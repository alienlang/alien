#ifndef ALIEN_ML_RT_CUDA_EP8_TRAIN_H
#define ALIEN_ML_RT_CUDA_EP8_TRAIN_H

/* -------------------------------------------------------------------------
 * 8-GPU Expert Parallelism (EP=1..16) Differentiable MoE Training & QLoRA
 * Extensions for alien-ml-rt:
 *   - Exact FP32 Top-K routing (E <= 256, K <= 16) with optional top-K renorm,
 *     Switch-Transformer auxiliary load-balancing loss + exact backward, and
 *     DeepSeek-style Auxiliary-Loss-Free dynamic routing bias updates.
 *   - True variable-length NCCL All-to-All (ncclGroupStart/Send/Recv/End, zero
 *     padding waste) for both Forward (dispatch + combine) and Backward
 *     (d_out dispatch + d_x combine), with hardware-timed comm telemetry.
 *   - Stacked per-rank W4A16 frozen base experts + BF16/FP32 LoRA (gate/up/down)
 *     using vectorized W4->BF16 dequantization + cuBLAS Tensor Core GEMMs
 *     (CUBLAS_COMPUTE_32F) and fused SwiGLU fwd/bwd in a single RPC per layer.
 *   - Bulk sharded safetensors expert W4 loader (streams & quantizes only
 *     experts [e_start .. e_start + E_local - 1] in 1 RPC per layer).
 *
 * RPC verbs (rt_cuda_ep8t_try_dispatch):
 *   EP8T_PREPARE
 *   EP8T_COMM_STATS reset
 *   EP8T_LOAD_MOE_SHARD_W4 fid layer e_start E_local I D g_c g_s u_c u_s d_c d_s
 *   EP8T_W4_QUANT_SYNTH w_src codes_u32 scales_f32 N K
 *   EP8T_AUXFREE_BIAS_UPD counts_i32 bias_f32 E gamma max_abs
 *   EP8T_MOE_EP_FWD pg_id seq plan_slot cache_bwd x_in w_router bias_h
 *                   g_c g_s u_c u_s d_c d_s ga16 gb16 ua16 ub16 da16 db16
 *                   ws_probs ws_ids ws_wts ws_perm ws_inv ws_ret out_y
 *                   aux_loss_out gcounts_out T D I E K_top rank lora_alpha
 *                   norm_topk aux_alpha
 *   EP8T_MOE_EP_BWD pg_id seq plan_slot x_in w_router dy_in
 *                   g_c g_s u_c u_s d_c d_s ga16 gb16 ua16 ub16 da16 db16
 *                   ws_probs ws_ids ws_wts ws_perm ws_ret
 *                   dx_out dw_router dga dgb dua dub dda ddb
 *                   T D I E K_top rank lora_alpha norm_topk aux_alpha
 *
 * RT_EP8T_PTX is generated from the CUDA C reference source kept in the `#if 0`
 * block below (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3, ".version" pinned to
 * 7.0; ptxas -arch=sm_80/sm_90 -v: 0 stack frame, 0 spills for every entry).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if 0
---- ep8t_kernels.cu (CUDA C reference source of RT_EP8T_PTX) ----
// Alien-ML EP=1..16 Differentiable MoE Training & W4A16 QLoRA kernels.
// Device-only build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 ep8t_kernels.cu, ".version" pinned to 7.0.

typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned long long u64;
typedef int i32;
struct __align__(16) u32x4 { u32 x, y, z, w; };

static __device__ __forceinline__ u32 ep_tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ep_ntid_x() { u32 r; asm("mov.u32 %0, %%ntid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ep_ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ep_ctaid_y() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ep_nctaid_x() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ void ep_bar() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ void ep_syncwarp() { asm volatile("bar.warp.sync -1;" ::: "memory"); }
static __device__ __forceinline__ float ep_bits_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u32 ep_f_bits(float x) { u32 r; asm("mov.b32 %0, %1;" : "=r"(r) : "f"(x)); return r; }
static __device__ __forceinline__ u16 ep_f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float ep_bf2f(u16 h) { return ep_bits_f(((u32)h) << 16); }
static __device__ __forceinline__ float ep_expf(float x) {
    float r;
    asm("ex2.approx.f32 %0, %1;" : "=f"(r) : "f"(x * 1.4426950408889634f));
    return r;
}
static __device__ __forceinline__ float ep_div_rn(float a, float b) {
    float r;
    asm("div.rn.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b));
    return r;
}
static __device__ __forceinline__ float ep_fma(float a, float b, float c) {
    float r;
    asm("fma.rn.f32 %0, %1, %2, %3;" : "=f"(r) : "f"(a), "f"(b), "f"(c));
    return r;
}
static __device__ __forceinline__ float ep_fabs(float x) {
    float r;
    asm("abs.f32 %0, %1;" : "=f"(r) : "f"(x));
    return r;
}
static __device__ __forceinline__ float ep_fmax(float a, float b) {
    float r;
    asm("max.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b));
    return r;
}
static __device__ __forceinline__ float ep_fmin(float a, float b) {
    float r;
    asm("min.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b));
    return r;
}
static __device__ __forceinline__ float ep_rint(float x) {
    float r;
    asm("cvt.rni.f32.f32 %0, %1;" : "=f"(r) : "f"(x));
    return r;
}
static __device__ __forceinline__ u32 ep_shfl_xor_u32(u32 v, int m) {
    u32 r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(r) : "r"(v), "r"(m));
    return r;
}
static __device__ __forceinline__ u32 ep_shfl_idx_u32(u32 v, u32 lane) {
    u32 r;
    asm volatile("shfl.sync.idx.b32 %0, %1, %2, 31, -1;" : "=r"(r) : "r"(v), "r"(lane));
    return r;
}
static __device__ __forceinline__ float ep_shfl_xor_f32(float v, int m) {
    return ep_bits_f(ep_shfl_xor_u32(ep_f_bits(v), m));
}
static __device__ __forceinline__ float ep_warp_sum(float x) {
    x += ep_shfl_xor_f32(x, 16);
    x += ep_shfl_xor_f32(x, 8);
    x += ep_shfl_xor_f32(x, 4);
    x += ep_shfl_xor_f32(x, 2);
    x += ep_shfl_xor_f32(x, 1);
    return x;
}
static __device__ __forceinline__ float ep_warp_max_f32(float x) {
    x = ep_fmax(x, ep_shfl_xor_f32(x, 16));
    x = ep_fmax(x, ep_shfl_xor_f32(x, 8));
    x = ep_fmax(x, ep_shfl_xor_f32(x, 4));
    x = ep_fmax(x, ep_shfl_xor_f32(x, 2));
    x = ep_fmax(x, ep_shfl_xor_f32(x, 1));
    return x;
}
static __device__ __forceinline__ u64 ep_warp_max_u64(u64 x) {
#pragma unroll
    for (int m = 16; m >= 1; m >>= 1) {
        u32 lo = ep_shfl_xor_u32((u32)x, m);
        u32 hi = ep_shfl_xor_u32((u32)(x >> 32), m);
        u64 o = ((u64)hi << 32) | (u64)lo;
        if (o > x) x = o;
    }
    return x;
}
static __device__ __forceinline__ u64 ep_rank_key(float x, u32 j) {
    if (!(x == x)) x = -3.4028234663852886e38f;
    if (x == 0.0f) x = 0.0f;
    u32 bits = ep_f_bits(x);
    u32 ord = (bits & 0x80000000u) ? ~bits : (bits ^ 0x80000000u);
    return ((u64)ord << 32) | (u64)(255u - j);
}
static __device__ __forceinline__ u32 ep_atom_add_smem_u32(u32 *p, u32 v) {
    u32 o;
    asm volatile("{ .reg .u64 sa; cvta.to.shared.u64 sa, %1; atom.shared.add.u32 %0, [sa], %2; }"
                 : "=r"(o) : "l"(p), "r"(v) : "memory");
    return o;
}
static __device__ __forceinline__ void ep_atom_add_smem_f32(float *p, float v) {
    asm volatile("{ .reg .u64 sa; cvta.to.shared.u64 sa, %0; red.shared.add.f32 [sa], %1; }"
                 :: "l"(p), "f"(v) : "memory");
}
static __device__ __forceinline__ void ep_atom_add_glob_u32(u32 *p, u32 v) {
    asm volatile("red.global.add.u32 [%0], %1;" :: "l"(p), "r"(v) : "memory");
}
static __device__ __forceinline__ void ep_atom_add_glob_f32(float *p, float v) {
    asm volatile("red.global.add.f32 [%0], %1;" :: "l"(p), "f"(v) : "memory");
}

// -------------------------------------------------------------------------
// 1. Exact Top-K Routing Forward (E <= 256, K <= 16) with optional Aux-Free bias
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(128)
ep8t_route_fwd(
    const float *__restrict__ logits,
    const float *__restrict__ bias,
    float *__restrict__ probs,
    i32 *__restrict__ topk_ids,
    float *__restrict__ topk_wts,
    u32 *__restrict__ counts,
    float *__restrict__ prob_sum,
    u32 T, u32 E, u32 K, u32 norm_topk)
{
    __shared__ u32 s_cnt[256];
    __shared__ float s_psum[256];
    u32 tid = ep_tid_x();
    for (u32 i = tid; i < E; i += 128u) {
        s_cnt[i] = 0u;
        s_psum[i] = 0.0f;
    }
    ep_bar();

    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 t = ep_ctaid_x() * 4u + warp;
    if (t < T) {
        const float *row = logits + (u64)t * (u64)E;
        float *prow = probs + (u64)t * (u64)E;
        float mx = -3.4028234663852886e38f;
        for (u32 j = lane; j < E; j += 32u) {
            float v = row[j];
            if (v > mx) mx = v;
        }
        mx = ep_warp_max_f32(mx);
        float esum = 0.0f;
        for (u32 j = lane; j < E; j += 32u) {
            esum += ep_expf(row[j] - mx);
        }
        esum = ep_warp_sum(esum);
        float inv = esum > 0.0f ? ep_div_rn(1.0f, esum) : 0.0f;

        for (u32 j = lane; j < E; j += 32u) {
            float p = ep_expf(row[j] - mx) * inv;
            prow[j] = p;
            ep_atom_add_smem_f32(&s_psum[j], p);
        }

        // Track already-picked mask per lane (up to 8 experts per lane for E <= 256).
        u32 picked_mask = 0u;
        i32 my_id = 0;
        float my_p = 0.0f;
        float sel_sum = 0.0f;
        for (u32 k = 0; k < K; ++k) {
            u64 best = 0ull;
            for (u32 g = 0; g < 8u; ++g) {
                u32 j = g * 32u + lane;
                if (j < E && ((picked_mask >> g) & 1u) == 0u) {
                    float sc = prow[j] + (bias ? bias[j] : 0.0f);
                    u64 ky = ep_rank_key(sc, j);
                    if (ky > best) best = ky;
                }
            }
            u64 win = ep_warp_max_u64(best);
            u32 we = 255u - (u32)(win & 255u);
            u32 wlane = we & 31u;
            u32 wg = we >> 5;
            if (lane == wlane) picked_mask |= (1u << wg);
            float wp_local = (lane == wlane) ? prow[we] : 0.0f;
            float wp = ep_bits_f(ep_shfl_idx_u32(ep_f_bits(wp_local), wlane));
            sel_sum += wp;
            if (lane == k) {
                my_id = (i32)we;
                my_p = wp;
                ep_atom_add_smem_u32(&s_cnt[we], 1u);
            }
        }
        if (lane < K) {
            u64 oidx = (u64)t * (u64)K + (u64)lane;
            topk_ids[oidx] = my_id;
            topk_wts[oidx] = (norm_topk != 0u && sel_sum > 0.0f) ? ep_div_rn(my_p, sel_sum) : my_p;
        }
    }
    ep_bar();
    for (u32 i = tid; i < E; i += 128u) {
        if (s_cnt[i] != 0u) ep_atom_add_glob_u32(&counts[i], s_cnt[i]);
        if (s_psum[i] != 0.0f) ep_atom_add_glob_f32(&prob_sum[i], s_psum[i]);
    }
}

// -------------------------------------------------------------------------
// 2. Exact Router Backward (Top-K renorm/raw + Switch Aux-Loss gradient) -> BF16
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(128)
ep8t_route_bwd(
    const float *__restrict__ probs,
    const i32 *__restrict__ topk_ids,
    const float *__restrict__ topk_wts,
    const float *__restrict__ d_wts,
    const i32 *__restrict__ gcounts,
    u16 *__restrict__ d_logits_bf16,
    u32 T, u32 E, u32 K, u32 norm_topk, float aux_grad_coeff)
{
    __shared__ i32 s_ids[4][16];
    __shared__ float s_gw[4][16];

    u32 tid = ep_tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 t = ep_ctaid_x() * 4u + warp;
    if (t >= T) return;

    float w_i = 0.0f, dw_i = 0.0f;
    i32 id_i = -1;
    if (lane < K) {
        u64 idx = (u64)t * (u64)K + (u64)lane;
        id_i = topk_ids[idx];
        w_i = topk_wts[idx];
        dw_i = d_wts[idx];
    }
    float dot = ep_warp_sum(lane < K ? w_i * dw_i : 0.0f);
    if (lane < K) {
        s_ids[warp][lane] = id_i;
        s_gw[warp][lane] = (norm_topk != 0u) ? (w_i * (dw_i - dot)) : dw_i;
    }
    ep_syncwarp();

    const float *prow = probs + (u64)t * (u64)E;
    u16 *drow = d_logits_bf16 + (u64)t * (u64)E;
    bool has_aux = (aux_grad_coeff != 0.0f) && (gcounts != 0);
    float s_aux = 0.0f;
    if (has_aux) {
        for (u32 j = lane; j < E; j += 32u) {
            s_aux += prow[j] * (aux_grad_coeff * (float)gcounts[j]);
        }
        s_aux = ep_warp_sum(s_aux);
    }

    for (u32 j = lane; j < E; j += 32u) {
        float dl = 0.0f;
        float p = prow[j];
        if (norm_topk != 0u) {
            if (has_aux) {
                float ga = aux_grad_coeff * (float)gcounts[j];
                dl = p * (ga - s_aux);
            }
            for (u32 k = 0; k < K; ++k) {
                if ((u32)s_ids[warp][k] == j) dl += s_gw[warp][k];
            }
        } else {
            float gp = has_aux ? (aux_grad_coeff * (float)gcounts[j]) : 0.0f;
            for (u32 k = 0; k < K; ++k) {
                if ((u32)s_ids[warp][k] == j) gp += s_gw[warp][k];
            }
            dl = p * (gp - (dot + s_aux));
        }
        drow[j] = ep_f2bf(dl);
    }
}

// -------------------------------------------------------------------------
// 3. Switch-Transformer Aux Loss Scalar: alpha * E * sum(f_i * P_i)
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_aux_loss_calc(
    const i32 *__restrict__ gcounts,
    const float *__restrict__ gprob_sum,
    float *__restrict__ aux_out,
    u32 E, u32 T_global, u32 K, float aux_alpha)
{
    __shared__ float s_part[8];
    u32 tid = ep_tid_x();
    u32 lane = tid & 31u;
    u32 warp = tid >> 5;
    float v = 0.0f;
    if (tid < E && T_global > 0u && K > 0u) {
        float fi = ep_div_rn((float)gcounts[tid], (float)((u64)T_global * (u64)K));
        float pi = ep_div_rn(gprob_sum[tid], (float)T_global);
        v = fi * pi;
    }
    v = ep_warp_sum(v);
    if (lane == 0u) s_part[warp] = v;
    ep_bar();
    if (tid == 0u) {
        float tot = 0.0f;
        for (u32 w = 0; w < 8u; ++w) tot += s_part[w];
        aux_out[0] = aux_alpha * (float)E * tot;
    }
}

// -------------------------------------------------------------------------
// 4. DeepSeek-style Aux-Free Dynamic Bias Update (zero-gradient balancing)
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_auxfree_bias_upd(
    const i32 *__restrict__ gcounts,
    float *__restrict__ bias,
    u32 E, float gamma, float max_abs)
{
    __shared__ float s_part[8];
    __shared__ float s_mean;
    u32 tid = ep_tid_x();
    u32 lane = tid & 31u;
    u32 warp = tid >> 5;
    float c = (tid < E) ? (float)gcounts[tid] : 0.0f;
    float wsum = ep_warp_sum(c);
    if (lane == 0u) s_part[warp] = wsum;
    ep_bar();
    if (tid == 0u) {
        float tot = 0.0f;
        for (u32 w = 0; w < 8u; ++w) tot += s_part[w];
        s_mean = (E > 0u) ? ep_div_rn(tot, (float)E) : 0.0f;
    }
    ep_bar();
    if (tid < E) {
        float b = bias[tid];
        float mean = s_mean;
        if (c > mean) b -= gamma;
        else if (c < mean) b += gamma;
        b = ep_fmin(ep_fmax(b, -max_abs), max_abs);
        bias[tid] = b;
    }
}

// -------------------------------------------------------------------------
// 5. Build Expert-Sorted Permutation (perm_pos[p] = sorted_row, inv_pos[s] = p)
//    Preserves exact increasing slot order within each expert for total <= 4096
//    so 1-GPU and EP=W receive identical row ordering per expert; atomic fast path above.
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_build_perm(
    const i32 *__restrict__ topk_ids,
    const i32 *__restrict__ src_offs,
    i32 *__restrict__ perm_pos,
    i32 *__restrict__ inv_pos,
    u32 total, u32 E)
{
    __shared__ u32 s_cur[256];
    u32 tid = ep_tid_x();
    if (total <= 4096u) {
        if (tid < E) {
            u32 dst = (u32)src_offs[tid];
            for (u32 p = 0u; p < total; ++p) {
                if ((u32)topk_ids[p] == tid) {
                    if (dst < total) {
                        perm_pos[p] = (i32)dst;
                        inv_pos[dst] = (i32)p;
                    }
                    dst++;
                }
            }
        }
        return;
    }
    if (tid < E) s_cur[tid] = (u32)src_offs[tid];
    ep_bar();
    for (u32 p = tid; p < total; p += 256u) {
        u32 e = (u32)topk_ids[p];
        if (e < E) {
            u32 dst = ep_atom_add_smem_u32(&s_cur[e], 1u);
            if (dst < total) {
                perm_pos[p] = (i32)dst;
                inv_pos[dst] = (i32)p;
            }
        }
    }
}

// -------------------------------------------------------------------------
// 6. Gather BF16 Token Rows into Expert-Sorted Send Buffer (128-bit uint4)
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_gather_rows_bf16(
    const u16 *__restrict__ src_x,
    const i32 *__restrict__ inv_pos,
    u16 *__restrict__ dst_send,
    u32 total, u32 D, u32 K)
{
    u32 s = ep_ctaid_x();
    if (s >= total) return;
    u32 p = (u32)inv_pos[s];
    if (p >= total) return;
    u32 t = p / K;
    u32 vcols = D >> 3;
    const u32x4 *sp = (const u32x4 *)(src_x + (u64)t * (u64)D);
    u32x4 *dp = (u32x4 *)(dst_send + (u64)s * (u64)D);
    for (u32 i = ep_tid_x(); i < vcols; i += 256u) {
        dp[i] = sp[i];
    }
}

// -------------------------------------------------------------------------
// 7. Copy Row Spans BF16 (recv_buf <-> local_expert_buf, 128-bit uint4)
//    span table layout: 3 u32 per span: (recv_row, local_row, n_rows)
//    reverse == 0: local[local_row + r] = recv[recv_row + r]
//    reverse == 1: recv[recv_row + r] = local[local_row + r]
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_copy_spans_bf16(
    u16 *__restrict__ recv_buf,
    u16 *__restrict__ local_buf,
    const u32 *__restrict__ spans,
    u32 n_spans, u32 D, u32 reverse)
{
    u32 sid = ep_ctaid_x();
    if (sid >= n_spans) return;
    u32 r0 = spans[sid * 3u + 0u];
    u32 l0 = spans[sid * 3u + 1u];
    u32 nr = spans[sid * 3u + 2u];
    u32 vcols = D >> 3;
    u64 total_v = (u64)nr * (u64)vcols;
    u32x4 *rp = (u32x4 *)(recv_buf + (u64)r0 * (u64)D);
    u32x4 *lp = (u32x4 *)(local_buf + (u64)l0 * (u64)D);
    for (u64 i = ep_tid_x(); i < total_v; i += 256u) {
        if (reverse == 0u) lp[i] = rp[i];
        else rp[i] = lp[i];
    }
}

// -------------------------------------------------------------------------
// 8. Weighted Combine Forward (ret_buf[perm_pos[t*K+k]] * topk_wts -> out)
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_combine_fwd_bf16(
    const u16 *__restrict__ ret_buf,
    const i32 *__restrict__ perm_pos,
    const float *__restrict__ topk_wts,
    u16 *__restrict__ out_y,
    u32 T, u32 D, u32 K)
{
    u32 t = ep_ctaid_x();
    if (t >= T) return;
    u64 total = (u64)T * (u64)K;
    u32 tid = ep_tid_x();
    for (u32 d = tid; d < D; d += 256u) {
        float acc = 0.0f;
        for (u32 k = 0; k < K; ++k) {
            u64 p = (u64)t * (u64)K + (u64)k;
            u32 s = (u32)perm_pos[p];
            if ((u64)s < total) {
                float w = topk_wts[p];
                acc = ep_fma(w, ep_bf2f(ret_buf[(u64)s * (u64)D + (u64)d]), acc);
            }
        }
        out_y[(u64)t * (u64)D + (u64)d] = ep_f2bf(acc);
    }
}

// -------------------------------------------------------------------------
// 9. Fused Combine Backward:
//    - d_ret[perm_pos[t*K+k], d] = w * d_out[t, d]
//    - d_wts[t, k] = sum_d d_out[t, d] * ret_buf[perm_pos[t*K+k], d]
//    Grid: (T, K), Block: 256 threads
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_combine_bwd_bf16(
    const u16 *__restrict__ d_out,
    const u16 *__restrict__ ret_buf,
    const i32 *__restrict__ perm_pos,
    const float *__restrict__ topk_wts,
    u16 *__restrict__ d_ret,
    float *__restrict__ d_wts,
    u32 T, u32 D, u32 K)
{
    __shared__ float s_part[8];
    u32 t = ep_ctaid_x();
    u32 k = ep_ctaid_y();
    if (t >= T || k >= K) return;
    u32 tid = ep_tid_x();
    u32 lane = tid & 31u;
    u32 warp = tid >> 5;
    u64 total = (u64)T * (u64)K;
    u64 p = (u64)t * (u64)K + (u64)k;
    u32 s = (u32)perm_pos[p];
    if ((u64)s >= total) {
        if (tid == 0u) d_wts[p] = 0.0f;
        return;
    }
    float w = topk_wts[p];
    const u16 *dy_row = d_out + (u64)t * (u64)D;
    const u16 *ry_row = ret_buf + (u64)s * (u64)D;
    u16 *dr_row = d_ret + (u64)s * (u64)D;
    float acc = 0.0f;
    for (u32 d = tid; d < D; d += 256u) {
        float dy = ep_bf2f(dy_row[d]);
        float ry = ep_bf2f(ry_row[d]);
        dr_row[d] = ep_f2bf(w * dy);
        acc = ep_fma(dy, ry, acc);
    }
    acc = ep_warp_sum(acc);
    if (lane == 0u) s_part[warp] = acc;
    ep_bar();
    if (tid == 0u) {
        float tot = 0.0f;
        for (u32 i = 0; i < 8u; ++i) tot += s_part[i];
        d_wts[p] = tot;
    }
}

// -------------------------------------------------------------------------
// 10. Unweighted Scatter-Add for Expert Input Gradients (d_send -> dx)
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_scatter_dx_bf16(
    const u16 *__restrict__ d_send,
    const i32 *__restrict__ perm_pos,
    u16 *__restrict__ dx_out,
    u32 T, u32 D, u32 K)
{
    u32 t = ep_ctaid_x();
    if (t >= T) return;
    u64 total = (u64)T * (u64)K;
    for (u32 d = ep_tid_x(); d < D; d += 256u) {
        float acc = 0.0f;
        for (u32 k = 0; k < K; ++k) {
            u32 s = (u32)perm_pos[(u64)t * (u64)K + (u64)k];
            if ((u64)s < total) acc += ep_bf2f(d_send[(u64)s * (u64)D + (u64)d]);
        }
        dx_out[(u64)t * (u64)D + (u64)d] = ep_f2bf(acc);
    }
}

// -------------------------------------------------------------------------
// 11. Vectorized Symmetric W4 (group=128, zero=8) -> BF16 Dequant (128-bit store)
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_w4_dequant_bf16(
    const u32 *__restrict__ codes,
    const float *__restrict__ scales,
    u16 *__restrict__ out_bf16,
    u32 N, u32 K)
{
    u32 wpr = K >> 3;
    u32 gpr = K >> 7;
    u64 total = (u64)N * (u64)wpr;
    u64 stride = (u64)ep_ntid_x() * (u64)ep_nctaid_x();
    u32x4 *dst = (u32x4 *)out_bf16;
    for (u64 wi = (u64)ep_ctaid_x() * (u64)ep_ntid_x() + (u64)ep_tid_x(); wi < total; wi += stride) {
        u32 row = (u32)(wi / (u64)wpr);
        u32 wcol = (u32)(wi - (u64)row * (u64)wpr);
        u32 grp = wcol >> 4;
        float sc = scales[(u64)row * (u64)gpr + (u64)grp];
        u32 word = codes[wi];
        u16 b0 = ep_f2bf((float)((int)(word & 15u) - 8) * sc);
        u16 b1 = ep_f2bf((float)((int)((word >> 4) & 15u) - 8) * sc);
        u16 b2 = ep_f2bf((float)((int)((word >> 8) & 15u) - 8) * sc);
        u16 b3 = ep_f2bf((float)((int)((word >> 12) & 15u) - 8) * sc);
        u16 b4 = ep_f2bf((float)((int)((word >> 16) & 15u) - 8) * sc);
        u16 b5 = ep_f2bf((float)((int)((word >> 20) & 15u) - 8) * sc);
        u16 b6 = ep_f2bf((float)((int)((word >> 24) & 15u) - 8) * sc);
        u16 b7 = ep_f2bf((float)((int)((word >> 28) & 15u) - 8) * sc);
        u32x4 out;
        out.x = (u32)b0 | ((u32)b1 << 16);
        out.y = (u32)b2 | ((u32)b3 << 16);
        out.z = (u32)b4 | ((u32)b5 << 16);
        out.w = (u32)b6 | ((u32)b7 << 16);
        dst[wi] = out;
    }
}

// -------------------------------------------------------------------------
// 12. Symmetric W4 Quantizer (group=128, zero=8) from BF16 or F32
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_w4_quant_g128(
    const void *__restrict__ src,
    u32 is_bf16,
    u32 *__restrict__ codes,
    float *__restrict__ scales,
    u32 N, u32 K)
{
    u32 lane = ep_tid_x() & 31u;
    u32 gpr = K >> 7;
    u64 warp = ((u64)ep_ctaid_x() * 256ull + (u64)ep_tid_x()) >> 5;
    if (warp >= (u64)N * (u64)gpr) return;
    u32 row = (u32)(warp / (u64)gpr);
    u32 grp = (u32)(warp - (u64)row * (u64)gpr);
    u64 base = (u64)row * (u64)K + (u64)grp * 128ull + (u64)lane * 4ull;
    float v0, v1, v2, v3;
    if (is_bf16 != 0u) {
        const u16 *p = (const u16 *)src + base;
        v0 = ep_bf2f(p[0]); v1 = ep_bf2f(p[1]); v2 = ep_bf2f(p[2]); v3 = ep_bf2f(p[3]);
    } else {
        const float *p = (const float *)src + base;
        v0 = p[0]; v1 = p[1]; v2 = p[2]; v3 = p[3];
    }
    float amax = ep_fmax(ep_fmax(ep_fabs(v0), ep_fabs(v1)), ep_fmax(ep_fabs(v2), ep_fabs(v3)));
    amax = ep_warp_max_f32(amax);
    float sc = ep_div_rn(amax, 7.0f);
    u32 nibs = 0u;
    float vs[4] = {v0, v1, v2, v3};
#pragma unroll
    for (u32 i = 0; i < 4u; ++i) {
        float q = (sc > 0.0f) ? ep_rint(ep_div_rn(vs[i], sc)) : 0.0f;
        q = ep_fmin(ep_fmax(q, -8.0f), 7.0f);
        u32 code = (u32)((int)q + 8);
        u32 pos = ((lane & 1u) << 2) + i;
        nibs |= (code << (pos << 2));
    }
    nibs |= ep_shfl_xor_u32(nibs, 1);
    if ((lane & 1u) == 0u) {
        u64 widx = (u64)row * (u64)(K >> 3) + (u64)grp * 16ull + (u64)(lane >> 1);
        codes[widx] = nibs;
    }
    if (lane == 0u) {
        scales[(u64)row * (u64)gpr + (u64)grp] = sc;
    }
}

// -------------------------------------------------------------------------
// 13. Fused SwiGLU Forward & Backward (BF16)
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
ep8t_swiglu_fwd_bf16(
    const u16 *__restrict__ gate,
    const u16 *__restrict__ up,
    u16 *__restrict__ act,
    u64 n)
{
    u64 stride = (u64)ep_ntid_x() * (u64)ep_nctaid_x();
    for (u64 i = (u64)ep_ctaid_x() * (u64)ep_ntid_x() + (u64)ep_tid_x(); i < n; i += stride) {
        float g = ep_bf2f(gate[i]);
        float u = ep_bf2f(up[i]);
        float sig = ep_div_rn(1.0f, 1.0f + ep_expf(-g));
        act[i] = ep_f2bf((g * sig) * u);
    }
}

extern "C" __global__ void __launch_bounds__(256)
ep8t_swiglu_bwd_bf16(
    const u16 *__restrict__ gate,
    const u16 *__restrict__ up,
    const u16 *__restrict__ dact,
    u16 *__restrict__ dgate,
    u16 *__restrict__ dup,
    u64 n)
{
    u64 stride = (u64)ep_ntid_x() * (u64)ep_nctaid_x();
    for (u64 i = (u64)ep_ctaid_x() * (u64)ep_ntid_x() + (u64)ep_tid_x(); i < n; i += stride) {
        float g = ep_bf2f(gate[i]);
        float u = ep_bf2f(up[i]);
        float da = ep_bf2f(dact[i]);
        float sig = ep_div_rn(1.0f, 1.0f + ep_expf(-g));
        float silu = g * sig;
        float dsilu = sig * (1.0f + g * (1.0f - sig));
        dgate[i] = ep_f2bf(da * u * dsilu);
        dup[i] = ep_f2bf(da * silu);
    }
}
#endif

static const char RT_EP8T_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry ep8t_route_fwd(\n"
    "  .param .u64 ep8t_route_fwd_param_0,\n"
    "  .param .u64 ep8t_route_fwd_param_1,\n"
    "  .param .u64 ep8t_route_fwd_param_2,\n"
    "  .param .u64 ep8t_route_fwd_param_3,\n"
    "  .param .u64 ep8t_route_fwd_param_4,\n"
    "  .param .u64 ep8t_route_fwd_param_5,\n"
    "  .param .u64 ep8t_route_fwd_param_6,\n"
    "  .param .u32 ep8t_route_fwd_param_7,\n"
    "  .param .u32 ep8t_route_fwd_param_8,\n"
    "  .param .u32 ep8t_route_fwd_param_9,\n"
    "  .param .u32 ep8t_route_fwd_param_10\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<123>;\n"
    "  .reg .f32   %f<171>;\n"
    "  .reg .b32   %r<297>;\n"
    "  .reg .b64   %rd<210>;\n"
    "  .shared .align 4 .b8 _ZZ14ep8t_route_fwdE5s_cnt[1024];\n"
    "  .shared .align 4 .b8 _ZZ14ep8t_route_fwdE6s_psum[1024];\n"
    "  ld.param.u64   %rd44, [ep8t_route_fwd_param_0];\n"
    "  ld.param.u64   %rd38, [ep8t_route_fwd_param_1];\n"
    "  ld.param.u64   %rd39, [ep8t_route_fwd_param_2];\n"
    "  ld.param.u32   %r34, [ep8t_route_fwd_param_7];\n"
    "  ld.param.u32   %r35, [ep8t_route_fwd_param_8];\n"
    "  ld.param.u32   %r36, [ep8t_route_fwd_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd44;\n"
    "  cvta.to.global.u64   %rd2, %rd39;\n"
    "  mov.u32 %r296, %tid.x;\n"
    "  setp.ge.u32   %p2, %r296, %r35;\n"
    "  @%p2 bra   $L__BB0_3;\n"
    "  mov.u32   %r286, %r296;\n"
    "$L__BB0_2:\n"
    "  shl.b32   %r39, %r286, 2;\n"
    "  mov.u32   %r40, _ZZ14ep8t_route_fwdE5s_cnt;\n"
    "  add.s32   %r41, %r40, %r39;\n"
    "  mov.u32   %r42, 0;\n"
    "  st.shared.u32   [%r41], %r42;\n"
    "  mov.u32   %r43, _ZZ14ep8t_route_fwdE6s_psum;\n"
    "  add.s32   %r44, %r43, %r39;\n"
    "  st.shared.u32   [%r44], %r42;\n"
    "  add.s32   %r286, %r286, 128;\n"
    "  setp.lt.u32   %p3, %r286, %r35;\n"
    "  @%p3 bra   $L__BB0_2;\n"
    "$L__BB0_3:\n"
    "  bar.sync 0;\n"
    "  and.b32    %r4, %r296, 31;\n"
    "  mov.u32 %r45, %ctaid.x;\n"
    "  shl.b32   %r46, %r45, 2;\n"
    "  shr.u32   %r47, %r296, 5;\n"
    "  add.s32   %r5, %r46, %r47;\n"
    "  setp.ge.u32   %p4, %r5, %r34;\n"
    "  @%p4 bra   $L__BB0_59;\n"
    "  mul.wide.u32   %rd4, %r5, %r35;\n"
    "  setp.ge.u32   %p5, %r4, %r35;\n"
    "  mov.f32   %f160, 0fFF7FFFFF;\n"
    "  @%p5 bra   $L__BB0_7;\n"
    "  mov.f32   %f160, 0fFF7FFFFF;\n"
    "  mov.u32   %r287, %r4;\n"
    "$L__BB0_6:\n"
    "  cvt.u64.u32   %rd45, %r287;\n"
    "  add.s64   %rd46, %rd4, %rd45;\n"
    "  shl.b64   %rd47, %rd46, 2;\n"
    "  add.s64   %rd48, %rd1, %rd47;\n"
    "  ld.global.nc.f32   %f25, [%rd48];\n"
    "  setp.gt.f32   %p6, %f25, %f160;\n"
    "  selp.f32   %f160, %f25, %f160, %p6;\n"
    "  add.s32   %r287, %r287, 32;\n"
    "  setp.lt.u32   %p7, %r287, %r35;\n"
    "  @%p7 bra   $L__BB0_6;\n"
    "$L__BB0_7:\n"
    "  mov.b32 %r48, %f160;\n"
    "  mov.u32   %r51, 16;\n"
    "  shfl.sync.bfly.b32 %r49, %r48, %r51, 31, -1;\n"
    "  mov.b32 %f27, %r49;\n"
    "  max.f32 %f28, %f160, %f27;\n"
    "  mov.b32 %r53, %f28;\n"
    "  mov.u32   %r56, 8;\n"
    "  shfl.sync.bfly.b32 %r54, %r53, %r56, 31, -1;\n"
    "  mov.b32 %f32, %r54;\n"
    "  max.f32 %f33, %f28, %f32;\n"
    "  mov.b32 %r58, %f33;\n"
    "  mov.u32   %r61, 4;\n"
    "  shfl.sync.bfly.b32 %r59, %r58, %r61, 31, -1;\n"
    "  mov.b32 %f37, %r59;\n"
    "  max.f32 %f38, %f33, %f37;\n"
    "  mov.b32 %r63, %f38;\n"
    "  mov.u32   %r66, 2;\n"
    "  shfl.sync.bfly.b32 %r64, %r63, %r66, 31, -1;\n"
    "  mov.b32 %f42, %r64;\n"
    "  max.f32 %f43, %f38, %f42;\n"
    "  mov.b32 %r68, %f43;\n"
    "  mov.u32   %r71, 1;\n"
    "  shfl.sync.bfly.b32 %r69, %r68, %r71, 31, -1;\n"
    "  mov.b32 %f47, %r69;\n"
    "  max.f32 %f48, %f43, %f47;\n"
    "  mov.f32   %f163, 0f00000000;\n"
    "  mov.f32   %f162, %f163;\n"
    "  @%p5 bra   $L__BB0_10;\n"
    "  mov.f32   %f162, 0f00000000;\n"
    "  mov.u32   %r288, %r4;\n"
    "$L__BB0_9:\n"
    "  cvt.u64.u32   %rd49, %r288;\n"
    "  add.s64   %rd50, %rd4, %rd49;\n"
    "  shl.b64   %rd51, %rd50, 2;\n"
    "  add.s64   %rd52, %rd1, %rd51;\n"
    "  ld.global.nc.f32   %f55, [%rd52];\n"
    "  sub.f32   %f56, %f55, %f48;\n"
    "  mul.f32   %f54, %f56, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f53, %f54;\n"
    "  add.f32   %f162, %f162, %f53;\n"
    "  add.s32   %r288, %r288, 32;\n"
    "  setp.lt.u32   %p9, %r288, %r35;\n"
    "  @%p9 bra   $L__BB0_9;\n"
    "$L__BB0_10:\n"
    "  mov.b32 %r73, %f162;\n"
    "  shfl.sync.bfly.b32 %r74, %r73, %r51, 31, -1;\n"
    "  mov.b32 %f58, %r74;\n"
    "  add.f32   %f59, %f162, %f58;\n"
    "  mov.b32 %r78, %f59;\n"
    "  shfl.sync.bfly.b32 %r79, %r78, %r56, 31, -1;\n"
    "  mov.b32 %f60, %r79;\n"
    "  add.f32   %f61, %f59, %f60;\n"
    "  mov.b32 %r83, %f61;\n"
    "  shfl.sync.bfly.b32 %r84, %r83, %r61, 31, -1;\n"
    "  mov.b32 %f62, %r84;\n"
    "  add.f32   %f63, %f61, %f62;\n"
    "  mov.b32 %r88, %f63;\n"
    "  shfl.sync.bfly.b32 %r89, %r88, %r66, 31, -1;\n"
    "  mov.b32 %f64, %r89;\n"
    "  add.f32   %f65, %f63, %f64;\n"
    "  mov.b32 %r93, %f65;\n"
    "  shfl.sync.bfly.b32 %r94, %r93, %r71, 31, -1;\n"
    "  mov.b32 %f66, %r94;\n"
    "  add.f32   %f8, %f65, %f66;\n"
    "  setp.leu.f32   %p10, %f8, 0f00000000;\n"
    "  @%p10 bra   $L__BB0_12;\n"
    "  mov.f32   %f69, 0f3F800000;\n"
    "  div.rn.f32 %f163, %f69, %f8;\n"
    "$L__BB0_12:\n"
    "  @%p5 bra   $L__BB0_15;\n"
    "  mov.u32   %r98, _ZZ14ep8t_route_fwdE6s_psum;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r98;\n"
    "    cvta.shared.u64   %rd60, %tmp; }\n"
    "  mov.u32   %r289, %r4;\n"
    "$L__BB0_14:\n"
    "  cvt.u64.u32   %rd54, %r289;\n"
    "  add.s64   %rd55, %rd4, %rd54;\n"
    "  shl.b64   %rd56, %rd55, 2;\n"
    "  add.s64   %rd57, %rd1, %rd56;\n"
    "  ld.global.nc.f32   %f74, [%rd57];\n"
    "  sub.f32   %f75, %f74, %f48;\n"
    "  mul.f32   %f72, %f75, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f71, %f72;\n"
    "  mul.f32   %f73, %f163, %f71;\n"
    "  add.s64   %rd58, %rd2, %rd56;\n"
    "  st.global.f32   [%rd58], %f73;\n"
    "  mul.wide.u32   %rd59, %r289, 4;\n"
    "  add.s64   %rd53, %rd60, %rd59;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd53; red.shared.add.f32 [sa], %f73; }\n"
    "  add.s32   %r289, %r289, 32;\n"
    "  setp.lt.u32   %p12, %r289, %r35;\n"
    "  @%p12 bra   $L__BB0_14;\n"
    "$L__BB0_15:\n"
    "  setp.eq.s32   %p13, %r36, 0;\n"
    "  mov.f32   %f167, 0f00000000;\n"
    "  mov.u32   %r294, 0;\n"
    "  mov.f32   %f169, %f167;\n"
    "  @%p13 bra   $L__BB0_55;\n"
    "  cvt.u64.u32   %rd61, %r4;\n"
    "  add.s64   %rd62, %rd4, %rd61;\n"
    "  shl.b64   %rd63, %rd62, 2;\n"
    "  add.s64   %rd5, %rd2, %rd63;\n"
    "  or.b32    %r12, %r4, 32;\n"
    "  or.b32    %r13, %r4, 64;\n"
    "  or.b32    %r14, %r4, 96;\n"
    "  or.b32    %r15, %r4, 128;\n"
    "  or.b32    %r16, %r4, 160;\n"
    "  or.b32    %r17, %r4, 192;\n"
    "  or.b32    %r18, %r4, 224;\n"
    "  neg.s32   %r290, %r4;\n"
    "  mov.u32   %r291, 0;\n"
    "  mov.f32   %f169, 0f00000000;\n"
    "  mov.f32   %f167, %f169;\n"
    "  mov.u32   %r294, %r291;\n"
    "  mov.u32   %r293, %r291;\n"
    "$L__BB0_17:\n"
    "  and.b32    %r103, %r293, 1;\n"
    "  setp.eq.b32   %p14, %r103, 1;\n"
    "  not.pred   %p15, %p14;\n"
    "  setp.lt.u32   %p16, %r4, %r35;\n"
    "  and.pred    %p1, %p16, %p15;\n"
    "  mov.u64   %rd196, 0;\n"
    "  setp.eq.s64   %p17, %rd38, 0;\n"
    "  @%p17 bra   $L__BB0_34;\n"
    "  not.pred   %p18, %p1;\n"
    "  @%p18 bra   $L__BB0_20;\n"
    "  ld.global.f32   %f81, [%rd5];\n"
    "  and.b32    %r105, %r296, 31;\n"
    "  cvta.to.global.u64   %rd65, %rd38;\n"
    "  shl.b32   %r106, %r296, 2;\n"
    "  cvt.u64.u32   %rd66, %r106;\n"
    "  and.b64    %rd67, %rd66, 124;\n"
    "  add.s64   %rd68, %rd65, %rd67;\n"
    "  ld.global.nc.f32   %f82, [%rd68];\n"
    "  add.f32   %f83, %f81, %f82;\n"
    "  setp.nan.f32   %p19, %f83, %f83;\n"
    "  selp.f32   %f84, 0fFF7FFFFF, %f83, %p19;\n"
    "  setp.eq.f32   %p20, %f84, 0f00000000;\n"
    "  selp.f32   %f80, 0f00000000, %f84, %p20;\n"
    "  mov.b32 %r104, %f80;\n"
    "  setp.lt.s32   %p21, %r104, 0;\n"
    "  selp.b32   %r107, -1, -2147483648, %p21;\n"
    "  xor.b32    %r108, %r107, %r104;\n"
    "  cvt.u64.u32   %rd69, %r108;\n"
    "  xor.b32    %r109, %r105, 255;\n"
    "  cvt.u64.u32   %rd70, %r109;\n"
    "  bfi.b64   %rd196, %rd69, %rd70, 32, 32;\n"
    "$L__BB0_20:\n"
    "  shr.u32   %r110, %r293, 1;\n"
    "  and.b32    %r111, %r110, 1;\n"
    "  setp.eq.b32   %p22, %r111, 1;\n"
    "  setp.ge.u32   %p23, %r12, %r35;\n"
    "  or.pred    %p24, %p23, %p22;\n"
    "  @%p24 bra   $L__BB0_22;\n"
    "  and.b32    %r113, %r296, 31;\n"
    "  cvta.to.global.u64   %rd71, %rd38;\n"
    "  shl.b32   %r114, %r296, 2;\n"
    "  cvt.u64.u32   %rd72, %r114;\n"
    "  and.b64    %rd73, %rd72, 124;\n"
    "  add.s64   %rd74, %rd71, %rd73;\n"
    "  ld.global.nc.f32   %f86, [%rd74+128];\n"
    "  ld.global.f32   %f87, [%rd5+128];\n"
    "  add.f32   %f88, %f87, %f86;\n"
    "  setp.nan.f32   %p25, %f88, %f88;\n"
    "  selp.f32   %f89, 0fFF7FFFFF, %f88, %p25;\n"
    "  setp.eq.f32   %p26, %f89, 0f00000000;\n"
    "  selp.f32   %f85, 0f00000000, %f89, %p26;\n"
    "  mov.b32 %r112, %f85;\n"
    "  setp.lt.s32   %p27, %r112, 0;\n"
    "  selp.b32   %r115, -1, -2147483648, %p27;\n"
    "  xor.b32    %r116, %r115, %r112;\n"
    "  cvt.u64.u32   %rd75, %r116;\n"
    "  mov.u32   %r117, 223;\n"
    "  sub.s32   %r118, %r117, %r113;\n"
    "  cvt.u64.u32   %rd76, %r118;\n"
    "  bfi.b64   %rd77, %rd75, %rd76, 32, 32;\n"
    "  max.u64   %rd196, %rd77, %rd196;\n"
    "$L__BB0_22:\n"
    "  shr.u32   %r119, %r293, 2;\n"
    "  and.b32    %r120, %r119, 1;\n"
    "  setp.eq.b32   %p28, %r120, 1;\n"
    "  setp.ge.u32   %p29, %r13, %r35;\n"
    "  or.pred    %p30, %p29, %p28;\n"
    "  @%p30 bra   $L__BB0_24;\n"
    "  and.b32    %r122, %r296, 31;\n"
    "  cvta.to.global.u64   %rd78, %rd38;\n"
    "  shl.b32   %r123, %r296, 2;\n"
    "  cvt.u64.u32   %rd79, %r123;\n"
    "  and.b64    %rd80, %rd79, 124;\n"
    "  add.s64   %rd81, %rd78, %rd80;\n"
    "  ld.global.nc.f32   %f91, [%rd81+256];\n"
    "  ld.global.f32   %f92, [%rd5+256];\n"
    "  add.f32   %f93, %f92, %f91;\n"
    "  setp.nan.f32   %p31, %f93, %f93;\n"
    "  selp.f32   %f94, 0fFF7FFFFF, %f93, %p31;\n"
    "  setp.eq.f32   %p32, %f94, 0f00000000;\n"
    "  selp.f32   %f90, 0f00000000, %f94, %p32;\n"
    "  mov.b32 %r121, %f90;\n"
    "  setp.lt.s32   %p33, %r121, 0;\n"
    "  selp.b32   %r124, -1, -2147483648, %p33;\n"
    "  xor.b32    %r125, %r124, %r121;\n"
    "  cvt.u64.u32   %rd82, %r125;\n"
    "  mov.u32   %r126, 191;\n"
    "  sub.s32   %r127, %r126, %r122;\n"
    "  cvt.u64.u32   %rd83, %r127;\n"
    "  bfi.b64   %rd84, %rd82, %rd83, 32, 32;\n"
    "  max.u64   %rd196, %rd84, %rd196;\n"
    "$L__BB0_24:\n"
    "  shr.u32   %r128, %r293, 3;\n"
    "  and.b32    %r129, %r128, 1;\n"
    "  setp.eq.b32   %p34, %r129, 1;\n"
    "  setp.ge.u32   %p35, %r14, %r35;\n"
    "  or.pred    %p36, %p35, %p34;\n"
    "  @%p36 bra   $L__BB0_26;\n"
    "  and.b32    %r131, %r296, 31;\n"
    "  cvta.to.global.u64   %rd85, %rd38;\n"
    "  shl.b32   %r132, %r296, 2;\n"
    "  cvt.u64.u32   %rd86, %r132;\n"
    "  and.b64    %rd87, %rd86, 124;\n"
    "  add.s64   %rd88, %rd85, %rd87;\n"
    "  ld.global.nc.f32   %f96, [%rd88+384];\n"
    "  ld.global.f32   %f97, [%rd5+384];\n"
    "  add.f32   %f98, %f97, %f96;\n"
    "  setp.nan.f32   %p37, %f98, %f98;\n"
    "  selp.f32   %f99, 0fFF7FFFFF, %f98, %p37;\n"
    "  setp.eq.f32   %p38, %f99, 0f00000000;\n"
    "  selp.f32   %f95, 0f00000000, %f99, %p38;\n"
    "  mov.b32 %r130, %f95;\n"
    "  setp.lt.s32   %p39, %r130, 0;\n"
    "  selp.b32   %r133, -1, -2147483648, %p39;\n"
    "  xor.b32    %r134, %r133, %r130;\n"
    "  cvt.u64.u32   %rd89, %r134;\n"
    "  mov.u32   %r135, 159;\n"
    "  sub.s32   %r136, %r135, %r131;\n"
    "  cvt.u64.u32   %rd90, %r136;\n"
    "  bfi.b64   %rd91, %rd89, %rd90, 32, 32;\n"
    "  max.u64   %rd196, %rd91, %rd196;\n"
    "$L__BB0_26:\n"
    "  shr.u32   %r137, %r293, 4;\n"
    "  and.b32    %r138, %r137, 1;\n"
    "  setp.eq.b32   %p40, %r138, 1;\n"
    "  setp.ge.u32   %p41, %r15, %r35;\n"
    "  or.pred    %p42, %p41, %p40;\n"
    "  @%p42 bra   $L__BB0_28;\n"
    "  and.b32    %r140, %r296, 31;\n"
    "  cvta.to.global.u64   %rd92, %rd38;\n"
    "  shl.b32   %r141, %r296, 2;\n"
    "  cvt.u64.u32   %rd93, %r141;\n"
    "  and.b64    %rd94, %rd93, 124;\n"
    "  add.s64   %rd95, %rd92, %rd94;\n"
    "  ld.global.nc.f32   %f101, [%rd95+512];\n"
    "  ld.global.f32   %f102, [%rd5+512];\n"
    "  add.f32   %f103, %f102, %f101;\n"
    "  setp.nan.f32   %p43, %f103, %f103;\n"
    "  selp.f32   %f104, 0fFF7FFFFF, %f103, %p43;\n"
    "  setp.eq.f32   %p44, %f104, 0f00000000;\n"
    "  selp.f32   %f100, 0f00000000, %f104, %p44;\n"
    "  mov.b32 %r139, %f100;\n"
    "  setp.lt.s32   %p45, %r139, 0;\n"
    "  selp.b32   %r142, -1, -2147483648, %p45;\n"
    "  xor.b32    %r143, %r142, %r139;\n"
    "  cvt.u64.u32   %rd96, %r143;\n"
    "  xor.b32    %r144, %r140, 127;\n"
    "  cvt.u64.u32   %rd97, %r144;\n"
    "  bfi.b64   %rd98, %rd96, %rd97, 32, 32;\n"
    "  max.u64   %rd196, %rd98, %rd196;\n"
    "$L__BB0_28:\n"
    "  shr.u32   %r145, %r293, 5;\n"
    "  and.b32    %r146, %r145, 1;\n"
    "  setp.eq.b32   %p46, %r146, 1;\n"
    "  setp.ge.u32   %p47, %r16, %r35;\n"
    "  or.pred    %p48, %p47, %p46;\n"
    "  @%p48 bra   $L__BB0_30;\n"
    "  and.b32    %r148, %r296, 31;\n"
    "  cvta.to.global.u64   %rd99, %rd38;\n"
    "  shl.b32   %r149, %r296, 2;\n"
    "  cvt.u64.u32   %rd100, %r149;\n"
    "  and.b64    %rd101, %rd100, 124;\n"
    "  add.s64   %rd102, %rd99, %rd101;\n"
    "  ld.global.nc.f32   %f106, [%rd102+640];\n"
    "  ld.global.f32   %f107, [%rd5+640];\n"
    "  add.f32   %f108, %f107, %f106;\n"
    "  setp.nan.f32   %p49, %f108, %f108;\n"
    "  selp.f32   %f109, 0fFF7FFFFF, %f108, %p49;\n"
    "  setp.eq.f32   %p50, %f109, 0f00000000;\n"
    "  selp.f32   %f105, 0f00000000, %f109, %p50;\n"
    "  mov.b32 %r147, %f105;\n"
    "  setp.lt.s32   %p51, %r147, 0;\n"
    "  selp.b32   %r150, -1, -2147483648, %p51;\n"
    "  xor.b32    %r151, %r150, %r147;\n"
    "  cvt.u64.u32   %rd103, %r151;\n"
    "  mov.u32   %r152, 95;\n"
    "  sub.s32   %r153, %r152, %r148;\n"
    "  cvt.u64.u32   %rd104, %r153;\n"
    "  bfi.b64   %rd105, %rd103, %rd104, 32, 32;\n"
    "  max.u64   %rd196, %rd105, %rd196;\n"
    "$L__BB0_30:\n"
    "  shr.u32   %r154, %r293, 6;\n"
    "  and.b32    %r155, %r154, 1;\n"
    "  setp.eq.b32   %p52, %r155, 1;\n"
    "  setp.ge.u32   %p53, %r17, %r35;\n"
    "  or.pred    %p54, %p53, %p52;\n"
    "  @%p54 bra   $L__BB0_32;\n"
    "  and.b32    %r157, %r296, 31;\n"
    "  cvta.to.global.u64   %rd106, %rd38;\n"
    "  shl.b32   %r158, %r296, 2;\n"
    "  cvt.u64.u32   %rd107, %r158;\n"
    "  and.b64    %rd108, %rd107, 124;\n"
    "  add.s64   %rd109, %rd106, %rd108;\n"
    "  ld.global.nc.f32   %f111, [%rd109+768];\n"
    "  ld.global.f32   %f112, [%rd5+768];\n"
    "  add.f32   %f113, %f112, %f111;\n"
    "  setp.nan.f32   %p55, %f113, %f113;\n"
    "  selp.f32   %f114, 0fFF7FFFFF, %f113, %p55;\n"
    "  setp.eq.f32   %p56, %f114, 0f00000000;\n"
    "  selp.f32   %f110, 0f00000000, %f114, %p56;\n"
    "  mov.b32 %r156, %f110;\n"
    "  setp.lt.s32   %p57, %r156, 0;\n"
    "  selp.b32   %r159, -1, -2147483648, %p57;\n"
    "  xor.b32    %r160, %r159, %r156;\n"
    "  cvt.u64.u32   %rd110, %r160;\n"
    "  xor.b32    %r161, %r157, 63;\n"
    "  cvt.u64.u32   %rd111, %r161;\n"
    "  bfi.b64   %rd112, %rd110, %rd111, 32, 32;\n"
    "  max.u64   %rd196, %rd112, %rd196;\n"
    "$L__BB0_32:\n"
    "  shr.u32   %r162, %r293, 7;\n"
    "  and.b32    %r163, %r162, 1;\n"
    "  setp.eq.b32   %p58, %r163, 1;\n"
    "  setp.ge.u32   %p59, %r18, %r35;\n"
    "  or.pred    %p60, %p59, %p58;\n"
    "  @%p60 bra   $L__BB0_50;\n"
    "  not.b32   %r165, %r296;\n"
    "  cvta.to.global.u64   %rd113, %rd38;\n"
    "  shl.b32   %r166, %r296, 2;\n"
    "  cvt.u64.u32   %rd114, %r166;\n"
    "  and.b64    %rd115, %rd114, 124;\n"
    "  add.s64   %rd116, %rd113, %rd115;\n"
    "  ld.global.nc.f32   %f116, [%rd116+896];\n"
    "  ld.global.f32   %f117, [%rd5+896];\n"
    "  add.f32   %f118, %f117, %f116;\n"
    "  setp.nan.f32   %p61, %f118, %f118;\n"
    "  selp.f32   %f119, 0fFF7FFFFF, %f118, %p61;\n"
    "  setp.eq.f32   %p62, %f119, 0f00000000;\n"
    "  selp.f32   %f115, 0f00000000, %f119, %p62;\n"
    "  mov.b32 %r164, %f115;\n"
    "  setp.lt.s32   %p63, %r164, 0;\n"
    "  selp.b32   %r167, -1, -2147483648, %p63;\n"
    "  xor.b32    %r168, %r167, %r164;\n"
    "  cvt.u64.u32   %rd117, %r168;\n"
    "  and.b32    %r169, %r165, 31;\n"
    "  cvt.u64.u32   %rd118, %r169;\n"
    "  bfi.b64   %rd119, %rd117, %rd118, 32, 32;\n"
    "  max.u64   %rd196, %rd119, %rd196;\n"
    "  bra.uni   $L__BB0_50;\n"
    "$L__BB0_34:\n"
    "  not.pred   %p64, %p1;\n"
    "  @%p64 bra   $L__BB0_36;\n"
    "  ld.global.f32   %f121, [%rd5];\n"
    "  add.f32   %f122, %f121, 0f00000000;\n"
    "  setp.nan.f32   %p65, %f122, %f122;\n"
    "  selp.f32   %f123, 0fFF7FFFFF, %f122, %p65;\n"
    "  setp.eq.f32   %p66, %f123, 0f00000000;\n"
    "  selp.f32   %f120, 0f00000000, %f123, %p66;\n"
    "  mov.b32 %r170, %f120;\n"
    "  setp.lt.s32   %p67, %r170, 0;\n"
    "  selp.b32   %r171, -1, -2147483648, %p67;\n"
    "  xor.b32    %r172, %r171, %r170;\n"
    "  cvt.u64.u32   %rd121, %r172;\n"
    "  and.b32    %r173, %r296, 31;\n"
    "  xor.b32    %r174, %r173, 255;\n"
    "  cvt.u64.u32   %rd122, %r174;\n"
    "  bfi.b64   %rd196, %rd121, %rd122, 32, 32;\n"
    "$L__BB0_36:\n"
    "  shr.u32   %r175, %r293, 1;\n"
    "  and.b32    %r176, %r175, 1;\n"
    "  setp.eq.b32   %p68, %r176, 1;\n"
    "  setp.ge.u32   %p69, %r12, %r35;\n"
    "  or.pred    %p70, %p69, %p68;\n"
    "  @%p70 bra   $L__BB0_38;\n"
    "  ld.global.f32   %f125, [%rd5+128];\n"
    "  add.f32   %f126, %f125, 0f00000000;\n"
    "  setp.nan.f32   %p71, %f126, %f126;\n"
    "  selp.f32   %f127, 0fFF7FFFFF, %f126, %p71;\n"
    "  setp.eq.f32   %p72, %f127, 0f00000000;\n"
    "  selp.f32   %f124, 0f00000000, %f127, %p72;\n"
    "  mov.b32 %r177, %f124;\n"
    "  setp.lt.s32   %p73, %r177, 0;\n"
    "  selp.b32   %r178, -1, -2147483648, %p73;\n"
    "  xor.b32    %r179, %r178, %r177;\n"
    "  cvt.u64.u32   %rd123, %r179;\n"
    "  and.b32    %r180, %r296, 31;\n"
    "  mov.u32   %r181, 223;\n"
    "  sub.s32   %r182, %r181, %r180;\n"
    "  cvt.u64.u32   %rd124, %r182;\n"
    "  bfi.b64   %rd125, %rd123, %rd124, 32, 32;\n"
    "  max.u64   %rd196, %rd125, %rd196;\n"
    "$L__BB0_38:\n"
    "  shr.u32   %r183, %r293, 2;\n"
    "  and.b32    %r184, %r183, 1;\n"
    "  setp.eq.b32   %p74, %r184, 1;\n"
    "  setp.ge.u32   %p75, %r13, %r35;\n"
    "  or.pred    %p76, %p75, %p74;\n"
    "  @%p76 bra   $L__BB0_40;\n"
    "  ld.global.f32   %f129, [%rd5+256];\n"
    "  add.f32   %f130, %f129, 0f00000000;\n"
    "  setp.nan.f32   %p77, %f130, %f130;\n"
    "  selp.f32   %f131, 0fFF7FFFFF, %f130, %p77;\n"
    "  setp.eq.f32   %p78, %f131, 0f00000000;\n"
    "  selp.f32   %f128, 0f00000000, %f131, %p78;\n"
    "  mov.b32 %r185, %f128;\n"
    "  setp.lt.s32   %p79, %r185, 0;\n"
    "  selp.b32   %r186, -1, -2147483648, %p79;\n"
    "  xor.b32    %r187, %r186, %r185;\n"
    "  cvt.u64.u32   %rd126, %r187;\n"
    "  and.b32    %r188, %r296, 31;\n"
    "  mov.u32   %r189, 191;\n"
    "  sub.s32   %r190, %r189, %r188;\n"
    "  cvt.u64.u32   %rd127, %r190;\n"
    "  bfi.b64   %rd128, %rd126, %rd127, 32, 32;\n"
    "  max.u64   %rd196, %rd128, %rd196;\n"
    "$L__BB0_40:\n"
    "  shr.u32   %r191, %r293, 3;\n"
    "  and.b32    %r192, %r191, 1;\n"
    "  setp.eq.b32   %p80, %r192, 1;\n"
    "  setp.ge.u32   %p81, %r14, %r35;\n"
    "  or.pred    %p82, %p81, %p80;\n"
    "  @%p82 bra   $L__BB0_42;\n"
    "  ld.global.f32   %f133, [%rd5+384];\n"
    "  add.f32   %f134, %f133, 0f00000000;\n"
    "  setp.nan.f32   %p83, %f134, %f134;\n"
    "  selp.f32   %f135, 0fFF7FFFFF, %f134, %p83;\n"
    "  setp.eq.f32   %p84, %f135, 0f00000000;\n"
    "  selp.f32   %f132, 0f00000000, %f135, %p84;\n"
    "  mov.b32 %r193, %f132;\n"
    "  setp.lt.s32   %p85, %r193, 0;\n"
    "  selp.b32   %r194, -1, -2147483648, %p85;\n"
    "  xor.b32    %r195, %r194, %r193;\n"
    "  cvt.u64.u32   %rd129, %r195;\n"
    "  and.b32    %r196, %r296, 31;\n"
    "  mov.u32   %r197, 159;\n"
    "  sub.s32   %r198, %r197, %r196;\n"
    "  cvt.u64.u32   %rd130, %r198;\n"
    "  bfi.b64   %rd131, %rd129, %rd130, 32, 32;\n"
    "  max.u64   %rd196, %rd131, %rd196;\n"
    "$L__BB0_42:\n"
    "  shr.u32   %r199, %r293, 4;\n"
    "  and.b32    %r200, %r199, 1;\n"
    "  setp.eq.b32   %p86, %r200, 1;\n"
    "  setp.ge.u32   %p87, %r15, %r35;\n"
    "  or.pred    %p88, %p87, %p86;\n"
    "  @%p88 bra   $L__BB0_44;\n"
    "  ld.global.f32   %f137, [%rd5+512];\n"
    "  add.f32   %f138, %f137, 0f00000000;\n"
    "  setp.nan.f32   %p89, %f138, %f138;\n"
    "  selp.f32   %f139, 0fFF7FFFFF, %f138, %p89;\n"
    "  setp.eq.f32   %p90, %f139, 0f00000000;\n"
    "  selp.f32   %f136, 0f00000000, %f139, %p90;\n"
    "  mov.b32 %r201, %f136;\n"
    "  setp.lt.s32   %p91, %r201, 0;\n"
    "  selp.b32   %r202, -1, -2147483648, %p91;\n"
    "  xor.b32    %r203, %r202, %r201;\n"
    "  cvt.u64.u32   %rd132, %r203;\n"
    "  and.b32    %r204, %r296, 31;\n"
    "  xor.b32    %r205, %r204, 127;\n"
    "  cvt.u64.u32   %rd133, %r205;\n"
    "  bfi.b64   %rd134, %rd132, %rd133, 32, 32;\n"
    "  max.u64   %rd196, %rd134, %rd196;\n"
    "$L__BB0_44:\n"
    "  shr.u32   %r206, %r293, 5;\n"
    "  and.b32    %r207, %r206, 1;\n"
    "  setp.eq.b32   %p92, %r207, 1;\n"
    "  setp.ge.u32   %p93, %r16, %r35;\n"
    "  or.pred    %p94, %p93, %p92;\n"
    "  @%p94 bra   $L__BB0_46;\n"
    "  ld.global.f32   %f141, [%rd5+640];\n"
    "  add.f32   %f142, %f141, 0f00000000;\n"
    "  setp.nan.f32   %p95, %f142, %f142;\n"
    "  selp.f32   %f143, 0fFF7FFFFF, %f142, %p95;\n"
    "  setp.eq.f32   %p96, %f143, 0f00000000;\n"
    "  selp.f32   %f140, 0f00000000, %f143, %p96;\n"
    "  mov.b32 %r208, %f140;\n"
    "  setp.lt.s32   %p97, %r208, 0;\n"
    "  selp.b32   %r209, -1, -2147483648, %p97;\n"
    "  xor.b32    %r210, %r209, %r208;\n"
    "  cvt.u64.u32   %rd135, %r210;\n"
    "  and.b32    %r211, %r296, 31;\n"
    "  mov.u32   %r212, 95;\n"
    "  sub.s32   %r213, %r212, %r211;\n"
    "  cvt.u64.u32   %rd136, %r213;\n"
    "  bfi.b64   %rd137, %rd135, %rd136, 32, 32;\n"
    "  max.u64   %rd196, %rd137, %rd196;\n"
    "$L__BB0_46:\n"
    "  shr.u32   %r214, %r293, 6;\n"
    "  and.b32    %r215, %r214, 1;\n"
    "  setp.eq.b32   %p98, %r215, 1;\n"
    "  setp.ge.u32   %p99, %r17, %r35;\n"
    "  or.pred    %p100, %p99, %p98;\n"
    "  @%p100 bra   $L__BB0_48;\n"
    "  ld.global.f32   %f145, [%rd5+768];\n"
    "  add.f32   %f146, %f145, 0f00000000;\n"
    "  setp.nan.f32   %p101, %f146, %f146;\n"
    "  selp.f32   %f147, 0fFF7FFFFF, %f146, %p101;\n"
    "  setp.eq.f32   %p102, %f147, 0f00000000;\n"
    "  selp.f32   %f144, 0f00000000, %f147, %p102;\n"
    "  mov.b32 %r216, %f144;\n"
    "  setp.lt.s32   %p103, %r216, 0;\n"
    "  selp.b32   %r217, -1, -2147483648, %p103;\n"
    "  xor.b32    %r218, %r217, %r216;\n"
    "  cvt.u64.u32   %rd138, %r218;\n"
    "  and.b32    %r219, %r296, 31;\n"
    "  xor.b32    %r220, %r219, 63;\n"
    "  cvt.u64.u32   %rd139, %r220;\n"
    "  bfi.b64   %rd140, %rd138, %rd139, 32, 32;\n"
    "  max.u64   %rd196, %rd140, %rd196;\n"
    "$L__BB0_48:\n"
    "  shr.u32   %r221, %r293, 7;\n"
    "  and.b32    %r222, %r221, 1;\n"
    "  setp.eq.b32   %p104, %r222, 1;\n"
    "  setp.ge.u32   %p105, %r18, %r35;\n"
    "  or.pred    %p106, %p105, %p104;\n"
    "  @%p106 bra   $L__BB0_50;\n"
    "  ld.global.f32   %f149, [%rd5+896];\n"
    "  add.f32   %f150, %f149, 0f00000000;\n"
    "  setp.nan.f32   %p107, %f150, %f150;\n"
    "  selp.f32   %f151, 0fFF7FFFFF, %f150, %p107;\n"
    "  setp.eq.f32   %p108, %f151, 0f00000000;\n"
    "  selp.f32   %f148, 0f00000000, %f151, %p108;\n"
    "  mov.b32 %r223, %f148;\n"
    "  setp.lt.s32   %p109, %r223, 0;\n"
    "  selp.b32   %r224, -1, -2147483648, %p109;\n"
    "  xor.b32    %r225, %r224, %r223;\n"
    "  cvt.u64.u32   %rd141, %r225;\n"
    "  not.b32   %r226, %r296;\n"
    "  and.b32    %r227, %r226, 31;\n"
    "  cvt.u64.u32   %rd142, %r227;\n"
    "  bfi.b64   %rd143, %rd141, %rd142, 32, 32;\n"
    "  max.u64   %rd196, %rd143, %rd196;\n"
    "$L__BB0_50:\n"
    "  cvt.u32.u64   %r229, %rd196;\n"
    "  mov.u32   %r233, 16;\n"
    "  shfl.sync.bfly.b32 %r228, %r229, %r233, 31, -1;\n"
    "  shr.u64   %rd144, %rd196, 32;\n"
    "  cvt.u32.u64   %r232, %rd144;\n"
    "  shfl.sync.bfly.b32 %r231, %r232, %r233, 31, -1;\n"
    "  cvt.u64.u32   %rd145, %r231;\n"
    "  cvt.u64.u32   %rd146, %r228;\n"
    "  bfi.b64   %rd147, %rd145, %rd146, 32, 32;\n"
    "  max.u64   %rd148, %rd147, %rd196;\n"
    "  cvt.u32.u64   %r235, %rd148;\n"
    "  mov.u32   %r239, 8;\n"
    "  shfl.sync.bfly.b32 %r234, %r235, %r239, 31, -1;\n"
    "  shr.u64   %rd149, %rd148, 32;\n"
    "  cvt.u32.u64   %r238, %rd149;\n"
    "  shfl.sync.bfly.b32 %r237, %r238, %r239, 31, -1;\n"
    "  cvt.u64.u32   %rd150, %r237;\n"
    "  cvt.u64.u32   %rd151, %r234;\n"
    "  bfi.b64   %rd152, %rd150, %rd151, 32, 32;\n"
    "  max.u64   %rd153, %rd152, %rd148;\n"
    "  cvt.u32.u64   %r241, %rd153;\n"
    "  mov.u32   %r245, 4;\n"
    "  shfl.sync.bfly.b32 %r240, %r241, %r245, 31, -1;\n"
    "  shr.u64   %rd154, %rd153, 32;\n"
    "  cvt.u32.u64   %r244, %rd154;\n"
    "  shfl.sync.bfly.b32 %r243, %r244, %r245, 31, -1;\n"
    "  cvt.u64.u32   %rd155, %r243;\n"
    "  cvt.u64.u32   %rd156, %r240;\n"
    "  bfi.b64   %rd157, %rd155, %rd156, 32, 32;\n"
    "  max.u64   %rd158, %rd157, %rd153;\n"
    "  cvt.u32.u64   %r247, %rd158;\n"
    "  mov.u32   %r251, 2;\n"
    "  shfl.sync.bfly.b32 %r246, %r247, %r251, 31, -1;\n"
    "  shr.u64   %rd159, %rd158, 32;\n"
    "  cvt.u32.u64   %r250, %rd159;\n"
    "  shfl.sync.bfly.b32 %r249, %r250, %r251, 31, -1;\n"
    "  cvt.u64.u32   %rd160, %r249;\n"
    "  cvt.u64.u32   %rd161, %r246;\n"
    "  bfi.b64   %rd162, %rd160, %rd161, 32, 32;\n"
    "  max.u64   %rd163, %rd162, %rd158;\n"
    "  cvt.u32.u64   %r253, %rd163;\n"
    "  mov.u32   %r257, 1;\n"
    "  shfl.sync.bfly.b32 %r252, %r253, %r257, 31, -1;\n"
    "  shr.u64   %rd164, %rd163, 32;\n"
    "  cvt.u32.u64   %r256, %rd164;\n"
    "  shfl.sync.bfly.b32 %r255, %r256, %r257, 31, -1;\n"
    "  cvt.u64.u32   %rd165, %r255;\n"
    "  cvt.u64.u32   %rd166, %r252;\n"
    "  bfi.b64   %rd167, %rd165, %rd166, 32, 32;\n"
    "  max.u64   %rd168, %rd167, %rd163;\n"
    "  cvt.u32.u64   %r258, %rd168;\n"
    "  not.b32   %r259, %r258;\n"
    "  and.b32    %r24, %r259, 255;\n"
    "  and.b32    %r25, %r259, 31;\n"
    "  shr.u32   %r260, %r24, 5;\n"
    "  setp.ne.s32   %p110, %r4, %r25;\n"
    "  setp.eq.s32   %p111, %r4, %r25;\n"
    "  shl.b32   %r261, %r257, %r260;\n"
    "  selp.b32   %r262, %r261, 0, %p111;\n"
    "  or.b32    %r293, %r262, %r293;\n"
    "  mov.f32   %f166, 0f00000000;\n"
    "  @%p110 bra   $L__BB0_52;\n"
    "  not.b32   %r285, %r258;\n"
    "  and.b32    %r284, %r285, 255;\n"
    "  cvt.u64.u32   %rd169, %r284;\n"
    "  add.s64   %rd170, %rd4, %rd169;\n"
    "  shl.b64   %rd172, %rd170, 2;\n"
    "  add.s64   %rd173, %rd2, %rd172;\n"
    "  ld.global.f32   %f166, [%rd173];\n"
    "$L__BB0_52:\n"
    "  mov.b32 %r263, %f166;\n"
    "  shfl.sync.idx.b32 %r264, %r263, %r25, 31, -1;\n"
    "  mov.b32 %f154, %r264;\n"
    "  add.f32   %f169, %f169, %f154;\n"
    "  setp.ne.s32   %p112, %r290, 0;\n"
    "  @%p112 bra   $L__BB0_54;\n"
    "  not.b32   %r283, %r258;\n"
    "  and.b32    %r294, %r283, 255;\n"
    "  mul.wide.u32   %rd175, %r294, 4;\n"
    "  mov.u32   %r270, _ZZ14ep8t_route_fwdE5s_cnt;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r270;\n"
    "    cvta.shared.u64   %rd176, %tmp; }\n"
    "  add.s64   %rd174, %rd176, %rd175;\n"
    "  mov.u32   %r269, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd174; atom.shared.add.u32 %r268, [sa], %r269; }\n"
    "  mov.f32   %f167, %f154;\n"
    "$L__BB0_54:\n"
    "  add.s32   %r290, %r290, 1;\n"
    "  add.s32   %r291, %r291, 1;\n"
    "  setp.lt.u32   %p113, %r291, %r36;\n"
    "  @%p113 bra   $L__BB0_17;\n"
    "$L__BB0_55:\n"
    "  setp.ge.u32   %p114, %r4, %r36;\n"
    "  @%p114 bra   $L__BB0_59;\n"
    "  shr.u32   %r281, %r296, 5;\n"
    "  shl.b32   %r280, %r45, 2;\n"
    "  add.s32   %r279, %r280, %r281;\n"
    "  cvt.u64.u32   %rd194, %r279;\n"
    "  ld.param.u32   %r278, [ep8t_route_fwd_param_10];\n"
    "  ld.param.u64   %rd192, [ep8t_route_fwd_param_3];\n"
    "  cvt.u64.u32   %rd177, %r36;\n"
    "  mul.lo.s64   %rd178, %rd194, %rd177;\n"
    "  cvt.u64.u32   %rd179, %r4;\n"
    "  add.s64   %rd37, %rd178, %rd179;\n"
    "  cvta.to.global.u64   %rd180, %rd192;\n"
    "  shl.b64   %rd181, %rd37, 2;\n"
    "  add.s64   %rd182, %rd180, %rd181;\n"
    "  st.global.u32   [%rd182], %r294;\n"
    "  setp.leu.f32   %p115, %f169, 0f00000000;\n"
    "  setp.eq.s32   %p116, %r278, 0;\n"
    "  or.pred    %p117, %p116, %p115;\n"
    "  @%p117 bra   $L__BB0_58;\n"
    "  div.rn.f32 %f167, %f167, %f169;\n"
    "$L__BB0_58:\n"
    "  ld.param.u64   %rd193, [ep8t_route_fwd_param_4];\n"
    "  cvta.to.global.u64   %rd183, %rd193;\n"
    "  add.s64   %rd185, %rd183, %rd181;\n"
    "  st.global.f32   [%rd185], %f167;\n"
    "$L__BB0_59:\n"
    "  setp.ge.u32   %p122, %r296, %r35;\n"
    "  bar.sync 0;\n"
    "  @%p122 bra   $L__BB0_66;\n"
    "  mov.u32   %r272, _ZZ14ep8t_route_fwdE5s_cnt;\n"
    "$L__BB0_61:\n"
    "  shl.b32   %r271, %r296, 2;\n"
    "  add.s32   %r273, %r272, %r271;\n"
    "  ld.shared.u32   %r32, [%r273];\n"
    "  setp.eq.s32   %p119, %r32, 0;\n"
    "  @%p119 bra   $L__BB0_63;\n"
    "  ld.param.u64   %rd190, [ep8t_route_fwd_param_5];\n"
    "  mul.wide.u32   %rd187, %r296, 4;\n"
    "  add.s64   %rd186, %rd190, %rd187;\n"
    "  red.global.add.u32 [%rd186], %r32;\n"
    "$L__BB0_63:\n"
    "  mov.u32   %r276, _ZZ14ep8t_route_fwdE6s_psum;\n"
    "  add.s32   %r277, %r276, %r271;\n"
    "  ld.shared.f32   %f22, [%r277];\n"
    "  setp.eq.f32   %p120, %f22, 0f00000000;\n"
    "  @%p120 bra   $L__BB0_65;\n"
    "  ld.param.u64   %rd191, [ep8t_route_fwd_param_6];\n"
    "  mul.wide.u32   %rd189, %r296, 4;\n"
    "  add.s64   %rd188, %rd191, %rd189;\n"
    "  red.global.add.f32 [%rd188], %f22;\n"
    "$L__BB0_65:\n"
    "  add.s32   %r296, %r296, 128;\n"
    "  setp.lt.u32   %p121, %r296, %r35;\n"
    "  @%p121 bra   $L__BB0_61;\n"
    "$L__BB0_66:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_route_bwd(\n"
    "  .param .u64 ep8t_route_bwd_param_0,\n"
    "  .param .u64 ep8t_route_bwd_param_1,\n"
    "  .param .u64 ep8t_route_bwd_param_2,\n"
    "  .param .u64 ep8t_route_bwd_param_3,\n"
    "  .param .u64 ep8t_route_bwd_param_4,\n"
    "  .param .u64 ep8t_route_bwd_param_5,\n"
    "  .param .u32 ep8t_route_bwd_param_6,\n"
    "  .param .u32 ep8t_route_bwd_param_7,\n"
    "  .param .u32 ep8t_route_bwd_param_8,\n"
    "  .param .u32 ep8t_route_bwd_param_9,\n"
    "  .param .f32 ep8t_route_bwd_param_10\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<57>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<173>;\n"
    "  .reg .b32   %r<215>;\n"
    "  .reg .b64   %rd<53>;\n"
    "  .shared .align 4 .b8 _ZZ14ep8t_route_bwdE5s_ids[256];\n"
    "  .shared .align 4 .b8 _ZZ14ep8t_route_bwdE4s_gw[256];\n"
    "  ld.param.u64   %rd13, [ep8t_route_bwd_param_0];\n"
    "  ld.param.u64   %rd14, [ep8t_route_bwd_param_1];\n"
    "  ld.param.u64   %rd15, [ep8t_route_bwd_param_2];\n"
    "  ld.param.u64   %rd16, [ep8t_route_bwd_param_3];\n"
    "  ld.param.u64   %rd17, [ep8t_route_bwd_param_4];\n"
    "  ld.param.u64   %rd18, [ep8t_route_bwd_param_5];\n"
    "  ld.param.u32   %r55, [ep8t_route_bwd_param_6];\n"
    "  ld.param.u32   %r50, [ep8t_route_bwd_param_7];\n"
    "  ld.param.u32   %r51, [ep8t_route_bwd_param_8];\n"
    "  ld.param.u32   %r52, [ep8t_route_bwd_param_9];\n"
    "  ld.param.f32   %f67, [ep8t_route_bwd_param_10];\n"
    "  mov.u32 %r53, %tid.x;\n"
    "  shr.u32   %r56, %r53, 5;\n"
    "  mov.u32 %r54, %ctaid.x;\n"
    "  shl.b32   %r57, %r54, 2;\n"
    "  add.s32   %r2, %r57, %r56;\n"
    "  setp.ge.u32   %p2, %r2, %r55;\n"
    "  @%p2 bra   $L__BB1_84;\n"
    "  and.b32    %r211, %r53, 31;\n"
    "  setp.ge.u32   %p3, %r211, %r51;\n"
    "  mov.u32   %r201, -1;\n"
    "  mov.f32   %f137, 0f00000000;\n"
    "  mov.f32   %f138, %f137;\n"
    "  @%p3 bra   $L__BB1_3;\n"
    "  mul.wide.u32   %rd19, %r2, %r51;\n"
    "  and.b32    %r60, %r53, 31;\n"
    "  cvt.u64.u32   %rd20, %r60;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  cvta.to.global.u64   %rd22, %rd14;\n"
    "  shl.b64   %rd23, %rd21, 2;\n"
    "  add.s64   %rd24, %rd22, %rd23;\n"
    "  ld.global.nc.u32   %r201, [%rd24];\n"
    "  cvta.to.global.u64   %rd25, %rd15;\n"
    "  add.s64   %rd26, %rd25, %rd23;\n"
    "  ld.global.nc.f32   %f137, [%rd26];\n"
    "  cvta.to.global.u64   %rd27, %rd16;\n"
    "  add.s64   %rd28, %rd27, %rd23;\n"
    "  ld.global.nc.f32   %f138, [%rd28];\n"
    "$L__BB1_3:\n"
    "  setp.lt.u32   %p5, %r211, %r51;\n"
    "  mul.f32   %f80, %f137, %f138;\n"
    "  selp.f32   %f70, %f80, 0f00000000, %p5;\n"
    "  mov.b32 %r61, %f70;\n"
    "  mov.u32   %r64, 16;\n"
    "  shfl.sync.bfly.b32 %r62, %r61, %r64, 31, -1;\n"
    "  mov.b32 %f71, %r62;\n"
    "  add.f32   %f72, %f70, %f71;\n"
    "  mov.b32 %r66, %f72;\n"
    "  mov.u32   %r69, 8;\n"
    "  shfl.sync.bfly.b32 %r67, %r66, %r69, 31, -1;\n"
    "  mov.b32 %f73, %r67;\n"
    "  add.f32   %f74, %f72, %f73;\n"
    "  mov.b32 %r71, %f74;\n"
    "  mov.u32   %r74, 4;\n"
    "  shfl.sync.bfly.b32 %r72, %r71, %r74, 31, -1;\n"
    "  mov.b32 %f75, %r72;\n"
    "  add.f32   %f76, %f74, %f75;\n"
    "  mov.b32 %r76, %f76;\n"
    "  mov.u32   %r79, 2;\n"
    "  shfl.sync.bfly.b32 %r77, %r76, %r79, 31, -1;\n"
    "  mov.b32 %f77, %r77;\n"
    "  add.f32   %f78, %f76, %f77;\n"
    "  mov.b32 %r81, %f78;\n"
    "  mov.u32   %r84, 1;\n"
    "  shfl.sync.bfly.b32 %r82, %r81, %r84, 31, -1;\n"
    "  mov.b32 %f79, %r82;\n"
    "  add.f32   %f5, %f78, %f79;\n"
    "  @%p3 bra   $L__BB1_5;\n"
    "  shl.b32   %r87, %r53, 1;\n"
    "  and.b32    %r88, %r87, -64;\n"
    "  mov.u32   %r89, _ZZ14ep8t_route_bwdE5s_ids;\n"
    "  add.s32   %r90, %r89, %r88;\n"
    "  shl.b32   %r91, %r53, 2;\n"
    "  and.b32    %r92, %r91, 124;\n"
    "  add.s32   %r93, %r90, %r92;\n"
    "  st.shared.u32   [%r93], %r201;\n"
    "  sub.f32   %f81, %f138, %f5;\n"
    "  mul.f32   %f82, %f137, %f81;\n"
    "  setp.eq.s32   %p6, %r52, 0;\n"
    "  selp.f32   %f83, %f138, %f82, %p6;\n"
    "  mov.u32   %r94, _ZZ14ep8t_route_bwdE4s_gw;\n"
    "  add.s32   %r95, %r94, %r88;\n"
    "  add.s32   %r96, %r95, %r92;\n"
    "  st.shared.f32   [%r96], %f83;\n"
    "$L__BB1_5:\n"
    "  bar.warp.sync -1;\n"
    "  mul.wide.u32   %rd1, %r2, %r50;\n"
    "  setp.ne.s64   %p7, %rd17, 0;\n"
    "  setp.neu.f32   %p8, %f67, 0f00000000;\n"
    "  mov.f32   %f141, 0f00000000;\n"
    "  and.pred    %p1, %p7, %p8;\n"
    "  not.pred   %p9, %p1;\n"
    "  @%p9 bra   $L__BB1_10;\n"
    "  and.b32    %r202, %r53, 31;\n"
    "  setp.ge.u32   %p10, %r202, %r50;\n"
    "  mov.f32   %f140, 0f00000000;\n"
    "  @%p10 bra   $L__BB1_9;\n"
    "  cvta.to.global.u64   %rd2, %rd17;\n"
    "  cvta.to.global.u64   %rd3, %rd13;\n"
    "  mov.f32   %f140, 0f00000000;\n"
    "$L__BB1_8:\n"
    "  cvt.u64.u32   %rd29, %r202;\n"
    "  add.s64   %rd30, %rd1, %rd29;\n"
    "  shl.b64   %rd31, %rd30, 2;\n"
    "  add.s64   %rd32, %rd3, %rd31;\n"
    "  mul.wide.u32   %rd33, %r202, 4;\n"
    "  add.s64   %rd34, %rd2, %rd33;\n"
    "  ld.global.nc.u32   %r98, [%rd34];\n"
    "  cvt.rn.f32.s32   %f87, %r98;\n"
    "  mul.f32   %f88, %f87, %f67;\n"
    "  ld.global.nc.f32   %f89, [%rd32];\n"
    "  fma.rn.f32   %f140, %f89, %f88, %f140;\n"
    "  add.s32   %r202, %r202, 32;\n"
    "  setp.lt.u32   %p11, %r202, %r50;\n"
    "  @%p11 bra   $L__BB1_8;\n"
    "$L__BB1_9:\n"
    "  mov.b32 %r99, %f140;\n"
    "  mov.u32   %r102, 16;\n"
    "  shfl.sync.bfly.b32 %r100, %r99, %r102, 31, -1;\n"
    "  mov.b32 %f91, %r100;\n"
    "  add.f32   %f92, %f140, %f91;\n"
    "  mov.b32 %r104, %f92;\n"
    "  mov.u32   %r107, 8;\n"
    "  shfl.sync.bfly.b32 %r105, %r104, %r107, 31, -1;\n"
    "  mov.b32 %f93, %r105;\n"
    "  add.f32   %f94, %f92, %f93;\n"
    "  mov.b32 %r109, %f94;\n"
    "  mov.u32   %r112, 4;\n"
    "  shfl.sync.bfly.b32 %r110, %r109, %r112, 31, -1;\n"
    "  mov.b32 %f95, %r110;\n"
    "  add.f32   %f96, %f94, %f95;\n"
    "  mov.b32 %r114, %f96;\n"
    "  mov.u32   %r117, 2;\n"
    "  shfl.sync.bfly.b32 %r115, %r114, %r117, 31, -1;\n"
    "  mov.b32 %f97, %r115;\n"
    "  add.f32   %f98, %f96, %f97;\n"
    "  mov.b32 %r119, %f98;\n"
    "  mov.u32   %r122, 1;\n"
    "  shfl.sync.bfly.b32 %r120, %r119, %r122, 31, -1;\n"
    "  mov.b32 %f99, %r120;\n"
    "  add.f32   %f141, %f98, %f99;\n"
    "$L__BB1_10:\n"
    "  setp.ge.u32   %p12, %r211, %r50;\n"
    "  @%p12 bra   $L__BB1_84;\n"
    "  setp.eq.s32   %p13, %r52, 0;\n"
    "  add.s32   %r8, %r51, -1;\n"
    "  and.b32    %r9, %r51, 3;\n"
    "  sub.s32   %r10, %r51, %r9;\n"
    "  @%p13 bra   $L__BB1_59;\n"
    "  @%p1 bra   $L__BB1_36;\n"
    "  bra.uni   $L__BB1_13;\n"
    "$L__BB1_36:\n"
    "  and.b32    %r207, %r53, 31;\n"
    "  cvta.to.global.u64   %rd5, %rd17;\n"
    "  cvta.to.global.u64   %rd6, %rd18;\n"
    "  cvta.to.global.u64   %rd7, %rd13;\n"
    "$L__BB1_37:\n"
    "  cvt.u64.u32   %rd39, %r207;\n"
    "  add.s64   %rd8, %rd1, %rd39;\n"
    "  shl.b64   %rd40, %rd8, 2;\n"
    "  add.s64   %rd41, %rd7, %rd40;\n"
    "  mul.wide.u32   %rd42, %r207, 4;\n"
    "  add.s64   %rd43, %rd5, %rd42;\n"
    "  ld.global.nc.u32   %r147, [%rd43];\n"
    "  cvt.rn.f32.s32   %f112, %r147;\n"
    "  mul.f32   %f113, %f112, %f67;\n"
    "  sub.f32   %f114, %f113, %f141;\n"
    "  ld.global.nc.f32   %f115, [%rd41];\n"
    "  mul.f32   %f153, %f115, %f114;\n"
    "  setp.eq.s32   %p28, %r51, 0;\n"
    "  @%p28 bra   $L__BB1_58;\n"
    "  setp.lt.u32   %p29, %r8, 3;\n"
    "  mov.u32   %r210, 0;\n"
    "  @%p29 bra   $L__BB1_49;\n"
    "  mov.u32   %r210, 0;\n"
    "  mov.u32   %r209, %r10;\n"
    "$L__BB1_40:\n"
    "  shl.b32   %r150, %r56, 6;\n"
    "  mov.u32   %r151, _ZZ14ep8t_route_bwdE5s_ids;\n"
    "  add.s32   %r152, %r151, %r150;\n"
    "  shl.b32   %r153, %r210, 2;\n"
    "  add.s32   %r29, %r152, %r153;\n"
    "  ld.shared.u32   %r154, [%r29];\n"
    "  setp.ne.s32   %p30, %r154, %r207;\n"
    "  mov.u32   %r155, _ZZ14ep8t_route_bwdE4s_gw;\n"
    "  add.s32   %r156, %r155, %r150;\n"
    "  add.s32   %r30, %r156, %r153;\n"
    "  @%p30 bra   $L__BB1_42;\n"
    "  ld.shared.f32   %f117, [%r30];\n"
    "  add.f32   %f153, %f153, %f117;\n"
    "$L__BB1_42:\n"
    "  ld.shared.u32   %r157, [%r29+4];\n"
    "  setp.ne.s32   %p31, %r157, %r207;\n"
    "  @%p31 bra   $L__BB1_44;\n"
    "  ld.shared.f32   %f118, [%r30+4];\n"
    "  add.f32   %f153, %f153, %f118;\n"
    "$L__BB1_44:\n"
    "  ld.shared.u32   %r158, [%r29+8];\n"
    "  setp.ne.s32   %p32, %r158, %r207;\n"
    "  @%p32 bra   $L__BB1_46;\n"
    "  ld.shared.f32   %f119, [%r30+8];\n"
    "  add.f32   %f153, %f153, %f119;\n"
    "$L__BB1_46:\n"
    "  ld.shared.u32   %r159, [%r29+12];\n"
    "  setp.ne.s32   %p33, %r159, %r207;\n"
    "  @%p33 bra   $L__BB1_48;\n"
    "  ld.shared.f32   %f120, [%r30+12];\n"
    "  add.f32   %f153, %f153, %f120;\n"
    "$L__BB1_48:\n"
    "  add.s32   %r210, %r210, 4;\n"
    "  add.s32   %r209, %r209, -4;\n"
    "  setp.ne.s32   %p34, %r209, 0;\n"
    "  @%p34 bra   $L__BB1_40;\n"
    "$L__BB1_49:\n"
    "  setp.eq.s32   %p35, %r9, 0;\n"
    "  @%p35 bra   $L__BB1_58;\n"
    "  shl.b32   %r160, %r53, 1;\n"
    "  and.b32    %r161, %r160, -64;\n"
    "  mov.u32   %r162, _ZZ14ep8t_route_bwdE5s_ids;\n"
    "  add.s32   %r163, %r162, %r161;\n"
    "  shl.b32   %r164, %r210, 2;\n"
    "  add.s32   %r34, %r163, %r164;\n"
    "  ld.shared.u32   %r165, [%r34];\n"
    "  setp.ne.s32   %p36, %r165, %r207;\n"
    "  mov.u32   %r166, _ZZ14ep8t_route_bwdE4s_gw;\n"
    "  add.s32   %r167, %r166, %r161;\n"
    "  add.s32   %r35, %r167, %r164;\n"
    "  @%p36 bra   $L__BB1_52;\n"
    "  ld.shared.f32   %f121, [%r35];\n"
    "  add.f32   %f153, %f153, %f121;\n"
    "$L__BB1_52:\n"
    "  setp.eq.s32   %p37, %r9, 1;\n"
    "  @%p37 bra   $L__BB1_58;\n"
    "  ld.shared.u32   %r168, [%r34+4];\n"
    "  setp.ne.s32   %p38, %r168, %r207;\n"
    "  @%p38 bra   $L__BB1_55;\n"
    "  ld.shared.f32   %f122, [%r35+4];\n"
    "  add.f32   %f153, %f153, %f122;\n"
    "$L__BB1_55:\n"
    "  setp.eq.s32   %p39, %r9, 2;\n"
    "  @%p39 bra   $L__BB1_58;\n"
    "  ld.shared.u32   %r169, [%r34+8];\n"
    "  setp.ne.s32   %p40, %r169, %r207;\n"
    "  @%p40 bra   $L__BB1_58;\n"
    "  ld.shared.f32   %f123, [%r35+8];\n"
    "  add.f32   %f153, %f153, %f123;\n"
    "$L__BB1_58:\n"
    "  cvt.rn.bf16.f32 %rs2, %f153;\n"
    "  shl.b64   %rd44, %rd8, 1;\n"
    "  add.s64   %rd45, %rd6, %rd44;\n"
    "  st.global.u16   [%rd45], %rs2;\n"
    "  add.s32   %r207, %r207, 32;\n"
    "  setp.lt.u32   %p41, %r207, %r50;\n"
    "  @%p41 bra   $L__BB1_37;\n"
    "  bra.uni   $L__BB1_84;\n"
    "$L__BB1_59:\n"
    "  cvta.to.global.u64   %rd9, %rd18;\n"
    "  cvta.to.global.u64   %rd10, %rd13;\n"
    "  add.f32   %f46, %f5, %f141;\n"
    "$L__BB1_60:\n"
    "  cvt.u64.u32   %rd11, %r211;\n"
    "  add.s64   %rd12, %rd1, %rd11;\n"
    "  shl.b64   %rd46, %rd12, 2;\n"
    "  add.s64   %rd47, %rd10, %rd46;\n"
    "  ld.global.nc.f32   %f47, [%rd47];\n"
    "  mov.f32   %f164, 0f00000000;\n"
    "  @%p9 bra   $L__BB1_62;\n"
    "  cvta.to.global.u64   %rd48, %rd17;\n"
    "  shl.b64   %rd49, %rd11, 2;\n"
    "  add.s64   %rd50, %rd48, %rd49;\n"
    "  ld.global.nc.u32   %r170, [%rd50];\n"
    "  cvt.rn.f32.s32   %f126, %r170;\n"
    "  mul.f32   %f164, %f126, %f67;\n"
    "$L__BB1_62:\n"
    "  setp.eq.s32   %p43, %r51, 0;\n"
    "  @%p43 bra   $L__BB1_83;\n"
    "  setp.lt.u32   %p44, %r8, 3;\n"
    "  mov.u32   %r214, 0;\n"
    "  @%p44 bra   $L__BB1_74;\n"
    "  mov.u32   %r214, 0;\n"
    "  mov.u32   %r213, %r10;\n"
    "$L__BB1_65:\n"
    "  shl.b32   %r173, %r56, 6;\n"
    "  mov.u32   %r174, _ZZ14ep8t_route_bwdE5s_ids;\n"
    "  add.s32   %r175, %r174, %r173;\n"
    "  shl.b32   %r176, %r214, 2;\n"
    "  add.s32   %r42, %r175, %r176;\n"
    "  ld.shared.u32   %r177, [%r42];\n"
    "  cvt.u32.u64   %r178, %rd11;\n"
    "  setp.ne.s32   %p45, %r177, %r178;\n"
    "  mov.u32   %r179, _ZZ14ep8t_route_bwdE4s_gw;\n"
    "  add.s32   %r180, %r179, %r173;\n"
    "  add.s32   %r43, %r180, %r176;\n"
    "  @%p45 bra   $L__BB1_67;\n"
    "  ld.shared.f32   %f128, [%r43];\n"
    "  add.f32   %f164, %f164, %f128;\n"
    "$L__BB1_67:\n"
    "  ld.shared.u32   %r181, [%r42+4];\n"
    "  setp.ne.s32   %p46, %r181, %r178;\n"
    "  @%p46 bra   $L__BB1_69;\n"
    "  ld.shared.f32   %f129, [%r43+4];\n"
    "  add.f32   %f164, %f164, %f129;\n"
    "$L__BB1_69:\n"
    "  ld.shared.u32   %r183, [%r42+8];\n"
    "  setp.ne.s32   %p47, %r183, %r178;\n"
    "  @%p47 bra   $L__BB1_71;\n"
    "  ld.shared.f32   %f130, [%r43+8];\n"
    "  add.f32   %f164, %f164, %f130;\n"
    "$L__BB1_71:\n"
    "  ld.shared.u32   %r185, [%r42+12];\n"
    "  setp.ne.s32   %p48, %r185, %r178;\n"
    "  @%p48 bra   $L__BB1_73;\n"
    "  ld.shared.f32   %f131, [%r43+12];\n"
    "  add.f32   %f164, %f164, %f131;\n"
    "$L__BB1_73:\n"
    "  add.s32   %r214, %r214, 4;\n"
    "  add.s32   %r213, %r213, -4;\n"
    "  setp.ne.s32   %p49, %r213, 0;\n"
    "  @%p49 bra   $L__BB1_65;\n"
    "$L__BB1_74:\n"
    "  setp.eq.s32   %p50, %r9, 0;\n"
    "  @%p50 bra   $L__BB1_83;\n"
    "  cvt.u32.u64   %r187, %rd11;\n"
    "  shl.b32   %r188, %r53, 1;\n"
    "  and.b32    %r189, %r188, -64;\n"
    "  mov.u32   %r190, _ZZ14ep8t_route_bwdE5s_ids;\n"
    "  add.s32   %r191, %r190, %r189;\n"
    "  shl.b32   %r192, %r214, 2;\n"
    "  add.s32   %r47, %r191, %r192;\n"
    "  ld.shared.u32   %r193, [%r47];\n"
    "  setp.ne.s32   %p51, %r193, %r187;\n"
    "  mov.u32   %r194, _ZZ14ep8t_route_bwdE4s_gw;\n"
    "  add.s32   %r195, %r194, %r189;\n"
    "  add.s32   %r48, %r195, %r192;\n"
    "  @%p51 bra   $L__BB1_77;\n"
    "  ld.shared.f32   %f132, [%r48];\n"
    "  add.f32   %f164, %f164, %f132;\n"
    "$L__BB1_77:\n"
    "  setp.eq.s32   %p52, %r9, 1;\n"
    "  @%p52 bra   $L__BB1_83;\n"
    "  ld.shared.u32   %r197, [%r47+4];\n"
    "  setp.ne.s32   %p53, %r197, %r187;\n"
    "  @%p53 bra   $L__BB1_80;\n"
    "  ld.shared.f32   %f133, [%r48+4];\n"
    "  add.f32   %f164, %f164, %f133;\n"
    "$L__BB1_80:\n"
    "  setp.eq.s32   %p54, %r9, 2;\n"
    "  @%p54 bra   $L__BB1_83;\n"
    "  ld.shared.u32   %r199, [%r47+8];\n"
    "  setp.ne.s32   %p55, %r199, %r187;\n"
    "  @%p55 bra   $L__BB1_83;\n"
    "  ld.shared.f32   %f134, [%r48+8];\n"
    "  add.f32   %f164, %f164, %f134;\n"
    "$L__BB1_83:\n"
    "  sub.f32   %f136, %f164, %f46;\n"
    "  mul.f32   %f135, %f47, %f136;\n"
    "  cvt.rn.bf16.f32 %rs3, %f135;\n"
    "  shl.b64   %rd51, %rd12, 1;\n"
    "  add.s64   %rd52, %rd9, %rd51;\n"
    "  st.global.u16   [%rd52], %rs3;\n"
    "  cvt.u32.u64   %r200, %rd11;\n"
    "  add.s32   %r211, %r200, 32;\n"
    "  setp.lt.u32   %p56, %r211, %r50;\n"
    "  @%p56 bra   $L__BB1_60;\n"
    "  bra.uni   $L__BB1_84;\n"
    "$L__BB1_13:\n"
    "  and.b32    %r203, %r53, 31;\n"
    "  cvta.to.global.u64   %rd4, %rd18;\n"
    "$L__BB1_14:\n"
    "  setp.eq.s32   %p14, %r51, 0;\n"
    "  mov.f32   %f143, 0f00000000;\n"
    "  @%p14 bra   $L__BB1_35;\n"
    "  setp.lt.u32   %p15, %r8, 3;\n"
    "  mov.f32   %f143, 0f00000000;\n"
    "  mov.u32   %r206, 0;\n"
    "  @%p15 bra   $L__BB1_26;\n"
    "  mov.f32   %f143, 0f00000000;\n"
    "  mov.u32   %r206, 0;\n"
    "  mov.u32   %r205, %r10;\n"
    "$L__BB1_17:\n"
    "  shl.b32   %r127, %r56, 6;\n"
    "  mov.u32   %r128, _ZZ14ep8t_route_bwdE5s_ids;\n"
    "  add.s32   %r129, %r128, %r127;\n"
    "  shl.b32   %r130, %r206, 2;\n"
    "  add.s32   %r16, %r129, %r130;\n"
    "  ld.shared.u32   %r131, [%r16];\n"
    "  setp.ne.s32   %p16, %r131, %r203;\n"
    "  mov.u32   %r132, _ZZ14ep8t_route_bwdE4s_gw;\n"
    "  add.s32   %r133, %r132, %r127;\n"
    "  add.s32   %r17, %r133, %r130;\n"
    "  @%p16 bra   $L__BB1_19;\n"
    "  ld.shared.f32   %f104, [%r17];\n"
    "  add.f32   %f143, %f143, %f104;\n"
    "$L__BB1_19:\n"
    "  ld.shared.u32   %r134, [%r16+4];\n"
    "  setp.ne.s32   %p17, %r134, %r203;\n"
    "  @%p17 bra   $L__BB1_21;\n"
    "  ld.shared.f32   %f105, [%r17+4];\n"
    "  add.f32   %f143, %f143, %f105;\n"
    "$L__BB1_21:\n"
    "  ld.shared.u32   %r135, [%r16+8];\n"
    "  setp.ne.s32   %p18, %r135, %r203;\n"
    "  @%p18 bra   $L__BB1_23;\n"
    "  ld.shared.f32   %f106, [%r17+8];\n"
    "  add.f32   %f143, %f143, %f106;\n"
    "$L__BB1_23:\n"
    "  ld.shared.u32   %r136, [%r16+12];\n"
    "  setp.ne.s32   %p19, %r136, %r203;\n"
    "  @%p19 bra   $L__BB1_25;\n"
    "  ld.shared.f32   %f107, [%r17+12];\n"
    "  add.f32   %f143, %f143, %f107;\n"
    "$L__BB1_25:\n"
    "  add.s32   %r206, %r206, 4;\n"
    "  add.s32   %r205, %r205, -4;\n"
    "  setp.ne.s32   %p20, %r205, 0;\n"
    "  @%p20 bra   $L__BB1_17;\n"
    "$L__BB1_26:\n"
    "  setp.eq.s32   %p21, %r9, 0;\n"
    "  @%p21 bra   $L__BB1_35;\n"
    "  shl.b32   %r137, %r53, 1;\n"
    "  and.b32    %r138, %r137, -64;\n"
    "  mov.u32   %r139, _ZZ14ep8t_route_bwdE5s_ids;\n"
    "  add.s32   %r140, %r139, %r138;\n"
    "  shl.b32   %r141, %r206, 2;\n"
    "  add.s32   %r21, %r140, %r141;\n"
    "  ld.shared.u32   %r142, [%r21];\n"
    "  setp.ne.s32   %p22, %r142, %r203;\n"
    "  mov.u32   %r143, _ZZ14ep8t_route_bwdE4s_gw;\n"
    "  add.s32   %r144, %r143, %r138;\n"
    "  add.s32   %r22, %r144, %r141;\n"
    "  @%p22 bra   $L__BB1_29;\n"
    "  ld.shared.f32   %f108, [%r22];\n"
    "  add.f32   %f143, %f143, %f108;\n"
    "$L__BB1_29:\n"
    "  setp.eq.s32   %p23, %r9, 1;\n"
    "  @%p23 bra   $L__BB1_35;\n"
    "  ld.shared.u32   %r145, [%r21+4];\n"
    "  setp.ne.s32   %p24, %r145, %r203;\n"
    "  @%p24 bra   $L__BB1_32;\n"
    "  ld.shared.f32   %f109, [%r22+4];\n"
    "  add.f32   %f143, %f143, %f109;\n"
    "$L__BB1_32:\n"
    "  setp.eq.s32   %p25, %r9, 2;\n"
    "  @%p25 bra   $L__BB1_35;\n"
    "  ld.shared.u32   %r146, [%r21+8];\n"
    "  setp.ne.s32   %p26, %r146, %r203;\n"
    "  @%p26 bra   $L__BB1_35;\n"
    "  ld.shared.f32   %f110, [%r22+8];\n"
    "  add.f32   %f143, %f143, %f110;\n"
    "$L__BB1_35:\n"
    "  cvt.rn.bf16.f32 %rs1, %f143;\n"
    "  cvt.u64.u32   %rd35, %r203;\n"
    "  add.s64   %rd36, %rd1, %rd35;\n"
    "  shl.b64   %rd37, %rd36, 1;\n"
    "  add.s64   %rd38, %rd4, %rd37;\n"
    "  st.global.u16   [%rd38], %rs1;\n"
    "  add.s32   %r203, %r203, 32;\n"
    "  setp.lt.u32   %p27, %r203, %r50;\n"
    "  @%p27 bra   $L__BB1_14;\n"
    "$L__BB1_84:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_aux_loss_calc(\n"
    "  .param .u64 ep8t_aux_loss_calc_param_0,\n"
    "  .param .u64 ep8t_aux_loss_calc_param_1,\n"
    "  .param .u64 ep8t_aux_loss_calc_param_2,\n"
    "  .param .u32 ep8t_aux_loss_calc_param_3,\n"
    "  .param .u32 ep8t_aux_loss_calc_param_4,\n"
    "  .param .u32 ep8t_aux_loss_calc_param_5,\n"
    "  .param .f32 ep8t_aux_loss_calc_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .f32   %f<42>;\n"
    "  .reg .b32   %r<37>;\n"
    "  .reg .b64   %rd<11>;\n"
    "  .shared .align 4 .b8 _ZZ18ep8t_aux_loss_calcE6s_part[32];\n"
    "  ld.param.u64   %rd1, [ep8t_aux_loss_calc_param_0];\n"
    "  ld.param.u64   %rd2, [ep8t_aux_loss_calc_param_1];\n"
    "  ld.param.u64   %rd3, [ep8t_aux_loss_calc_param_2];\n"
    "  ld.param.u32   %r2, [ep8t_aux_loss_calc_param_3];\n"
    "  ld.param.u32   %r3, [ep8t_aux_loss_calc_param_4];\n"
    "  ld.param.u32   %r4, [ep8t_aux_loss_calc_param_5];\n"
    "  ld.param.f32   %f4, [ep8t_aux_loss_calc_param_6];\n"
    "  mov.u32 %r5, %tid.x;\n"
    "  setp.ge.u32   %p1, %r5, %r2;\n"
    "  setp.eq.s32   %p2, %r3, 0;\n"
    "  or.pred    %p3, %p2, %p1;\n"
    "  setp.eq.s32   %p4, %r4, 0;\n"
    "  mov.f32   %f41, 0f00000000;\n"
    "  or.pred    %p5, %p4, %p3;\n"
    "  @%p5 bra   $L__BB2_2;\n"
    "  cvta.to.global.u64   %rd4, %rd1;\n"
    "  mul.wide.u32   %rd5, %r5, 4;\n"
    "  add.s64   %rd6, %rd4, %rd5;\n"
    "  ld.global.nc.u32   %r6, [%rd6];\n"
    "  cvt.rn.f32.s32   %f7, %r6;\n"
    "  mul.wide.u32   %rd7, %r4, %r3;\n"
    "  cvt.rn.f32.u64   %f8, %rd7;\n"
    "  div.rn.f32 %f6, %f7, %f8;\n"
    "  cvta.to.global.u64   %rd8, %rd2;\n"
    "  add.s64   %rd9, %rd8, %rd5;\n"
    "  ld.global.nc.f32   %f10, [%rd9];\n"
    "  cvt.rn.f32.u32   %f11, %r3;\n"
    "  div.rn.f32 %f9, %f10, %f11;\n"
    "  mul.f32   %f41, %f6, %f9;\n"
    "$L__BB2_2:\n"
    "  mov.b32 %r7, %f41;\n"
    "  mov.u32   %r10, 16;\n"
    "  shfl.sync.bfly.b32 %r8, %r7, %r10, 31, -1;\n"
    "  mov.b32 %f13, %r8;\n"
    "  add.f32   %f14, %f41, %f13;\n"
    "  mov.b32 %r12, %f14;\n"
    "  mov.u32   %r15, 8;\n"
    "  shfl.sync.bfly.b32 %r13, %r12, %r15, 31, -1;\n"
    "  mov.b32 %f15, %r13;\n"
    "  add.f32   %f16, %f14, %f15;\n"
    "  mov.b32 %r17, %f16;\n"
    "  mov.u32   %r20, 4;\n"
    "  shfl.sync.bfly.b32 %r18, %r17, %r20, 31, -1;\n"
    "  mov.b32 %f17, %r18;\n"
    "  add.f32   %f18, %f16, %f17;\n"
    "  mov.b32 %r22, %f18;\n"
    "  mov.u32   %r25, 2;\n"
    "  shfl.sync.bfly.b32 %r23, %r22, %r25, 31, -1;\n"
    "  mov.b32 %f19, %r23;\n"
    "  add.f32   %f20, %f18, %f19;\n"
    "  mov.b32 %r27, %f20;\n"
    "  mov.u32   %r30, 1;\n"
    "  shfl.sync.bfly.b32 %r28, %r27, %r30, 31, -1;\n"
    "  mov.b32 %f21, %r28;\n"
    "  add.f32   %f3, %f20, %f21;\n"
    "  and.b32    %r32, %r5, 31;\n"
    "  setp.ne.s32   %p6, %r32, 0;\n"
    "  @%p6 bra   $L__BB2_4;\n"
    "  shr.u32   %r33, %r5, 3;\n"
    "  and.b32    %r34, %r33, 536870908;\n"
    "  mov.u32   %r35, _ZZ18ep8t_aux_loss_calcE6s_part;\n"
    "  add.s32   %r36, %r35, %r34;\n"
    "  st.shared.f32   [%r36], %f3;\n"
    "$L__BB2_4:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p7, %r5, 0;\n"
    "  @%p7 bra   $L__BB2_6;\n"
    "  ld.shared.f32   %f22, [_ZZ18ep8t_aux_loss_calcE6s_part];\n"
    "  add.f32   %f23, %f22, 0f00000000;\n"
    "  ld.shared.f32   %f24, [_ZZ18ep8t_aux_loss_calcE6s_part+4];\n"
    "  add.f32   %f25, %f23, %f24;\n"
    "  ld.shared.f32   %f26, [_ZZ18ep8t_aux_loss_calcE6s_part+8];\n"
    "  add.f32   %f27, %f25, %f26;\n"
    "  ld.shared.f32   %f28, [_ZZ18ep8t_aux_loss_calcE6s_part+12];\n"
    "  add.f32   %f29, %f27, %f28;\n"
    "  ld.shared.f32   %f30, [_ZZ18ep8t_aux_loss_calcE6s_part+16];\n"
    "  add.f32   %f31, %f29, %f30;\n"
    "  ld.shared.f32   %f32, [_ZZ18ep8t_aux_loss_calcE6s_part+20];\n"
    "  add.f32   %f33, %f31, %f32;\n"
    "  ld.shared.f32   %f34, [_ZZ18ep8t_aux_loss_calcE6s_part+24];\n"
    "  add.f32   %f35, %f33, %f34;\n"
    "  ld.shared.f32   %f36, [_ZZ18ep8t_aux_loss_calcE6s_part+28];\n"
    "  add.f32   %f37, %f35, %f36;\n"
    "  cvt.rn.f32.u32   %f38, %r2;\n"
    "  mul.f32   %f39, %f38, %f4;\n"
    "  mul.f32   %f40, %f39, %f37;\n"
    "  cvta.to.global.u64   %rd10, %rd3;\n"
    "  st.global.f32   [%rd10], %f40;\n"
    "$L__BB2_6:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_auxfree_bias_upd(\n"
    "  .param .u64 ep8t_auxfree_bias_upd_param_0,\n"
    "  .param .u64 ep8t_auxfree_bias_upd_param_1,\n"
    "  .param .u32 ep8t_auxfree_bias_upd_param_2,\n"
    "  .param .f32 ep8t_auxfree_bias_upd_param_3,\n"
    "  .param .f32 ep8t_auxfree_bias_upd_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .f32   %f<51>;\n"
    "  .reg .b32   %r<35>;\n"
    "  .reg .b64   %rd<9>;\n"
    "  .shared .align 4 .b8 _ZZ21ep8t_auxfree_bias_updE6s_part[32];\n"
    "  .shared .align 4 .f32 _ZZ21ep8t_auxfree_bias_updE6s_mean;\n"
    "  ld.param.u64   %rd1, [ep8t_auxfree_bias_upd_param_0];\n"
    "  ld.param.u64   %rd2, [ep8t_auxfree_bias_upd_param_1];\n"
    "  ld.param.u32   %r2, [ep8t_auxfree_bias_upd_param_2];\n"
    "  ld.param.f32   %f6, [ep8t_auxfree_bias_upd_param_3];\n"
    "  ld.param.f32   %f7, [ep8t_auxfree_bias_upd_param_4];\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  setp.ge.u32   %p1, %r3, %r2;\n"
    "  mov.f32   %f49, 0f00000000;\n"
    "  @%p1 bra   $L__BB3_2;\n"
    "  cvta.to.global.u64   %rd3, %rd1;\n"
    "  mul.wide.u32   %rd4, %r3, 4;\n"
    "  add.s64   %rd5, %rd3, %rd4;\n"
    "  ld.global.nc.u32   %r4, [%rd5];\n"
    "  cvt.rn.f32.s32   %f49, %r4;\n"
    "$L__BB3_2:\n"
    "  mov.b32 %r5, %f49;\n"
    "  mov.u32   %r8, 16;\n"
    "  shfl.sync.bfly.b32 %r6, %r5, %r8, 31, -1;\n"
    "  mov.b32 %f10, %r6;\n"
    "  add.f32   %f11, %f49, %f10;\n"
    "  mov.b32 %r10, %f11;\n"
    "  mov.u32   %r13, 8;\n"
    "  shfl.sync.bfly.b32 %r11, %r10, %r13, 31, -1;\n"
    "  mov.b32 %f12, %r11;\n"
    "  add.f32   %f13, %f11, %f12;\n"
    "  mov.b32 %r15, %f13;\n"
    "  mov.u32   %r18, 4;\n"
    "  shfl.sync.bfly.b32 %r16, %r15, %r18, 31, -1;\n"
    "  mov.b32 %f14, %r16;\n"
    "  add.f32   %f15, %f13, %f14;\n"
    "  mov.b32 %r20, %f15;\n"
    "  mov.u32   %r23, 2;\n"
    "  shfl.sync.bfly.b32 %r21, %r20, %r23, 31, -1;\n"
    "  mov.b32 %f16, %r21;\n"
    "  add.f32   %f17, %f15, %f16;\n"
    "  mov.b32 %r25, %f17;\n"
    "  mov.u32   %r28, 1;\n"
    "  shfl.sync.bfly.b32 %r26, %r25, %r28, 31, -1;\n"
    "  mov.b32 %f18, %r26;\n"
    "  add.f32   %f3, %f17, %f18;\n"
    "  and.b32    %r30, %r3, 31;\n"
    "  setp.ne.s32   %p2, %r30, 0;\n"
    "  @%p2 bra   $L__BB3_4;\n"
    "  shr.u32   %r31, %r3, 3;\n"
    "  and.b32    %r32, %r31, 536870908;\n"
    "  mov.u32   %r33, _ZZ21ep8t_auxfree_bias_updE6s_part;\n"
    "  add.s32   %r34, %r33, %r32;\n"
    "  st.shared.f32   [%r34], %f3;\n"
    "$L__BB3_4:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p3, %r3, 0;\n"
    "  @%p3 bra   $L__BB3_8;\n"
    "  setp.eq.s32   %p4, %r2, 0;\n"
    "  mov.f32   %f50, 0f00000000;\n"
    "  @%p4 bra   $L__BB3_7;\n"
    "  ld.shared.f32   %f23, [_ZZ21ep8t_auxfree_bias_updE6s_part];\n"
    "  ld.shared.f32   %f24, [_ZZ21ep8t_auxfree_bias_updE6s_part+4];\n"
    "  ld.shared.f32   %f25, [_ZZ21ep8t_auxfree_bias_updE6s_part+8];\n"
    "  ld.shared.f32   %f26, [_ZZ21ep8t_auxfree_bias_updE6s_part+12];\n"
    "  ld.shared.f32   %f27, [_ZZ21ep8t_auxfree_bias_updE6s_part+16];\n"
    "  ld.shared.f32   %f28, [_ZZ21ep8t_auxfree_bias_updE6s_part+20];\n"
    "  ld.shared.f32   %f29, [_ZZ21ep8t_auxfree_bias_updE6s_part+24];\n"
    "  ld.shared.f32   %f30, [_ZZ21ep8t_auxfree_bias_updE6s_part+28];\n"
    "  cvt.rn.f32.u32   %f22, %r2;\n"
    "  add.f32   %f31, %f23, 0f00000000;\n"
    "  add.f32   %f32, %f31, %f24;\n"
    "  add.f32   %f33, %f32, %f25;\n"
    "  add.f32   %f34, %f33, %f26;\n"
    "  add.f32   %f35, %f34, %f27;\n"
    "  add.f32   %f36, %f35, %f28;\n"
    "  add.f32   %f37, %f36, %f29;\n"
    "  add.f32   %f21, %f37, %f30;\n"
    "  div.rn.f32 %f50, %f21, %f22;\n"
    "$L__BB3_7:\n"
    "  st.shared.f32   [_ZZ21ep8t_auxfree_bias_updE6s_mean], %f50;\n"
    "$L__BB3_8:\n"
    "  bar.sync 0;\n"
    "  @%p1 bra   $L__BB3_10;\n"
    "  cvta.to.global.u64   %rd6, %rd2;\n"
    "  mul.wide.u32   %rd7, %r3, 4;\n"
    "  add.s64   %rd8, %rd6, %rd7;\n"
    "  ld.shared.f32   %f44, [_ZZ21ep8t_auxfree_bias_updE6s_mean];\n"
    "  setp.gt.f32   %p6, %f49, %f44;\n"
    "  ld.global.f32   %f45, [%rd8];\n"
    "  sub.f32   %f46, %f45, %f6;\n"
    "  setp.lt.f32   %p7, %f49, %f44;\n"
    "  add.f32   %f47, %f45, %f6;\n"
    "  selp.f32   %f48, %f47, %f45, %p7;\n"
    "  selp.f32   %f39, %f46, %f48, %p6;\n"
    "  neg.f32   %f40, %f7;\n"
    "  max.f32 %f38, %f39, %f40;\n"
    "  min.f32 %f41, %f38, %f7;\n"
    "  st.global.f32   [%rd8], %f41;\n"
    "$L__BB3_10:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_build_perm(\n"
    "  .param .u64 ep8t_build_perm_param_0,\n"
    "  .param .u64 ep8t_build_perm_param_1,\n"
    "  .param .u64 ep8t_build_perm_param_2,\n"
    "  .param .u64 ep8t_build_perm_param_3,\n"
    "  .param .u32 ep8t_build_perm_param_4,\n"
    "  .param .u32 ep8t_build_perm_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<23>;\n"
    "  .reg .b32   %r<68>;\n"
    "  .reg .b64   %rd<62>;\n"
    "  .shared .align 4 .b8 _ZZ15ep8t_build_permE5s_cur[1024];\n"
    "  ld.param.u64   %rd13, [ep8t_build_perm_param_0];\n"
    "  ld.param.u64   %rd16, [ep8t_build_perm_param_1];\n"
    "  ld.param.u64   %rd14, [ep8t_build_perm_param_2];\n"
    "  ld.param.u64   %rd15, [ep8t_build_perm_param_3];\n"
    "  ld.param.u32   %r31, [ep8t_build_perm_param_4];\n"
    "  ld.param.u32   %r32, [ep8t_build_perm_param_5];\n"
    "  mov.u32 %r54, %tid.x;\n"
    "  cvta.to.global.u64   %rd17, %rd16;\n"
    "  mul.wide.u32   %rd18, %r54, 4;\n"
    "  add.s64   %rd1, %rd17, %rd18;\n"
    "  setp.lt.u32   %p1, %r31, 4097;\n"
    "  @%p1 bra   $L__BB4_9;\n"
    "  bra.uni   $L__BB4_1;\n"
    "$L__BB4_9:\n"
    "  setp.ge.u32   %p7, %r54, %r32;\n"
    "  @%p7 bra   $L__BB4_37;\n"
    "  setp.eq.s32   %p8, %r31, 0;\n"
    "  @%p8 bra   $L__BB4_37;\n"
    "  ld.global.nc.u32   %r58, [%rd1];\n"
    "  add.s32   %r42, %r31, -1;\n"
    "  setp.lt.u32   %p9, %r42, 3;\n"
    "  mov.u32   %r62, 0;\n"
    "  @%p9 bra   $L__BB4_30;\n"
    "  and.b32    %r44, %r31, 3;\n"
    "  sub.s32   %r57, %r31, %r44;\n"
    "  mov.u32   %r62, 0;\n"
    "  cvta.to.global.u64   %rd28, %rd13;\n"
    "  cvta.to.global.u64   %rd30, %rd14;\n"
    "  cvta.to.global.u64   %rd33, %rd15;\n"
    "$L__BB4_13:\n"
    "  mul.wide.u32   %rd29, %r62, 4;\n"
    "  add.s64   %rd6, %rd28, %rd29;\n"
    "  ld.global.nc.u32   %r45, [%rd6];\n"
    "  setp.ne.s32   %p10, %r45, %r54;\n"
    "  @%p10 bra   $L__BB4_17;\n"
    "  setp.ge.u32   %p11, %r58, %r31;\n"
    "  @%p11 bra   $L__BB4_16;\n"
    "  add.s64   %rd32, %rd30, %rd29;\n"
    "  st.global.u32   [%rd32], %r58;\n"
    "  mul.wide.u32   %rd34, %r58, 4;\n"
    "  add.s64   %rd35, %rd33, %rd34;\n"
    "  st.global.u32   [%rd35], %r62;\n"
    "$L__BB4_16:\n"
    "  add.s32   %r58, %r58, 1;\n"
    "$L__BB4_17:\n"
    "  ld.global.nc.u32   %r46, [%rd6+4];\n"
    "  setp.ne.s32   %p12, %r46, %r54;\n"
    "  @%p12 bra   $L__BB4_21;\n"
    "  setp.ge.u32   %p13, %r58, %r31;\n"
    "  @%p13 bra   $L__BB4_20;\n"
    "  add.s64   %rd38, %rd30, %rd29;\n"
    "  st.global.u32   [%rd38+4], %r58;\n"
    "  mul.wide.u32   %rd40, %r58, 4;\n"
    "  add.s64   %rd41, %rd33, %rd40;\n"
    "  add.s32   %r47, %r62, 1;\n"
    "  st.global.u32   [%rd41], %r47;\n"
    "$L__BB4_20:\n"
    "  add.s32   %r58, %r58, 1;\n"
    "$L__BB4_21:\n"
    "  ld.global.nc.u32   %r48, [%rd6+8];\n"
    "  setp.ne.s32   %p14, %r48, %r54;\n"
    "  @%p14 bra   $L__BB4_25;\n"
    "  setp.ge.u32   %p15, %r58, %r31;\n"
    "  @%p15 bra   $L__BB4_24;\n"
    "  add.s64   %rd44, %rd30, %rd29;\n"
    "  st.global.u32   [%rd44+8], %r58;\n"
    "  mul.wide.u32   %rd46, %r58, 4;\n"
    "  add.s64   %rd47, %rd33, %rd46;\n"
    "  add.s32   %r49, %r62, 2;\n"
    "  st.global.u32   [%rd47], %r49;\n"
    "$L__BB4_24:\n"
    "  add.s32   %r58, %r58, 1;\n"
    "$L__BB4_25:\n"
    "  ld.global.nc.u32   %r50, [%rd6+12];\n"
    "  setp.ne.s32   %p16, %r50, %r54;\n"
    "  @%p16 bra   $L__BB4_29;\n"
    "  setp.ge.u32   %p17, %r58, %r31;\n"
    "  @%p17 bra   $L__BB4_28;\n"
    "  add.s64   %rd50, %rd30, %rd29;\n"
    "  st.global.u32   [%rd50+12], %r58;\n"
    "  mul.wide.u32   %rd52, %r58, 4;\n"
    "  add.s64   %rd53, %rd33, %rd52;\n"
    "  add.s32   %r51, %r62, 3;\n"
    "  st.global.u32   [%rd53], %r51;\n"
    "$L__BB4_28:\n"
    "  add.s32   %r58, %r58, 1;\n"
    "$L__BB4_29:\n"
    "  add.s32   %r62, %r62, 4;\n"
    "  add.s32   %r57, %r57, -4;\n"
    "  setp.ne.s32   %p18, %r57, 0;\n"
    "  @%p18 bra   $L__BB4_13;\n"
    "$L__BB4_30:\n"
    "  and.b32    %r66, %r31, 3;\n"
    "  setp.eq.s32   %p19, %r66, 0;\n"
    "  @%p19 bra   $L__BB4_37;\n"
    "  cvta.to.global.u64   %rd54, %rd14;\n"
    "  mul.wide.u32   %rd55, %r62, 4;\n"
    "  add.s64   %rd61, %rd54, %rd55;\n"
    "  cvta.to.global.u64   %rd56, %rd13;\n"
    "  add.s64   %rd60, %rd56, %rd55;\n"
    "$L__BB4_32:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.u32   %r53, [%rd60];\n"
    "  setp.ne.s32   %p20, %r53, %r54;\n"
    "  @%p20 bra   $L__BB4_36;\n"
    "  setp.ge.u32   %p21, %r58, %r31;\n"
    "  @%p21 bra   $L__BB4_35;\n"
    "  st.global.u32   [%rd61], %r58;\n"
    "  cvta.to.global.u64   %rd57, %rd15;\n"
    "  mul.wide.u32   %rd58, %r58, 4;\n"
    "  add.s64   %rd59, %rd57, %rd58;\n"
    "  st.global.u32   [%rd59], %r62;\n"
    "$L__BB4_35:\n"
    "  add.s32   %r58, %r58, 1;\n"
    "$L__BB4_36:\n"
    "  add.s32   %r62, %r62, 1;\n"
    "  add.s64   %rd61, %rd61, 4;\n"
    "  add.s64   %rd60, %rd60, 4;\n"
    "  add.s32   %r66, %r66, -1;\n"
    "  setp.ne.s32   %p22, %r66, 0;\n"
    "  @%p22 bra   $L__BB4_32;\n"
    "  bra.uni   $L__BB4_37;\n"
    "$L__BB4_1:\n"
    "  setp.ge.u32   %p2, %r54, %r32;\n"
    "  @%p2 bra   $L__BB4_3;\n"
    "  ld.global.nc.u32   %r34, [%rd1];\n"
    "  shl.b32   %r35, %r54, 2;\n"
    "  mov.u32   %r36, _ZZ15ep8t_build_permE5s_cur;\n"
    "  add.s32   %r37, %r36, %r35;\n"
    "  st.shared.u32   [%r37], %r34;\n"
    "$L__BB4_3:\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p3, %r54, %r31;\n"
    "  @%p3 bra   $L__BB4_37;\n"
    "  cvta.to.global.u64   %rd2, %rd13;\n"
    "  cvta.to.global.u64   %rd3, %rd14;\n"
    "  cvta.to.global.u64   %rd4, %rd15;\n"
    "$L__BB4_5:\n"
    "  cvt.u64.u32   %rd5, %r54;\n"
    "  mul.wide.u32   %rd19, %r54, 4;\n"
    "  add.s64   %rd20, %rd2, %rd19;\n"
    "  ld.global.nc.u32   %r3, [%rd20];\n"
    "  setp.ge.u32   %p4, %r3, %r32;\n"
    "  @%p4 bra   $L__BB4_8;\n"
    "  mul.wide.u32   %rd22, %r3, 4;\n"
    "  mov.u32   %r40, _ZZ15ep8t_build_permE5s_cur;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r40;\n"
    "    cvta.shared.u64   %rd23, %tmp; }\n"
    "  add.s64   %rd21, %rd23, %rd22;\n"
    "  mov.u32   %r39, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd21; atom.shared.add.u32 %r38, [sa], %r39; }\n"
    "  setp.ge.u32   %p5, %r38, %r31;\n"
    "  @%p5 bra   $L__BB4_8;\n"
    "  shl.b64   %rd24, %rd5, 2;\n"
    "  add.s64   %rd25, %rd3, %rd24;\n"
    "  st.global.u32   [%rd25], %r38;\n"
    "  mul.wide.u32   %rd26, %r38, 4;\n"
    "  add.s64   %rd27, %rd4, %rd26;\n"
    "  st.global.u32   [%rd27], %r54;\n"
    "$L__BB4_8:\n"
    "  add.s32   %r54, %r54, 256;\n"
    "  setp.lt.u32   %p6, %r54, %r31;\n"
    "  @%p6 bra   $L__BB4_5;\n"
    "$L__BB4_37:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_gather_rows_bf16(\n"
    "  .param .u64 ep8t_gather_rows_bf16_param_0,\n"
    "  .param .u64 ep8t_gather_rows_bf16_param_1,\n"
    "  .param .u64 ep8t_gather_rows_bf16_param_2,\n"
    "  .param .u32 ep8t_gather_rows_bf16_param_3,\n"
    "  .param .u32 ep8t_gather_rows_bf16_param_4,\n"
    "  .param .u32 ep8t_gather_rows_bf16_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .b32   %r<74>;\n"
    "  .reg .b64   %rd<32>;\n"
    "  ld.param.u64   %rd4, [ep8t_gather_rows_bf16_param_0];\n"
    "  ld.param.u64   %rd5, [ep8t_gather_rows_bf16_param_1];\n"
    "  ld.param.u64   %rd6, [ep8t_gather_rows_bf16_param_2];\n"
    "  ld.param.u32   %r15, [ep8t_gather_rows_bf16_param_3];\n"
    "  ld.param.u32   %r16, [ep8t_gather_rows_bf16_param_4];\n"
    "  ld.param.u32   %r17, [ep8t_gather_rows_bf16_param_5];\n"
    "  mov.u32 %r18, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r18, %r15;\n"
    "  @%p1 bra   $L__BB5_7;\n"
    "  cvta.to.global.u64   %rd7, %rd5;\n"
    "  cvt.u64.u32   %rd1, %r18;\n"
    "  mul.wide.u32   %rd8, %r18, 4;\n"
    "  add.s64   %rd9, %rd7, %rd8;\n"
    "  ld.global.nc.u32   %r2, [%rd9];\n"
    "  setp.ge.u32   %p2, %r2, %r15;\n"
    "  @%p2 bra   $L__BB5_7;\n"
    "  mov.u32 %r72, %tid.x;\n"
    "  shr.u32   %r4, %r16, 3;\n"
    "  setp.ge.u32   %p3, %r72, %r4;\n"
    "  @%p3 bra   $L__BB5_7;\n"
    "  cvt.u64.u32   %rd10, %r16;\n"
    "  cvta.to.global.u64   %rd11, %rd4;\n"
    "  div.u32   %r20, %r2, %r17;\n"
    "  mul.wide.u32   %rd12, %r20, %r16;\n"
    "  shl.b64   %rd13, %rd12, 1;\n"
    "  add.s64   %rd2, %rd11, %rd13;\n"
    "  cvta.to.global.u64   %rd14, %rd6;\n"
    "  mul.lo.s64   %rd15, %rd1, %rd10;\n"
    "  shl.b64   %rd16, %rd15, 1;\n"
    "  add.s64   %rd3, %rd14, %rd16;\n"
    "  not.b32   %r21, %r72;\n"
    "  add.s32   %r5, %r4, %r21;\n"
    "  shr.u32   %r22, %r5, 8;\n"
    "  add.s32   %r23, %r22, 1;\n"
    "  and.b32    %r71, %r23, 3;\n"
    "  setp.eq.s32   %p4, %r71, 0;\n"
    "  @%p4 bra   $L__BB5_5;\n"
    "$L__BB5_4:\n"
    "  .pragma \"nounroll\";\n"
    "  mul.wide.u32   %rd17, %r72, 16;\n"
    "  add.s64   %rd18, %rd3, %rd17;\n"
    "  add.s64   %rd19, %rd2, %rd17;\n"
    "  ld.global.nc.v4.u32   {%r27, %r28, %r29, %r30}, [%rd19];\n"
    "  st.global.v4.u32   [%rd18], {%r27, %r28, %r29, %r30};\n"
    "  add.s32   %r72, %r72, 256;\n"
    "  add.s32   %r71, %r71, -1;\n"
    "  setp.ne.s32   %p5, %r71, 0;\n"
    "  @%p5 bra   $L__BB5_4;\n"
    "$L__BB5_5:\n"
    "  setp.lt.u32   %p6, %r5, 768;\n"
    "  @%p6 bra   $L__BB5_7;\n"
    "$L__BB5_6:\n"
    "  mul.wide.u32   %rd20, %r72, 16;\n"
    "  add.s64   %rd21, %rd3, %rd20;\n"
    "  add.s64   %rd22, %rd2, %rd20;\n"
    "  ld.global.nc.v4.u32   {%r35, %r36, %r37, %r38}, [%rd22];\n"
    "  st.global.v4.u32   [%rd21], {%r35, %r36, %r37, %r38};\n"
    "  add.s32   %r43, %r72, 256;\n"
    "  mul.wide.u32   %rd23, %r43, 16;\n"
    "  add.s64   %rd24, %rd3, %rd23;\n"
    "  add.s64   %rd25, %rd2, %rd23;\n"
    "  ld.global.nc.v4.u32   {%r44, %r45, %r46, %r47}, [%rd25];\n"
    "  st.global.v4.u32   [%rd24], {%r44, %r45, %r46, %r47};\n"
    "  add.s32   %r52, %r72, 512;\n"
    "  mul.wide.u32   %rd26, %r52, 16;\n"
    "  add.s64   %rd27, %rd3, %rd26;\n"
    "  add.s64   %rd28, %rd2, %rd26;\n"
    "  ld.global.nc.v4.u32   {%r53, %r54, %r55, %r56}, [%rd28];\n"
    "  st.global.v4.u32   [%rd27], {%r53, %r54, %r55, %r56};\n"
    "  add.s32   %r61, %r72, 768;\n"
    "  mul.wide.u32   %rd29, %r61, 16;\n"
    "  add.s64   %rd30, %rd3, %rd29;\n"
    "  add.s64   %rd31, %rd2, %rd29;\n"
    "  ld.global.nc.v4.u32   {%r62, %r63, %r64, %r65}, [%rd31];\n"
    "  st.global.v4.u32   [%rd30], {%r62, %r63, %r64, %r65};\n"
    "  add.s32   %r72, %r72, 1024;\n"
    "  setp.lt.u32   %p7, %r72, %r4;\n"
    "  @%p7 bra   $L__BB5_6;\n"
    "$L__BB5_7:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_copy_spans_bf16(\n"
    "  .param .u64 ep8t_copy_spans_bf16_param_0,\n"
    "  .param .u64 ep8t_copy_spans_bf16_param_1,\n"
    "  .param .u64 ep8t_copy_spans_bf16_param_2,\n"
    "  .param .u32 ep8t_copy_spans_bf16_param_3,\n"
    "  .param .u32 ep8t_copy_spans_bf16_param_4,\n"
    "  .param .u32 ep8t_copy_spans_bf16_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<12>;\n"
    "  .reg .b32   %r<94>;\n"
    "  .reg .b64   %rd<120>;\n"
    "  ld.param.u64   %rd47, [ep8t_copy_spans_bf16_param_0];\n"
    "  ld.param.u64   %rd48, [ep8t_copy_spans_bf16_param_1];\n"
    "  ld.param.u64   %rd49, [ep8t_copy_spans_bf16_param_2];\n"
    "  ld.param.u32   %r5, [ep8t_copy_spans_bf16_param_3];\n"
    "  ld.param.u32   %r2, [ep8t_copy_spans_bf16_param_4];\n"
    "  ld.param.u32   %r3, [ep8t_copy_spans_bf16_param_5];\n"
    "  mov.u32 %r4, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r4, %r5;\n"
    "  @%p1 bra   $L__BB6_15;\n"
    "  cvta.to.global.u64   %rd50, %rd49;\n"
    "  mul.lo.s32   %r7, %r4, 3;\n"
    "  mul.wide.u32   %rd51, %r7, 4;\n"
    "  add.s64   %rd52, %rd50, %rd51;\n"
    "  add.s32   %r8, %r7, 1;\n"
    "  mul.wide.u32   %rd53, %r8, 4;\n"
    "  add.s64   %rd54, %rd50, %rd53;\n"
    "  add.s32   %r9, %r7, 2;\n"
    "  mul.wide.u32   %rd55, %r9, 4;\n"
    "  add.s64   %rd56, %rd50, %rd55;\n"
    "  ld.global.nc.u32   %r10, [%rd56];\n"
    "  shr.u32   %r11, %r2, 3;\n"
    "  mul.wide.u32   %rd1, %r10, %r11;\n"
    "  ld.global.nc.u32   %r12, [%rd52];\n"
    "  cvt.u64.u32   %rd2, %r12;\n"
    "  ld.global.nc.u32   %r13, [%rd54];\n"
    "  cvt.u64.u32   %rd3, %r13;\n"
    "  mov.u32 %r6, %tid.x;\n"
    "  cvt.u64.u32   %rd116, %r6;\n"
    "  setp.le.u64   %p2, %rd1, %rd116;\n"
    "  @%p2 bra   $L__BB6_15;\n"
    "  setp.eq.s32   %p3, %r3, 0;\n"
    "  not.b64   %rd57, %rd116;\n"
    "  add.s64   %rd5, %rd1, %rd57;\n"
    "  shr.u64   %rd58, %rd5, 8;\n"
    "  add.s64   %rd59, %rd58, 1;\n"
    "  and.b64    %rd6, %rd59, 3;\n"
    "  @%p3 bra   $L__BB6_9;\n"
    "  setp.eq.s64   %p4, %rd6, 0;\n"
    "  @%p4 bra   $L__BB6_6;\n"
    "  shl.b64   %rd60, %rd116, 3;\n"
    "  cvt.u64.u32   %rd61, %r2;\n"
    "  mul.lo.s64   %rd62, %rd3, %rd61;\n"
    "  add.s64   %rd63, %rd60, %rd62;\n"
    "  cvta.to.global.u64   %rd64, %rd48;\n"
    "  shl.b64   %rd65, %rd63, 1;\n"
    "  add.s64   %rd106, %rd64, %rd65;\n"
    "  mul.lo.s64   %rd66, %rd2, %rd61;\n"
    "  add.s64   %rd67, %rd60, %rd66;\n"
    "  cvta.to.global.u64   %rd68, %rd47;\n"
    "  shl.b64   %rd69, %rd67, 1;\n"
    "  add.s64   %rd105, %rd68, %rd69;\n"
    "  neg.s64   %rd104, %rd6;\n"
    "$L__BB6_5:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.v4.u32   {%r14, %r15, %r16, %r17}, [%rd106];\n"
    "  st.global.v4.u32   [%rd105], {%r14, %r15, %r16, %r17};\n"
    "  add.s64   %rd116, %rd116, 256;\n"
    "  add.s64   %rd106, %rd106, 4096;\n"
    "  add.s64   %rd105, %rd105, 4096;\n"
    "  add.s64   %rd104, %rd104, 1;\n"
    "  setp.ne.s64   %p5, %rd104, 0;\n"
    "  @%p5 bra   $L__BB6_5;\n"
    "$L__BB6_6:\n"
    "  setp.lt.u64   %p6, %rd5, 768;\n"
    "  @%p6 bra   $L__BB6_15;\n"
    "  shl.b64   %rd70, %rd116, 3;\n"
    "  cvt.u64.u32   %rd71, %r2;\n"
    "  mul.lo.s64   %rd72, %rd2, %rd71;\n"
    "  cvta.to.global.u64   %rd73, %rd47;\n"
    "  add.s64   %rd74, %rd70, %rd72;\n"
    "  shl.b64   %rd75, %rd74, 1;\n"
    "  add.s64   %rd76, %rd73, %rd75;\n"
    "  add.s64   %rd110, %rd76, 8192;\n"
    "  mul.lo.s64   %rd77, %rd3, %rd71;\n"
    "  cvta.to.global.u64   %rd78, %rd48;\n"
    "  add.s64   %rd79, %rd70, %rd77;\n"
    "  shl.b64   %rd80, %rd79, 1;\n"
    "  add.s64   %rd81, %rd78, %rd80;\n"
    "  add.s64   %rd109, %rd81, 8192;\n"
    "$L__BB6_8:\n"
    "  ld.global.v4.u32   {%r22, %r23, %r24, %r25}, [%rd109+-8192];\n"
    "  st.global.v4.u32   [%rd110+-8192], {%r22, %r23, %r24, %r25};\n"
    "  ld.global.v4.u32   {%r30, %r31, %r32, %r33}, [%rd109+-4096];\n"
    "  st.global.v4.u32   [%rd110+-4096], {%r30, %r31, %r32, %r33};\n"
    "  ld.global.v4.u32   {%r38, %r39, %r40, %r41}, [%rd109];\n"
    "  st.global.v4.u32   [%rd110], {%r38, %r39, %r40, %r41};\n"
    "  ld.global.v4.u32   {%r46, %r47, %r48, %r49}, [%rd109+4096];\n"
    "  st.global.v4.u32   [%rd110+4096], {%r46, %r47, %r48, %r49};\n"
    "  add.s64   %rd110, %rd110, 16384;\n"
    "  add.s64   %rd109, %rd109, 16384;\n"
    "  add.s64   %rd116, %rd116, 1024;\n"
    "  setp.lt.u64   %p7, %rd116, %rd1;\n"
    "  @%p7 bra   $L__BB6_8;\n"
    "  bra.uni   $L__BB6_15;\n"
    "$L__BB6_9:\n"
    "  setp.eq.s64   %p8, %rd6, 0;\n"
    "  @%p8 bra   $L__BB6_12;\n"
    "  shl.b64   %rd82, %rd116, 3;\n"
    "  cvt.u64.u32   %rd83, %r2;\n"
    "  mul.lo.s64   %rd84, %rd2, %rd83;\n"
    "  add.s64   %rd85, %rd82, %rd84;\n"
    "  cvta.to.global.u64   %rd86, %rd47;\n"
    "  shl.b64   %rd87, %rd85, 1;\n"
    "  add.s64   %rd114, %rd86, %rd87;\n"
    "  mul.lo.s64   %rd88, %rd3, %rd83;\n"
    "  add.s64   %rd89, %rd82, %rd88;\n"
    "  cvta.to.global.u64   %rd90, %rd48;\n"
    "  shl.b64   %rd91, %rd89, 1;\n"
    "  add.s64   %rd113, %rd90, %rd91;\n"
    "  neg.s64   %rd112, %rd6;\n"
    "$L__BB6_11:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.v4.u32   {%r54, %r55, %r56, %r57}, [%rd114];\n"
    "  st.global.v4.u32   [%rd113], {%r54, %r55, %r56, %r57};\n"
    "  add.s64   %rd116, %rd116, 256;\n"
    "  add.s64   %rd114, %rd114, 4096;\n"
    "  add.s64   %rd113, %rd113, 4096;\n"
    "  add.s64   %rd112, %rd112, 1;\n"
    "  setp.ne.s64   %p9, %rd112, 0;\n"
    "  @%p9 bra   $L__BB6_11;\n"
    "$L__BB6_12:\n"
    "  setp.lt.u64   %p10, %rd5, 768;\n"
    "  @%p10 bra   $L__BB6_15;\n"
    "  shl.b64   %rd92, %rd116, 3;\n"
    "  cvt.u64.u32   %rd93, %r2;\n"
    "  mul.lo.s64   %rd94, %rd3, %rd93;\n"
    "  cvta.to.global.u64   %rd95, %rd48;\n"
    "  add.s64   %rd96, %rd92, %rd94;\n"
    "  shl.b64   %rd97, %rd96, 1;\n"
    "  add.s64   %rd98, %rd95, %rd97;\n"
    "  add.s64   %rd118, %rd98, 8192;\n"
    "  mul.lo.s64   %rd99, %rd2, %rd93;\n"
    "  cvta.to.global.u64   %rd100, %rd47;\n"
    "  add.s64   %rd101, %rd92, %rd99;\n"
    "  shl.b64   %rd102, %rd101, 1;\n"
    "  add.s64   %rd103, %rd100, %rd102;\n"
    "  add.s64   %rd117, %rd103, 8192;\n"
    "$L__BB6_14:\n"
    "  ld.global.v4.u32   {%r62, %r63, %r64, %r65}, [%rd117+-8192];\n"
    "  st.global.v4.u32   [%rd118+-8192], {%r62, %r63, %r64, %r65};\n"
    "  ld.global.v4.u32   {%r70, %r71, %r72, %r73}, [%rd117+-4096];\n"
    "  st.global.v4.u32   [%rd118+-4096], {%r70, %r71, %r72, %r73};\n"
    "  ld.global.v4.u32   {%r78, %r79, %r80, %r81}, [%rd117];\n"
    "  st.global.v4.u32   [%rd118], {%r78, %r79, %r80, %r81};\n"
    "  ld.global.v4.u32   {%r86, %r87, %r88, %r89}, [%rd117+4096];\n"
    "  st.global.v4.u32   [%rd118+4096], {%r86, %r87, %r88, %r89};\n"
    "  add.s64   %rd118, %rd118, 16384;\n"
    "  add.s64   %rd117, %rd117, 16384;\n"
    "  add.s64   %rd116, %rd116, 1024;\n"
    "  setp.lt.u64   %p11, %rd116, %rd1;\n"
    "  @%p11 bra   $L__BB6_14;\n"
    "$L__BB6_15:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_combine_fwd_bf16(\n"
    "  .param .u64 ep8t_combine_fwd_bf16_param_0,\n"
    "  .param .u64 ep8t_combine_fwd_bf16_param_1,\n"
    "  .param .u64 ep8t_combine_fwd_bf16_param_2,\n"
    "  .param .u64 ep8t_combine_fwd_bf16_param_3,\n"
    "  .param .u32 ep8t_combine_fwd_bf16_param_4,\n"
    "  .param .u32 ep8t_combine_fwd_bf16_param_5,\n"
    "  .param .u32 ep8t_combine_fwd_bf16_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<18>;\n"
    "  .reg .b16   %rs<10>;\n"
    "  .reg .f32   %f<68>;\n"
    "  .reg .b32   %r<52>;\n"
    "  .reg .b64   %rd<87>;\n"
    "  ld.param.u64   %rd16, [ep8t_combine_fwd_bf16_param_0];\n"
    "  ld.param.u64   %rd17, [ep8t_combine_fwd_bf16_param_1];\n"
    "  ld.param.u64   %rd18, [ep8t_combine_fwd_bf16_param_2];\n"
    "  ld.param.u64   %rd19, [ep8t_combine_fwd_bf16_param_3];\n"
    "  ld.param.u32   %r13, [ep8t_combine_fwd_bf16_param_4];\n"
    "  ld.param.u32   %r14, [ep8t_combine_fwd_bf16_param_5];\n"
    "  ld.param.u32   %r15, [ep8t_combine_fwd_bf16_param_6];\n"
    "  mov.u32 %r16, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r16, %r13;\n"
    "  @%p1 bra   $L__BB7_27;\n"
    "  mov.u32 %r47, %tid.x;\n"
    "  setp.ge.u32   %p2, %r47, %r14;\n"
    "  @%p2 bra   $L__BB7_27;\n"
    "  setp.eq.s32   %p3, %r15, 0;\n"
    "  mul.wide.u32   %rd1, %r16, %r14;\n"
    "  mul.wide.u32   %rd2, %r16, %r15;\n"
    "  @%p3 bra   $L__BB7_25;\n"
    "  add.s32   %r19, %r15, -1;\n"
    "  cvta.to.global.u64   %rd22, %rd17;\n"
    "$L__BB7_4:\n"
    "  setp.lt.u32   %p4, %r19, 3;\n"
    "  cvt.u64.u32   %rd3, %r47;\n"
    "  mov.f32   %f59, 0f00000000;\n"
    "  mov.u32   %r50, 0;\n"
    "  @%p4 bra   $L__BB7_15;\n"
    "  and.b32    %r21, %r15, 3;\n"
    "  sub.s32   %r49, %r15, %r21;\n"
    "  mov.f32   %f59, 0f00000000;\n"
    "  mov.u32   %r50, 0;\n"
    "$L__BB7_6:\n"
    "  cvt.u64.u32   %rd20, %r50;\n"
    "  add.s64   %rd21, %rd2, %rd20;\n"
    "  shl.b64   %rd23, %rd21, 2;\n"
    "  add.s64   %rd4, %rd22, %rd23;\n"
    "  ld.global.nc.u32   %r22, [%rd4];\n"
    "  cvt.u64.u32   %rd5, %r22;\n"
    "  mul.wide.u32   %rd24, %r15, %r13;\n"
    "  setp.le.u64   %p5, %rd24, %rd5;\n"
    "  cvta.to.global.u64   %rd25, %rd18;\n"
    "  add.s64   %rd6, %rd25, %rd23;\n"
    "  @%p5 bra   $L__BB7_8;\n"
    "  ld.global.nc.f32   %f23, [%rd6];\n"
    "  cvt.u64.u32   %rd26, %r14;\n"
    "  mul.lo.s64   %rd27, %rd5, %rd26;\n"
    "  add.s64   %rd28, %rd27, %rd3;\n"
    "  cvta.to.global.u64   %rd29, %rd16;\n"
    "  shl.b64   %rd30, %rd28, 1;\n"
    "  add.s64   %rd31, %rd29, %rd30;\n"
    "  ld.global.nc.u16   %rs1, [%rd31];\n"
    "  cvt.u32.u16   %r24, %rs1;\n"
    "  shl.b32   %r23, %r24, 16;\n"
    "  mov.b32 %f21, %r23;\n"
    "  fma.rn.f32 %f59, %f23, %f21, %f59;\n"
    "$L__BB7_8:\n"
    "  ld.global.nc.u32   %r25, [%rd4+4];\n"
    "  cvt.u64.u32   %rd7, %r25;\n"
    "  setp.le.u64   %p6, %rd24, %rd7;\n"
    "  @%p6 bra   $L__BB7_10;\n"
    "  ld.global.nc.f32   %f28, [%rd6+4];\n"
    "  cvt.u64.u32   %rd33, %r14;\n"
    "  mul.lo.s64   %rd34, %rd7, %rd33;\n"
    "  add.s64   %rd35, %rd34, %rd3;\n"
    "  cvta.to.global.u64   %rd36, %rd16;\n"
    "  shl.b64   %rd37, %rd35, 1;\n"
    "  add.s64   %rd38, %rd36, %rd37;\n"
    "  ld.global.nc.u16   %rs2, [%rd38];\n"
    "  cvt.u32.u16   %r27, %rs2;\n"
    "  shl.b32   %r26, %r27, 16;\n"
    "  mov.b32 %f26, %r26;\n"
    "  fma.rn.f32 %f59, %f28, %f26, %f59;\n"
    "$L__BB7_10:\n"
    "  ld.global.nc.u32   %r28, [%rd4+8];\n"
    "  cvt.u64.u32   %rd8, %r28;\n"
    "  setp.le.u64   %p7, %rd24, %rd8;\n"
    "  @%p7 bra   $L__BB7_12;\n"
    "  ld.global.nc.f32   %f33, [%rd6+8];\n"
    "  cvt.u64.u32   %rd40, %r14;\n"
    "  mul.lo.s64   %rd41, %rd8, %rd40;\n"
    "  add.s64   %rd42, %rd41, %rd3;\n"
    "  cvta.to.global.u64   %rd43, %rd16;\n"
    "  shl.b64   %rd44, %rd42, 1;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  ld.global.nc.u16   %rs3, [%rd45];\n"
    "  cvt.u32.u16   %r30, %rs3;\n"
    "  shl.b32   %r29, %r30, 16;\n"
    "  mov.b32 %f31, %r29;\n"
    "  fma.rn.f32 %f59, %f33, %f31, %f59;\n"
    "$L__BB7_12:\n"
    "  ld.global.nc.u32   %r31, [%rd4+12];\n"
    "  cvt.u64.u32   %rd9, %r31;\n"
    "  setp.le.u64   %p8, %rd24, %rd9;\n"
    "  @%p8 bra   $L__BB7_14;\n"
    "  ld.global.nc.f32   %f38, [%rd6+12];\n"
    "  cvt.u64.u32   %rd47, %r14;\n"
    "  mul.lo.s64   %rd48, %rd9, %rd47;\n"
    "  add.s64   %rd49, %rd48, %rd3;\n"
    "  cvta.to.global.u64   %rd50, %rd16;\n"
    "  shl.b64   %rd51, %rd49, 1;\n"
    "  add.s64   %rd52, %rd50, %rd51;\n"
    "  ld.global.nc.u16   %rs4, [%rd52];\n"
    "  cvt.u32.u16   %r33, %rs4;\n"
    "  shl.b32   %r32, %r33, 16;\n"
    "  mov.b32 %f36, %r32;\n"
    "  fma.rn.f32 %f59, %f38, %f36, %f59;\n"
    "$L__BB7_14:\n"
    "  add.s32   %r50, %r50, 4;\n"
    "  add.s32   %r49, %r49, -4;\n"
    "  setp.ne.s32   %p9, %r49, 0;\n"
    "  @%p9 bra   $L__BB7_6;\n"
    "$L__BB7_15:\n"
    "  and.b32    %r34, %r15, 3;\n"
    "  setp.eq.s32   %p10, %r34, 0;\n"
    "  @%p10 bra   $L__BB7_24;\n"
    "  cvt.u64.u32   %rd53, %r50;\n"
    "  add.s64   %rd54, %rd2, %rd53;\n"
    "  shl.b64   %rd56, %rd54, 2;\n"
    "  add.s64   %rd10, %rd22, %rd56;\n"
    "  ld.global.nc.u32   %r35, [%rd10];\n"
    "  cvt.u64.u32   %rd11, %r35;\n"
    "  mul.wide.u32   %rd57, %r15, %r13;\n"
    "  setp.le.u64   %p11, %rd57, %rd11;\n"
    "  cvta.to.global.u64   %rd58, %rd18;\n"
    "  add.s64   %rd12, %rd58, %rd56;\n"
    "  @%p11 bra   $L__BB7_18;\n"
    "  ld.global.nc.f32   %f43, [%rd12];\n"
    "  cvt.u64.u32   %rd59, %r14;\n"
    "  mul.lo.s64   %rd60, %rd11, %rd59;\n"
    "  add.s64   %rd61, %rd60, %rd3;\n"
    "  cvta.to.global.u64   %rd62, %rd16;\n"
    "  shl.b64   %rd63, %rd61, 1;\n"
    "  add.s64   %rd64, %rd62, %rd63;\n"
    "  ld.global.nc.u16   %rs5, [%rd64];\n"
    "  cvt.u32.u16   %r37, %rs5;\n"
    "  shl.b32   %r36, %r37, 16;\n"
    "  mov.b32 %f41, %r36;\n"
    "  fma.rn.f32 %f59, %f43, %f41, %f59;\n"
    "$L__BB7_18:\n"
    "  setp.eq.s32   %p12, %r34, 1;\n"
    "  @%p12 bra   $L__BB7_24;\n"
    "  ld.global.nc.u32   %r39, [%rd10+4];\n"
    "  cvt.u64.u32   %rd13, %r39;\n"
    "  setp.le.u64   %p13, %rd57, %rd13;\n"
    "  @%p13 bra   $L__BB7_21;\n"
    "  ld.global.nc.f32   %f48, [%rd12+4];\n"
    "  cvt.u64.u32   %rd66, %r14;\n"
    "  mul.lo.s64   %rd67, %rd13, %rd66;\n"
    "  add.s64   %rd68, %rd67, %rd3;\n"
    "  cvta.to.global.u64   %rd69, %rd16;\n"
    "  shl.b64   %rd70, %rd68, 1;\n"
    "  add.s64   %rd71, %rd69, %rd70;\n"
    "  ld.global.nc.u16   %rs6, [%rd71];\n"
    "  cvt.u32.u16   %r41, %rs6;\n"
    "  shl.b32   %r40, %r41, 16;\n"
    "  mov.b32 %f46, %r40;\n"
    "  fma.rn.f32 %f59, %f48, %f46, %f59;\n"
    "$L__BB7_21:\n"
    "  setp.eq.s32   %p14, %r34, 2;\n"
    "  @%p14 bra   $L__BB7_24;\n"
    "  ld.global.nc.u32   %r43, [%rd10+8];\n"
    "  cvt.u64.u32   %rd14, %r43;\n"
    "  setp.le.u64   %p15, %rd57, %rd14;\n"
    "  @%p15 bra   $L__BB7_24;\n"
    "  ld.global.nc.f32   %f53, [%rd12+8];\n"
    "  cvt.u64.u32   %rd73, %r14;\n"
    "  mul.lo.s64   %rd74, %rd14, %rd73;\n"
    "  add.s64   %rd75, %rd74, %rd3;\n"
    "  cvta.to.global.u64   %rd76, %rd16;\n"
    "  shl.b64   %rd77, %rd75, 1;\n"
    "  add.s64   %rd78, %rd76, %rd77;\n"
    "  ld.global.nc.u16   %rs7, [%rd78];\n"
    "  cvt.u32.u16   %r45, %rs7;\n"
    "  shl.b32   %r44, %r45, 16;\n"
    "  mov.b32 %f51, %r44;\n"
    "  fma.rn.f32 %f59, %f53, %f51, %f59;\n"
    "$L__BB7_24:\n"
    "  cvt.rn.bf16.f32 %rs8, %f59;\n"
    "  cvta.to.global.u64   %rd79, %rd19;\n"
    "  add.s64   %rd80, %rd1, %rd3;\n"
    "  shl.b64   %rd81, %rd80, 1;\n"
    "  add.s64   %rd82, %rd79, %rd81;\n"
    "  st.global.u16   [%rd82], %rs8;\n"
    "  cvt.u32.u64   %r46, %rd3;\n"
    "  add.s32   %r47, %r46, 256;\n"
    "  setp.lt.u32   %p16, %r47, %r14;\n"
    "  @%p16 bra   $L__BB7_4;\n"
    "  bra.uni   $L__BB7_27;\n"
    "$L__BB7_25:\n"
    "  cvta.to.global.u64   %rd15, %rd19;\n"
    "$L__BB7_26:\n"
    "  mov.f32   %f57, 0f00000000;\n"
    "  cvt.rn.bf16.f32 %rs9, %f57;\n"
    "  cvt.u64.u32   %rd83, %r47;\n"
    "  add.s64   %rd84, %rd1, %rd83;\n"
    "  shl.b64   %rd85, %rd84, 1;\n"
    "  add.s64   %rd86, %rd15, %rd85;\n"
    "  st.global.u16   [%rd86], %rs9;\n"
    "  add.s32   %r47, %r47, 256;\n"
    "  setp.lt.u32   %p17, %r47, %r14;\n"
    "  @%p17 bra   $L__BB7_26;\n"
    "$L__BB7_27:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_combine_bwd_bf16(\n"
    "  .param .u64 ep8t_combine_bwd_bf16_param_0,\n"
    "  .param .u64 ep8t_combine_bwd_bf16_param_1,\n"
    "  .param .u64 ep8t_combine_bwd_bf16_param_2,\n"
    "  .param .u64 ep8t_combine_bwd_bf16_param_3,\n"
    "  .param .u64 ep8t_combine_bwd_bf16_param_4,\n"
    "  .param .u64 ep8t_combine_bwd_bf16_param_5,\n"
    "  .param .u32 ep8t_combine_bwd_bf16_param_6,\n"
    "  .param .u32 ep8t_combine_bwd_bf16_param_7,\n"
    "  .param .u32 ep8t_combine_bwd_bf16_param_8\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<10>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<43>;\n"
    "  .reg .b32   %r<49>;\n"
    "  .reg .b64   %rd<35>;\n"
    "  .shared .align 4 .b8 _ZZ21ep8t_combine_bwd_bf16E6s_part[32];\n"
    "  ld.param.u64   %rd10, [ep8t_combine_bwd_bf16_param_0];\n"
    "  ld.param.u64   %rd11, [ep8t_combine_bwd_bf16_param_1];\n"
    "  ld.param.u64   %rd12, [ep8t_combine_bwd_bf16_param_2];\n"
    "  ld.param.u64   %rd13, [ep8t_combine_bwd_bf16_param_3];\n"
    "  ld.param.u64   %rd14, [ep8t_combine_bwd_bf16_param_4];\n"
    "  ld.param.u64   %rd15, [ep8t_combine_bwd_bf16_param_5];\n"
    "  ld.param.u32   %r6, [ep8t_combine_bwd_bf16_param_6];\n"
    "  ld.param.u32   %r7, [ep8t_combine_bwd_bf16_param_7];\n"
    "  ld.param.u32   %r8, [ep8t_combine_bwd_bf16_param_8];\n"
    "  mov.u32 %r9, %ctaid.x;\n"
    "  mov.u32 %r10, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r9, %r6;\n"
    "  setp.ge.u32   %p2, %r10, %r8;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  @%p3 bra   $L__BB8_11;\n"
    "  cvta.to.global.u64   %rd16, %rd12;\n"
    "  mov.u32 %r11, %tid.x;\n"
    "  mul.wide.u32   %rd17, %r8, %r6;\n"
    "  cvt.u64.u32   %rd1, %r9;\n"
    "  mul.wide.u32   %rd18, %r9, %r8;\n"
    "  cvt.u64.u32   %rd19, %r10;\n"
    "  add.s64   %rd2, %rd18, %rd19;\n"
    "  shl.b64   %rd20, %rd2, 2;\n"
    "  add.s64   %rd21, %rd16, %rd20;\n"
    "  ld.global.nc.u32   %r12, [%rd21];\n"
    "  cvt.u64.u32   %rd3, %r12;\n"
    "  setp.gt.u64   %p4, %rd17, %rd3;\n"
    "  cvta.to.global.u64   %rd22, %rd15;\n"
    "  add.s64   %rd4, %rd22, %rd20;\n"
    "  @%p4 bra   $L__BB8_4;\n"
    "  bra.uni   $L__BB8_2;\n"
    "$L__BB8_4:\n"
    "  setp.ge.u32   %p6, %r11, %r7;\n"
    "  mov.f32   %f42, 0f00000000;\n"
    "  @%p6 bra   $L__BB8_7;\n"
    "  cvta.to.global.u64   %rd23, %rd13;\n"
    "  add.s64   %rd25, %rd23, %rd20;\n"
    "  ld.global.nc.f32   %f1, [%rd25];\n"
    "  cvt.u64.u32   %rd26, %r7;\n"
    "  cvta.to.global.u64   %rd5, %rd10;\n"
    "  cvta.to.global.u64   %rd6, %rd11;\n"
    "  cvta.to.global.u64   %rd7, %rd14;\n"
    "  mul.lo.s64   %rd8, %rd3, %rd26;\n"
    "  mul.lo.s64   %rd9, %rd1, %rd26;\n"
    "  mov.f32   %f42, 0f00000000;\n"
    "  mov.u32   %r48, %r11;\n"
    "$L__BB8_6:\n"
    "  cvt.u64.u32   %rd27, %r48;\n"
    "  add.s64   %rd28, %rd9, %rd27;\n"
    "  shl.b64   %rd29, %rd28, 1;\n"
    "  add.s64   %rd30, %rd5, %rd29;\n"
    "  ld.global.nc.u16   %rs2, [%rd30];\n"
    "  cvt.u32.u16   %r16, %rs2;\n"
    "  shl.b32   %r14, %r16, 16;\n"
    "  mov.b32 %f8, %r14;\n"
    "  add.s64   %rd31, %rd8, %rd27;\n"
    "  shl.b64   %rd32, %rd31, 1;\n"
    "  add.s64   %rd33, %rd6, %rd32;\n"
    "  ld.global.nc.u16   %rs3, [%rd33];\n"
    "  cvt.u32.u16   %r17, %rs3;\n"
    "  shl.b32   %r15, %r17, 16;\n"
    "  mov.b32 %f9, %r15;\n"
    "  mul.f32   %f10, %f1, %f8;\n"
    "  cvt.rn.bf16.f32 %rs1, %f10;\n"
    "  add.s64   %rd34, %rd7, %rd32;\n"
    "  st.global.u16   [%rd34], %rs1;\n"
    "  fma.rn.f32 %f42, %f8, %f9, %f42;\n"
    "  add.s32   %r48, %r48, 256;\n"
    "  setp.lt.u32   %p7, %r48, %r7;\n"
    "  @%p7 bra   $L__BB8_6;\n"
    "$L__BB8_7:\n"
    "  mov.b32 %r18, %f42;\n"
    "  mov.u32   %r21, 16;\n"
    "  shfl.sync.bfly.b32 %r19, %r18, %r21, 31, -1;\n"
    "  mov.b32 %f16, %r19;\n"
    "  add.f32   %f17, %f42, %f16;\n"
    "  mov.b32 %r23, %f17;\n"
    "  mov.u32   %r26, 8;\n"
    "  shfl.sync.bfly.b32 %r24, %r23, %r26, 31, -1;\n"
    "  mov.b32 %f18, %r24;\n"
    "  add.f32   %f19, %f17, %f18;\n"
    "  mov.b32 %r28, %f19;\n"
    "  mov.u32   %r31, 4;\n"
    "  shfl.sync.bfly.b32 %r29, %r28, %r31, 31, -1;\n"
    "  mov.b32 %f20, %r29;\n"
    "  add.f32   %f21, %f19, %f20;\n"
    "  mov.b32 %r33, %f21;\n"
    "  mov.u32   %r36, 2;\n"
    "  shfl.sync.bfly.b32 %r34, %r33, %r36, 31, -1;\n"
    "  mov.b32 %f22, %r34;\n"
    "  add.f32   %f23, %f21, %f22;\n"
    "  mov.b32 %r38, %f23;\n"
    "  mov.u32   %r41, 1;\n"
    "  shfl.sync.bfly.b32 %r39, %r38, %r41, 31, -1;\n"
    "  mov.b32 %f24, %r39;\n"
    "  add.f32   %f5, %f23, %f24;\n"
    "  and.b32    %r43, %r11, 31;\n"
    "  setp.ne.s32   %p8, %r43, 0;\n"
    "  @%p8 bra   $L__BB8_9;\n"
    "  shr.u32   %r44, %r11, 3;\n"
    "  and.b32    %r45, %r44, 536870908;\n"
    "  mov.u32   %r46, _ZZ21ep8t_combine_bwd_bf16E6s_part;\n"
    "  add.s32   %r47, %r46, %r45;\n"
    "  st.shared.f32   [%r47], %f5;\n"
    "$L__BB8_9:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p9, %r11, 0;\n"
    "  @%p9 bra   $L__BB8_11;\n"
    "  ld.shared.f32   %f25, [_ZZ21ep8t_combine_bwd_bf16E6s_part];\n"
    "  add.f32   %f26, %f25, 0f00000000;\n"
    "  ld.shared.f32   %f27, [_ZZ21ep8t_combine_bwd_bf16E6s_part+4];\n"
    "  add.f32   %f28, %f26, %f27;\n"
    "  ld.shared.f32   %f29, [_ZZ21ep8t_combine_bwd_bf16E6s_part+8];\n"
    "  add.f32   %f30, %f28, %f29;\n"
    "  ld.shared.f32   %f31, [_ZZ21ep8t_combine_bwd_bf16E6s_part+12];\n"
    "  add.f32   %f32, %f30, %f31;\n"
    "  ld.shared.f32   %f33, [_ZZ21ep8t_combine_bwd_bf16E6s_part+16];\n"
    "  add.f32   %f34, %f32, %f33;\n"
    "  ld.shared.f32   %f35, [_ZZ21ep8t_combine_bwd_bf16E6s_part+20];\n"
    "  add.f32   %f36, %f34, %f35;\n"
    "  ld.shared.f32   %f37, [_ZZ21ep8t_combine_bwd_bf16E6s_part+24];\n"
    "  add.f32   %f38, %f36, %f37;\n"
    "  ld.shared.f32   %f39, [_ZZ21ep8t_combine_bwd_bf16E6s_part+28];\n"
    "  add.f32   %f40, %f38, %f39;\n"
    "  st.global.f32   [%rd4], %f40;\n"
    "  bra.uni   $L__BB8_11;\n"
    "$L__BB8_2:\n"
    "  setp.ne.s32   %p5, %r11, 0;\n"
    "  @%p5 bra   $L__BB8_11;\n"
    "  mov.u32   %r13, 0;\n"
    "  st.global.u32   [%rd4], %r13;\n"
    "$L__BB8_11:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_scatter_dx_bf16(\n"
    "  .param .u64 ep8t_scatter_dx_bf16_param_0,\n"
    "  .param .u64 ep8t_scatter_dx_bf16_param_1,\n"
    "  .param .u64 ep8t_scatter_dx_bf16_param_2,\n"
    "  .param .u32 ep8t_scatter_dx_bf16_param_3,\n"
    "  .param .u32 ep8t_scatter_dx_bf16_param_4,\n"
    "  .param .u32 ep8t_scatter_dx_bf16_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<18>;\n"
    "  .reg .b16   %rs<10>;\n"
    "  .reg .f32   %f<40>;\n"
    "  .reg .b32   %r<52>;\n"
    "  .reg .b64   %rd<66>;\n"
    "  ld.param.u64   %rd20, [ep8t_scatter_dx_bf16_param_0];\n"
    "  ld.param.u64   %rd18, [ep8t_scatter_dx_bf16_param_1];\n"
    "  ld.param.u64   %rd19, [ep8t_scatter_dx_bf16_param_2];\n"
    "  ld.param.u32   %r13, [ep8t_scatter_dx_bf16_param_3];\n"
    "  ld.param.u32   %r14, [ep8t_scatter_dx_bf16_param_4];\n"
    "  ld.param.u32   %r15, [ep8t_scatter_dx_bf16_param_5];\n"
    "  cvta.to.global.u64   %rd1, %rd20;\n"
    "  mov.u32 %r16, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r16, %r13;\n"
    "  @%p1 bra   $L__BB9_27;\n"
    "  cvt.u64.u32   %rd2, %r15;\n"
    "  mul.wide.u32   %rd3, %r15, %r13;\n"
    "  mov.u32 %r47, %tid.x;\n"
    "  setp.ge.u32   %p2, %r47, %r14;\n"
    "  @%p2 bra   $L__BB9_27;\n"
    "  setp.eq.s32   %p3, %r15, 0;\n"
    "  cvt.u64.u32   %rd4, %r14;\n"
    "  cvt.u64.u32   %rd21, %r16;\n"
    "  mul.wide.u32   %rd5, %r16, %r14;\n"
    "  mul.lo.s64   %rd6, %rd21, %rd2;\n"
    "  @%p3 bra   $L__BB9_25;\n"
    "  add.s32   %r19, %r15, -1;\n"
    "$L__BB9_4:\n"
    "  setp.lt.u32   %p4, %r19, 3;\n"
    "  cvt.u64.u32   %rd7, %r47;\n"
    "  mov.f32   %f31, 0f00000000;\n"
    "  mov.u32   %r50, 0;\n"
    "  @%p4 bra   $L__BB9_15;\n"
    "  and.b32    %r21, %r15, 3;\n"
    "  sub.s32   %r49, %r15, %r21;\n"
    "  mov.f32   %f31, 0f00000000;\n"
    "  mov.u32   %r50, 0;\n"
    "$L__BB9_6:\n"
    "  cvt.u64.u32   %rd22, %r50;\n"
    "  add.s64   %rd23, %rd6, %rd22;\n"
    "  cvta.to.global.u64   %rd24, %rd18;\n"
    "  shl.b64   %rd25, %rd23, 2;\n"
    "  add.s64   %rd8, %rd24, %rd25;\n"
    "  ld.global.nc.u32   %r22, [%rd8];\n"
    "  cvt.u64.u32   %rd9, %r22;\n"
    "  setp.le.u64   %p5, %rd3, %rd9;\n"
    "  @%p5 bra   $L__BB9_8;\n"
    "  mul.lo.s64   %rd26, %rd9, %rd4;\n"
    "  add.s64   %rd27, %rd26, %rd7;\n"
    "  shl.b64   %rd28, %rd27, 1;\n"
    "  add.s64   %rd29, %rd1, %rd28;\n"
    "  ld.global.nc.u16   %rs1, [%rd29];\n"
    "  cvt.u32.u16   %r24, %rs1;\n"
    "  shl.b32   %r23, %r24, 16;\n"
    "  mov.b32 %f21, %r23;\n"
    "  add.f32   %f31, %f31, %f21;\n"
    "$L__BB9_8:\n"
    "  ld.global.nc.u32   %r25, [%rd8+4];\n"
    "  cvt.u64.u32   %rd10, %r25;\n"
    "  setp.le.u64   %p6, %rd3, %rd10;\n"
    "  @%p6 bra   $L__BB9_10;\n"
    "  mul.lo.s64   %rd30, %rd10, %rd4;\n"
    "  add.s64   %rd31, %rd30, %rd7;\n"
    "  shl.b64   %rd32, %rd31, 1;\n"
    "  add.s64   %rd33, %rd1, %rd32;\n"
    "  ld.global.nc.u16   %rs2, [%rd33];\n"
    "  cvt.u32.u16   %r27, %rs2;\n"
    "  shl.b32   %r26, %r27, 16;\n"
    "  mov.b32 %f22, %r26;\n"
    "  add.f32   %f31, %f31, %f22;\n"
    "$L__BB9_10:\n"
    "  ld.global.nc.u32   %r28, [%rd8+8];\n"
    "  cvt.u64.u32   %rd11, %r28;\n"
    "  setp.le.u64   %p7, %rd3, %rd11;\n"
    "  @%p7 bra   $L__BB9_12;\n"
    "  mul.lo.s64   %rd34, %rd11, %rd4;\n"
    "  add.s64   %rd35, %rd34, %rd7;\n"
    "  shl.b64   %rd36, %rd35, 1;\n"
    "  add.s64   %rd37, %rd1, %rd36;\n"
    "  ld.global.nc.u16   %rs3, [%rd37];\n"
    "  cvt.u32.u16   %r30, %rs3;\n"
    "  shl.b32   %r29, %r30, 16;\n"
    "  mov.b32 %f23, %r29;\n"
    "  add.f32   %f31, %f31, %f23;\n"
    "$L__BB9_12:\n"
    "  ld.global.nc.u32   %r31, [%rd8+12];\n"
    "  cvt.u64.u32   %rd12, %r31;\n"
    "  setp.le.u64   %p8, %rd3, %rd12;\n"
    "  @%p8 bra   $L__BB9_14;\n"
    "  mul.lo.s64   %rd38, %rd12, %rd4;\n"
    "  add.s64   %rd39, %rd38, %rd7;\n"
    "  shl.b64   %rd40, %rd39, 1;\n"
    "  add.s64   %rd41, %rd1, %rd40;\n"
    "  ld.global.nc.u16   %rs4, [%rd41];\n"
    "  cvt.u32.u16   %r33, %rs4;\n"
    "  shl.b32   %r32, %r33, 16;\n"
    "  mov.b32 %f24, %r32;\n"
    "  add.f32   %f31, %f31, %f24;\n"
    "$L__BB9_14:\n"
    "  add.s32   %r50, %r50, 4;\n"
    "  add.s32   %r49, %r49, -4;\n"
    "  setp.ne.s32   %p9, %r49, 0;\n"
    "  @%p9 bra   $L__BB9_6;\n"
    "$L__BB9_15:\n"
    "  and.b32    %r34, %r15, 3;\n"
    "  setp.eq.s32   %p10, %r34, 0;\n"
    "  @%p10 bra   $L__BB9_24;\n"
    "  cvt.u64.u32   %rd42, %r50;\n"
    "  add.s64   %rd43, %rd6, %rd42;\n"
    "  cvta.to.global.u64   %rd44, %rd18;\n"
    "  shl.b64   %rd45, %rd43, 2;\n"
    "  add.s64   %rd13, %rd44, %rd45;\n"
    "  ld.global.nc.u32   %r35, [%rd13];\n"
    "  cvt.u64.u32   %rd14, %r35;\n"
    "  setp.le.u64   %p11, %rd3, %rd14;\n"
    "  @%p11 bra   $L__BB9_18;\n"
    "  mul.lo.s64   %rd46, %rd14, %rd4;\n"
    "  add.s64   %rd47, %rd46, %rd7;\n"
    "  shl.b64   %rd48, %rd47, 1;\n"
    "  add.s64   %rd49, %rd1, %rd48;\n"
    "  ld.global.nc.u16   %rs5, [%rd49];\n"
    "  cvt.u32.u16   %r37, %rs5;\n"
    "  shl.b32   %r36, %r37, 16;\n"
    "  mov.b32 %f25, %r36;\n"
    "  add.f32   %f31, %f31, %f25;\n"
    "$L__BB9_18:\n"
    "  setp.eq.s32   %p12, %r34, 1;\n"
    "  @%p12 bra   $L__BB9_24;\n"
    "  ld.global.nc.u32   %r39, [%rd13+4];\n"
    "  cvt.u64.u32   %rd15, %r39;\n"
    "  setp.le.u64   %p13, %rd3, %rd15;\n"
    "  @%p13 bra   $L__BB9_21;\n"
    "  mul.lo.s64   %rd50, %rd15, %rd4;\n"
    "  add.s64   %rd51, %rd50, %rd7;\n"
    "  shl.b64   %rd52, %rd51, 1;\n"
    "  add.s64   %rd53, %rd1, %rd52;\n"
    "  ld.global.nc.u16   %rs6, [%rd53];\n"
    "  cvt.u32.u16   %r41, %rs6;\n"
    "  shl.b32   %r40, %r41, 16;\n"
    "  mov.b32 %f26, %r40;\n"
    "  add.f32   %f31, %f31, %f26;\n"
    "$L__BB9_21:\n"
    "  setp.eq.s32   %p14, %r34, 2;\n"
    "  @%p14 bra   $L__BB9_24;\n"
    "  ld.global.nc.u32   %r43, [%rd13+8];\n"
    "  cvt.u64.u32   %rd16, %r43;\n"
    "  setp.le.u64   %p15, %rd3, %rd16;\n"
    "  @%p15 bra   $L__BB9_24;\n"
    "  mul.lo.s64   %rd54, %rd16, %rd4;\n"
    "  add.s64   %rd55, %rd54, %rd7;\n"
    "  shl.b64   %rd56, %rd55, 1;\n"
    "  add.s64   %rd57, %rd1, %rd56;\n"
    "  ld.global.nc.u16   %rs7, [%rd57];\n"
    "  cvt.u32.u16   %r45, %rs7;\n"
    "  shl.b32   %r44, %r45, 16;\n"
    "  mov.b32 %f27, %r44;\n"
    "  add.f32   %f31, %f31, %f27;\n"
    "$L__BB9_24:\n"
    "  cvt.rn.bf16.f32 %rs8, %f31;\n"
    "  cvta.to.global.u64   %rd58, %rd19;\n"
    "  add.s64   %rd59, %rd5, %rd7;\n"
    "  shl.b64   %rd60, %rd59, 1;\n"
    "  add.s64   %rd61, %rd58, %rd60;\n"
    "  st.global.u16   [%rd61], %rs8;\n"
    "  cvt.u32.u64   %r46, %rd7;\n"
    "  add.s32   %r47, %r46, 256;\n"
    "  setp.lt.u32   %p16, %r47, %r14;\n"
    "  @%p16 bra   $L__BB9_4;\n"
    "  bra.uni   $L__BB9_27;\n"
    "$L__BB9_25:\n"
    "  cvta.to.global.u64   %rd17, %rd19;\n"
    "$L__BB9_26:\n"
    "  mov.f32   %f29, 0f00000000;\n"
    "  cvt.rn.bf16.f32 %rs9, %f29;\n"
    "  cvt.u64.u32   %rd62, %r47;\n"
    "  add.s64   %rd63, %rd5, %rd62;\n"
    "  shl.b64   %rd64, %rd63, 1;\n"
    "  add.s64   %rd65, %rd17, %rd64;\n"
    "  st.global.u16   [%rd65], %rs9;\n"
    "  add.s32   %r47, %r47, 256;\n"
    "  setp.lt.u32   %p17, %r47, %r14;\n"
    "  @%p17 bra   $L__BB9_26;\n"
    "$L__BB9_27:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_w4_dequant_bf16(\n"
    "  .param .u64 ep8t_w4_dequant_bf16_param_0,\n"
    "  .param .u64 ep8t_w4_dequant_bf16_param_1,\n"
    "  .param .u64 ep8t_w4_dequant_bf16_param_2,\n"
    "  .param .u32 ep8t_w4_dequant_bf16_param_3,\n"
    "  .param .u32 ep8t_w4_dequant_bf16_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<4>;\n"
    "  .reg .b16   %rs<9>;\n"
    "  .reg .f32   %f<18>;\n"
    "  .reg .b32   %r<42>;\n"
    "  .reg .b64   %rd<35>;\n"
    "  ld.param.u64   %rd14, [ep8t_w4_dequant_bf16_param_0];\n"
    "  ld.param.u64   %rd15, [ep8t_w4_dequant_bf16_param_1];\n"
    "  ld.param.u64   %rd16, [ep8t_w4_dequant_bf16_param_2];\n"
    "  ld.param.u32   %r9, [ep8t_w4_dequant_bf16_param_3];\n"
    "  ld.param.u32   %r3, [ep8t_w4_dequant_bf16_param_4];\n"
    "  shr.u32   %r10, %r3, 3;\n"
    "  cvt.u64.u32   %rd1, %r10;\n"
    "  mul.wide.u32   %rd2, %r10, %r9;\n"
    "  mov.u32 %r4, %ntid.x;\n"
    "  mov.u32 %r5, %nctaid.x;\n"
    "  mov.u32 %r6, %ctaid.x;\n"
    "  mov.u32 %r7, %ntid.x;\n"
    "  mul.wide.u32   %rd17, %r7, %r6;\n"
    "  mov.u32 %r8, %tid.x;\n"
    "  cvt.u64.u32   %rd18, %r8;\n"
    "  add.s64   %rd33, %rd17, %rd18;\n"
    "  setp.ge.u64   %p1, %rd33, %rd2;\n"
    "  @%p1 bra   $L__BB10_6;\n"
    "  shr.u32   %r11, %r3, 7;\n"
    "  cvt.u64.u32   %rd4, %r11;\n"
    "  mul.wide.u32   %rd5, %r5, %r4;\n"
    "  cvta.to.global.u64   %rd6, %rd15;\n"
    "  cvta.to.global.u64   %rd7, %rd14;\n"
    "  cvta.to.global.u64   %rd8, %rd16;\n"
    "  cvt.u32.u64   %r12, %rd1;\n"
    "$L__BB10_2:\n"
    "  and.b64    %rd19, %rd33, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd19, 0;\n"
    "  @%p2 bra   $L__BB10_4;\n"
    "  div.u64   %rd34, %rd33, %rd1;\n"
    "  bra.uni   $L__BB10_5;\n"
    "$L__BB10_4:\n"
    "  cvt.u32.u64   %r13, %rd33;\n"
    "  div.u32   %r14, %r13, %r12;\n"
    "  cvt.u64.u32   %rd34, %r14;\n"
    "$L__BB10_5:\n"
    "  and.b64    %rd20, %rd34, 4294967295;\n"
    "  mul.lo.s64   %rd21, %rd20, %rd1;\n"
    "  sub.s64   %rd22, %rd33, %rd21;\n"
    "  shr.u64   %rd23, %rd22, 4;\n"
    "  mul.lo.s64   %rd24, %rd20, %rd4;\n"
    "  and.b64    %rd25, %rd23, 268435455;\n"
    "  add.s64   %rd26, %rd25, %rd24;\n"
    "  shl.b64   %rd27, %rd26, 2;\n"
    "  add.s64   %rd28, %rd6, %rd27;\n"
    "  shl.b64   %rd29, %rd33, 2;\n"
    "  add.s64   %rd30, %rd7, %rd29;\n"
    "  ld.global.nc.u32   %r15, [%rd30];\n"
    "  and.b32    %r16, %r15, 15;\n"
    "  add.s32   %r17, %r16, -8;\n"
    "  cvt.rn.f32.s32   %f9, %r17;\n"
    "  ld.global.nc.f32   %f10, [%rd28];\n"
    "  mul.f32   %f1, %f10, %f9;\n"
    "  cvt.rn.bf16.f32 %rs1, %f1;\n"
    "  shr.u32   %r18, %r15, 4;\n"
    "  and.b32    %r19, %r18, 15;\n"
    "  add.s32   %r20, %r19, -8;\n"
    "  cvt.rn.f32.s32   %f11, %r20;\n"
    "  mul.f32   %f2, %f10, %f11;\n"
    "  cvt.rn.bf16.f32 %rs2, %f2;\n"
    "  shr.u32   %r21, %r15, 8;\n"
    "  and.b32    %r22, %r21, 15;\n"
    "  add.s32   %r23, %r22, -8;\n"
    "  cvt.rn.f32.s32   %f12, %r23;\n"
    "  mul.f32   %f3, %f10, %f12;\n"
    "  cvt.rn.bf16.f32 %rs3, %f3;\n"
    "  shr.u32   %r24, %r15, 12;\n"
    "  and.b32    %r25, %r24, 15;\n"
    "  add.s32   %r26, %r25, -8;\n"
    "  cvt.rn.f32.s32   %f13, %r26;\n"
    "  mul.f32   %f4, %f10, %f13;\n"
    "  cvt.rn.bf16.f32 %rs4, %f4;\n"
    "  shr.u32   %r27, %r15, 16;\n"
    "  and.b32    %r28, %r27, 15;\n"
    "  add.s32   %r29, %r28, -8;\n"
    "  cvt.rn.f32.s32   %f14, %r29;\n"
    "  mul.f32   %f5, %f10, %f14;\n"
    "  cvt.rn.bf16.f32 %rs5, %f5;\n"
    "  shr.u32   %r30, %r15, 20;\n"
    "  and.b32    %r31, %r30, 15;\n"
    "  add.s32   %r32, %r31, -8;\n"
    "  cvt.rn.f32.s32   %f15, %r32;\n"
    "  mul.f32   %f6, %f10, %f15;\n"
    "  cvt.rn.bf16.f32 %rs6, %f6;\n"
    "  shr.u32   %r33, %r15, 24;\n"
    "  and.b32    %r34, %r33, 15;\n"
    "  add.s32   %r35, %r34, -8;\n"
    "  cvt.rn.f32.s32   %f16, %r35;\n"
    "  mul.f32   %f7, %f10, %f16;\n"
    "  cvt.rn.bf16.f32 %rs7, %f7;\n"
    "  shr.u32   %r36, %r15, 28;\n"
    "  add.s32   %r37, %r36, -8;\n"
    "  cvt.rn.f32.s32   %f17, %r37;\n"
    "  mul.f32   %f8, %f10, %f17;\n"
    "  cvt.rn.bf16.f32 %rs8, %f8;\n"
    "  shl.b64   %rd31, %rd33, 4;\n"
    "  add.s64   %rd32, %rd8, %rd31;\n"
    "  mov.b32   %r38, {%rs7, %rs8};\n"
    "  mov.b32   %r39, {%rs5, %rs6};\n"
    "  mov.b32   %r40, {%rs3, %rs4};\n"
    "  mov.b32   %r41, {%rs1, %rs2};\n"
    "  st.global.v4.u32   [%rd32], {%r41, %r40, %r39, %r38};\n"
    "  add.s64   %rd33, %rd33, %rd5;\n"
    "  setp.lt.u64   %p3, %rd33, %rd2;\n"
    "  @%p3 bra   $L__BB10_2;\n"
    "$L__BB10_6:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_w4_quant_g128(\n"
    "  .param .u64 ep8t_w4_quant_g128_param_0,\n"
    "  .param .u32 ep8t_w4_quant_g128_param_1,\n"
    "  .param .u64 ep8t_w4_quant_g128_param_2,\n"
    "  .param .u64 ep8t_w4_quant_g128_param_3,\n"
    "  .param .u32 ep8t_w4_quant_g128_param_4,\n"
    "  .param .u32 ep8t_w4_quant_g128_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<10>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<128>;\n"
    "  .reg .b32   %r<74>;\n"
    "  .reg .b64   %rd<44>;\n"
    "  ld.param.u64   %rd13, [ep8t_w4_quant_g128_param_0];\n"
    "  ld.param.u32   %r7, [ep8t_w4_quant_g128_param_1];\n"
    "  ld.param.u64   %rd11, [ep8t_w4_quant_g128_param_2];\n"
    "  ld.param.u64   %rd12, [ep8t_w4_quant_g128_param_3];\n"
    "  ld.param.u32   %r12, [ep8t_w4_quant_g128_param_4];\n"
    "  ld.param.u32   %r8, [ep8t_w4_quant_g128_param_5];\n"
    "  cvta.to.global.u64   %rd1, %rd13;\n"
    "  mov.u32 %r9, %tid.x;\n"
    "  and.b32    %r2, %r9, 31;\n"
    "  mov.u32 %r10, %ctaid.x;\n"
    "  mul.wide.u32   %rd14, %r10, 256;\n"
    "  mov.u32 %r11, %tid.x;\n"
    "  cvt.u64.u32   %rd15, %r11;\n"
    "  add.s64   %rd16, %rd14, %rd15;\n"
    "  shr.u64   %rd2, %rd16, 5;\n"
    "  shr.u32   %r13, %r8, 7;\n"
    "  cvt.u64.u32   %rd3, %r13;\n"
    "  mul.wide.u32   %rd17, %r13, %r12;\n"
    "  setp.ge.u64   %p1, %rd2, %rd17;\n"
    "  @%p1 bra   $L__BB11_19;\n"
    "  and.b64    %rd18, %rd2, 576460748008456192;\n"
    "  setp.eq.s64   %p2, %rd18, 0;\n"
    "  @%p2 bra   $L__BB11_3;\n"
    "  div.u64   %rd43, %rd2, %rd3;\n"
    "  bra.uni   $L__BB11_4;\n"
    "$L__BB11_3:\n"
    "  cvt.u32.u64   %r14, %rd3;\n"
    "  cvt.u32.u64   %r15, %rd2;\n"
    "  div.u32   %r16, %r15, %r14;\n"
    "  cvt.u64.u32   %rd43, %r16;\n"
    "$L__BB11_4:\n"
    "  and.b64    %rd7, %rd43, 4294967295;\n"
    "  mul.lo.s64   %rd8, %rd7, %rd3;\n"
    "  sub.s64   %rd19, %rd2, %rd8;\n"
    "  cvt.u64.u32   %rd20, %r8;\n"
    "  mul.lo.s64   %rd21, %rd7, %rd20;\n"
    "  and.b64    %rd9, %rd19, 4294967295;\n"
    "  shl.b64   %rd22, %rd19, 7;\n"
    "  and.b64    %rd23, %rd22, 549755813760;\n"
    "  shl.b32   %r17, %r2, 2;\n"
    "  cvt.u64.u32   %rd24, %r17;\n"
    "  add.s64   %rd25, %rd21, %rd24;\n"
    "  add.s64   %rd10, %rd25, %rd23;\n"
    "  setp.eq.s32   %p3, %r7, 0;\n"
    "  @%p3 bra   $L__BB11_6;\n"
    "  shl.b64   %rd26, %rd10, 1;\n"
    "  add.s64   %rd27, %rd1, %rd26;\n"
    "  ld.global.nc.u16   %rs1, [%rd27];\n"
    "  cvt.u32.u16   %r22, %rs1;\n"
    "  shl.b32   %r18, %r22, 16;\n"
    "  mov.b32 %f120, %r18;\n"
    "  ld.global.nc.u16   %rs2, [%rd27+2];\n"
    "  cvt.u32.u16   %r23, %rs2;\n"
    "  shl.b32   %r19, %r23, 16;\n"
    "  mov.b32 %f121, %r19;\n"
    "  ld.global.nc.u16   %rs3, [%rd27+4];\n"
    "  cvt.u32.u16   %r24, %rs3;\n"
    "  shl.b32   %r20, %r24, 16;\n"
    "  mov.b32 %f122, %r20;\n"
    "  ld.global.nc.u16   %rs4, [%rd27+6];\n"
    "  cvt.u32.u16   %r25, %rs4;\n"
    "  shl.b32   %r21, %r25, 16;\n"
    "  mov.b32 %f123, %r21;\n"
    "  bra.uni   $L__BB11_7;\n"
    "$L__BB11_6:\n"
    "  shl.b64   %rd28, %rd10, 2;\n"
    "  add.s64   %rd29, %rd1, %rd28;\n"
    "  ld.global.nc.f32   %f120, [%rd29];\n"
    "  ld.global.nc.f32   %f121, [%rd29+4];\n"
    "  ld.global.nc.f32   %f122, [%rd29+8];\n"
    "  ld.global.nc.f32   %f123, [%rd29+12];\n"
    "$L__BB11_7:\n"
    "  abs.f32 %f27, %f120;\n"
    "  abs.f32 %f29, %f121;\n"
    "  max.f32 %f31, %f27, %f29;\n"
    "  abs.f32 %f34, %f122;\n"
    "  abs.f32 %f36, %f123;\n"
    "  max.f32 %f38, %f34, %f36;\n"
    "  max.f32 %f41, %f31, %f38;\n"
    "  mov.b32 %r26, %f41;\n"
    "  mov.u32   %r29, 16;\n"
    "  shfl.sync.bfly.b32 %r27, %r26, %r29, 31, -1;\n"
    "  mov.b32 %f45, %r27;\n"
    "  max.f32 %f46, %f41, %f45;\n"
    "  mov.b32 %r31, %f46;\n"
    "  mov.u32   %r34, 8;\n"
    "  shfl.sync.bfly.b32 %r32, %r31, %r34, 31, -1;\n"
    "  mov.b32 %f50, %r32;\n"
    "  max.f32 %f51, %f46, %f50;\n"
    "  mov.b32 %r36, %f51;\n"
    "  mov.u32   %r39, 4;\n"
    "  shfl.sync.bfly.b32 %r37, %r36, %r39, 31, -1;\n"
    "  mov.b32 %f55, %r37;\n"
    "  max.f32 %f56, %f51, %f55;\n"
    "  mov.b32 %r41, %f56;\n"
    "  mov.u32   %r44, 2;\n"
    "  shfl.sync.bfly.b32 %r42, %r41, %r44, 31, -1;\n"
    "  mov.b32 %f60, %r42;\n"
    "  max.f32 %f61, %f56, %f60;\n"
    "  mov.b32 %r46, %f61;\n"
    "  mov.u32   %r49, 1;\n"
    "  shfl.sync.bfly.b32 %r47, %r46, %r49, 31, -1;\n"
    "  mov.b32 %f65, %r47;\n"
    "  max.f32 %f66, %f61, %f65;\n"
    "  mov.f32   %f71, 0f40E00000;\n"
    "  div.rn.f32 %f69, %f66, %f71;\n"
    "  setp.leu.f32   %p4, %f69, 0f00000000;\n"
    "  mov.f32   %f125, 0f00000000;\n"
    "  and.b32    %r3, %r9, 1;\n"
    "  mov.f32   %f124, %f125;\n"
    "  @%p4 bra   $L__BB11_9;\n"
    "  div.rn.f32 %f73, %f120, %f69;\n"
    "  cvt.rni.f32.f32 %f124, %f73;\n"
    "$L__BB11_9:\n"
    "  mov.f32   %f80, 0fC1000000;\n"
    "  max.f32 %f78, %f124, %f80;\n"
    "  min.f32 %f81, %f78, %f71;\n"
    "  @%p4 bra   $L__BB11_11;\n"
    "  div.rn.f32 %f85, %f121, %f69;\n"
    "  cvt.rni.f32.f32 %f125, %f85;\n"
    "$L__BB11_11:\n"
    "  max.f32 %f90, %f125, %f80;\n"
    "  mov.f32   %f95, 0f40E00000;\n"
    "  min.f32 %f93, %f90, %f95;\n"
    "  cvt.rzi.s32.f32   %r51, %f93;\n"
    "  add.s32   %r52, %r51, 8;\n"
    "  shl.b32   %r53, %r3, 4;\n"
    "  or.b32    %r54, %r53, 4;\n"
    "  shl.b32   %r55, %r52, %r54;\n"
    "  cvt.rzi.s32.f32   %r56, %f81;\n"
    "  add.s32   %r57, %r56, 8;\n"
    "  shl.b32   %r58, %r57, %r53;\n"
    "  or.b32    %r4, %r55, %r58;\n"
    "  mov.f32   %f127, 0f00000000;\n"
    "  mov.f32   %f126, %f127;\n"
    "  @%p4 bra   $L__BB11_13;\n"
    "  div.rn.f32 %f97, %f122, %f69;\n"
    "  cvt.rni.f32.f32 %f126, %f97;\n"
    "$L__BB11_13:\n"
    "  mov.f32   %f104, 0fC1000000;\n"
    "  max.f32 %f102, %f126, %f104;\n"
    "  min.f32 %f105, %f102, %f95;\n"
    "  cvt.rzi.s32.f32   %r59, %f105;\n"
    "  add.s32   %r60, %r59, 8;\n"
    "  or.b32    %r62, %r53, 8;\n"
    "  shl.b32   %r63, %r60, %r62;\n"
    "  or.b32    %r5, %r63, %r4;\n"
    "  @%p4 bra   $L__BB11_15;\n"
    "  div.rn.f32 %f109, %f123, %f69;\n"
    "  cvt.rni.f32.f32 %f127, %f109;\n"
    "$L__BB11_15:\n"
    "  max.f32 %f114, %f127, %f104;\n"
    "  mov.f32   %f119, 0f40E00000;\n"
    "  min.f32 %f117, %f114, %f119;\n"
    "  cvt.rzi.s32.f32   %r67, %f117;\n"
    "  add.s32   %r68, %r67, 8;\n"
    "  or.b32    %r70, %r53, 12;\n"
    "  shl.b32   %r71, %r68, %r70;\n"
    "  or.b32    %r65, %r71, %r5;\n"
    "  mov.u32   %r66, 1;\n"
    "  shfl.sync.bfly.b32 %r64, %r65, %r66, 31, -1;\n"
    "  or.b32    %r6, %r64, %r65;\n"
    "  setp.ne.s32   %p8, %r3, 0;\n"
    "  @%p8 bra   $L__BB11_17;\n"
    "  shr.u32   %r72, %r8, 3;\n"
    "  cvt.u64.u32   %rd30, %r72;\n"
    "  mul.lo.s64   %rd31, %rd7, %rd30;\n"
    "  shr.u32   %r73, %r2, 1;\n"
    "  cvt.u64.u32   %rd32, %r73;\n"
    "  add.s64   %rd33, %rd31, %rd32;\n"
    "  shl.b64   %rd34, %rd9, 4;\n"
    "  add.s64   %rd35, %rd33, %rd34;\n"
    "  cvta.to.global.u64   %rd36, %rd11;\n"
    "  shl.b64   %rd37, %rd35, 2;\n"
    "  add.s64   %rd38, %rd36, %rd37;\n"
    "  st.global.u32   [%rd38], %r6;\n"
    "$L__BB11_17:\n"
    "  setp.ne.s32   %p9, %r2, 0;\n"
    "  @%p9 bra   $L__BB11_19;\n"
    "  add.s64   %rd39, %rd9, %rd8;\n"
    "  cvta.to.global.u64   %rd40, %rd12;\n"
    "  shl.b64   %rd41, %rd39, 2;\n"
    "  add.s64   %rd42, %rd40, %rd41;\n"
    "  st.global.f32   [%rd42], %f69;\n"
    "$L__BB11_19:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_swiglu_fwd_bf16(\n"
    "  .param .u64 ep8t_swiglu_fwd_bf16_param_0,\n"
    "  .param .u64 ep8t_swiglu_fwd_bf16_param_1,\n"
    "  .param .u64 ep8t_swiglu_fwd_bf16_param_2,\n"
    "  .param .u64 ep8t_swiglu_fwd_bf16_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<10>;\n"
    "  .reg .b32   %r<12>;\n"
    "  .reg .b64   %rd<19>;\n"
    "  ld.param.u64   %rd8, [ep8t_swiglu_fwd_bf16_param_0];\n"
    "  ld.param.u64   %rd9, [ep8t_swiglu_fwd_bf16_param_1];\n"
    "  ld.param.u64   %rd10, [ep8t_swiglu_fwd_bf16_param_2];\n"
    "  ld.param.u64   %rd11, [ep8t_swiglu_fwd_bf16_param_3];\n"
    "  mov.u32 %r3, %ntid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  mov.u32 %r6, %ntid.x;\n"
    "  mul.wide.u32   %rd12, %r6, %r5;\n"
    "  mov.u32 %r7, %tid.x;\n"
    "  cvt.u64.u32   %rd13, %r7;\n"
    "  add.s64   %rd18, %rd12, %rd13;\n"
    "  setp.ge.u64   %p1, %rd18, %rd11;\n"
    "  @%p1 bra   $L__BB12_3;\n"
    "  cvta.to.global.u64   %rd2, %rd8;\n"
    "  mul.wide.u32   %rd3, %r4, %r3;\n"
    "  cvta.to.global.u64   %rd4, %rd9;\n"
    "  cvta.to.global.u64   %rd5, %rd10;\n"
    "$L__BB12_2:\n"
    "  shl.b64   %rd14, %rd18, 1;\n"
    "  add.s64   %rd15, %rd2, %rd14;\n"
    "  ld.global.nc.u16   %rs2, [%rd15];\n"
    "  cvt.u32.u16   %r10, %rs2;\n"
    "  shl.b32   %r8, %r10, 16;\n"
    "  mov.b32 %f1, %r8;\n"
    "  add.s64   %rd16, %rd4, %rd14;\n"
    "  ld.global.nc.u16   %rs3, [%rd16];\n"
    "  cvt.u32.u16   %r11, %rs3;\n"
    "  shl.b32   %r9, %r11, 16;\n"
    "  mov.b32 %f2, %r9;\n"
    "  mul.f32   %f4, %f1, 0fBFB8AA3B;\n"
    "  ex2.approx.f32 %f3, %f4;\n"
    "  add.f32   %f7, %f3, 0f3F800000;\n"
    "  mov.f32   %f6, 0f3F800000;\n"
    "  div.rn.f32 %f5, %f6, %f7;\n"
    "  mul.f32   %f9, %f1, %f5;\n"
    "  mul.f32   %f8, %f2, %f9;\n"
    "  cvt.rn.bf16.f32 %rs1, %f8;\n"
    "  add.s64   %rd17, %rd5, %rd14;\n"
    "  st.global.u16   [%rd17], %rs1;\n"
    "  add.s64   %rd18, %rd18, %rd3;\n"
    "  setp.lt.u64   %p2, %rd18, %rd11;\n"
    "  @%p2 bra   $L__BB12_2;\n"
    "$L__BB12_3:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ep8t_swiglu_bwd_bf16(\n"
    "  .param .u64 ep8t_swiglu_bwd_bf16_param_0,\n"
    "  .param .u64 ep8t_swiglu_bwd_bf16_param_1,\n"
    "  .param .u64 ep8t_swiglu_bwd_bf16_param_2,\n"
    "  .param .u64 ep8t_swiglu_bwd_bf16_param_3,\n"
    "  .param .u64 ep8t_swiglu_bwd_bf16_param_4,\n"
    "  .param .u64 ep8t_swiglu_bwd_bf16_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .b16   %rs<6>;\n"
    "  .reg .f32   %f<16>;\n"
    "  .reg .b32   %r<14>;\n"
    "  .reg .b64   %rd<25>;\n"
    "  ld.param.u64   %rd10, [ep8t_swiglu_bwd_bf16_param_0];\n"
    "  ld.param.u64   %rd11, [ep8t_swiglu_bwd_bf16_param_1];\n"
    "  ld.param.u64   %rd12, [ep8t_swiglu_bwd_bf16_param_2];\n"
    "  ld.param.u64   %rd13, [ep8t_swiglu_bwd_bf16_param_3];\n"
    "  ld.param.u64   %rd14, [ep8t_swiglu_bwd_bf16_param_4];\n"
    "  ld.param.u64   %rd15, [ep8t_swiglu_bwd_bf16_param_5];\n"
    "  mov.u32 %r3, %ntid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  mov.u32 %r6, %ntid.x;\n"
    "  mul.wide.u32   %rd16, %r6, %r5;\n"
    "  mov.u32 %r7, %tid.x;\n"
    "  cvt.u64.u32   %rd17, %r7;\n"
    "  add.s64   %rd24, %rd16, %rd17;\n"
    "  setp.ge.u64   %p1, %rd24, %rd15;\n"
    "  @%p1 bra   $L__BB13_3;\n"
    "  cvta.to.global.u64   %rd2, %rd10;\n"
    "  mul.wide.u32   %rd3, %r4, %r3;\n"
    "  cvta.to.global.u64   %rd4, %rd11;\n"
    "  cvta.to.global.u64   %rd5, %rd12;\n"
    "  cvta.to.global.u64   %rd6, %rd13;\n"
    "  cvta.to.global.u64   %rd7, %rd14;\n"
    "$L__BB13_2:\n"
    "  shl.b64   %rd18, %rd24, 1;\n"
    "  add.s64   %rd19, %rd2, %rd18;\n"
    "  ld.global.nc.u16   %rs3, [%rd19];\n"
    "  cvt.u32.u16   %r11, %rs3;\n"
    "  shl.b32   %r8, %r11, 16;\n"
    "  mov.b32 %f1, %r8;\n"
    "  add.s64   %rd20, %rd4, %rd18;\n"
    "  ld.global.nc.u16   %rs4, [%rd20];\n"
    "  cvt.u32.u16   %r12, %rs4;\n"
    "  shl.b32   %r9, %r12, 16;\n"
    "  mov.b32 %f2, %r9;\n"
    "  add.s64   %rd21, %rd5, %rd18;\n"
    "  ld.global.nc.u16   %rs5, [%rd21];\n"
    "  cvt.u32.u16   %r13, %rs5;\n"
    "  shl.b32   %r10, %r13, 16;\n"
    "  mov.b32 %f3, %r10;\n"
    "  mul.f32   %f5, %f1, 0fBFB8AA3B;\n"
    "  ex2.approx.f32 %f4, %f5;\n"
    "  add.f32   %f8, %f4, 0f3F800000;\n"
    "  mov.f32   %f7, 0f3F800000;\n"
    "  div.rn.f32 %f6, %f7, %f8;\n"
    "  mul.f32   %f11, %f1, %f6;\n"
    "  sub.f32   %f12, %f7, %f6;\n"
    "  fma.rn.f32   %f13, %f1, %f12, 0f3F800000;\n"
    "  mul.f32   %f14, %f6, %f13;\n"
    "  mul.f32   %f15, %f2, %f3;\n"
    "  mul.f32   %f9, %f15, %f14;\n"
    "  cvt.rn.bf16.f32 %rs1, %f9;\n"
    "  add.s64   %rd22, %rd6, %rd18;\n"
    "  st.global.u16   [%rd22], %rs1;\n"
    "  mul.f32   %f10, %f3, %f11;\n"
    "  cvt.rn.bf16.f32 %rs2, %f10;\n"
    "  add.s64   %rd23, %rd7, %rd18;\n"
    "  st.global.u16   [%rd23], %rs2;\n"
    "  add.s64   %rd24, %rd24, %rd3;\n"
    "  setp.lt.u64   %p2, %rd24, %rd15;\n"
    "  @%p2 bra   $L__BB13_2;\n"
    "$L__BB13_3:\n"
    "  ret;\n"
    "}\n";

/* -------------------------------------------------------------------------
 * Host Runtime State & Helpers
 * ------------------------------------------------------------------------- */

#define RT_EP8T_MAX_WORLD 16
#define RT_EP8T_MAX_EXPERTS 256
#define RT_EP8T_MAX_PLANS 64
#define RT_EP8T_MAX_EV 512
#define RT_EP8T_ERR(code, fmt, ...) \
    do { strcpy(errcode, (code)); snprintf(errbuf, errsz, fmt, ##__VA_ARGS__); } while (0)

typedef struct {
    CUdeviceptr ptr;
    size_t cap;
} RtEp8tBuf;

enum {
    RT_EP8T_SCR_LOGITS = 0,
    RT_EP8T_SCR_SRC_OFFS,
    RT_EP8T_SCR_SPANS,
    RT_EP8T_SCR_SEND,
    RT_EP8T_SCR_RECV,
    RT_EP8T_SCR_WTMP,
    RT_EP8T_SCR_HTMP,
    RT_EP8T_SCR_GTMP,
    RT_EP8T_SCR_LX,
    RT_EP8T_SCR_LY,
    RT_EP8T_SCR_GATE,
    RT_EP8T_SCR_UP,
    RT_EP8T_SCR_ACT,
    RT_EP8T_SCR_DWTS,
    RT_EP8T_SCR_DRET,
    RT_EP8T_SCR_DLOGITS,
    RT_EP8T_SCR_GCNT,
    RT_EP8T_SCR_DRECV,
    RT_EP8T_SCR_LDY,
    RT_EP8T_SCR_LDX,
    RT_EP8T_SCR_DACT,
    RT_EP8T_SCR_DGATE,
    RT_EP8T_SCR_DUP,
    RT_EP8T_SCR_DSEND,
    RT_EP8T_SCR_COUNT
};

typedef struct {
    bool valid;
    bool batched;
    int W;
    int rank;
    int E;
    int E_local;
    int T;
    int D;
    int I;
    int K;
    int total_recv;
    int c_max;
    int32_t send_cnt[RT_EP8T_MAX_WORLD];
    int32_t send_off[RT_EP8T_MAX_WORLD];
    int32_t recv_cnt[RT_EP8T_MAX_WORLD];
    int32_t recv_off[RT_EP8T_MAX_WORLD];
    int32_t exp_offs[RT_EP8T_MAX_EXPERTS + 1];
    int32_t src_offs[RT_EP8T_MAX_EXPERTS + 1];
    int32_t global_counts[RT_EP8T_MAX_EXPERTS];
    uint32_t n_spans;
    uint32_t spans[RT_EP8T_MAX_WORLD * RT_EP8T_MAX_EXPERTS * 3];
    /* Persistent cached backward activations from rematerialized forward (freed on shutdown). */
    bool has_cache;
    RtEp8tBuf c_local_x;
    RtEp8tBuf c_gate;
    RtEp8tBuf c_up;
    RtEp8tBuf c_act;
    /* Selective MoE comm-checkpoint (cache_bwd == 2): saves post-All-to-All recv/ret + routing. */
    bool has_comm_cache;
    RtEp8tBuf c_recv;
    RtEp8tBuf c_ret;
    RtEp8tBuf c_probs;
    RtEp8tBuf c_ids;
    RtEp8tBuf c_wts;
    RtEp8tBuf c_perm;
} RtEp8tPlan;

typedef struct {
    CUmodule mod;
    CUfunction fn_route_fwd;
    CUfunction fn_route_bwd;
    CUfunction fn_aux_loss;
    CUfunction fn_bias_upd;
    CUfunction fn_build_perm;
    CUfunction fn_gather_rows;
    CUfunction fn_copy_spans;
    CUfunction fn_combine_fwd;
    CUfunction fn_combine_bwd;
    CUfunction fn_scatter_dx;
    CUfunction fn_w4_dequant;
    CUfunction fn_w4_quant;
    CUfunction fn_swiglu_fwd;
    CUfunction fn_swiglu_bwd;
    RtEp8tPlan plans[RT_EP8T_MAX_PLANS];
    RtEp8tBuf scr[RT_EP8T_SCR_COUNT];
    CUevent ev_start[RT_EP8T_MAX_EV];
    CUevent ev_end[RT_EP8T_MAX_EV];
    int ev_count;
    double a2a_ms;
    uint64_t a2a_bytes;
    uint64_t a2a_calls;
    const RtState *owner;
    CUcontext ctx;
} RtEp8tState;

static RtEp8tState g_ep8t;

static CUresult rt_ep8t_h2d_async(RtState *st, CUdeviceptr dst, const void *src, size_t n) {
    if (st->cu.cuMemcpyHtoDAsync_v2) return st->cu.cuMemcpyHtoDAsync_v2(dst, src, n, st->cu.stream);
    return st->cu.cuMemcpyHtoD_v2(dst, src, n);
}

static CUresult rt_ep8t_d2h_sync(RtState *st, void *dst, CUdeviceptr src, size_t n) {
    if (st->cu.cuMemcpyDtoHAsync_v2) {
        CUresult r = st->cu.cuMemcpyDtoHAsync_v2(dst, src, n, st->cu.stream);
        if (r != CUDA_SUCCESS) return r;
        return rt_cuda_sync(st);
    }
    CUresult r = rt_cuda_sync(st);
    if (r != CUDA_SUCCESS) return r;
    return st->cu.cuMemcpyDtoH_v2(dst, src, n);
}

static CUresult rt_ep8t_d2d_async(RtState *st, CUdeviceptr dst, CUdeviceptr src, size_t n) {
    if (st->cu.cuMemcpyDtoDAsync_v2) return st->cu.cuMemcpyDtoDAsync_v2(dst, src, n, st->cu.stream);
    if (st->cu.cuMemcpyDtoD_v2) {
        CUresult r = rt_cuda_sync(st);
        if (r != CUDA_SUCCESS) return r;
        return st->cu.cuMemcpyDtoD_v2(dst, src, n);
    }
    return (CUresult)801; /* CUDA_ERROR_NOT_SUPPORTED */
}

static bool rt_ep8t_buf_ensure(RtState *st, RtEp8tBuf *b, size_t need, CUdeviceptr *out) {
    size_t want = need > 16u ? need : 16u;
    if (b->ptr && b->cap >= want) {
        *out = b->ptr;
        return true;
    }
    if (b->ptr) {
        (void)rt_cuda_sync(st);
        rt_cuda_free_dev(st, b->ptr, b->cap);
        b->ptr = 0;
        b->cap = 0;
    }
    /* Grow with 25% headroom to prevent reallocation across variable-length MoE routing steps. */
    size_t grow = want + (want >> 2);
    size_t alloc = 0;
    CUdeviceptr p = 0;
    if (!rt_cuda_alloc_dev(st, grow, &p, &alloc)) {
        if (!rt_cuda_alloc_dev(st, want, &p, &alloc)) return false;
    }
    b->ptr = p;
    b->cap = alloc;
    *out = p;
    return true;
}

static void rt_ep8t_buf_free(RtState *st, RtEp8tBuf *b) {
    if (b->ptr && st && st->is_cuda && st->cu.loaded) {
        rt_cuda_free_dev(st, b->ptr, b->cap);
    }
    b->ptr = 0;
    b->cap = 0;
}

static void rt_ep8t_drain_a2a_events(RtState *st) {
    if (g_ep8t.ev_count <= 0) return;
    if (st && st->is_cuda && st->cu.loaded && st->cu.cuEventSynchronize && st->cu.cuEventElapsedTime) {
        (void)st->cu.cuEventSynchronize(g_ep8t.ev_end[g_ep8t.ev_count - 1]);
        for (int i = 0; i < g_ep8t.ev_count; ++i) {
            float ms = 0.0f;
            if (st->cu.cuEventElapsedTime(&ms, g_ep8t.ev_start[i], g_ep8t.ev_end[i]) == CUDA_SUCCESS && ms >= 0.0f) {
                g_ep8t.a2a_ms += (double)ms;
            }
        }
    }
    g_ep8t.ev_count = 0;
}

static void rt_ep8t_free_plan_comm_cache(RtState *st, RtEp8tPlan *pl) {
    if (!pl) return;
    rt_ep8t_buf_free(st, &pl->c_recv);
    rt_ep8t_buf_free(st, &pl->c_ret);
    rt_ep8t_buf_free(st, &pl->c_probs);
    rt_ep8t_buf_free(st, &pl->c_ids);
    rt_ep8t_buf_free(st, &pl->c_wts);
    rt_ep8t_buf_free(st, &pl->c_perm);
    pl->has_comm_cache = false;
}

static void rt_ep8t_free_plan_cache(RtState *st, RtEp8tPlan *pl) {
    if (!pl) return;
    rt_ep8t_buf_free(st, &pl->c_local_x);
    rt_ep8t_buf_free(st, &pl->c_gate);
    rt_ep8t_buf_free(st, &pl->c_up);
    rt_ep8t_buf_free(st, &pl->c_act);
    rt_ep8t_free_plan_comm_cache(st, pl);
    pl->has_cache = false;
    pl->valid = false;
}

static void rt_ep8t_release_all_caches(RtState *st) {
    bool any = false;
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
        RtEp8tPlan *pl = &g_ep8t.plans[i];
        if (pl->valid || pl->has_cache || pl->has_comm_cache ||
            pl->c_local_x.ptr || pl->c_gate.ptr || pl->c_up.ptr || pl->c_act.ptr ||
            pl->c_recv.ptr || pl->c_ret.ptr || pl->c_probs.ptr ||
            pl->c_ids.ptr || pl->c_wts.ptr || pl->c_perm.ptr) {
            any = true;
            break;
        }
    }
    if (!any) return;
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned) (void)rt_cuda_sync(st);
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
        rt_ep8t_free_plan_cache(st, &g_ep8t.plans[i]);
    }
}

static void rt_ep8t_release_idle_comm_caches(RtState *st) {
    bool any = false;
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
        RtEp8tPlan *pl = &g_ep8t.plans[i];
        if (!pl->has_comm_cache && (pl->c_recv.ptr || pl->c_ret.ptr || pl->c_probs.ptr ||
                                    pl->c_ids.ptr || pl->c_wts.ptr || pl->c_perm.ptr)) {
            any = true;
            break;
        }
    }
    if (!any) return;
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned) (void)rt_cuda_sync(st);
    for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
        RtEp8tPlan *pl = &g_ep8t.plans[i];
        if (!pl->has_comm_cache) rt_ep8t_free_plan_comm_cache(st, pl);
    }
}

static void rt_ep8t_shutdown(RtState *st) {
    if (g_ep8t.owner && g_ep8t.owner != st) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cu_ok) {
        rt_ep8t_drain_a2a_events(st);
        if (st->cu.cuEventDestroy_v2) {
            for (int i = 0; i < RT_EP8T_MAX_EV; ++i) {
                if (g_ep8t.ev_start[i]) (void)st->cu.cuEventDestroy_v2(g_ep8t.ev_start[i]);
                if (g_ep8t.ev_end[i]) (void)st->cu.cuEventDestroy_v2(g_ep8t.ev_end[i]);
            }
        }
        for (int i = 0; i < RT_EP8T_SCR_COUNT; ++i) rt_ep8t_buf_free(st, &g_ep8t.scr[i]);
        for (int i = 0; i < RT_EP8T_MAX_PLANS; ++i) {
            rt_ep8t_free_plan_cache(st, &g_ep8t.plans[i]);
            g_ep8t.plans[i].valid = false;
        }
        if (g_ep8t.mod && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(g_ep8t.mod);
        }
    } else if (cap_blocked && g_ep8t.mod) {
        (void)rt_cublas_defer_stuck_handle((void *)g_ep8t.mod);
    }
    memset(&g_ep8t, 0, sizeof(g_ep8t));
}

static bool rt_ep8t_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (g_ep8t.mod) {
        if ((!g_ep8t.owner || g_ep8t.owner == st) && (!g_ep8t.ctx || g_ep8t.ctx == st->cu.ctx)) return true;
        RT_EP8T_ERR("ERR_BUSY", "EP8T module is currently owned by another live session");
        return false;
    }
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || !rt_l3_supported(st)) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T kernels require an sm_80+ CUDA device");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_EP8T_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "cuModuleLoadDataEx(ep8t) failed: %d", (int)r);
        return false;
    }
    static const char *const names[14] = {
        "ep8t_route_fwd", "ep8t_route_bwd", "ep8t_aux_loss_calc", "ep8t_auxfree_bias_upd",
        "ep8t_build_perm", "ep8t_gather_rows_bf16", "ep8t_copy_spans_bf16",
        "ep8t_combine_fwd_bf16", "ep8t_combine_bwd_bf16", "ep8t_scatter_dx_bf16",
        "ep8t_w4_dequant_bf16", "ep8t_w4_quant_g128", "ep8t_swiglu_fwd_bf16", "ep8t_swiglu_bwd_bf16"
    };
    CUfunction *fns[14] = {
        &g_ep8t.fn_route_fwd, &g_ep8t.fn_route_bwd, &g_ep8t.fn_aux_loss, &g_ep8t.fn_bias_upd,
        &g_ep8t.fn_build_perm, &g_ep8t.fn_gather_rows, &g_ep8t.fn_copy_spans,
        &g_ep8t.fn_combine_fwd, &g_ep8t.fn_combine_bwd, &g_ep8t.fn_scatter_dx,
        &g_ep8t.fn_w4_dequant, &g_ep8t.fn_w4_quant, &g_ep8t.fn_swiglu_fwd, &g_ep8t.fn_swiglu_bwd
    };
    for (int i = 0; i < 14; ++i) {
        if (st->cu.cuModuleGetFunction(fns[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            memset(&g_ep8t, 0, sizeof(g_ep8t));
            RT_EP8T_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    g_ep8t.mod = mod;
    g_ep8t.owner = st;
    g_ep8t.ctx = st->cu.ctx;
    return true;
}

static bool rt_ep8t_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx,
                           void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u) return true;
    if (gx > 0x7FFFFFFFu || gy > 65535u) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T kernel grid overflow (gx=%u gy=%u)", gx, gy);
        return false;
    }
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T kernel launch failed: %d", (int)r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_ep8t_no_alias(RtSlot *const *outs, int nout, RtSlot *const *ins, int nin) {
    for (int i = 0; i < nout; ++i) {
        if (!outs[i]) continue;
        for (int j = i + 1; j < nout; ++j) {
            if (outs[j] && rt_l3_overlap(outs[i], outs[j])) return false;
        }
        for (int j = 0; j < nin; ++j) {
            if (ins[j] && rt_l3_overlap(outs[i], ins[j])) return false;
        }
    }
    return true;
}

static bool rt_ep8t_parse_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    errno = 0;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || errno == ERANGE || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* Row-major C[M, N] = alpha * opA(A)[M, K] @ opB(B)[K, N] + beta * C[M, N] via cublasGemmEx (FP32 compute). */
static bool rt_ep8t_gemm(RtState *st, CUdeviceptr A, cudaDataType_t adt,
                         CUdeviceptr B, cudaDataType_t bdt,
                         CUdeviceptr C, cudaDataType_t cdt,
                         int M, int N, int K, bool ta, bool tb,
                         float alpha, float beta, char *errcode, char *errbuf, size_t errsz) {
    if (M <= 0 || N <= 0 || K <= 0) return true;
    if (!st->cublas.loaded || !st->cublas.cublasGemmEx) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T requires cuBLAS cublasGemmEx");
        return false;
    }
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int ldb = tb ? K : N;
    int lda = ta ? M : K;
    int ldc = N;
    bool entered = rt_cublas_math16_enter(st);
    cublasStatus_t cs = rt_cublas_math16_leave(st, entered, st->cublas.cublasGemmEx(
        st->cublas.handle, opB, opA, N, M, K,
        &alpha,
        (const void *)(uintptr_t)B, bdt, ldb,
        (const void *)(uintptr_t)A, adt, lda,
        &beta,
        (void *)(uintptr_t)C, cdt, ldc,
        CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    if (cs != CUBLAS_STATUS_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T cublasGemmEx failed: %d (M=%d N=%d K=%d)", (int)cs, M, N, K);
        return false;
    }
    return true;
}

/* Row-major batched C_b[M, N] = alpha * opA(A_b)[M, K] @ opB(B_b)[K, N] + beta * C_b[M, N]. */
static bool rt_ep8t_gemm_batched(RtState *st, CUdeviceptr A, cudaDataType_t adt, long long strideA,
                                 CUdeviceptr B, cudaDataType_t bdt, long long strideB,
                                 CUdeviceptr C, cudaDataType_t cdt, long long strideC,
                                 int M, int N, int K, int batch_count, bool ta, bool tb,
                                 float alpha, float beta, char *errcode, char *errbuf, size_t errsz) {
    if (M <= 0 || N <= 0 || K <= 0 || batch_count <= 0) return true;
    if (!st->cublas.loaded || !st->cublas.cublasGemmStridedBatchedEx) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T requires cuBLAS cublasGemmStridedBatchedEx");
        return false;
    }
    cublasOperation_t opB = tb ? CUBLAS_OP_T : CUBLAS_OP_N;
    cublasOperation_t opA = ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    int ldb = tb ? K : N;
    int lda = ta ? M : K;
    int ldc = N;
    bool entered = rt_cublas_math16_enter(st);
    cublasStatus_t cs = rt_cublas_math16_leave(st, entered, st->cublas.cublasGemmStridedBatchedEx(
        st->cublas.handle, opB, opA, N, M, K,
        &alpha,
        (const void *)(uintptr_t)B, bdt, ldb, strideB,
        (const void *)(uintptr_t)A, adt, lda, strideA,
        &beta,
        (void *)(uintptr_t)C, cdt, ldc, strideC,
        batch_count, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    if (cs != CUBLAS_STATUS_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T cublasGemmStridedBatchedEx failed: %d (B=%d M=%d N=%d K=%d)",
                    (int)cs, batch_count, M, N, K);
        return false;
    }
    return true;
}

/* Variable-length NCCL All-to-All (zero padding): sends send_cnt[p] BF16 rows of width D to peer p
 * and receives recv_cnt[p] BF16 rows of width D from peer p. Tracks async CUDA-event comm stats. */
static bool rt_ep8t_alltoallv(RtState *st, RtDistGroup *pg,
                              CUdeviceptr send_ptr, const int32_t *send_cnt, const int32_t *send_off,
                              CUdeviceptr recv_ptr, const int32_t *recv_cnt, const int32_t *recv_off,
                              int D, char *errcode, char *errbuf, size_t errsz) {
    int W = pg ? pg->world_size : 1;
    int r = pg ? pg->rank : 0;
    size_t row_bytes = (size_t)D * sizeof(uint16_t);
    CUstream stream = st->cu.stream;

    uint64_t xfer_bytes = 0;
    for (int p = 0; p < W; ++p) {
        if (p != r) xfer_bytes += (uint64_t)(uint32_t)send_cnt[p] * (uint64_t)row_bytes;
    }

    int ev_idx = -1;
    if (W > 1 && st->cu.cuEventCreate && st->cu.cuEventRecord && st->cu.cuEventElapsedTime) {
        if (g_ep8t.ev_count >= RT_EP8T_MAX_EV) rt_ep8t_drain_a2a_events(st);
        ev_idx = g_ep8t.ev_count;
        if (!g_ep8t.ev_start[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_start[ev_idx], 0u) != CUDA_SUCCESS) ev_idx = -1;
        if (ev_idx >= 0 && !g_ep8t.ev_end[ev_idx] && st->cu.cuEventCreate(&g_ep8t.ev_end[ev_idx], 0u) != CUDA_SUCCESS) ev_idx = -1;
        if (ev_idx >= 0) (void)st->cu.cuEventRecord(g_ep8t.ev_start[ev_idx], stream);
    }

    /* Local self-chunk copy on the session stream. */
    if (send_cnt[r] > 0) {
        size_t nbytes = (size_t)send_cnt[r] * row_bytes;
        CUdeviceptr s = send_ptr + (size_t)send_off[r] * row_bytes;
        CUdeviceptr d = recv_ptr + (size_t)recv_off[r] * row_bytes;
        if (rt_ep8t_d2d_async(st, d, s, nbytes) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T alltoallv self copy failed");
            return false;
        }
    }

    if (W > 1) {
        rt_nccl_p2p_resolve(st);
        if (!pg->is_nccl || !pg->nccl_comm || !g_nccl_p2p.p2p_ok) {
            RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T alltoallv requires live NCCL P2P communicator");
            return false;
        }
        rt_nccl_mark_launch(st);
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        if (ok) {
            for (int k = 1; k < W; ++k) {
                int to = (r + k) % W;
                int from = (r - k + W) % W;
                if (send_cnt[to] > 0) {
                    size_t sc = (size_t)send_cnt[to] * (size_t)D;
                    const void *sp = (const void *)(uintptr_t)(send_ptr + (size_t)send_off[to] * row_bytes);
                    if (g_nccl_p2p.ncclSend(sp, sc, ncclBfloat16, to, pg->nccl_comm, stream) != ncclSuccess) ok = false;
                }
                if (recv_cnt[from] > 0) {
                    size_t rc = (size_t)recv_cnt[from] * (size_t)D;
                    void *rp = (void *)(uintptr_t)(recv_ptr + (size_t)recv_off[from] * row_bytes);
                    if (g_nccl_p2p.ncclRecv(rp, rc, ncclBfloat16, from, pg->nccl_comm, stream) != ncclSuccess) ok = false;
                }
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
        if (!ok) {
            rt_nccl_abort_comm(pg);
            RT_EP8T_ERR("ERR_DIST_NCCL", "EP8T variable-length alltoallv ncclSend/ncclRecv failed");
            return false;
        }
        if (ev_idx >= 0) {
            (void)st->cu.cuEventRecord(g_ep8t.ev_end[ev_idx], stream);
            g_ep8t.ev_count = ev_idx + 1;
        }
        g_ep8t.a2a_bytes += xfer_bytes;
        g_ep8t.a2a_calls += 1u;
    }
    return true;
}

static bool rt_ep8t_dequant_expert(RtState *st, CUdeviceptr codes, CUdeviceptr scales,
                                   CUdeviceptr out_bf16, int N, int K,
                                   char *errcode, char *errbuf, size_t errsz) {
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    uint64_t words = (uint64_t)uN * (uint64_t)(uK >> 3);
    unsigned gx = (unsigned)((words + 255u) / 256u);
    if (gx > 65535u) gx = 65535u;
    void *params[] = {&codes, &scales, &out_bf16, &uN, &uK};
    return rt_ep8t_launch(st, g_ep8t.fn_w4_dequant, gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * RPC 1: EP8T_LOAD_MOE_SHARD_W4 fid layer e_start E_local I D g_c g_s u_c u_s d_c d_s
 * Streams & W4-quantizes experts [e_start .. e_start + E_local - 1] in 1 RPC.
 * ------------------------------------------------------------------------- */
static int rt_ep8t_load_moe_shard_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4 is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_st_cuda_ok(st) || !rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    int layer_idx = 0, e_start = 0, E_local = 0, I = 0, D = 0;
    RtSlot *gc, *gs, *uc, *us, *dc, *ds;
    if (!f || !rt_parse_int(a[1], &layer_idx) || !rt_parse_int(a[2], &e_start) ||
        !rt_parse_int(a[3], &E_local) || !rt_parse_int(a[4], &I) || !rt_parse_int(a[5], &D) ||
        layer_idx < 0 || e_start < 0 || e_start > 1000000 || E_local < 1 || E_local > RT_EP8T_MAX_EXPERTS ||
        I < 128 || (I & 127) || D < 128 || (D & 127) ||
        !rt_l3_slot(st, a[6], false, &gc) || !rt_l3_slot(st, a[7], false, &gs) ||
        !rt_l3_slot(st, a[8], false, &uc) || !rt_l3_slot(st, a[9], false, &us) ||
        !rt_l3_slot(st, a[10], false, &dc) || !rt_l3_slot(st, a[11], false, &ds)) {
        RT_EP8T_ERR("ERR_INVALID_ARG",
                    "EP8T_LOAD_MOE_SHARD_W4 expects fid layer e_start E_local I(%%128) D(%%128) gc gs uc us dc ds");
        return -1;
    }
    uint64_t g_cw = 0, g_sc = 0, d_cw = 0, d_sc = 0, tot_gcw = 0, tot_gsc = 0, tot_dcw = 0, tot_dsc = 0;
    if (__builtin_mul_overflow((uint64_t)(uint32_t)I, (uint64_t)(uint32_t)(D >> 3), &g_cw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)I, (uint64_t)(uint32_t)(D >> 7), &g_sc) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)D, (uint64_t)(uint32_t)(I >> 3), &d_cw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)D, (uint64_t)(uint32_t)(I >> 7), &d_sc) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)E_local, g_cw, &tot_gcw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)E_local, g_sc, &tot_gsc) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)E_local, d_cw, &tot_dcw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)E_local, d_sc, &tot_dsc)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: size overflow");
        return -1;
    }
    RtSlot *load_outs[6] = {gc, gs, uc, us, dc, ds};
    if (!rt_l3_fits(gc, DT_U32, tot_gcw) || !rt_l3_fits(gs, DT_F32, tot_gsc) ||
        !rt_l3_fits(uc, DT_U32, tot_gcw) || !rt_l3_fits(us, DT_F32, tot_gsc) ||
        !rt_l3_fits(dc, DT_U32, tot_dcw) || !rt_l3_fits(ds, DT_F32, tot_dsc) ||
        !rt_ep8t_no_alias(load_outs, 6, NULL, 0)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz)) return -1;

    uint64_t max_raw_bytes = 0;
    if (__builtin_mul_overflow((uint64_t)(uint32_t)I, (uint64_t)(uint32_t)D, &max_raw_bytes) ||
        __builtin_mul_overflow(max_raw_bytes, 4u, &max_raw_bytes)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: staging size overflow");
        return -1;
    }
    CUdeviceptr raw = 0, err = 0;
    size_t raw_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)max_raw_bytes, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) RT_EP8T_ERR("ERR_OOM", "EP8T_LOAD_MOE_SHARD_W4: temp allocation failed");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_LOAD_MOE_SHARD_W4: cuMemsetD32Async failed");
        ok = false;
    }

    uint32_t uI = (uint32_t)I, uD = (uint32_t)D, g32 = 128u, roff0 = 0u;
    char name_g[160], name_u[160], name_d[160];
    for (int le = 0; ok && le < E_local; ++le) {
        int e = e_start + le;
        snprintf(name_g, sizeof(name_g), "model.layers.%d.mlp.experts.%d.gate_proj.weight", layer_idx, e);
        snprintf(name_u, sizeof(name_u), "model.layers.%d.mlp.experts.%d.up_proj.weight", layer_idx, e);
        snprintf(name_d, sizeof(name_d), "model.layers.%d.mlp.experts.%d.down_proj.weight", layer_idx, e);
        int ig = rt_st_lookup(f, name_g), iu = rt_st_lookup(f, name_u), id = rt_st_lookup(f, name_d);
        if (ig < 0 || iu < 0 || id < 0) {
            RT_EP8T_ERR("ERR_NOT_FOUND", "EP8T_LOAD_MOE_SHARD_W4: missing expert %d in layer %d", e, layer_idx);
            ok = false;
            break;
        }
        const RtStTensor *tg = &f->tensors[ig], *tu = &f->tensors[iu], *td = &f->tensors[id];
        int sg_dt = rt_st_dtypes[tg->dtype].rt >= 0 ? rt_st_float_code((RtDtype)rt_st_dtypes[tg->dtype].rt) : -1;
        int su_dt = rt_st_dtypes[tu->dtype].rt >= 0 ? rt_st_float_code((RtDtype)rt_st_dtypes[tu->dtype].rt) : -1;
        int sd_dt = rt_st_dtypes[td->dtype].rt >= 0 ? rt_st_float_code((RtDtype)rt_st_dtypes[td->dtype].rt) : -1;
        if (tg->rank != 2 || tu->rank != 2 || td->rank != 2 || sg_dt < 0 || su_dt < 0 || sd_dt < 0 ||
            tg->shape[0] != uI || tg->shape[1] != uD || tu->shape[0] != uI || tu->shape[1] != uD ||
            td->shape[0] != uD || td->shape[1] != uI) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: bad shape/dtype for expert %d", e);
            ok = false;
            break;
        }
        CUdeviceptr dst_gc = gc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u;
        CUdeviceptr dst_gs = gs->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u;
        CUdeviceptr dst_uc = uc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u;
        CUdeviceptr dst_us = us->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u;
        CUdeviceptr dst_dc = dc->dev_ptr + (uint64_t)(uint32_t)le * d_cw * 4u;
        CUdeviceptr dst_ds = ds->dev_ptr + (uint64_t)(uint32_t)le * d_sc * 4u;

        const RtStShard *shg = &f->shards[tg->shard];
        ok = rt_st_upload(st, s, shg, shg->data_off + tg->begin, tg->end - tg->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &sg_dt, &dst_gc, &dst_gs, &uI, &uD, &g32, &roff0, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        const RtStShard *shu = &f->shards[tu->shard];
        if (ok) ok = rt_st_upload(st, s, shu, shu->data_off + tu->begin, tu->end - tu->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &su_dt, &dst_uc, &dst_us, &uI, &uD, &g32, &roff0, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        const RtStShard *shd = &f->shards[td->shard];
        if (ok) ok = rt_st_upload(st, s, shd, shd->data_off + td->begin, td->end - td->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            void *qp[] = {&raw, &sd_dt, &dst_dc, &dst_ds, &uD, &uI, &g32, &roff0, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uD * (uI / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_EP8T_ERR("ERR_SESSION_POISONED", "EP8T_LOAD_MOE_SHARD_W4: error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_LOAD_MOE_SHARD_W4: non-finite expert weight in layer %d", layer_idx);
            ok = false;
        }
    }
    if (!ok && !st->poisoned && (raw || err)) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)E_local * 3u;
    return ok ? 1 : -1;
}

/* -------------------------------------------------------------------------
 * RPC 2: EP8T_W4_QUANT_SYNTH w_src codes_u32 scales_f32 N K
 * ------------------------------------------------------------------------- */
static int rt_ep8t_w4_quant_synth(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src, *codes, *scales;
    int N = 0, K = 0;
    if (!rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) ||
        N < 1 || K < 128 || (K & 127) ||
        !rt_l3_slot(st, a[0], false, &src) || !rt_l3_slot(st, a[1], false, &codes) || !rt_l3_slot(st, a[2], false, &scales)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH expects w_src codes_u32 scales_f32 N K(%%128)");
        return -1;
    }
    uint64_t ne = 0, cw = 0, sc = 0;
    if (__builtin_mul_overflow((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)K, &ne) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)(K >> 3), &cw) ||
        __builtin_mul_overflow((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)(K >> 7), &sc)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH: overflow");
        return -1;
    }
    if ((src->dtype != DT_BF16 && src->dtype != DT_F32) || (uint64_t)src->numel < ne ||
        !rt_l3_fits(codes, DT_U32, cw) || !rt_l3_fits(scales, DT_F32, sc) ||
        rt_l3_overlap(codes, scales) || rt_l3_overlap(codes, src) || rt_l3_overlap(scales, src)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ps = src->dev_ptr, pc = codes->dev_ptr, psc = scales->dev_ptr;
    uint32_t is_bf16 = (src->dtype == DT_BF16) ? 1u : 0u;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    uint64_t warps = sc;
    uint64_t gx64 = (warps + 7ULL) / 8ULL;
    if (gx64 > 0x7FFFFFFFULL) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_W4_QUANT_SYNTH: grid overflow");
        return -1;
    }
    unsigned gx = (unsigned)gx64;
    void *params[] = {&ps, &is_bf16, &pc, &psc, &uN, &uK};
    return rt_ep8t_launch(st, g_ep8t.fn_w4_quant, gx, 1u, 256u, params, errcode, errbuf, errsz) ? 1 : -1;
}

/* -------------------------------------------------------------------------
 * RPC 3: EP8T_AUXFREE_BIAS_UPD counts_i32 bias_f32 E gamma max_abs
 * ------------------------------------------------------------------------- */
static int rt_ep8t_auxfree_bias_upd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *cnt, *bias;
    int E = 0;
    double gamma_d = 0.0, max_abs_d = 0.0;
    if (!rt_parse_int(a[2], &E) || !rt_ep8t_parse_f64(a[3], &gamma_d) || !rt_ep8t_parse_f64(a[4], &max_abs_d) ||
        E < 1 || E > RT_EP8T_MAX_EXPERTS || gamma_d < 0.0 || max_abs_d <= 0.0 ||
        !rt_l3_slot(st, a[0], false, &cnt) || !rt_l3_slot(st, a[1], false, &bias)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_AUXFREE_BIAS_UPD expects counts_i32 bias_f32 E(1..256) gamma(>=0) max_abs(>0)");
        return -1;
    }
    if ((cnt->dtype != DT_I32 && cnt->dtype != DT_U32) || (uint64_t)cnt->numel < (uint64_t)(uint32_t)E ||
        !rt_l3_fits(bias, DT_F32, (uint64_t)(uint32_t)E) || rt_l3_overlap(cnt, bias)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_AUXFREE_BIAS_UPD: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pc = cnt->dev_ptr, pb = bias->dev_ptr;
    uint32_t uE = (uint32_t)E;
    float gamma = (float)gamma_d, max_abs = (float)max_abs_d;
    void *params[] = {&pc, &pb, &uE, &gamma, &max_abs};
    return rt_ep8t_launch(st, g_ep8t.fn_bias_upd, 1u, 1u, 256u, params, errcode, errbuf, errsz) ? 1 : -1;
}

/* -------------------------------------------------------------------------
 * Shared geometry check for EP8T_MOE_EP_FWD & EP8T_MOE_EP_BWD
 * ------------------------------------------------------------------------- */
static bool rt_ep8t_check_dims(int W, int T, int D, int I, int E, int K, int R,
                               double lora_alpha, int norm_topk, double aux_alpha,
                               char *errcode, char *errbuf, size_t errsz) {
    if (W < 1 || W > RT_EP8T_MAX_WORLD || T < 1 || T > (1 << 18) ||
        D < 128 || D > 65536 || (D & 127) || I < 128 || I > 65536 || (I & 127) ||
        E < 1 || E > RT_EP8T_MAX_EXPERTS || (E % W) != 0 ||
        K < 1 || K > 16 || K > E || R < 0 || R > 256 ||
        (norm_topk != 0 && norm_topk != 1) || aux_alpha < 0.0 ||
        !isfinite(lora_alpha) || !isfinite(aux_alpha)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE: invalid dims/hyperparams (W=%d T=%d D=%d I=%d E=%d K=%d R=%d)",
                    W, T, D, I, E, K, R);
        return false;
    }
    uint64_t tmp = 0;
    if (__builtin_mul_overflow((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)K, &tmp) ||
        __builtin_mul_overflow(tmp, (uint64_t)(uint32_t)W, &tmp) ||
        __builtin_mul_overflow(tmp, (uint64_t)(uint32_t)(D > I ? D : I), &tmp) ||
        __builtin_mul_overflow(tmp, 2u, &tmp) || tmp > (uint64_t)RT_MAX_SLOT_BYTES) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE: tensor byte size overflow");
        return false;
    }
    return true;
}

/* Shared local expert forward: copy_spans(d_recv -> d_lx) + Gate + Up + SwiGLU -> d_act. */
static bool rt_ep8t_local_gate_up_swiglu(RtState *st, const RtEp8tPlan *pl,
                                         CUdeviceptr d_recv_in, CUdeviceptr d_spans,
                                         const RtSlot *gc, const RtSlot *gs,
                                         const RtSlot *uc, const RtSlot *us,
                                         const RtSlot *ga16, const RtSlot *gb16,
                                         const RtSlot *ua16, const RtSlot *ub16,
                                         CUdeviceptr d_lx, CUdeviceptr d_gate,
                                         CUdeviceptr d_up, CUdeviceptr d_act,
                                         CUdeviceptr d_wtmp, CUdeviceptr d_htmp,
                                         int R, float lalpha,
                                         char *errcode, char *errbuf, size_t errsz) {
    int E_local = pl->E_local, D = pl->D, I = pl->I, nr_tot = pl->total_recv;
    bool use_batched = pl->batched;
    int c_max = pl->c_max;
    int local_rows = use_batched ? (E_local * c_max) : nr_tot;
    size_t local_d_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)D * sizeof(uint16_t) : 16u;
    uint32_t ns = pl->n_spans;
    uint64_t g_cw = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 3);
    uint64_t g_sc = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 7);
    bool use_lora = (R > 0 && lalpha != 0.0f);

    if (use_batched && local_rows > 0) {
        if (st->cu.cuMemsetD32Async(d_lx, 0u, local_d_bytes / 4u, st->cu.stream) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T: zero padded local_x failed");
            return false;
        }
    }
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev0 = 0u;
        void *cp[] = {&d_recv_in, &d_lx, &d_spans, &ns, &uD, &rev0};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) return false;
    }
    if (use_batched) {
        long long s_x = (long long)c_max * (long long)D;
        long long s_g = (long long)c_max * (long long)I;
        long long s_h = (long long)c_max * (long long)R;
        long long s_w = (long long)I * (long long)D;
        long long s_rd = (long long)R * (long long)D;
        long long s_ri = (long long)R * (long long)I;
        if (!rt_ep8t_dequant_expert(st, gc->dev_ptr, gs->dev_ptr, d_wtmp, E_local * I, D, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_lx, CUDA_R_16BF, s_x, d_wtmp, CUDA_R_16BF, s_w,
                                  d_gate, CUDA_R_16BF, s_g, c_max, I, D, E_local, false, true,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) return false;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_lx, CUDA_R_16BF, s_x, ga16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_htmp, CUDA_R_16BF, s_h, gb16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_gate, CUDA_R_16BF, s_g, c_max, I, R, E_local, false, true,
                                      lalpha, 1.0f, errcode, errbuf, errsz)) return false;
        }
        if (!rt_ep8t_dequant_expert(st, uc->dev_ptr, us->dev_ptr, d_wtmp, E_local * I, D, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_lx, CUDA_R_16BF, s_x, d_wtmp, CUDA_R_16BF, s_w,
                                  d_up, CUDA_R_16BF, s_g, c_max, I, D, E_local, false, true,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) return false;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_lx, CUDA_R_16BF, s_x, ua16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_htmp, CUDA_R_16BF, s_h, ub16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_up, CUDA_R_16BF, s_g, c_max, I, R, E_local, false, true,
                                      lalpha, 1.0f, errcode, errbuf, errsz)) return false;
        }
        uint64_t n_act = (uint64_t)(uint32_t)local_rows * (uint64_t)(uint32_t)I;
        unsigned gx = (unsigned)((n_act + 255u) / 256u);
        if (gx > 65535u) gx = 65535u;
        void *sp[] = {&d_gate, &d_up, &d_act, &n_act};
        if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_fwd, gx, 1u, 256u, sp, errcode, errbuf, errsz)) return false;
    } else {
        for (int le = 0; le < E_local; ++le) {
            int r0 = pl->exp_offs[le];
            int me = pl->exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            CUdeviceptr xe = d_lx + (size_t)r0 * (size_t)D * 2u;
            CUdeviceptr ge = d_gate + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr ue = d_up + (size_t)r0 * (size_t)I * 2u;
            if (!rt_ep8t_dequant_expert(st, gc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                                        gs->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, d_wtmp, I, D, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, xe, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, ge, CUDA_R_16BF,
                              me, I, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz)) return false;
            if (use_lora) {
                CUdeviceptr a_e = ga16->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 2u;
                CUdeviceptr b_e = gb16->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 2u;
                if (!rt_ep8t_gemm(st, xe, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_htmp, CUDA_R_16BF, b_e, CUDA_R_16BF, ge, CUDA_R_16BF,
                                  me, I, R, false, true, lalpha, 1.0f, errcode, errbuf, errsz)) return false;
            }
            if (!rt_ep8t_dequant_expert(st, uc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                                        us->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, d_wtmp, I, D, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, xe, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, ue, CUDA_R_16BF,
                              me, I, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz)) return false;
            if (use_lora) {
                CUdeviceptr a_e = ua16->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 2u;
                CUdeviceptr b_e = ub16->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 2u;
                if (!rt_ep8t_gemm(st, xe, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_htmp, CUDA_R_16BF, b_e, CUDA_R_16BF, ue, CUDA_R_16BF,
                                  me, I, R, false, true, lalpha, 1.0f, errcode, errbuf, errsz)) return false;
            }
        }
        if (nr_tot > 0) {
            uint64_t n_act = (uint64_t)(uint32_t)nr_tot * (uint64_t)(uint32_t)I;
            unsigned gx = (unsigned)((n_act + 255u) / 256u);
            if (gx > 65535u) gx = 65535u;
            void *sp[] = {&d_gate, &d_up, &d_act, &n_act};
            if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_fwd, gx, 1u, 256u, sp, errcode, errbuf, errsz)) return false;
        }
    }
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 4: EP8T_MOE_EP_FWD (37 args)
 * ------------------------------------------------------------------------- */
static int rt_ep8t_moe_ep_fwd(RtState *st, char **a, char *payload, size_t psz,
                              char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_FWD is not allowed during CUDA Graph capture");
        return -1;
    }
    int pg_id = -1, plan_slot = 0, cache_bwd = 0;
    int64_t seq = 0;
    int T = 0, D = 0, I = 0, E = 0, K = 0, R = 0, norm_topk = 1;
    double lora_alpha_d = 0.0, aux_alpha_d = 0.0;
    if (!rt_parse_int(a[0], &pg_id) || !rt_parse_i64(a[1], &seq) ||
        !rt_parse_int(a[2], &plan_slot) || !rt_parse_int(a[3], &cache_bwd) ||
        plan_slot < 0 || plan_slot >= RT_EP8T_MAX_PLANS || (cache_bwd < 0 || cache_bwd > 2) ||
        !rt_parse_int(a[28], &T) || !rt_parse_int(a[29], &D) || !rt_parse_int(a[30], &I) ||
        !rt_parse_int(a[31], &E) || !rt_parse_int(a[32], &K) || !rt_parse_int(a[33], &R) ||
        !rt_ep8t_parse_f64(a[34], &lora_alpha_d) || !rt_parse_int(a[35], &norm_topk) ||
        !rt_ep8t_parse_f64(a[36], &aux_alpha_d)) {
        RT_EP8T_ERR("ERR_PARSE", "EP8T_MOE_EP_FWD: bad scalar arguments");
        return -1;
    }
    RtDistGroup *pg = NULL;
    if (pg_id >= 0) {
        pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
    }
    int W = pg ? pg->world_size : 1;
    int rank = pg ? pg->rank : 0;
    if (!rt_ep8t_check_dims(W, T, D, I, E, K, R, lora_alpha_d, norm_topk, aux_alpha_d, errcode, errbuf, errsz))
        return -1;
    int E_local = E / W;

    RtSlot *x_in, *w_rtr, *bias_h, *gc, *gs, *uc, *us, *dc, *ds;
    RtSlot *ga16, *gb16, *ua16, *ub16, *da16, *db16;
    RtSlot *ws_probs, *ws_ids, *ws_wts, *ws_perm, *ws_inv, *ws_ret, *out_y, *aux_out, *gcnt_out;
    if (!rt_l3_slot(st, a[4], false, &x_in) || !rt_l3_slot(st, a[5], false, &w_rtr) ||
        !rt_l3_slot(st, a[6], true, &bias_h) ||
        !rt_l3_slot(st, a[7], false, &gc) || !rt_l3_slot(st, a[8], false, &gs) ||
        !rt_l3_slot(st, a[9], false, &uc) || !rt_l3_slot(st, a[10], false, &us) ||
        !rt_l3_slot(st, a[11], false, &dc) || !rt_l3_slot(st, a[12], false, &ds) ||
        !rt_l3_slot(st, a[13], R == 0, &ga16) || !rt_l3_slot(st, a[14], R == 0, &gb16) ||
        !rt_l3_slot(st, a[15], R == 0, &ua16) || !rt_l3_slot(st, a[16], R == 0, &ub16) ||
        !rt_l3_slot(st, a[17], R == 0, &da16) || !rt_l3_slot(st, a[18], R == 0, &db16) ||
        !rt_l3_slot(st, a[19], false, &ws_probs) || !rt_l3_slot(st, a[20], false, &ws_ids) ||
        !rt_l3_slot(st, a[21], false, &ws_wts) || !rt_l3_slot(st, a[22], false, &ws_perm) ||
        !rt_l3_slot(st, a[23], false, &ws_inv) || !rt_l3_slot(st, a[24], false, &ws_ret) ||
        !rt_l3_slot(st, a[25], false, &out_y) || !rt_l3_slot(st, a[26], true, &aux_out) ||
        !rt_l3_slot(st, a[27], true, &gcnt_out)) {
        RT_EP8T_ERR("ERR_STALE_HANDLE", "EP8T_MOE_EP_FWD: invalid handle");
        return -1;
    }
    uint64_t tk = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K;
    uint64_t g_cw = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 3);
    uint64_t g_sc = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 7);
    uint64_t d_cw = (uint64_t)(uint32_t)D * (uint64_t)(uint32_t)(I >> 3);
    uint64_t d_sc = (uint64_t)(uint32_t)D * (uint64_t)(uint32_t)(I >> 7);
    RtSlot *fwd_outs[9] = {ws_probs, ws_ids, ws_wts, ws_perm, ws_inv, ws_ret, out_y, aux_out, gcnt_out};
    RtSlot *fwd_ins[15] = {x_in, w_rtr, bias_h, gc, gs, uc, us, dc, ds, ga16, gb16, ua16, ub16, da16, db16};
    if (!rt_l3_fits(x_in, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(w_rtr, DT_BF16, (uint64_t)(uint32_t)E * (uint64_t)(uint32_t)D) ||
        (bias_h && !rt_l3_fits(bias_h, DT_F32, (uint64_t)(uint32_t)E)) ||
        !rt_l3_fits(gc, DT_U32, (uint64_t)(uint32_t)E_local * g_cw) ||
        !rt_l3_fits(gs, DT_F32, (uint64_t)(uint32_t)E_local * g_sc) ||
        !rt_l3_fits(uc, DT_U32, (uint64_t)(uint32_t)E_local * g_cw) ||
        !rt_l3_fits(us, DT_F32, (uint64_t)(uint32_t)E_local * g_sc) ||
        !rt_l3_fits(dc, DT_U32, (uint64_t)(uint32_t)E_local * d_cw) ||
        !rt_l3_fits(ds, DT_F32, (uint64_t)(uint32_t)E_local * d_sc) ||
        !rt_l3_fits(ws_probs, DT_F32, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)E) ||
        !rt_l3_fits(ws_ids, DT_I32, tk) || !rt_l3_fits(ws_wts, DT_F32, tk) ||
        !rt_l3_fits(ws_perm, DT_I32, tk) || !rt_l3_fits(ws_inv, DT_I32, tk) ||
        !rt_l3_fits(ws_ret, DT_BF16, tk * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(out_y, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        (aux_out && !rt_l3_fits(aux_out, DT_F32, 1u)) ||
        (gcnt_out && !rt_l3_fits(gcnt_out, DT_I32, (uint64_t)(uint32_t)E)) ||
        !rt_ep8t_no_alias(fwd_outs, 9, fwd_ins, 15)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_FWD: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (R > 0) {
        uint64_t rD = (uint64_t)(uint32_t)E_local * (uint64_t)(uint32_t)R * (uint64_t)(uint32_t)D;
        uint64_t rI = (uint64_t)(uint32_t)E_local * (uint64_t)(uint32_t)R * (uint64_t)(uint32_t)I;
        if (!rt_l3_fits(ga16, DT_BF16, rD) || !rt_l3_fits(gb16, DT_BF16, rI) ||
            !rt_l3_fits(ua16, DT_BF16, rD) || !rt_l3_fits(ub16, DT_BF16, rI) ||
            !rt_l3_fits(da16, DT_BF16, rI) || !rt_l3_fits(db16, DT_BF16, rD)) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_FWD: LoRA buffer shape mismatch");
            return -1;
        }
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;

    RtEp8tPlan *pl = &g_ep8t.plans[plan_slot];
    pl->has_cache = false;
    pl->has_comm_cache = false;
    pl->valid = false;
    pl->batched = false;
    pl->c_max = 0;

    /* Reuse persistent grow-only scratch buffers (zero per-layer cuMemAlloc/cuMemFree churn). */
    CUdeviceptr d_logits = 0, d_src_offs = 0, d_spans = 0, d_send = 0, d_recv = 0, d_wtmp = 0, d_htmp = 0;
    CUdeviceptr d_lx = 0, d_gate = 0, d_up = 0, d_act = 0, d_ly = 0;
    uint64_t cnt_slot_h = 0, gcnt_all_h = 0, psum_slot_h = 0, psum_red_h = 0;
    bool ok = false;

    size_t logits_bytes = (size_t)T * (size_t)E * sizeof(float);
    size_t send_bytes = (size_t)tk * (size_t)D * sizeof(uint16_t);

    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LOGITS], logits_bytes, &d_logits) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SRC_OFFS], (size_t)(E + 1) * sizeof(int32_t), &d_src_offs) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SEND], send_bytes, &d_send)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: temporary allocation failed");
        goto cleanup;
    }
    int cslot = rt_alloc_slot(st, DT_I32, (int64_t)E, &cnt_slot_h, errbuf, errsz);
    int pslot = rt_alloc_slot(st, DT_F32, (int64_t)E, &psum_slot_h, errbuf, errsz);
    if (cslot < 0 || pslot < 0) {
        strcpy(errcode, "ERR_OOM");
        goto cleanup;
    }
    CUdeviceptr d_cnt = st->slots[cslot].dev_ptr;
    CUdeviceptr d_psum = st->slots[pslot].dev_ptr;
    if (st->cu.cuMemsetD32Async(d_cnt, 0u, (size_t)E, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(d_psum, 0u, (size_t)E, st->cu.stream) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: memset failed");
        goto cleanup;
    }

    /* 1. Router GEMM: logits [T, E] (f32) = x_in [T, D] (bf16) @ w_rtr^T [D, E] (bf16) */
    if (!rt_ep8t_gemm(st, x_in->dev_ptr, CUDA_R_16BF, w_rtr->dev_ptr, CUDA_R_16BF,
                      d_logits, CUDA_R_32F, T, E, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz))
        goto cleanup;

    /* 2. Top-K route forward */
    {
        CUdeviceptr pb = bias_h ? bias_h->dev_ptr : 0;
        CUdeviceptr pp = ws_probs->dev_ptr, pi = ws_ids->dev_ptr, pw = ws_wts->dev_ptr;
        uint32_t uT = (uint32_t)T, uE = (uint32_t)E, uK = (uint32_t)K, un = (uint32_t)norm_topk;
        unsigned gx = (unsigned)(((uint64_t)uT + 3u) / 4u);
        void *rp[] = {&d_logits, &pb, &pp, &pi, &pw, &d_cnt, &d_psum, &uT, &uE, &uK, &un};
        if (!rt_ep8t_launch(st, g_ep8t.fn_route_fwd, gx, 1u, 128u, rp, errcode, errbuf, errsz)) goto cleanup;
    }

    /* 3. Exchange counts across W ranks + optional Switch aux_loss */
    int32_t all_counts[RT_EP8T_MAX_WORLD][RT_EP8T_MAX_EXPERTS];
    memset(all_counts, 0, sizeof(all_counts));
    if (W > 1) {
        int gslot = rt_alloc_slot(st, DT_I32, (int64_t)W * (int64_t)E, &gcnt_all_h, errbuf, errsz);
        if (gslot < 0) { strcpy(errcode, "ERR_OOM"); goto cleanup; }
        uint64_t out_h = 0;
        if (!rt_dist_allgather_into(st, pg_id, seq, cnt_slot_h, gcnt_all_h, &out_h, errcode, errbuf, errsz)) goto cleanup;
        if (rt_ep8t_d2h_sync(st, all_counts, st->slots[gslot].dev_ptr,
                             (size_t)W * (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: all_counts readback failed");
            goto cleanup;
        }
        /* Re-pack contiguous [W][E] into all_counts[p][e] if E < RT_EP8T_MAX_EXPERTS. */
        if (E < RT_EP8T_MAX_EXPERTS) {
            int32_t *flat = &all_counts[0][0];
            for (int p = W - 1; p >= 0; --p) {
                memmove(all_counts[p], flat + (size_t)p * (size_t)E, (size_t)E * sizeof(int32_t));
            }
        }
    } else {
        if (rt_ep8t_d2h_sync(st, all_counts[0], d_cnt, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: local counts readback failed");
            goto cleanup;
        }
    }

    /* Build plan metadata on host. */
    pl->W = W; pl->rank = rank; pl->E = E; pl->E_local = E_local;
    pl->T = T; pl->D = D; pl->I = I; pl->K = K;
    pl->src_offs[0] = 0;
    for (int e = 0; e < E; ++e) {
        int32_t gc_e = 0;
        for (int p = 0; p < W; ++p) gc_e += all_counts[p][e];
        pl->global_counts[e] = gc_e;
        pl->src_offs[e + 1] = pl->src_offs[e] + all_counts[rank][e];
    }
    int s_acc = 0, r_acc = 0;
    for (int p = 0; p < W; ++p) {
        int sc = 0, rc = 0;
        for (int le = 0; le < E_local; ++le) {
            sc += all_counts[rank][p * E_local + le];
            rc += all_counts[p][rank * E_local + le];
        }
        pl->send_cnt[p] = sc;
        pl->send_off[p] = s_acc;
        s_acc += sc;
        pl->recv_cnt[p] = rc;
        pl->recv_off[p] = r_acc;
        r_acc += rc;
    }
    pl->total_recv = r_acc;
    pl->exp_offs[0] = 0;
    int c_max = 0;
    for (int le = 0; le < E_local; ++le) {
        int n = 0;
        for (int p = 0; p < W; ++p) n += all_counts[p][rank * E_local + le];
        pl->exp_offs[le + 1] = pl->exp_offs[le] + n;
        if (n > c_max) c_max = n;
    }
    bool use_batched = (E_local > 1 && r_acc > 0 && c_max > 0 &&
                        st->cublas.loaded && st->cublas.cublasGemmStridedBatchedEx != NULL &&
                        (int64_t)E_local * (int64_t)c_max <= (int64_t)r_acc * 4 + 256);
    pl->batched = use_batched;
    pl->c_max = use_batched ? c_max : 0;
    /* Span table: map (peer p, local expert le) from recv_buf to local_x (padded by c_max if batched). */
    uint32_t ns = 0;
    int32_t exp_cur[RT_EP8T_MAX_EXPERTS];
    for (int le = 0; le < E_local; ++le) exp_cur[le] = use_batched ? (le * c_max) : pl->exp_offs[le];
    for (int p = 0; p < W; ++p) {
        int rcur = pl->recv_off[p];
        for (int le = 0; le < E_local; ++le) {
            int nr = all_counts[p][rank * E_local + le];
            if (nr > 0) {
                pl->spans[ns * 3u + 0u] = (uint32_t)rcur;
                pl->spans[ns * 3u + 1u] = (uint32_t)exp_cur[le];
                pl->spans[ns * 3u + 2u] = (uint32_t)nr;
                ns++;
                rcur += nr;
                exp_cur[le] += nr;
            }
        }
    }
    pl->n_spans = ns;

    if (gcnt_out) {
        if (st->cu.cuMemcpyHtoD_v2(gcnt_out->dev_ptr, pl->global_counts,
                                   (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: gcnt_out upload failed");
            goto cleanup;
        }
    }
    if (aux_out) {
        if (aux_alpha_d > 0.0) {
            CUdeviceptr d_gcnt_tmp = gcnt_out ? gcnt_out->dev_ptr : d_cnt;
            if (!gcnt_out &&
                st->cu.cuMemcpyHtoD_v2(d_cnt, pl->global_counts, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
                RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: aux counts upload failed");
                goto cleanup;
            }
            CUdeviceptr d_gpsum = d_psum;
            if (W > 1) {
                int rslot = rt_alloc_slot(st, DT_F32, (int64_t)E, &psum_red_h, errbuf, errsz);
                if (rslot < 0) { strcpy(errcode, "ERR_OOM"); goto cleanup; }
                uint64_t out_h = 0;
                if (!rt_dist_allreduce_into(st, pg_id, seq + 1, "sum", psum_slot_h, psum_red_h, &out_h, errcode, errbuf, errsz))
                    goto cleanup;
                d_gpsum = st->slots[rslot].dev_ptr;
            }
            CUdeviceptr paux = aux_out->dev_ptr;
            uint32_t uE = (uint32_t)E, uTg = (uint32_t)(T * W), uK = (uint32_t)K;
            float aa = (float)aux_alpha_d;
            void *ap[] = {&d_gcnt_tmp, &d_gpsum, &paux, &uE, &uTg, &uK, &aa};
            if (!rt_ep8t_launch(st, g_ep8t.fn_aux_loss, 1u, 1u, 256u, ap, errcode, errbuf, errsz)) goto cleanup;
        } else {
            if (st->cu.cuMemsetD32Async(aux_out->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
                RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: zero aux_out failed");
                goto cleanup;
            }
        }
    }

    /* 4. Build expert-sorted permutation & gather tokens into d_send */
    if (st->cu.cuMemcpyHtoD_v2(d_src_offs, pl->src_offs, (size_t)(E + 1) * sizeof(int32_t)) != CUDA_SUCCESS) {
        RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: src_offs upload failed");
        goto cleanup;
    }
    {
        CUdeviceptr pi = ws_ids->dev_ptr, pp = ws_perm->dev_ptr, pinv = ws_inv->dev_ptr;
        uint32_t utot = (uint32_t)tk, uE = (uint32_t)E;
        void *bp[] = {&pi, &d_src_offs, &pp, &pinv, &utot, &uE};
        if (!rt_ep8t_launch(st, g_ep8t.fn_build_perm, 1u, 1u, 256u, bp, errcode, errbuf, errsz)) goto cleanup;

        CUdeviceptr px = x_in->dev_ptr;
        uint32_t uD = (uint32_t)D, uK = (uint32_t)K;
        void *gp[] = {&px, &pinv, &d_send, &utot, &uD, &uK};
        if (!rt_ep8t_launch(st, g_ep8t.fn_gather_rows, utot, 1u, 256u, gp, errcode, errbuf, errsz)) goto cleanup;
    }

    /* 5. Ensure persistent recv/local/weight buffers & run variable-length All-to-All dispatch */
    int nr_tot = pl->total_recv;
    int local_rows = use_batched ? (E_local * c_max) : nr_tot;
    size_t recv_bytes = nr_tot > 0 ? (size_t)nr_tot * (size_t)D * sizeof(uint16_t) : 16u;
    size_t local_d_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)D * sizeof(uint16_t) : 16u;
    size_t inter_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)I * sizeof(uint16_t) : 16u;
    size_t wtmp_bytes = (use_batched ? (size_t)E_local : 1u) * (size_t)I * (size_t)D * sizeof(uint16_t);
    RtEp8tBuf *b_lx = (cache_bwd == 1) ? &pl->c_local_x : &g_ep8t.scr[RT_EP8T_SCR_LX];
    RtEp8tBuf *b_gate = (cache_bwd == 1) ? &pl->c_gate : &g_ep8t.scr[RT_EP8T_SCR_GATE];
    RtEp8tBuf *b_up = (cache_bwd == 1) ? &pl->c_up : &g_ep8t.scr[RT_EP8T_SCR_UP];
    RtEp8tBuf *b_act = (cache_bwd == 1) ? &pl->c_act : &g_ep8t.scr[RT_EP8T_SCR_ACT];
    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_RECV], recv_bytes, &d_recv) ||
        !rt_ep8t_buf_ensure(st, b_lx, local_d_bytes, &d_lx) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LY], local_d_bytes, &d_ly) ||
        !rt_ep8t_buf_ensure(st, b_gate, inter_bytes, &d_gate) ||
        !rt_ep8t_buf_ensure(st, b_up, inter_bytes, &d_up) ||
        !rt_ep8t_buf_ensure(st, b_act, inter_bytes, &d_act) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_WTMP], wtmp_bytes, &d_wtmp)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: local expert buffer allocation failed");
        goto cleanup;
    }
    if (R > 0 && local_rows > 0) {
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_HTMP],
                                (size_t)local_rows * (size_t)R * sizeof(uint16_t), &d_htmp)) {
            RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_FWD: LoRA scratch allocation failed");
            goto cleanup;
        }
    }
    if (ns > 0) {
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SPANS], (size_t)ns * 3u * sizeof(uint32_t), &d_spans) ||
            st->cu.cuMemcpyHtoD_v2(d_spans, pl->spans, (size_t)ns * 3u * sizeof(uint32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_FWD: span upload failed");
            goto cleanup;
        }
    }

    if (!rt_ep8t_alltoallv(st, pg, d_send, pl->send_cnt, pl->send_off,
                           d_recv, pl->recv_cnt, pl->recv_off, D, errcode, errbuf, errsz)) goto cleanup;

    /* Selective MoE comm-checkpoint (cache_bwd == 2): save post-dispatch d_recv with graceful OOM fallback. */
    const char *fr_env = getenv("ALIEN_ML_EP8_FORCE_REMAT");
    bool has_d2d = (st->cu.cuMemcpyDtoDAsync_v2 != NULL || st->cu.cuMemcpyDtoD_v2 != NULL);
    bool cc_ok = (cache_bwd == 2 && has_d2d && !(fr_env && fr_env[0] == '1' && fr_env[1] == '\0'));
    if (cc_ok && nr_tot > 0) {
        CUdeviceptr d_crecv = 0;
        if (!rt_ep8t_buf_ensure(st, &pl->c_recv, recv_bytes, &d_crecv) ||
            rt_ep8t_d2d_async(st, d_crecv, d_recv, recv_bytes) != CUDA_SUCCESS) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            rt_ep8t_free_plan_comm_cache(st, pl);
            cc_ok = false;
        }
    }

    /* 6-7. Reorder recv_buf -> local_x + Gate + Up + SwiGLU + Down */
    float lalpha = (float)lora_alpha_d;
    bool use_lora = (R > 0 && lalpha != 0.0f);
    if (!rt_ep8t_local_gate_up_swiglu(st, pl, d_recv, d_spans, gc, gs, uc, us, ga16, gb16, ua16, ub16,
                                      d_lx, d_gate, d_up, d_act, d_wtmp, d_htmp, R, lalpha,
                                      errcode, errbuf, errsz)) goto cleanup;
    if (use_batched) {
        long long s_x = (long long)c_max * (long long)D;
        long long s_g = (long long)c_max * (long long)I;
        long long s_h = (long long)c_max * (long long)R;
        long long s_w = (long long)I * (long long)D;
        long long s_rd = (long long)R * (long long)D;
        long long s_ri = (long long)R * (long long)I;
        if (!rt_ep8t_dequant_expert(st, dc->dev_ptr, ds->dev_ptr, d_wtmp, E_local * D, I, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_act, CUDA_R_16BF, s_g, d_wtmp, CUDA_R_16BF, s_w,
                                  d_ly, CUDA_R_16BF, s_x, c_max, D, I, E_local, false, true,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_act, CUDA_R_16BF, s_g, da16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, I, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_htmp, CUDA_R_16BF, s_h, db16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_ly, CUDA_R_16BF, s_x, c_max, D, R, E_local, false, true,
                                      lalpha, 1.0f, errcode, errbuf, errsz)) goto cleanup;
        }
    } else {
        for (int le = 0; le < E_local; ++le) {
            int r0 = pl->exp_offs[le];
            int me = pl->exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            CUdeviceptr ae = d_act + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr ye = d_ly + (size_t)r0 * (size_t)D * 2u;
            if (!rt_ep8t_dequant_expert(st, dc->dev_ptr + (uint64_t)(uint32_t)le * d_cw * 4u,
                                        ds->dev_ptr + (uint64_t)(uint32_t)le * d_sc * 4u, d_wtmp, D, I, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, ae, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, ye, CUDA_R_16BF,
                              me, D, I, false, true, 1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            if (use_lora) {
                CUdeviceptr a_e = da16->dev_ptr + (size_t)le * (size_t)R * (size_t)I * 2u;
                CUdeviceptr b_e = db16->dev_ptr + (size_t)le * (size_t)D * (size_t)R * 2u;
                if (!rt_ep8t_gemm(st, ae, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, I, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_htmp, CUDA_R_16BF, b_e, CUDA_R_16BF, ye, CUDA_R_16BF,
                                  me, D, R, false, true, lalpha, 1.0f, errcode, errbuf, errsz)) goto cleanup;
            }
        }
    }

    /* 8. Unreorder local_y -> d_recv & variable-length All-to-All combine -> ws_ret */
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev1 = 1u;
        void *cp[] = {&d_recv, &d_ly, &d_spans, &ns, &uD, &rev1};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_alltoallv(st, pg, d_recv, pl->recv_cnt, pl->recv_off,
                           ws_ret->dev_ptr, pl->send_cnt, pl->send_off, D, errcode, errbuf, errsz)) goto cleanup;

    /* Selective MoE comm-checkpoint (cache_bwd == 2): save post-combine ws_ret + routing with graceful OOM fallback. */
    if (cc_ok) {
        size_t tk_d_b = (size_t)tk * (size_t)D * sizeof(uint16_t);
        size_t probs_b = (size_t)T * (size_t)E * sizeof(float);
        size_t tk_b = (size_t)tk * sizeof(uint32_t);
        CUdeviceptr p_ret = 0, p_pr = 0, p_id = 0, p_wt = 0, p_pm = 0;
        if (!rt_ep8t_buf_ensure(st, &pl->c_ret, tk_d_b, &p_ret) ||
            !rt_ep8t_buf_ensure(st, &pl->c_probs, probs_b, &p_pr) ||
            !rt_ep8t_buf_ensure(st, &pl->c_ids, tk_b, &p_id) ||
            !rt_ep8t_buf_ensure(st, &pl->c_wts, tk_b, &p_wt) ||
            !rt_ep8t_buf_ensure(st, &pl->c_perm, tk_b, &p_pm) ||
            rt_ep8t_d2d_async(st, p_ret, ws_ret->dev_ptr, tk_d_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_pr, ws_probs->dev_ptr, probs_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_id, ws_ids->dev_ptr, tk_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_wt, ws_wts->dev_ptr, tk_b) != CUDA_SUCCESS ||
            rt_ep8t_d2d_async(st, p_pm, ws_perm->dev_ptr, tk_b) != CUDA_SUCCESS) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            rt_ep8t_free_plan_comm_cache(st, pl);
            cc_ok = false;
        }
    }

    /* 9. Weighted scatter-add combine -> out_y */
    {
        CUdeviceptr pr = ws_ret->dev_ptr, pp = ws_perm->dev_ptr, pw = ws_wts->dev_ptr, py = out_y->dev_ptr;
        uint32_t uT = (uint32_t)T, uD = (uint32_t)D, uK = (uint32_t)K;
        void *cp[] = {&pr, &pp, &pw, &py, &uT, &uD, &uK};
        if (!rt_ep8t_launch(st, g_ep8t.fn_combine_fwd, uT, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
    }

    pl->valid = true;
    pl->has_cache = (cache_bwd == 1);
    pl->has_comm_cache = cc_ok;
    if (cache_bwd == 2 && payload && psz > 0) snprintf(payload, psz, "%d", cc_ok ? 1 : 0);
    ok = true;

cleanup:
    if (!ok) {
        if (!st->poisoned) (void)rt_cuda_sync(st);
        rt_ep8t_free_plan_comm_cache(st, pl);
    }
    if (cnt_slot_h) rt_free_slot_idx(st, rt_handle_slot(cnt_slot_h));
    if (gcnt_all_h) rt_free_slot_idx(st, rt_handle_slot(gcnt_all_h));
    if (psum_slot_h) rt_free_slot_idx(st, rt_handle_slot(psum_slot_h));
    if (psum_red_h) rt_free_slot_idx(st, rt_handle_slot(psum_red_h));
    return ok ? 1 : -1;
}

/* -------------------------------------------------------------------------
 * RPC 5: EP8T_MOE_EP_BWD (40 args)
 * ------------------------------------------------------------------------- */
static int rt_ep8t_moe_ep_bwd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_BWD is not allowed during CUDA Graph capture");
        return -1;
    }
    int pg_id = -1, plan_slot = 0;
    int64_t seq = 0;
    int T = 0, D = 0, I = 0, E = 0, K = 0, R = 0, norm_topk = 1;
    double lora_alpha_d = 0.0, aux_alpha_d = 0.0;
    if (!rt_parse_int(a[0], &pg_id) || !rt_parse_i64(a[1], &seq) || !rt_parse_int(a[2], &plan_slot) ||
        plan_slot < 0 || plan_slot >= RT_EP8T_MAX_PLANS ||
        !rt_parse_int(a[31], &T) || !rt_parse_int(a[32], &D) || !rt_parse_int(a[33], &I) ||
        !rt_parse_int(a[34], &E) || !rt_parse_int(a[35], &K) || !rt_parse_int(a[36], &R) ||
        !rt_ep8t_parse_f64(a[37], &lora_alpha_d) || !rt_parse_int(a[38], &norm_topk) ||
        !rt_ep8t_parse_f64(a[39], &aux_alpha_d)) {
        RT_EP8T_ERR("ERR_PARSE", "EP8T_MOE_EP_BWD: bad scalar arguments");
        return -1;
    }
    (void)seq;
    RtDistGroup *pg = NULL;
    if (pg_id >= 0) {
        pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
    }
    int W = pg ? pg->world_size : 1;
    int rank = pg ? pg->rank : 0;
    if (!rt_ep8t_check_dims(W, T, D, I, E, K, R, lora_alpha_d, norm_topk, aux_alpha_d, errcode, errbuf, errsz))
        return -1;
    RtEp8tPlan *pl = &g_ep8t.plans[plan_slot];
    if (!pl->valid || (!pl->has_cache && !pl->has_comm_cache) ||
        pl->W != W || pl->rank != rank || pl->T != T || pl->D != D || pl->I != I || pl->E != E || pl->K != K) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_BWD: missing or mismatched cached forward plan");
        return -1;
    }
    int E_local = pl->E_local;

    RtSlot *x_in, *w_rtr, *dy_in, *gc, *gs, *uc, *us, *dc, *ds;
    RtSlot *ga16, *gb16, *ua16, *ub16, *da16, *db16;
    RtSlot *ws_probs, *ws_ids, *ws_wts, *ws_perm, *ws_ret;
    RtSlot *dx_out, *dw_rtr, *dga, *dgb, *dua, *dub, *dda, *ddb;
    if (!rt_l3_slot(st, a[3], false, &x_in) || !rt_l3_slot(st, a[4], false, &w_rtr) ||
        !rt_l3_slot(st, a[5], false, &dy_in) ||
        !rt_l3_slot(st, a[6], false, &gc) || !rt_l3_slot(st, a[7], false, &gs) ||
        !rt_l3_slot(st, a[8], false, &uc) || !rt_l3_slot(st, a[9], false, &us) ||
        !rt_l3_slot(st, a[10], false, &dc) || !rt_l3_slot(st, a[11], false, &ds) ||
        !rt_l3_slot(st, a[12], R == 0, &ga16) || !rt_l3_slot(st, a[13], R == 0, &gb16) ||
        !rt_l3_slot(st, a[14], R == 0, &ua16) || !rt_l3_slot(st, a[15], R == 0, &ub16) ||
        !rt_l3_slot(st, a[16], R == 0, &da16) || !rt_l3_slot(st, a[17], R == 0, &db16) ||
        !rt_l3_slot(st, a[18], false, &ws_probs) || !rt_l3_slot(st, a[19], false, &ws_ids) ||
        !rt_l3_slot(st, a[20], false, &ws_wts) || !rt_l3_slot(st, a[21], false, &ws_perm) ||
        !rt_l3_slot(st, a[22], false, &ws_ret) || !rt_l3_slot(st, a[23], false, &dx_out) ||
        !rt_l3_slot(st, a[24], false, &dw_rtr) ||
        !rt_l3_slot(st, a[25], R == 0, &dga) || !rt_l3_slot(st, a[26], R == 0, &dgb) ||
        !rt_l3_slot(st, a[27], R == 0, &dua) || !rt_l3_slot(st, a[28], R == 0, &dub) ||
        !rt_l3_slot(st, a[29], R == 0, &dda) || !rt_l3_slot(st, a[30], R == 0, &ddb)) {
        RT_EP8T_ERR("ERR_STALE_HANDLE", "EP8T_MOE_EP_BWD: invalid handle");
        return -1;
    }

    uint64_t tk = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K;
    uint64_t g_cw = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 3);
    uint64_t g_sc = (uint64_t)(uint32_t)I * (uint64_t)(uint32_t)(D >> 7);
    uint64_t d_cw = (uint64_t)(uint32_t)D * (uint64_t)(uint32_t)(I >> 3);
    uint64_t d_sc = (uint64_t)(uint32_t)D * (uint64_t)(uint32_t)(I >> 7);
    RtSlot *bwd_outs[8] = {dx_out, dw_rtr, dga, dgb, dua, dub, dda, ddb};
    RtSlot *bwd_ins[20] = {x_in, w_rtr, dy_in, gc, gs, uc, us, dc, ds,
                           ga16, gb16, ua16, ub16, da16, db16,
                           ws_probs, ws_ids, ws_wts, ws_perm, ws_ret};
    if (!rt_l3_fits(x_in, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(w_rtr, DT_BF16, (uint64_t)(uint32_t)E * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(dy_in, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(gc, DT_U32, (uint64_t)(uint32_t)E_local * g_cw) ||
        !rt_l3_fits(gs, DT_F32, (uint64_t)(uint32_t)E_local * g_sc) ||
        !rt_l3_fits(uc, DT_U32, (uint64_t)(uint32_t)E_local * g_cw) ||
        !rt_l3_fits(us, DT_F32, (uint64_t)(uint32_t)E_local * g_sc) ||
        !rt_l3_fits(dc, DT_U32, (uint64_t)(uint32_t)E_local * d_cw) ||
        !rt_l3_fits(ds, DT_F32, (uint64_t)(uint32_t)E_local * d_sc) ||
        !rt_l3_fits(ws_probs, DT_F32, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)E) ||
        !rt_l3_fits(ws_ids, DT_I32, tk) || !rt_l3_fits(ws_wts, DT_F32, tk) ||
        !rt_l3_fits(ws_perm, DT_I32, tk) ||
        !rt_l3_fits(ws_ret, DT_BF16, tk * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(dx_out, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(dw_rtr, DT_F32, (uint64_t)(uint32_t)E * (uint64_t)(uint32_t)D) ||
        !rt_ep8t_no_alias(bwd_outs, 8, bwd_ins, 20)) {
        RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_BWD: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (R > 0) {
        uint64_t rD = (uint64_t)(uint32_t)E_local * (uint64_t)(uint32_t)R * (uint64_t)(uint32_t)D;
        uint64_t rI = (uint64_t)(uint32_t)E_local * (uint64_t)(uint32_t)R * (uint64_t)(uint32_t)I;
        if (!rt_l3_fits(ga16, DT_BF16, rD) || !rt_l3_fits(gb16, DT_BF16, rI) ||
            !rt_l3_fits(ua16, DT_BF16, rD) || !rt_l3_fits(ub16, DT_BF16, rI) ||
            !rt_l3_fits(da16, DT_BF16, rI) || !rt_l3_fits(db16, DT_BF16, rD) ||
            !rt_l3_fits(dga, DT_F32, rD) || !rt_l3_fits(dgb, DT_F32, rI) ||
            !rt_l3_fits(dua, DT_F32, rD) || !rt_l3_fits(dub, DT_F32, rI) ||
            !rt_l3_fits(dda, DT_F32, rI) || !rt_l3_fits(ddb, DT_F32, rD)) {
            RT_EP8T_ERR("ERR_INVALID_ARG", "EP8T_MOE_EP_BWD: LoRA grad buffer shape mismatch");
            return -1;
        }
    }
    if (!rt_ep8t_ensure_module(st, errcode, errbuf, errsz)) return -1;

    int nr_tot = pl->total_recv;
    bool use_batched = pl->batched;
    int c_max = pl->c_max;
    int local_rows = use_batched ? (E_local * c_max) : nr_tot;
    uint32_t ns = pl->n_spans;
    CUdeviceptr d_dwts = 0, d_dret = 0, d_dlogits = 0, d_gcnt = 0, d_spans = 0;
    CUdeviceptr d_drecv = 0, d_ldy = 0, d_ldx = 0, d_dact = 0, d_dgate = 0, d_dup = 0;
    CUdeviceptr d_dsend = 0, d_wtmp = 0, d_gtmp = 0, d_htmp = 0;
    bool ok = false;

    size_t tk_d_bytes = (size_t)tk * (size_t)D * sizeof(uint16_t);
    size_t recv_bytes = nr_tot > 0 ? (size_t)nr_tot * (size_t)D * sizeof(uint16_t) : 16u;
    size_t local_d_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)D * sizeof(uint16_t) : 16u;
    size_t inter_bytes = local_rows > 0 ? (size_t)local_rows * (size_t)I * sizeof(uint16_t) : 16u;
    size_t wtmp_bytes = (use_batched ? (size_t)E_local : 1u) * (size_t)I * (size_t)D * sizeof(uint16_t);

    if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DWTS], (size_t)tk * sizeof(float), &d_dwts) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DRET], tk_d_bytes, &d_dret) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DLOGITS], (size_t)T * (size_t)E * sizeof(uint16_t), &d_dlogits) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_GCNT], (size_t)E * sizeof(int32_t), &d_gcnt) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DRECV], recv_bytes, &d_drecv) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LDY], local_d_bytes, &d_ldy) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LDX], local_d_bytes, &d_ldx) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DACT], inter_bytes, &d_dact) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DGATE], inter_bytes, &d_dgate) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DUP], inter_bytes, &d_dup) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_DSEND], tk_d_bytes, &d_dsend) ||
        !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_WTMP], wtmp_bytes, &d_wtmp)) {
        RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_BWD: temporary allocation failed");
        goto cleanup;
    }
    if (R > 0 && local_rows > 0) {
        size_t lr_bytes = (size_t)local_rows * (size_t)R * sizeof(uint16_t);
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_GTMP], lr_bytes, &d_gtmp) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_HTMP], lr_bytes, &d_htmp)) {
            RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_BWD: LoRA scratch allocation failed");
            goto cleanup;
        }
    }
    if (ns > 0) {
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_SPANS], (size_t)ns * 3u * sizeof(uint32_t), &d_spans) ||
            st->cu.cuMemcpyHtoD_v2(d_spans, pl->spans, (size_t)ns * 3u * sizeof(uint32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: span upload failed");
            goto cleanup;
        }
    }

    /* Resolve cached routing/combine buffers (from selective comm-checkpoint or workspace). */
    bool from_comm = (pl->has_comm_cache && !pl->has_cache);
    CUdeviceptr p_ret = from_comm ? pl->c_ret.ptr : ws_ret->dev_ptr;
    CUdeviceptr p_probs = from_comm ? pl->c_probs.ptr : ws_probs->dev_ptr;
    CUdeviceptr p_ids = from_comm ? pl->c_ids.ptr : ws_ids->dev_ptr;
    CUdeviceptr p_wts = from_comm ? pl->c_wts.ptr : ws_wts->dev_ptr;
    CUdeviceptr p_perm = from_comm ? pl->c_perm.ptr : ws_perm->dev_ptr;

    CUdeviceptr c_lx = pl->c_local_x.ptr, c_gt = pl->c_gate.ptr, c_up = pl->c_up.ptr, c_ac = pl->c_act.ptr;
    if (from_comm) {
        if (!rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_LX], local_d_bytes, &c_lx) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_GATE], inter_bytes, &c_gt) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_UP], inter_bytes, &c_up) ||
            !rt_ep8t_buf_ensure(st, &g_ep8t.scr[RT_EP8T_SCR_ACT], inter_bytes, &c_ac)) {
            RT_EP8T_ERR("ERR_OOM", "EP8T_MOE_EP_BWD: comm-checkpoint local remat scratch OOM");
            goto cleanup;
        }
        /* Recompute ONLY local Gate + Up + SwiGLU from saved post-dispatch c_recv (0 All-to-Alls!). */
        if (!rt_ep8t_local_gate_up_swiglu(st, pl, pl->c_recv.ptr, d_spans, gc, gs, uc, us,
                                          ga16, gb16, ua16, ub16, c_lx, c_gt, c_up, c_ac,
                                          d_wtmp, d_htmp, R, (float)lora_alpha_d, errcode, errbuf, errsz))
            goto cleanup;
    }

    /* 1. Combine backward -> d_ret [T*K, D] & d_wts [T, K] */
    {
        CUdeviceptr pdy = dy_in->dev_ptr, pret = p_ret, pp = p_perm, pw = p_wts;
        uint32_t uT = (uint32_t)T, uD = (uint32_t)D, uK = (uint32_t)K;
        void *cb[] = {&pdy, &pret, &pp, &pw, &d_dret, &d_dwts, &uT, &uD, &uK};
        if (!rt_ep8t_launch(st, g_ep8t.fn_combine_bwd, uT, uK, 256u, cb, errcode, errbuf, errsz)) goto cleanup;
    }

    /* 2. Router backward (with exact Switch aux_loss grad) -> d_logits_bf16 [T, E] */
    if (aux_alpha_d > 0.0) {
        if (rt_ep8t_h2d_async(st, d_gcnt, pl->global_counts, (size_t)E * sizeof(int32_t)) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: gcnt upload failed");
            goto cleanup;
        }
    }
    {
        CUdeviceptr pp = p_probs, pi = p_ids, pw = p_wts;
        CUdeviceptr pgc = (aux_alpha_d > 0.0) ? d_gcnt : 0;
        uint32_t uT = (uint32_t)T, uE = (uint32_t)E, uK = (uint32_t)K, un = (uint32_t)norm_topk;
        double tg = (double)T * (double)W;
        float aux_coeff = (aux_alpha_d > 0.0) ? (float)(aux_alpha_d * (double)E / (tg * tg * (double)K)) : 0.0f;
        unsigned gx = (unsigned)(((uint64_t)uT + 3u) / 4u);
        void *rb[] = {&pp, &pi, &pw, &d_dwts, &pgc, &d_dlogits, &uT, &uE, &uK, &un, &aux_coeff};
        if (!rt_ep8t_launch(st, g_ep8t.fn_route_bwd, gx, 1u, 128u, rb, errcode, errbuf, errsz)) goto cleanup;
    }
    /* dW_router [E, D] (f32) = d_logits^T [E, T] @ x_in [T, D] */
    if (!rt_ep8t_gemm(st, d_dlogits, CUDA_R_16BF, x_in->dev_ptr, CUDA_R_16BF,
                      dw_rtr->dev_ptr, CUDA_R_32F, E, D, T, true, false, 1.0f, 0.0f, errcode, errbuf, errsz))
        goto cleanup;

    /* 3. Reverse All-to-All dispatch of d_ret -> d_drecv -> local_dy */
    if (!rt_ep8t_alltoallv(st, pg, d_dret, pl->send_cnt, pl->send_off,
                           d_drecv, pl->recv_cnt, pl->recv_off, D, errcode, errbuf, errsz)) goto cleanup;
    if (use_batched && local_rows > 0) {
        if (st->cu.cuMemsetD32Async(d_ldy, 0u, local_d_bytes / 4u, st->cu.stream) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: zero padded local_dy failed");
            goto cleanup;
        }
    }
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev0 = 0u;
        void *cp[] = {&d_drecv, &d_ldy, &d_spans, &ns, &uD, &rev0};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
    }

    /* 4. Zero all local expert LoRA grad buffers upfront so inactive experts (m_e == 0) stay exact 0. */
    float lalpha = (float)lora_alpha_d;
    bool use_lora = (R > 0 && lalpha != 0.0f);
    if (R > 0) {
        size_t n_rD = (size_t)E_local * (size_t)R * (size_t)D;
        size_t n_rI = (size_t)E_local * (size_t)R * (size_t)I;
        if (st->cu.cuMemsetD32Async(dga->dev_ptr, 0u, n_rD, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(dgb->dev_ptr, 0u, n_rI, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(dua->dev_ptr, 0u, n_rD, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(dub->dev_ptr, 0u, n_rI, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(dda->dev_ptr, 0u, n_rI, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(ddb->dev_ptr, 0u, n_rD, st->cu.stream) != CUDA_SUCCESS) {
            RT_EP8T_ERR("ERR_CUDA", "EP8T_MOE_EP_BWD: zero LoRA grads failed");
            goto cleanup;
        }
    }

    /* 5. Local Experts Backward: Down -> SwiGLU -> Gate + Up */
    if (use_batched) {
        long long s_x = (long long)c_max * (long long)D;
        long long s_g = (long long)c_max * (long long)I;
        long long s_h = (long long)c_max * (long long)R;
        long long s_w = (long long)I * (long long)D;
        long long s_rd = (long long)R * (long long)D;
        long long s_ri = (long long)R * (long long)I;
        /* Down backward: bulk W4 dequant + batched GEMMs */
        if (!rt_ep8t_dequant_expert(st, dc->dev_ptr, ds->dev_ptr, d_wtmp, E_local * D, I, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_ldy, CUDA_R_16BF, s_x, d_wtmp, CUDA_R_16BF, s_w,
                                  d_dact, CUDA_R_16BF, s_g, c_max, I, D, E_local, false, false,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_ldy, CUDA_R_16BF, s_x, db16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_gtmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, false,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, da16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_dact, CUDA_R_16BF, s_g, c_max, I, R, E_local, false, false,
                                      lalpha, 1.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, c_ac, CUDA_R_16BF, s_g, da16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, I, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_ldy, CUDA_R_16BF, s_x, d_htmp, CUDA_R_16BF, s_h,
                                      ddb->dev_ptr, CUDA_R_32F, s_rd, D, R, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, c_ac, CUDA_R_16BF, s_g,
                                      dda->dev_ptr, CUDA_R_32F, s_ri, R, I, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        }
        /* SwiGLU backward */
        {
            uint64_t n_act = (uint64_t)(uint32_t)local_rows * (uint64_t)(uint32_t)I;
            unsigned gx = (unsigned)((n_act + 255u) / 256u);
            if (gx > 65535u) gx = 65535u;
            void *sb[] = {&c_gt, &c_up, &d_dact, &d_dgate, &d_dup, &n_act};
            if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_bwd, gx, 1u, 256u, sb, errcode, errbuf, errsz)) goto cleanup;
        }
        /* Gate backward -> d_ldx (beta=0) */
        if (!rt_ep8t_dequant_expert(st, gc->dev_ptr, gs->dev_ptr, d_wtmp, E_local * I, D, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_dgate, CUDA_R_16BF, s_g, d_wtmp, CUDA_R_16BF, s_w,
                                  d_ldx, CUDA_R_16BF, s_x, c_max, D, I, E_local, false, false,
                                  1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_dgate, CUDA_R_16BF, s_g, gb16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_gtmp, CUDA_R_16BF, s_h, c_max, R, I, E_local, false, false,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, ga16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_ldx, CUDA_R_16BF, s_x, c_max, D, R, E_local, false, false,
                                      lalpha, 1.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, c_lx, CUDA_R_16BF, s_x, ga16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_dgate, CUDA_R_16BF, s_g, d_htmp, CUDA_R_16BF, s_h,
                                      dgb->dev_ptr, CUDA_R_32F, s_ri, I, R, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, c_lx, CUDA_R_16BF, s_x,
                                      dga->dev_ptr, CUDA_R_32F, s_rd, R, D, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        }
        /* Up backward -> d_ldx += ... (beta=1) */
        if (!rt_ep8t_dequant_expert(st, uc->dev_ptr, us->dev_ptr, d_wtmp, E_local * I, D, errcode, errbuf, errsz) ||
            !rt_ep8t_gemm_batched(st, d_dup, CUDA_R_16BF, s_g, d_wtmp, CUDA_R_16BF, s_w,
                                  d_ldx, CUDA_R_16BF, s_x, c_max, D, I, E_local, false, false,
                                  1.0f, 1.0f, errcode, errbuf, errsz)) goto cleanup;
        if (use_lora) {
            if (!rt_ep8t_gemm_batched(st, d_dup, CUDA_R_16BF, s_g, ub16->dev_ptr, CUDA_R_16BF, s_ri,
                                      d_gtmp, CUDA_R_16BF, s_h, c_max, R, I, E_local, false, false,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, ua16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_ldx, CUDA_R_16BF, s_x, c_max, D, R, E_local, false, false,
                                      lalpha, 1.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, c_lx, CUDA_R_16BF, s_x, ua16->dev_ptr, CUDA_R_16BF, s_rd,
                                      d_htmp, CUDA_R_16BF, s_h, c_max, R, D, E_local, false, true,
                                      1.0f, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_dup, CUDA_R_16BF, s_g, d_htmp, CUDA_R_16BF, s_h,
                                      dub->dev_ptr, CUDA_R_32F, s_ri, I, R, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm_batched(st, d_gtmp, CUDA_R_16BF, s_h, c_lx, CUDA_R_16BF, s_x,
                                      dua->dev_ptr, CUDA_R_32F, s_rd, R, D, c_max, E_local, true, false,
                                      lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
        }
    } else {
        for (int le = 0; le < E_local; ++le) {
            int r0 = pl->exp_offs[le];
            int me = pl->exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            CUdeviceptr dye = d_ldy + (size_t)r0 * (size_t)D * 2u;
            CUdeviceptr ae = c_ac + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr dacte = d_dact + (size_t)r0 * (size_t)I * 2u;
            if (!rt_ep8t_dequant_expert(st, dc->dev_ptr + (uint64_t)(uint32_t)le * d_cw * 4u,
                                        ds->dev_ptr + (uint64_t)(uint32_t)le * d_sc * 4u, d_wtmp, D, I, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, dye, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, dacte, CUDA_R_16BF,
                              me, I, D, false, false, 1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            if (use_lora) {
                CUdeviceptr a_e = da16->dev_ptr + (size_t)le * (size_t)R * (size_t)I * 2u;
                CUdeviceptr b_e = db16->dev_ptr + (size_t)le * (size_t)D * (size_t)R * 2u;
                CUdeviceptr da_e = dda->dev_ptr + (size_t)le * (size_t)R * (size_t)I * 4u;
                CUdeviceptr db_e = ddb->dev_ptr + (size_t)le * (size_t)D * (size_t)R * 4u;
                if (!rt_ep8t_gemm(st, dye, CUDA_R_16BF, b_e, CUDA_R_16BF, d_gtmp, CUDA_R_16BF,
                                  me, R, D, false, false, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, a_e, CUDA_R_16BF, dacte, CUDA_R_16BF,
                                  me, I, R, false, false, lalpha, 1.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, ae, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, I, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, dye, CUDA_R_16BF, d_htmp, CUDA_R_16BF, db_e, CUDA_R_32F,
                                  D, R, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, ae, CUDA_R_16BF, da_e, CUDA_R_32F,
                                  R, I, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            }
        }
        if (nr_tot > 0) {
            uint64_t n_act = (uint64_t)(uint32_t)nr_tot * (uint64_t)(uint32_t)I;
            unsigned gx = (unsigned)((n_act + 255u) / 256u);
            if (gx > 65535u) gx = 65535u;
            CUdeviceptr cg = c_gt, cu = c_up;
            void *sb[] = {&cg, &cu, &d_dact, &d_dgate, &d_dup, &n_act};
            if (!rt_ep8t_launch(st, g_ep8t.fn_swiglu_bwd, gx, 1u, 256u, sb, errcode, errbuf, errsz)) goto cleanup;
        }
        for (int le = 0; le < E_local; ++le) {
            int r0 = pl->exp_offs[le];
            int me = pl->exp_offs[le + 1] - r0;
            if (me <= 0) continue;
            CUdeviceptr xe = c_lx + (size_t)r0 * (size_t)D * 2u;
            CUdeviceptr dge = d_dgate + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr due = d_dup + (size_t)r0 * (size_t)I * 2u;
            CUdeviceptr dxe = d_ldx + (size_t)r0 * (size_t)D * 2u;
            if (!rt_ep8t_dequant_expert(st, gc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                                        gs->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, d_wtmp, I, D, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, dge, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, dxe, CUDA_R_16BF,
                              me, D, I, false, false, 1.0f, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            if (use_lora) {
                CUdeviceptr a_e = ga16->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 2u;
                CUdeviceptr b_e = gb16->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 2u;
                CUdeviceptr da_e = dga->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 4u;
                CUdeviceptr db_e = dgb->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 4u;
                if (!rt_ep8t_gemm(st, dge, CUDA_R_16BF, b_e, CUDA_R_16BF, d_gtmp, CUDA_R_16BF,
                                  me, R, I, false, false, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, a_e, CUDA_R_16BF, dxe, CUDA_R_16BF,
                                  me, D, R, false, false, lalpha, 1.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, xe, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, dge, CUDA_R_16BF, d_htmp, CUDA_R_16BF, db_e, CUDA_R_32F,
                                  I, R, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, xe, CUDA_R_16BF, da_e, CUDA_R_32F,
                                  R, D, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            }
            if (!rt_ep8t_dequant_expert(st, uc->dev_ptr + (uint64_t)(uint32_t)le * g_cw * 4u,
                                        us->dev_ptr + (uint64_t)(uint32_t)le * g_sc * 4u, d_wtmp, I, D, errcode, errbuf, errsz) ||
                !rt_ep8t_gemm(st, due, CUDA_R_16BF, d_wtmp, CUDA_R_16BF, dxe, CUDA_R_16BF,
                              me, D, I, false, false, 1.0f, 1.0f, errcode, errbuf, errsz)) goto cleanup;
            if (use_lora) {
                CUdeviceptr a_e = ua16->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 2u;
                CUdeviceptr b_e = ub16->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 2u;
                CUdeviceptr da_e = dua->dev_ptr + (size_t)le * (size_t)R * (size_t)D * 4u;
                CUdeviceptr db_e = dub->dev_ptr + (size_t)le * (size_t)I * (size_t)R * 4u;
                if (!rt_ep8t_gemm(st, due, CUDA_R_16BF, b_e, CUDA_R_16BF, d_gtmp, CUDA_R_16BF,
                                  me, R, I, false, false, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, a_e, CUDA_R_16BF, dxe, CUDA_R_16BF,
                                  me, D, R, false, false, lalpha, 1.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, xe, CUDA_R_16BF, a_e, CUDA_R_16BF, d_htmp, CUDA_R_16BF,
                                  me, R, D, false, true, 1.0f, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, due, CUDA_R_16BF, d_htmp, CUDA_R_16BF, db_e, CUDA_R_32F,
                                  I, R, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz) ||
                    !rt_ep8t_gemm(st, d_gtmp, CUDA_R_16BF, xe, CUDA_R_16BF, da_e, CUDA_R_32F,
                                  R, D, me, true, false, lalpha, 0.0f, errcode, errbuf, errsz)) goto cleanup;
            }
        }
    }

    /* 6. Unreorder local_dx -> d_drecv & reverse All-to-All combine -> d_dsend */
    if (ns > 0) {
        uint32_t uD = (uint32_t)D, rev1 = 1u;
        void *cp[] = {&d_drecv, &d_ldx, &d_spans, &ns, &uD, &rev1};
        if (!rt_ep8t_launch(st, g_ep8t.fn_copy_spans, ns, 1u, 256u, cp, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_alltoallv(st, pg, d_drecv, pl->recv_cnt, pl->recv_off,
                           d_dsend, pl->send_cnt, pl->send_off, D, errcode, errbuf, errsz)) goto cleanup;

    /* 7. Scatter-add expert dx -> dx_out, then accumulate router dx_router (beta=1.0)! */
    {
        CUdeviceptr pp = p_perm, pdx = dx_out->dev_ptr;
        uint32_t uT = (uint32_t)T, uD = (uint32_t)D, uK = (uint32_t)K;
        void *sp[] = {&d_dsend, &pp, &pdx, &uT, &uD, &uK};
        if (!rt_ep8t_launch(st, g_ep8t.fn_scatter_dx, uT, 1u, 256u, sp, errcode, errbuf, errsz)) goto cleanup;
    }
    if (!rt_ep8t_gemm(st, d_dlogits, CUDA_R_16BF, w_rtr->dev_ptr, CUDA_R_16BF,
                      dx_out->dev_ptr, CUDA_R_16BF, T, D, E, false, false, 1.0f, 1.0f, errcode, errbuf, errsz))
        goto cleanup;

    ok = true;

cleanup:
    if (!ok && !st->poisoned) (void)rt_cuda_sync(st);
    pl->has_cache = false;
    pl->has_comm_cache = false;
    pl->valid = false;
    return ok ? 1 : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not an EP8T_ verb. */
static int rt_cuda_ep8t_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "EP8T_", 5) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"EP8T_PREPARE", 0},
        {"EP8T_COMM_STATS", 1},
        {"EP8T_LOAD_MOE_SHARD_W4", 12},
        {"EP8T_W4_QUANT_SYNTH", 5},
        {"EP8T_AUXFREE_BIAS_UPD", 5},
        {"EP8T_MOE_EP_FWD", 37},
        {"EP8T_MOE_EP_BWD", 40},
        {"EP8T_RELEASE_CACHES", 0},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_EP8T_ERR("ERR_PARSE", "unknown EP8T verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_EP8T_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (g_ep8t.owner && g_ep8t.owner != st) {
        RT_EP8T_ERR("ERR_BUSY", "EP8T module is currently owned by another live session");
        return -1;
    }
    if (vi == 1) {
        int reset = 0;
        if (!rt_parse_int(toks[3], &reset) || (reset != 0 && reset != 1)) {
            RT_EP8T_ERR("ERR_PARSE", "EP8T_COMM_STATS expects 0 or 1");
            return -1;
        }
        rt_ep8t_drain_a2a_events(st);
        snprintf(payload, psz, "%.6f %" PRIu64 " %" PRIu64, g_ep8t.a2a_ms, g_ep8t.a2a_bytes, g_ep8t.a2a_calls);
        if (reset) { g_ep8t.a2a_ms = 0.0; g_ep8t.a2a_bytes = 0u; g_ep8t.a2a_calls = 0u; }
        return 1;
    }
    if (!rt_l3_supported(st)) {
        RT_EP8T_ERR("ERR_UNSUPPORTED", "EP8T kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0:
            rt_ep8t_release_idle_comm_caches(st);
            return rt_ep8t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 2: return rt_ep8t_load_moe_shard_w4(st, a, errcode, errbuf, errsz);
        case 3: return rt_ep8t_w4_quant_synth(st, a, errcode, errbuf, errsz);
        case 4: return rt_ep8t_auxfree_bias_upd(st, a, errcode, errbuf, errsz);
        case 5: return rt_ep8t_moe_ep_fwd(st, a, payload, psz, errcode, errbuf, errsz);
        case 6: return rt_ep8t_moe_ep_bwd(st, a, errcode, errbuf, errsz);
        case 7: rt_ep8t_release_all_caches(st); return 1;
        default: return -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_EP8_TRAIN_H */
