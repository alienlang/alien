#ifndef ALIEN_ML_RT_CUDA_MAMBA2_H
#define ALIEN_ML_RT_CUDA_MAMBA2_H

/* -------------------------------------------------------------------------
 * Native Mamba-2 Structured State Space (SSD) & Hybrid Serving Kernels:
 *   M2_PREPARE
 *   M2_CONV1D_SILU_PREFILL proj conv_w conv_b conv_state out B S C_conv proj_stride xbc_off has_init
 *   M2_CONV1D_SILU_STEP    proj conv_w conv_b conv_state out B C_conv proj_stride xbc_off
 *   M2_SSD_SCAN_PREFILL    xbc proj A_log dt_bias D_w ssm_state out_y B S H P N G proj_stride dt_off init_zero
 *   M2_GROUP_RMSNORM_GATED y z_src norm_w out M D_in n_groups z_stride z_off eps
 *   M2_SSD_STEP            xbc proj A_log dt_bias D_w norm_w ssm_state out ws sem B H P N G proj_stride z_off dt_off eps
 *   M2_RELU2_BF16          x out numel
 *   M2_NOPE_KV_WRITE_BF16  qkv slot_mapping q_out k_cache v_cache B Hq Hkv D block_size
 *   M2_NOPE_PREFILL_QKV_BF16 qkv slot_mapping q_bhsd k_bhsd v_bhsd k_cache v_cache B S Hq Hkv D block_size
 *   M2_BHSD_TO_BSD_BF16    src dst B H S D
 *   M2_STEP_PREP           ctx bt slots attn B mbps err
 *   M2_BF16_GEMV           x w out N K
 *
 * All launch verbs are stream-ordered and CUDA-Graph capturable once M2_PREPARE
 * has loaded RT_M2_PTX. RT_M2_PTX is generated from the CUDA C reference source
 * kept in the `#if 0` block below (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3,
 * ".version" pinned to 7.0; ptxas -arch=sm_80/sm_90 -v: 0 stack, 0 spills).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <float.h>

#if 0
---- m2_kernels.cu (CUDA C reference source of RT_M2_PTX) ----
// Alien-ML native Mamba-2 SSD serving kernels (CUDA C reference source for RT_M2_PTX).
// Build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 m2_kernels.cu (".version" pinned to 7.0).

typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned long long u64;
typedef int i32;
struct __align__(16) u32x4 { u32 x, y, z, w; };
struct __align__(8) u32x2 { u32 x, y; };
struct __align__(16) f32x4 { float x, y, z, w; };

static __device__ __forceinline__ u32 tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_y() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_z() { u32 r; asm("mov.u32 %0, %%ctaid.z;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 nctaid_x() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ void bar_sync() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ void fence_gpu() { asm volatile("fence.acq_rel.gpu;" ::: "memory"); }
static __device__ __forceinline__ float bits_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u16 f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float bf2f(u16 h) { return bits_f(((u32)h) << 16); }
static __device__ __forceinline__ u32 pack_bf2(float lo, float hi) {
    u32 r;
    asm("cvt.rn.bf16x2.f32 %0, %1, %2;" : "=r"(r) : "f"(hi), "f"(lo));
    return r;
}
static __device__ __forceinline__ void unpack_bf2(u32 v, float &lo, float &hi) {
    lo = bits_f((v & 0xffffu) << 16);
    hi = bits_f(v & 0xffff0000u);
}
static __device__ __forceinline__ float exp_f(float x) {
    float r;
    asm("ex2.approx.ftz.f32 %0, %1;" : "=f"(r) : "f"(x * 1.4426950408889634f));
    return r;
}
static __device__ __forceinline__ float log_f(float x) {
    float r;
    asm("lg2.approx.ftz.f32 %0, %1;" : "=f"(r) : "f"(x));
    return r * 0.6931471805599453f;
}
static __device__ __forceinline__ float rcp_f(float x) {
    float r;
    asm("rcp.approx.ftz.f32 %0, %1;" : "=f"(r) : "f"(x));
    return r;
}
static __device__ __forceinline__ float rsqrt_f(float x) {
    float y;
    asm("rsqrt.approx.ftz.f32 %0, %1;" : "=f"(y) : "f"(x));
    return y * (1.5f - 0.5f * x * y * y);
}
static __device__ __forceinline__ float silu_f(float x) {
    if (x < -80.0f) return 0.0f;
    return x * rcp_f(1.0f + exp_f(-x));
}
static __device__ __forceinline__ float softplus_f(float x) {
    if (x > 20.0f) return x;
    if (x < -20.0f) return exp_f(x);
    return log_f(1.0f + exp_f(x));
}
static __device__ __forceinline__ float warp_sum(float v) {
    float t;
    asm volatile("shfl.sync.bfly.b32 %0, %1, 16, 31, -1;" : "=f"(t) : "f"(v)); v += t;
    asm volatile("shfl.sync.bfly.b32 %0, %1, 8, 31, -1;"  : "=f"(t) : "f"(v)); v += t;
    asm volatile("shfl.sync.bfly.b32 %0, %1, 4, 31, -1;"  : "=f"(t) : "f"(v)); v += t;
    asm volatile("shfl.sync.bfly.b32 %0, %1, 2, 31, -1;"  : "=f"(t) : "f"(v)); v += t;
    asm volatile("shfl.sync.bfly.b32 %0, %1, 1, 31, -1;"  : "=f"(t) : "f"(v)); v += t;
    return v;
}
static __device__ __forceinline__ u32 atom_add(u32 *p, u32 v) {
    u32 o;
    asm volatile("atom.global.add.u32 %0, [%1], %2;" : "=r"(o) : "l"(p), "r"(v) : "memory");
    return o;
}
static __device__ __forceinline__ void atom_or(u32 *p, u32 v) {
    asm volatile("red.global.or.b32 [%0], %1;" :: "l"(p), "r"(v) : "memory");
}
static __device__ __forceinline__ u32x4 ld_cs_v4(const u32x4 *p) {
    u32x4 v;
    asm volatile("ld.global.cs.v4.u32 {%0, %1, %2, %3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w) : "l"(p));
    return v;
}

/* 1a. Causal depthwise Conv1D (k=4) + bias + SiLU prefill (has_init == 0: parallel over S chunks).
 * Grid: (ceil(C_conv/256), B, ceil(S/64)), Block: 256. */
extern "C" __global__ void m2_conv1d_silu_prefill_z0(
    const u16 *__restrict__ proj,
    const u16 *__restrict__ conv_w,
    const u16 *__restrict__ conv_b,
    u16 *__restrict__ conv_state,
    u16 *__restrict__ out_xbc,
    u32 B, u32 S, u32 C_conv, u32 proj_stride, u32 xbc_off
) {
    u32 c = ctaid_x() * 256u + tid_x();
    u32 b = ctaid_y();
    u32 t0 = ctaid_z() * 64u;
    if (c >= C_conv || b >= B || t0 >= S) return;

    u32x2 wpair = *reinterpret_cast<const u32x2 *>(conv_w + (u64)c * 4ull);
    float w0, w1, w2, w3;
    unpack_bf2(wpair.x, w0, w1);
    unpack_bf2(wpair.y, w2, w3);
    float bias = conv_b ? bf2f(conv_b[c]) : 0.0f;

    u64 base_tok = (u64)b * (u64)S;
    u64 col = (u64)xbc_off + (u64)c;
    u64 pstride = (u64)proj_stride;
    u64 cstride = (u64)C_conv;

    float s0 = (t0 >= 3u) ? bf2f(proj[(base_tok + (u64)(t0 - 3u)) * pstride + col]) : 0.0f;
    float s1 = (t0 >= 2u) ? bf2f(proj[(base_tok + (u64)(t0 - 2u)) * pstride + col]) : 0.0f;
    float s2 = (t0 >= 1u) ? bf2f(proj[(base_tok + (u64)(t0 - 1u)) * pstride + col]) : 0.0f;

    u32 t_end = t0 + 64u;
    if (t_end > S) t_end = S;
    for (u32 t = t0; t < t_end; ++t) {
        u16 raw = proj[(base_tok + (u64)t) * pstride + col];
        float x = bf2f(raw);
        float acc = w0 * s0 + w1 * s1 + w2 * s2 + w3 * x + bias;
        out_xbc[(base_tok + (u64)t) * cstride + (u64)c] = f2bf(silu_f(acc));
        s0 = s1;
        s1 = s2;
        s2 = x;
    }
    if (t_end == S) {
        u64 sb = (u64)b * 3ull * cstride + (u64)c;
        conv_state[sb] = f2bf(s0);
        conv_state[sb + cstride] = f2bf(s1);
        conv_state[sb + 2ull * cstride] = f2bf(s2);
    }
}

/* 1b. Causal depthwise Conv1D (k=4) + bias + SiLU prefill with prior conv_state (has_init == 1).
 * Grid: (ceil(C_conv/256), B, 1), Block: 256. */
extern "C" __global__ void m2_conv1d_silu_prefill_init(
    const u16 *__restrict__ proj,
    const u16 *__restrict__ conv_w,
    const u16 *__restrict__ conv_b,
    u16 *__restrict__ conv_state,
    u16 *__restrict__ out_xbc,
    u32 B, u32 S, u32 C_conv, u32 proj_stride, u32 xbc_off
) {
    u32 c = ctaid_x() * 256u + tid_x();
    u32 b = ctaid_y();
    if (c >= C_conv || b >= B) return;

    u32x2 wpair = *reinterpret_cast<const u32x2 *>(conv_w + (u64)c * 4ull);
    float w0, w1, w2, w3;
    unpack_bf2(wpair.x, w0, w1);
    unpack_bf2(wpair.y, w2, w3);
    float bias = conv_b ? bf2f(conv_b[c]) : 0.0f;

    u64 cstride = (u64)C_conv;
    u64 sb = (u64)b * 3ull * cstride + (u64)c;
    float s0 = bf2f(conv_state[sb]);
    float s1 = bf2f(conv_state[sb + cstride]);
    float s2 = bf2f(conv_state[sb + 2ull * cstride]);

    u64 base_tok = (u64)b * (u64)S;
    u64 col = (u64)xbc_off + (u64)c;
    u64 pstride = (u64)proj_stride;

    for (u32 t = 0; t < S; ++t) {
        float x = bf2f(proj[(base_tok + (u64)t) * pstride + col]);
        float acc = w0 * s0 + w1 * s1 + w2 * s2 + w3 * x + bias;
        out_xbc[(base_tok + (u64)t) * cstride + (u64)c] = f2bf(silu_f(acc));
        s0 = s1;
        s1 = s2;
        s2 = x;
    }
    conv_state[sb] = f2bf(s0);
    conv_state[sb + cstride] = f2bf(s1);
    conv_state[sb + 2ull * cstride] = f2bf(s2);
}

/* 2. Causal depthwise Conv1D (k=4) + bias + SiLU single decode step.
 * Grid: (ceil(C_conv/256), B, 1), Block: 256. */
extern "C" __global__ void m2_conv1d_silu_step(
    const u16 *__restrict__ proj,
    const u16 *__restrict__ conv_w,
    const u16 *__restrict__ conv_b,
    u16 *__restrict__ conv_state,
    u16 *__restrict__ out_xbc,
    u32 B, u32 C_conv, u32 proj_stride, u32 xbc_off
) {
    u32 c = ctaid_x() * 256u + tid_x();
    u32 b = ctaid_y();
    if (c >= C_conv || b >= B) return;

    u32x2 wpair = *reinterpret_cast<const u32x2 *>(conv_w + (u64)c * 4ull);
    float w0, w1, w2, w3;
    unpack_bf2(wpair.x, w0, w1);
    unpack_bf2(wpair.y, w2, w3);
    float bias = conv_b ? bf2f(conv_b[c]) : 0.0f;

    u64 cstride = (u64)C_conv;
    u64 sb = (u64)b * 3ull * cstride + (u64)c;
    u16 h0 = conv_state[sb];
    u16 h1 = conv_state[sb + cstride];
    u16 h2 = conv_state[sb + 2ull * cstride];
    u16 hx = proj[(u64)b * (u64)proj_stride + (u64)xbc_off + (u64)c];

    conv_state[sb] = h1;
    conv_state[sb + cstride] = h2;
    conv_state[sb + 2ull * cstride] = hx;

    float acc = w0 * bf2f(h0) + w1 * bf2f(h1) + w2 * bf2f(h2) + w3 * bf2f(hx) + bias;
    out_xbc[(u64)b * cstride + (u64)c] = f2bf(silu_f(acc));
}

/* 3. Register-resident SMEM-tiled Mamba-2 SSD prefill scan over [B, S, H, P] with FP32 state [B, H, P, N].
 * Supports 1 <= N <= 128 (N % 4 == 0 uses coalesced float4 loads/stores).
 * Grid: (ceil(P/16), H, B), Block: 256 (8 warps, 2 p-rows per warp = 16 p-rows per CTA). */
extern "C" __global__ void m2_ssd_scan_prefill(
    const u16 *__restrict__ xbc,
    const u16 *__restrict__ proj,
    const u16 *__restrict__ A_log,
    const u16 *__restrict__ dt_bias,
    const u16 *__restrict__ D_w,
    float *__restrict__ ssm_state,
    u16 *__restrict__ out_y,
    u32 B, u32 S, u32 H, u32 P, u32 N, u32 G,
    u32 proj_stride, u32 dt_off, u32 init_zero
) {
    u32 p_base = ctaid_x() * 16u;
    u32 h = ctaid_y();
    u32 b = ctaid_z();
    if (h >= H || b >= B) return;

    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 h_per_g = H / G;
    u32 g = h / h_per_g;
    u32 d_inner = H * P;
    u32 gn = G * N;
    u32 c_conv = d_inner + 2u * gn;

    float A_h = -exp_f(bf2f(A_log[h]));
    float dt_b = bf2f(dt_bias[h]);
    float D_h = bf2f(D_w[h]);

    u32 p0 = p_base + warp * 2u;
    u32 p1 = p0 + 1u;
    u32 n_base = lane * 4u;
    u64 state_head_off = (((u64)b * (u64)H) + (u64)h) * (u64)P * (u64)N;

    float s0_0 = 0.0f, s0_1 = 0.0f, s0_2 = 0.0f, s0_3 = 0.0f;
    float s1_0 = 0.0f, s1_1 = 0.0f, s1_2 = 0.0f, s1_3 = 0.0f;
    if (!init_zero) {
        if (p0 < P) {
            u64 off0 = state_head_off + (u64)p0 * (u64)N + (u64)n_base;
            if (n_base + 3u < N) {
                f32x4 v = *reinterpret_cast<const f32x4 *>(ssm_state + off0);
                s0_0 = v.x; s0_1 = v.y; s0_2 = v.z; s0_3 = v.w;
            } else {
                if (n_base + 0u < N) s0_0 = ssm_state[off0 + 0u];
                if (n_base + 1u < N) s0_1 = ssm_state[off0 + 1u];
                if (n_base + 2u < N) s0_2 = ssm_state[off0 + 2u];
                if (n_base + 3u < N) s0_3 = ssm_state[off0 + 3u];
            }
        }
        if (p1 < P) {
            u64 off1 = state_head_off + (u64)p1 * (u64)N + (u64)n_base;
            if (n_base + 3u < N) {
                f32x4 v = *reinterpret_cast<const f32x4 *>(ssm_state + off1);
                s1_0 = v.x; s1_1 = v.y; s1_2 = v.z; s1_3 = v.w;
            } else {
                if (n_base + 0u < N) s1_0 = ssm_state[off1 + 0u];
                if (n_base + 1u < N) s1_1 = ssm_state[off1 + 1u];
                if (n_base + 2u < N) s1_2 = ssm_state[off1 + 2u];
                if (n_base + 3u < N) s1_3 = ssm_state[off1 + 3u];
            }
        }
    }

    __shared__ u16 B_s[16][128];
    __shared__ u16 C_s[16][128];
    __shared__ float dt_s[16];
    __shared__ float dA_s[16];
    __shared__ float x_s[16][16];

    u64 seq_base = (u64)b * (u64)S;
    u64 b_col_off = (u64)d_inner + (u64)g * (u64)N;
    u64 c_col_off = (u64)d_inner + (u64)gn + (u64)g * (u64)N;
    u64 x_col_off = (u64)h * (u64)P + (u64)p_base;
    u64 dt_col_off = (u64)dt_off + (u64)h;

    for (u32 t0 = 0; t0 < S; t0 += 16u) {
        u32 tlen = S - t0;
        if (tlen > 16u) tlen = 16u;

        // Cooperative load of B_s and C_s: 16 * 128 = 2048 elements = 8 elements per thread.
        for (u32 idx = tid; idx < tlen * 128u; idx += 256u) {
            u32 tk = idx >> 7;
            u32 ni = idx & 127u;
            u64 row_off = (seq_base + (u64)(t0 + tk)) * (u64)c_conv;
            B_s[tk][ni] = (ni < N) ? xbc[row_off + b_col_off + (u64)ni] : 0u;
            C_s[tk][ni] = (ni < N) ? xbc[row_off + c_col_off + (u64)ni] : 0u;
        }
        if (tid < tlen) {
            float dtr = bf2f(proj[(seq_base + (u64)(t0 + tid)) * (u64)proj_stride + dt_col_off]);
            float dtv = softplus_f(dtr + dt_b);
            dt_s[tid] = dtv;
            dA_s[tid] = exp_f(dtv * A_h);
        }
        {
            u32 tk = tid >> 4;
            u32 pi = tid & 15u;
            if (tk < tlen && (p_base + pi) < P) {
                x_s[tk][pi] = bf2f(xbc[(seq_base + (u64)(t0 + tk)) * (u64)c_conv + x_col_off + (u64)pi]);
            }
        }
        bar_sync();

        for (u32 k = 0; k < tlen; ++k) {
            float dt_k = dt_s[k];
            float dA_k = dA_s[k];
            float xv0 = x_s[k][warp * 2u];
            float xv1 = x_s[k][warp * 2u + 1u];
            float dx0 = dt_k * xv0;
            float dx1 = dt_k * xv1;

            u32x2 bpack = *reinterpret_cast<const u32x2 *>(&B_s[k][n_base]);
            u32x2 cpack = *reinterpret_cast<const u32x2 *>(&C_s[k][n_base]);
            float b0, b1, b2, b3, c0, c1, c2, c3;
            unpack_bf2(bpack.x, b0, b1); unpack_bf2(bpack.y, b2, b3);
            unpack_bf2(cpack.x, c0, c1); unpack_bf2(cpack.y, c2, c3);

            s0_0 = dA_k * s0_0 + dx0 * b0;
            s0_1 = dA_k * s0_1 + dx0 * b1;
            s0_2 = dA_k * s0_2 + dx0 * b2;
            s0_3 = dA_k * s0_3 + dx0 * b3;
            float acc0 = s0_0 * c0 + s0_1 * c1 + s0_2 * c2 + s0_3 * c3;
            acc0 = warp_sum(acc0);

            s1_0 = dA_k * s1_0 + dx1 * b0;
            s1_1 = dA_k * s1_1 + dx1 * b1;
            s1_2 = dA_k * s1_2 + dx1 * b2;
            s1_3 = dA_k * s1_3 + dx1 * b3;
            float acc1 = s1_0 * c0 + s1_1 * c1 + s1_2 * c2 + s1_3 * c3;
            acc1 = warp_sum(acc1);

            /* Ensure all warp lanes have finished reading x_s[k] before lane 0 overwrites it
             * (SM 7.0+ independent thread scheduling; resolves racecheck WAR hazard). */
            __syncwarp();
            if (lane == 0u) {
                x_s[k][warp * 2u] = acc0 + D_h * xv0;
                x_s[k][warp * 2u + 1u] = acc1 + D_h * xv1;
            }
        }
        bar_sync();

        {
            u32 tk = tid >> 4;
            u32 pi = tid & 15u;
            if (tk < tlen && (p_base + pi) < P) {
                out_y[(seq_base + (u64)(t0 + tk)) * (u64)d_inner + x_col_off + (u64)pi] = f2bf(x_s[tk][pi]);
            }
        }
        bar_sync();
    }

    if (p0 < P) {
        u64 off0 = state_head_off + (u64)p0 * (u64)N + (u64)n_base;
        if (n_base + 3u < N) {
            f32x4 v = {s0_0, s0_1, s0_2, s0_3};
            *reinterpret_cast<f32x4 *>(ssm_state + off0) = v;
        } else {
            if (n_base + 0u < N) ssm_state[off0 + 0u] = s0_0;
            if (n_base + 1u < N) ssm_state[off0 + 1u] = s0_1;
            if (n_base + 2u < N) ssm_state[off0 + 2u] = s0_2;
            if (n_base + 3u < N) ssm_state[off0 + 3u] = s0_3;
        }
    }
    if (p1 < P) {
        u64 off1 = state_head_off + (u64)p1 * (u64)N + (u64)n_base;
        if (n_base + 3u < N) {
            f32x4 v = {s1_0, s1_1, s1_2, s1_3};
            *reinterpret_cast<f32x4 *>(ssm_state + off1) = v;
        } else {
            if (n_base + 0u < N) ssm_state[off1 + 0u] = s1_0;
            if (n_base + 1u < N) ssm_state[off1 + 1u] = s1_1;
            if (n_base + 2u < N) ssm_state[off1 + 2u] = s1_2;
            if (n_base + 3u < N) ssm_state[off1 + 3u] = s1_3;
        }
    }
}

/* 4. Group RMSNormGated (norm_before_gate = False): out = rmsnorm_g(y * silu(z)) * norm_w.
 * Grid: (M * n_groups, 1, 1), Block: 256. Supports arbitrary group_size (fast SMEM cache <= 2048). */
extern "C" __global__ void m2_group_rmsnorm_gated(
    const u16 *__restrict__ y,
    const u16 *__restrict__ z_src,
    const u16 *__restrict__ norm_w,
    u16 *__restrict__ out,
    u32 M, u32 D_in, u32 n_groups, u32 z_stride, u32 z_off, float eps
) {
    u32 bid = ctaid_x();
    u32 m = bid / n_groups;
    u32 g = bid % n_groups;
    if (m >= M) return;

    u32 tid = tid_x();
    u32 gs = D_in / n_groups;
    u32 col0 = g * gs;
    u64 y_row = (u64)m * (u64)D_in + (u64)col0;
    u64 z_row = (u64)m * (u64)z_stride + (u64)z_off + (u64)col0;

    __shared__ float u_smem[2048];
    __shared__ float w_ss[8];

    float ss = 0.0f;
    if (gs <= 2048u) {
        for (u32 i = tid; i < gs; i += 256u) {
            float uv = bf2f(y[y_row + (u64)i]) * silu_f(bf2f(z_src[z_row + (u64)i]));
            u_smem[i] = uv;
            ss += uv * uv;
        }
    } else {
        for (u32 i = tid; i < gs; i += 256u) {
            float uv = bf2f(y[y_row + (u64)i]) * silu_f(bf2f(z_src[z_row + (u64)i]));
            ss += uv * uv;
        }
    }
    ss = warp_sum(ss);
    if ((tid & 31u) == 0u) w_ss[tid >> 5] = ss;
    bar_sync();
    if (tid == 0u) {
        float tot = w_ss[0] + w_ss[1] + w_ss[2] + w_ss[3] + w_ss[4] + w_ss[5] + w_ss[6] + w_ss[7];
        w_ss[0] = rsqrt_f(tot / (float)gs + eps);
    }
    bar_sync();
    float inv_rms = w_ss[0];

    if (gs <= 2048u) {
        for (u32 i = tid; i < gs; i += 256u) {
            out[y_row + (u64)i] = f2bf(u_smem[i] * inv_rms * bf2f(norm_w[(u64)col0 + (u64)i]));
        }
    } else {
        for (u32 i = tid; i < gs; i += 256u) {
            float uv = bf2f(y[y_row + (u64)i]) * silu_f(bf2f(z_src[z_row + (u64)i]));
            out[y_row + (u64)i] = f2bf(uv * inv_rms * bf2f(norm_w[(u64)col0 + (u64)i]));
        }
    }
}

/* 5a. Fused single-kernel Mamba-2 SSD decode step (direct 1 CTA per (b, g), 0 scratch, 0 atomics).
 * Grid: (B * G, 1, 1), Block: 256 (8 warps). Requires gs <= 2048, N <= 128. */
extern "C" __global__ void m2_ssd_step_direct(
    const u16 *__restrict__ xbc,
    const u16 *__restrict__ proj,
    const u16 *__restrict__ A_log,
    const u16 *__restrict__ dt_bias,
    const u16 *__restrict__ D_w,
    const u16 *__restrict__ norm_w,
    float *__restrict__ ssm_state,
    u16 *__restrict__ out,
    u32 B, u32 H, u32 P, u32 N, u32 G,
    u32 proj_stride, u32 z_off, u32 dt_off, float eps
) {
    u32 bid = ctaid_x();
    u32 b = bid / G;
    u32 g = bid % G;
    if (b >= B) return;

    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 h_per_g = H / G;
    u32 d_inner = H * P;
    u32 gs = h_per_g * P;
    u32 gn = G * N;
    u32 c_conv = d_inner + 2u * gn;

    __shared__ u16 B_s[128];
    __shared__ u16 C_s[128];
    __shared__ float u_smem[2048];
    __shared__ float w_ss[8];

    u64 xbc_row = (u64)b * (u64)c_conv;
    u64 proj_row = (u64)b * (u64)proj_stride;
    if (tid < 128u) {
        B_s[tid] = (tid < N) ? xbc[xbc_row + (u64)d_inner + (u64)g * (u64)N + (u64)tid] : 0u;
        C_s[tid] = (tid < N) ? xbc[xbc_row + (u64)d_inner + (u64)gn + (u64)g * (u64)N + (u64)tid] : 0u;
    }
    bar_sync();

    u32 n_base = lane * 4u;
    u32x2 bpack = *reinterpret_cast<const u32x2 *>(&B_s[n_base]);
    u32x2 cpack = *reinterpret_cast<const u32x2 *>(&C_s[n_base]);
    float b0, b1, b2, b3, c0, c1, c2, c3;
    unpack_bf2(bpack.x, b0, b1); unpack_bf2(bpack.y, b2, b3);
    unpack_bf2(cpack.x, c0, c1); unpack_bf2(cpack.y, c2, c3);

    float ss = 0.0f;
    u32 col0 = g * gs;
    u32 h0 = g * h_per_g;
    for (u32 row = warp; row < gs; row += 8u) {
        u32 hl = row / P;
        u32 p = row % P;
        u32 h = h0 + hl;

        float A_h = -exp_f(bf2f(A_log[h]));
        float dt = softplus_f(bf2f(proj[proj_row + (u64)dt_off + (u64)h]) + bf2f(dt_bias[h]));
        float dA = exp_f(dt * A_h);
        float xv = bf2f(xbc[xbc_row + (u64)(col0 + row)]);
        float dx = dt * xv;

        u64 soff = ((((u64)b * (u64)H) + (u64)h) * (u64)P + (u64)p) * (u64)N + (u64)n_base;
        float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f, s3 = 0.0f;
        if (n_base + 3u < N) {
            f32x4 sv = *reinterpret_cast<const f32x4 *>(ssm_state + soff);
            s0 = dA * sv.x + dx * b0;
            s1 = dA * sv.y + dx * b1;
            s2 = dA * sv.z + dx * b2;
            s3 = dA * sv.w + dx * b3;
            f32x4 out_sv = {s0, s1, s2, s3};
            *reinterpret_cast<f32x4 *>(ssm_state + soff) = out_sv;
        } else {
            if (n_base + 0u < N) { s0 = dA * ssm_state[soff + 0u] + dx * b0; ssm_state[soff + 0u] = s0; }
            if (n_base + 1u < N) { s1 = dA * ssm_state[soff + 1u] + dx * b1; ssm_state[soff + 1u] = s1; }
            if (n_base + 2u < N) { s2 = dA * ssm_state[soff + 2u] + dx * b2; ssm_state[soff + 2u] = s2; }
            if (n_base + 3u < N) { s3 = dA * ssm_state[soff + 3u] + dx * b3; ssm_state[soff + 3u] = s3; }
        }
        float acc = warp_sum(s0 * c0 + s1 * c1 + s2 * c2 + s3 * c3);
        if (lane == 0u) {
            float yv = acc + bf2f(D_w[h]) * xv;
            float zv = bf2f(proj[proj_row + (u64)z_off + (u64)(col0 + row)]);
            float uv = yv * silu_f(zv);
            u_smem[row] = uv;
            ss += uv * uv;
        }
    }
    if (lane == 0u) w_ss[warp] = ss;
    bar_sync();
    if (tid == 0u) {
        float tot = w_ss[0] + w_ss[1] + w_ss[2] + w_ss[3] + w_ss[4] + w_ss[5] + w_ss[6] + w_ss[7];
        w_ss[0] = rsqrt_f(tot / (float)gs + eps);
    }
    bar_sync();
    float inv_rms = w_ss[0];
    u64 out_row = (u64)b * (u64)d_inner + (u64)col0;
    for (u32 i = tid; i < gs; i += 256u) {
        out[out_row + (u64)i] = f2bf(u_smem[i] * inv_rms * bf2f(norm_w[(u64)col0 + (u64)i]));
    }
}

/* 5b. Fused single-kernel Mamba-2 SSD decode step (split 1 CTA per (b, h) = 112 CTAs at B=1,
 * saturating all 108 A100 SMs, with deterministic self-resetting last-CTA Group-RMSNorm epilogue).
 * Grid: (B * H, 1, 1), Block: 256 (8 warps). */
extern "C" __global__ void m2_ssd_step_split(
    const u16 *__restrict__ xbc,
    const u16 *__restrict__ proj,
    const u16 *__restrict__ A_log,
    const u16 *__restrict__ dt_bias,
    const u16 *__restrict__ D_w,
    const u16 *__restrict__ norm_w,
    float *__restrict__ ssm_state,
    u16 *__restrict__ out,
    float *__restrict__ ws,
    u32 *__restrict__ sem,
    u32 B, u32 H, u32 P, u32 N, u32 G,
    u32 proj_stride, u32 z_off, u32 dt_off, float eps
) {
    u32 bid = ctaid_x();
    u32 b = bid / H;
    u32 h = bid % H;
    if (b >= B) return;

    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 h_per_g = H / G;
    u32 g = h / h_per_g;
    u32 d_inner = H * P;
    u32 gs = h_per_g * P;
    u32 gn = G * N;
    u32 c_conv = d_inner + 2u * gn;

    __shared__ u16 B_s[128];
    __shared__ u16 C_s[128];
    __shared__ float w_ss[8];
    __shared__ u32 is_last_s;

    u64 xbc_row = (u64)b * (u64)c_conv;
    u64 proj_row = (u64)b * (u64)proj_stride;
    if (tid < 128u) {
        B_s[tid] = (tid < N) ? xbc[xbc_row + (u64)d_inner + (u64)g * (u64)N + (u64)tid] : 0u;
        C_s[tid] = (tid < N) ? xbc[xbc_row + (u64)d_inner + (u64)gn + (u64)g * (u64)N + (u64)tid] : 0u;
    }
    bar_sync();

    float A_h = -exp_f(bf2f(A_log[h]));
    float dt = softplus_f(bf2f(proj[proj_row + (u64)dt_off + (u64)h]) + bf2f(dt_bias[h]));
    float dA = exp_f(dt * A_h);
    float D_h = bf2f(D_w[h]);

    u32 n_base = lane * 4u;
    u32x2 bpack = *reinterpret_cast<const u32x2 *>(&B_s[n_base]);
    u32x2 cpack = *reinterpret_cast<const u32x2 *>(&C_s[n_base]);
    float b0, b1, b2, b3, c0, c1, c2, c3;
    unpack_bf2(bpack.x, b0, b1); unpack_bf2(bpack.y, b2, b3);
    unpack_bf2(cpack.x, c0, c1); unpack_bf2(cpack.y, c2, c3);

    float *ws_u = ws;
    float *ws_ss = ws + (u64)B * (u64)d_inner;
    u64 head_base = (u64)b * (u64)d_inner + (u64)h * (u64)P;
    u64 state_head = ((((u64)b * (u64)H) + (u64)h) * (u64)P) * (u64)N;

    float ss = 0.0f;
    for (u32 p = warp; p < P; p += 8u) {
        float xv = bf2f(xbc[xbc_row + (u64)h * (u64)P + (u64)p]);
        float dx = dt * xv;
        u64 soff = state_head + (u64)p * (u64)N + (u64)n_base;
        float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f, s3 = 0.0f;
        if (n_base + 3u < N) {
            f32x4 sv = *reinterpret_cast<const f32x4 *>(ssm_state + soff);
            s0 = dA * sv.x + dx * b0;
            s1 = dA * sv.y + dx * b1;
            s2 = dA * sv.z + dx * b2;
            s3 = dA * sv.w + dx * b3;
            f32x4 out_sv = {s0, s1, s2, s3};
            *reinterpret_cast<f32x4 *>(ssm_state + soff) = out_sv;
        } else {
            if (n_base + 0u < N) { s0 = dA * ssm_state[soff + 0u] + dx * b0; ssm_state[soff + 0u] = s0; }
            if (n_base + 1u < N) { s1 = dA * ssm_state[soff + 1u] + dx * b1; ssm_state[soff + 1u] = s1; }
            if (n_base + 2u < N) { s2 = dA * ssm_state[soff + 2u] + dx * b2; ssm_state[soff + 2u] = s2; }
            if (n_base + 3u < N) { s3 = dA * ssm_state[soff + 3u] + dx * b3; ssm_state[soff + 3u] = s3; }
        }
        float acc = warp_sum(s0 * c0 + s1 * c1 + s2 * c2 + s3 * c3);
        if (lane == 0u) {
            float yv = acc + D_h * xv;
            float zv = bf2f(proj[proj_row + (u64)z_off + (u64)h * (u64)P + (u64)p]);
            float uv = yv * silu_f(zv);
            ws_u[head_base + (u64)p] = uv;
            ss += uv * uv;
        }
    }
    if (lane == 0u) w_ss[warp] = ss;
    bar_sync();
    if (tid == 0u) {
        float hss = w_ss[0] + w_ss[1] + w_ss[2] + w_ss[3] + w_ss[4] + w_ss[5] + w_ss[6] + w_ss[7];
        ws_ss[(u64)b * (u64)H + (u64)h] = hss;
        fence_gpu();
        u32 old = atom_add(&sem[b * G + g], 1u);
        u32 last = (old == h_per_g - 1u) ? 1u : 0u;
        is_last_s = last;
        if (last) {
            sem[b * G + g] = 0u;
            float tot = 0.0f;
            u64 hb = (u64)b * (u64)H + (u64)(g * h_per_g);
            for (u32 i = 0; i < h_per_g; ++i) tot += ws_ss[hb + (u64)i];
            w_ss[0] = rsqrt_f(tot / (float)gs + eps);
        }
    }
    bar_sync();
    if (is_last_s) {
        float inv_rms = w_ss[0];
        u32 col0 = g * gs;
        u64 out_row = (u64)b * (u64)d_inner + (u64)col0;
        for (u32 i = tid; i < gs; i += 256u) {
            out[out_row + (u64)i] = f2bf(ws_u[out_row + (u64)i] * inv_rms * bf2f(norm_w[(u64)col0 + (u64)i]));
        }
    }
}

/* 6. Fused Squared-ReLU BF16: out[i] = max(0, x[i])^2 (vectorized 8x bf16 fast path + scalar tail). */
extern "C" __global__ void m2_relu2_bf16(
    const u16 *__restrict__ x,
    u16 *__restrict__ out,
    u64 numel
) {
    u64 gtid = (u64)ctaid_x() * 256ull + (u64)tid_x();
    u64 stride = (u64)nctaid_x() * 256ull;
    u64 n8 = numel >> 3;
    const u32x4 *xv = reinterpret_cast<const u32x4 *>(x);
    u32x4 *ov = reinterpret_cast<u32x4 *>(out);
    for (u64 i = gtid; i < n8; i += stride) {
        u32x4 v = xv[i];
        u32 words[4] = {v.x, v.y, v.z, v.w};
        u32 res[4];
        #pragma unroll
        for (int k = 0; k < 4; ++k) {
            float a, b;
            unpack_bf2(words[k], a, b);
            a = a > 0.0f ? a * a : 0.0f;
            b = b > 0.0f ? b * b : 0.0f;
            res[k] = pack_bf2(a, b);
        }
        u32x4 o = {res[0], res[1], res[2], res[3]};
        ov[i] = o;
    }
    u64 tail0 = n8 << 3;
    for (u64 i = tail0 + gtid; i < numel; i += stride) {
        float a = bf2f(x[i]);
        out[i] = f2bf(a > 0.0f ? a * a : 0.0f);
    }
}

/* 7. NoPE decode QKV split + paged KV cache write (1 CTA per batch item, Block 256). */
extern "C" __global__ void m2_nope_kv_write_bf16(
    const u16 *__restrict__ qkv,
    const i32 *__restrict__ slots,
    u16 *__restrict__ q_out,
    u16 *__restrict__ k_cache,
    u16 *__restrict__ v_cache,
    u32 B, u32 Hq, u32 Hkv, u32 D, u32 block_size, u32 max_slots
) {
    u32 b = ctaid_x();
    if (b >= B) return;
    u32 tid = tid_x();
    u32 qd = Hq * D;
    u32 kvd = Hkv * D;
    u32 qw = qd + 2u * kvd;
    u64 src_row = (u64)b * (u64)qw;
    u64 q_row = (u64)b * (u64)qd;

    for (u32 i = tid; i < qd; i += 256u) {
        q_out[q_row + (u64)i] = qkv[src_row + (u64)i];
    }
    i32 sl = slots[b];
    if (sl < 0 || (u32)sl >= max_slots) return;
    u32 blk = (u32)sl / block_size;
    u32 boff = (u32)sl % block_size;
    u64 blk_base = (u64)blk * (u64)Hkv * (u64)block_size * (u64)D;

    for (u32 i = tid; i < kvd; i += 256u) {
        u32 hk = i / D;
        u32 di = i % D;
        u64 dst = blk_base + ((u64)hk * (u64)block_size + (u64)boff) * (u64)D + (u64)di;
        k_cache[dst] = qkv[src_row + (u64)qd + (u64)i];
        v_cache[dst] = qkv[src_row + (u64)(qd + kvd) + (u64)i];
    }
}

/* 8. NoPE prefill QKV split/transpose -> BHSD + paged KV scatter. Grid: (B*S, 1, 1), Block: 256. */
extern "C" __global__ void m2_nope_prefill_qkv_bf16(
    const u16 *__restrict__ qkv,
    const i32 *__restrict__ slots,
    u16 *__restrict__ q_bhsd,
    u16 *__restrict__ k_bhsd,
    u16 *__restrict__ v_bhsd,
    u16 *__restrict__ k_cache,
    u16 *__restrict__ v_cache,
    u32 B, u32 S, u32 Hq, u32 Hkv, u32 D, u32 block_size, u32 max_slots
) {
    u32 tok = ctaid_x();
    u32 total = B * S;
    if (tok >= total) return;
    u32 b = tok / S;
    u32 s = tok % S;
    u32 tid = tid_x();
    u32 qd = Hq * D;
    u32 kvd = Hkv * D;
    u32 qw = qd + 2u * kvd;
    u64 src_row = (u64)tok * (u64)qw;

    for (u32 i = tid; i < qd; i += 256u) {
        u32 hq = i / D;
        u32 di = i % D;
        u64 dst = ((((u64)b * (u64)Hq + (u64)hq) * (u64)S + (u64)s) * (u64)D) + (u64)di;
        q_bhsd[dst] = qkv[src_row + (u64)i];
    }

    i32 sl = slots[tok];
    bool valid_sl = (sl >= 0 && (u32)sl < max_slots);
    u64 blk_base = 0;
    u32 boff = 0;
    if (valid_sl) {
        u32 blk = (u32)sl / block_size;
        boff = (u32)sl % block_size;
        blk_base = (u64)blk * (u64)Hkv * (u64)block_size * (u64)D;
    }

    for (u32 i = tid; i < kvd; i += 256u) {
        u32 hk = i / D;
        u32 di = i % D;
        u16 kv = qkv[src_row + (u64)qd + (u64)i];
        u16 vv = qkv[src_row + (u64)(qd + kvd) + (u64)i];
        u64 dst_bhsd = ((((u64)b * (u64)Hkv + (u64)hk) * (u64)S + (u64)s) * (u64)D) + (u64)di;
        k_bhsd[dst_bhsd] = kv;
        v_bhsd[dst_bhsd] = vv;
        if (valid_sl) {
            u64 dst_p = blk_base + ((u64)hk * (u64)block_size + (u64)boff) * (u64)D + (u64)di;
            k_cache[dst_p] = kv;
            v_cache[dst_p] = vv;
        }
    }
}

/* 9. Transpose [B, H, S, D] -> [B * S, H * D] BF16. Grid: (B * S, 1, 1), Block: 256. */
extern "C" __global__ void m2_bhsd_to_bsd_bf16(
    const u16 *__restrict__ src,
    u16 *__restrict__ dst,
    u32 B, u32 H, u32 S, u32 D
) {
    u32 tok = ctaid_x();
    if (tok >= B * S) return;
    u32 b = tok / S;
    u32 s = tok % S;
    u32 tid = tid_x();
    u32 hd = H * D;
    u64 dst_row = (u64)tok * (u64)hd;
    for (u32 i = tid; i < hd; i += 256u) {
        u32 h = i / D;
        u32 di = i % D;
        u64 soff = ((((u64)b * (u64)H + (u64)h) * (u64)S + (u64)s) * (u64)D) + (u64)di;
        dst[dst_row + (u64)i] = src[soff];
    }
}

/* 10. Decode step bookkeeping for NoPE Attention (CUDA-Graph capturable). Grid: (1, 1, 1), Block: 256. */
extern "C" __global__ void m2_step_prep(
    i32 *__restrict__ ctx,
    const i32 *__restrict__ bt,
    i32 *__restrict__ slots,
    i32 *__restrict__ attn,
    u32 *__restrict__ err,
    u32 B, u32 mbps
) {
    u32 b = tid_x();
    for (; b < B; b += 256u) {
        i32 pos = ctx[b];
        if (pos < 0) {
            slots[b] = -1;
            attn[b] = 0;
            continue;
        }
        u32 blk_idx = (u32)pos >> 4;
        if (blk_idx >= mbps) {
            atom_or(err, 1u);
            slots[b] = -1;
            attn[b] = 0;
            continue;
        }
        i32 phys = bt[(u64)b * (u64)mbps + (u64)blk_idx];
        if (phys < 0 || phys > 134217727) {
            atom_or(err, 2u);
            slots[b] = -1;
            attn[b] = 0;
            continue;
        }
        ctx[b] = pos + 1;
        slots[b] = (phys << 4) + (pos & 15);
        attn[b] = pos + 1;
    }
}

/* 11. High-bandwidth BF16 GEMV for M=1: out[N] (bf16 if out_f32==0 else f32) = x[K] @ W[N, K]^T.
 * Grid: (ceil(N/4), 1, 1), Block: 128 (4 warps, 1 warp per output row, K % 8 == 0). */
extern "C" __global__ void m2_bf16_gemv_m1(
    const u16 *__restrict__ x,
    const u16 *__restrict__ w,
    void *__restrict__ out,
    u32 N, u32 K, u32 out_f32
) {
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 row = ctaid_x() * 4u + warp;
    if (row >= N) return;

    u32 k8 = K >> 3;
    const u32x4 *xv = reinterpret_cast<const u32x4 *>(x);
    const u32x4 *wv = reinterpret_cast<const u32x4 *>(w + (u64)row * (u64)K);

    float acc = 0.0f;
    for (u32 i = lane; i < k8; i += 32u) {
        u32x4 a = xv[i];
        u32x4 b = ld_cs_v4(&wv[i]);
        float a0, a1, b0, b1;
        unpack_bf2(a.x, a0, a1); unpack_bf2(b.x, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_bf2(a.y, a0, a1); unpack_bf2(b.y, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_bf2(a.z, a0, a1); unpack_bf2(b.z, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_bf2(a.w, a0, a1); unpack_bf2(b.w, b0, b1); acc += a0 * b0 + a1 * b1;
    }
    acc = warp_sum(acc);
    if (lane == 0u) {
        if (out_f32) reinterpret_cast<float *>(out)[row] = acc;
        else reinterpret_cast<u16 *>(out)[row] = f2bf(acc);
    }
}
#endif

/* BEGIN GENERATED RT_M2_PTX */
static const char RT_M2_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry m2_conv1d_silu_prefill_z0(\n"
    "  .param .u64 m2_conv1d_silu_prefill_z0_param_0,\n"
    "  .param .u64 m2_conv1d_silu_prefill_z0_param_1,\n"
    "  .param .u64 m2_conv1d_silu_prefill_z0_param_2,\n"
    "  .param .u64 m2_conv1d_silu_prefill_z0_param_3,\n"
    "  .param .u64 m2_conv1d_silu_prefill_z0_param_4,\n"
    "  .param .u32 m2_conv1d_silu_prefill_z0_param_5,\n"
    "  .param .u32 m2_conv1d_silu_prefill_z0_param_6,\n"
    "  .param .u32 m2_conv1d_silu_prefill_z0_param_7,\n"
    "  .param .u32 m2_conv1d_silu_prefill_z0_param_8,\n"
    "  .param .u32 m2_conv1d_silu_prefill_z0_param_9\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<19>;\n"
    "  .reg .b16   %rs<18>;\n"
    "  .reg .f32   %f<143>;\n"
    "  .reg .b32   %r<68>;\n"
    "  .reg .b64   %rd<108>;\n"
    "  ld.param.u64   %rd25, [m2_conv1d_silu_prefill_z0_param_0];\n"
    "  ld.param.u64   %rd22, [m2_conv1d_silu_prefill_z0_param_1];\n"
    "  ld.param.u64   %rd23, [m2_conv1d_silu_prefill_z0_param_2];\n"
    "  ld.param.u64   %rd24, [m2_conv1d_silu_prefill_z0_param_3];\n"
    "  ld.param.u64   %rd26, [m2_conv1d_silu_prefill_z0_param_4];\n"
    "  ld.param.u32   %r23, [m2_conv1d_silu_prefill_z0_param_5];\n"
    "  ld.param.u32   %r15, [m2_conv1d_silu_prefill_z0_param_6];\n"
    "  ld.param.u32   %r16, [m2_conv1d_silu_prefill_z0_param_7];\n"
    "  ld.param.u32   %r17, [m2_conv1d_silu_prefill_z0_param_8];\n"
    "  ld.param.u32   %r18, [m2_conv1d_silu_prefill_z0_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd26;\n"
    "  cvta.to.global.u64   %rd2, %rd25;\n"
    "  mov.u32 %r19, %ctaid.x;\n"
    "  shl.b32   %r24, %r19, 8;\n"
    "  mov.u32 %r20, %tid.x;\n"
    "  add.s32   %r1, %r24, %r20;\n"
    "  mov.u32 %r21, %ctaid.y;\n"
    "  mov.u32 %r22, %ctaid.z;\n"
    "  shl.b32   %r3, %r22, 6;\n"
    "  setp.ge.u32   %p1, %r1, %r16;\n"
    "  setp.ge.u32   %p2, %r21, %r23;\n"
    "  or.pred    %p3, %p2, %p1;\n"
    "  setp.ge.u32   %p4, %r3, %r15;\n"
    "  or.pred    %p5, %p3, %p4;\n"
    "  @%p5 bra   $L__BB0_23;\n"
    "  cvta.to.global.u64   %rd27, %rd22;\n"
    "  cvt.u64.u32   %rd3, %r1;\n"
    "  mul.wide.u32   %rd28, %r1, 4;\n"
    "  shl.b64   %rd29, %rd28, 1;\n"
    "  add.s64   %rd30, %rd27, %rd29;\n"
    "  ld.global.nc.v2.u32   {%r29, %r30}, [%rd30];\n"
    "  shl.b32   %r25, %r29, 16;\n"
    "  mov.b32 %f48, %r25;\n"
    "  and.b32    %r26, %r29, -65536;\n"
    "  mov.b32 %f49, %r26;\n"
    "  shl.b32   %r27, %r30, 16;\n"
    "  mov.b32 %f50, %r27;\n"
    "  and.b32    %r28, %r30, -65536;\n"
    "  mov.b32 %f51, %r28;\n"
    "  setp.eq.s64   %p6, %rd23, 0;\n"
    "  mov.f32   %f141, 0f00000000;\n"
    "  mov.f32   %f119, %f141;\n"
    "  @%p6 bra   $L__BB0_3;\n"
    "  cvta.to.global.u64   %rd31, %rd23;\n"
    "  shl.b64   %rd32, %rd3, 1;\n"
    "  add.s64   %rd33, %rd31, %rd32;\n"
    "  ld.global.nc.u16   %rs1, [%rd33];\n"
    "  cvt.u32.u16   %r34, %rs1;\n"
    "  shl.b32   %r33, %r34, 16;\n"
    "  mov.b32 %f119, %r33;\n"
    "$L__BB0_3:\n"
    "  cvt.u64.u32   %rd4, %r21;\n"
    "  mul.wide.u32   %rd5, %r21, %r15;\n"
    "  cvt.u64.u32   %rd6, %r18;\n"
    "  add.s64   %rd7, %rd3, %rd6;\n"
    "  cvt.u64.u32   %rd8, %r17;\n"
    "  cvt.u64.u32   %rd9, %r16;\n"
    "  setp.eq.s32   %p7, %r3, 0;\n"
    "  mov.f32   %f140, %f141;\n"
    "  mov.f32   %f142, %f141;\n"
    "  @%p7 bra   $L__BB0_5;\n"
    "  add.s32   %r38, %r3, -3;\n"
    "  cvt.u64.u32   %rd34, %r38;\n"
    "  add.s64   %rd35, %rd5, %rd34;\n"
    "  mul.lo.s64   %rd36, %rd35, %rd8;\n"
    "  add.s64   %rd37, %rd36, %rd7;\n"
    "  shl.b64   %rd38, %rd37, 1;\n"
    "  add.s64   %rd39, %rd2, %rd38;\n"
    "  ld.global.nc.u16   %rs2, [%rd39];\n"
    "  cvt.u32.u16   %r39, %rs2;\n"
    "  shl.b32   %r35, %r39, 16;\n"
    "  mov.b32 %f140, %r35;\n"
    "  add.s32   %r40, %r3, -2;\n"
    "  cvt.u64.u32   %rd40, %r40;\n"
    "  add.s64   %rd41, %rd5, %rd40;\n"
    "  mul.lo.s64   %rd42, %rd41, %rd8;\n"
    "  add.s64   %rd43, %rd42, %rd7;\n"
    "  shl.b64   %rd44, %rd43, 1;\n"
    "  add.s64   %rd45, %rd2, %rd44;\n"
    "  ld.global.nc.u16   %rs3, [%rd45];\n"
    "  cvt.u32.u16   %r41, %rs3;\n"
    "  shl.b32   %r36, %r41, 16;\n"
    "  mov.b32 %f141, %r36;\n"
    "  add.s32   %r42, %r3, -1;\n"
    "  cvt.u64.u32   %rd46, %r42;\n"
    "  add.s64   %rd47, %rd5, %rd46;\n"
    "  mul.lo.s64   %rd48, %rd47, %rd8;\n"
    "  add.s64   %rd49, %rd48, %rd7;\n"
    "  shl.b64   %rd50, %rd49, 1;\n"
    "  add.s64   %rd51, %rd2, %rd50;\n"
    "  ld.global.nc.u16   %rs4, [%rd51];\n"
    "  cvt.u32.u16   %r43, %rs4;\n"
    "  shl.b32   %r37, %r43, 16;\n"
    "  mov.b32 %f142, %r37;\n"
    "$L__BB0_5:\n"
    "  add.s32   %r4, %r3, 64;\n"
    "  min.u32   %r5, %r4, %r15;\n"
    "  setp.ge.u32   %p8, %r3, %r5;\n"
    "  @%p8 bra   $L__BB0_21;\n"
    "  not.b32   %r44, %r15;\n"
    "  mov.u32   %r45, -65;\n"
    "  sub.s32   %r46, %r45, %r3;\n"
    "  max.u32   %r6, %r46, %r44;\n"
    "  and.b32    %r47, %r6, 3;\n"
    "  xor.b32    %r65, %r47, 3;\n"
    "  setp.eq.s32   %p9, %r47, 3;\n"
    "  mov.u32   %r66, %r3;\n"
    "  @%p9 bra   $L__BB0_11;\n"
    "  cvt.u64.u32   %rd52, %r3;\n"
    "  add.s64   %rd53, %rd5, %rd52;\n"
    "  mul.lo.s64   %rd54, %rd53, %rd9;\n"
    "  add.s64   %rd55, %rd54, %rd3;\n"
    "  shl.b64   %rd56, %rd55, 1;\n"
    "  add.s64   %rd107, %rd1, %rd56;\n"
    "  shl.b64   %rd11, %rd9, 1;\n"
    "  mul.lo.s64   %rd57, %rd53, %rd8;\n"
    "  add.s64   %rd58, %rd57, %rd6;\n"
    "  add.s64   %rd59, %rd58, %rd3;\n"
    "  shl.b64   %rd60, %rd59, 1;\n"
    "  add.s64   %rd106, %rd2, %rd60;\n"
    "  shl.b64   %rd13, %rd8, 1;\n"
    "  mov.u32   %r66, %r3;\n"
    "  mov.f32   %f125, %f140;\n"
    "$L__BB0_8:\n"
    "  .pragma \"nounroll\";\n"
    "  mov.f32   %f140, %f141;\n"
    "  mov.f32   %f141, %f142;\n"
    "  ld.global.nc.u16   %rs5, [%rd106];\n"
    "  cvt.u32.u16   %r49, %rs5;\n"
    "  shl.b32   %r48, %r49, 16;\n"
    "  mov.b32 %f142, %r48;\n"
    "  mul.f32   %f63, %f49, %f140;\n"
    "  fma.rn.f32   %f64, %f48, %f125, %f63;\n"
    "  fma.rn.f32   %f65, %f50, %f141, %f64;\n"
    "  fma.rn.f32   %f66, %f51, %f142, %f65;\n"
    "  add.f32   %f17, %f119, %f66;\n"
    "  setp.lt.f32   %p10, %f17, 0fC2A00000;\n"
    "  mov.f32   %f126, 0f00000000;\n"
    "  @%p10 bra   $L__BB0_10;\n"
    "  mul.f32   %f68, %f17, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f67, %f68;\n"
    "  add.f32   %f70, %f67, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f69, %f70;\n"
    "  mul.f32   %f126, %f17, %f69;\n"
    "$L__BB0_10:\n"
    "  cvt.rn.bf16.f32 %rs6, %f126;\n"
    "  st.global.u16   [%rd107], %rs6;\n"
    "  add.s32   %r66, %r66, 1;\n"
    "  add.s64   %rd107, %rd107, %rd11;\n"
    "  add.s64   %rd106, %rd106, %rd13;\n"
    "  add.s32   %r65, %r65, -1;\n"
    "  setp.ne.s32   %p11, %r65, 0;\n"
    "  mov.f32   %f125, %f140;\n"
    "  @%p11 bra   $L__BB0_8;\n"
    "$L__BB0_11:\n"
    "  mov.u32   %r50, -2;\n"
    "  sub.s32   %r51, %r50, %r6;\n"
    "  sub.s32   %r52, %r51, %r3;\n"
    "  setp.lt.u32   %p12, %r52, 3;\n"
    "  @%p12 bra   $L__BB0_21;\n"
    "$L__BB0_12:\n"
    "  cvt.u64.u32   %rd61, %r66;\n"
    "  add.s64   %rd18, %rd5, %rd61;\n"
    "  mul.lo.s64   %rd62, %rd18, %rd8;\n"
    "  add.s64   %rd63, %rd62, %rd7;\n"
    "  shl.b64   %rd64, %rd63, 1;\n"
    "  add.s64   %rd65, %rd2, %rd64;\n"
    "  ld.global.nc.u16   %rs7, [%rd65];\n"
    "  cvt.u32.u16   %r54, %rs7;\n"
    "  shl.b32   %r53, %r54, 16;\n"
    "  mov.b32 %f72, %r53;\n"
    "  mul.f32   %f74, %f49, %f141;\n"
    "  fma.rn.f32   %f75, %f48, %f140, %f74;\n"
    "  fma.rn.f32   %f76, %f50, %f142, %f75;\n"
    "  fma.rn.f32   %f77, %f51, %f72, %f76;\n"
    "  add.f32   %f30, %f119, %f77;\n"
    "  setp.lt.f32   %p13, %f30, 0fC2A00000;\n"
    "  mov.f32   %f137, 0f00000000;\n"
    "  mov.f32   %f136, %f137;\n"
    "  @%p13 bra   $L__BB0_14;\n"
    "  mul.f32   %f79, %f30, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f78, %f79;\n"
    "  add.f32   %f81, %f78, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f80, %f81;\n"
    "  mul.f32   %f136, %f30, %f80;\n"
    "$L__BB0_14:\n"
    "  cvt.rn.bf16.f32 %rs8, %f136;\n"
    "  mul.lo.s64   %rd66, %rd18, %rd9;\n"
    "  add.s64   %rd67, %rd66, %rd3;\n"
    "  shl.b64   %rd68, %rd67, 1;\n"
    "  add.s64   %rd69, %rd1, %rd68;\n"
    "  st.global.u16   [%rd69], %rs8;\n"
    "  add.s32   %r56, %r66, 1;\n"
    "  cvt.u64.u32   %rd70, %r56;\n"
    "  add.s64   %rd19, %rd5, %rd70;\n"
    "  mul.lo.s64   %rd71, %rd19, %rd8;\n"
    "  add.s64   %rd72, %rd71, %rd7;\n"
    "  shl.b64   %rd73, %rd72, 1;\n"
    "  add.s64   %rd74, %rd2, %rd73;\n"
    "  ld.global.nc.u16   %rs9, [%rd74];\n"
    "  cvt.u32.u16   %r57, %rs9;\n"
    "  shl.b32   %r55, %r57, 16;\n"
    "  mov.b32 %f140, %r55;\n"
    "  mul.f32   %f85, %f49, %f142;\n"
    "  fma.rn.f32   %f86, %f48, %f141, %f85;\n"
    "  fma.rn.f32   %f87, %f50, %f72, %f86;\n"
    "  fma.rn.f32   %f88, %f51, %f140, %f87;\n"
    "  add.f32   %f34, %f119, %f88;\n"
    "  setp.lt.f32   %p14, %f34, 0fC2A00000;\n"
    "  @%p14 bra   $L__BB0_16;\n"
    "  mul.f32   %f90, %f34, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f89, %f90;\n"
    "  add.f32   %f92, %f89, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f91, %f92;\n"
    "  mul.f32   %f137, %f34, %f91;\n"
    "$L__BB0_16:\n"
    "  cvt.rn.bf16.f32 %rs10, %f137;\n"
    "  mul.lo.s64   %rd75, %rd19, %rd9;\n"
    "  add.s64   %rd76, %rd75, %rd3;\n"
    "  shl.b64   %rd77, %rd76, 1;\n"
    "  add.s64   %rd78, %rd1, %rd77;\n"
    "  st.global.u16   [%rd78], %rs10;\n"
    "  add.s32   %r59, %r66, 2;\n"
    "  cvt.u64.u32   %rd79, %r59;\n"
    "  add.s64   %rd20, %rd5, %rd79;\n"
    "  mul.lo.s64   %rd80, %rd20, %rd8;\n"
    "  add.s64   %rd81, %rd80, %rd7;\n"
    "  shl.b64   %rd82, %rd81, 1;\n"
    "  add.s64   %rd83, %rd2, %rd82;\n"
    "  ld.global.nc.u16   %rs11, [%rd83];\n"
    "  cvt.u32.u16   %r60, %rs11;\n"
    "  shl.b32   %r58, %r60, 16;\n"
    "  mov.b32 %f141, %r58;\n"
    "  mul.f32   %f96, %f49, %f72;\n"
    "  fma.rn.f32   %f97, %f48, %f142, %f96;\n"
    "  fma.rn.f32   %f98, %f50, %f140, %f97;\n"
    "  fma.rn.f32   %f99, %f51, %f141, %f98;\n"
    "  add.f32   %f38, %f119, %f99;\n"
    "  setp.lt.f32   %p15, %f38, 0fC2A00000;\n"
    "  mov.f32   %f139, 0f00000000;\n"
    "  mov.f32   %f138, %f139;\n"
    "  @%p15 bra   $L__BB0_18;\n"
    "  mul.f32   %f101, %f38, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f100, %f101;\n"
    "  add.f32   %f103, %f100, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f102, %f103;\n"
    "  mul.f32   %f138, %f38, %f102;\n"
    "$L__BB0_18:\n"
    "  cvt.rn.bf16.f32 %rs12, %f138;\n"
    "  mul.lo.s64   %rd84, %rd20, %rd9;\n"
    "  add.s64   %rd85, %rd84, %rd3;\n"
    "  shl.b64   %rd86, %rd85, 1;\n"
    "  add.s64   %rd87, %rd1, %rd86;\n"
    "  st.global.u16   [%rd87], %rs12;\n"
    "  add.s32   %r62, %r66, 3;\n"
    "  cvt.u64.u32   %rd88, %r62;\n"
    "  add.s64   %rd21, %rd5, %rd88;\n"
    "  mul.lo.s64   %rd89, %rd21, %rd8;\n"
    "  add.s64   %rd90, %rd89, %rd7;\n"
    "  shl.b64   %rd91, %rd90, 1;\n"
    "  add.s64   %rd92, %rd2, %rd91;\n"
    "  ld.global.nc.u16   %rs13, [%rd92];\n"
    "  cvt.u32.u16   %r63, %rs13;\n"
    "  shl.b32   %r61, %r63, 16;\n"
    "  mov.b32 %f142, %r61;\n"
    "  mul.f32   %f107, %f49, %f140;\n"
    "  fma.rn.f32   %f108, %f48, %f72, %f107;\n"
    "  fma.rn.f32   %f109, %f50, %f141, %f108;\n"
    "  fma.rn.f32   %f110, %f51, %f142, %f109;\n"
    "  add.f32   %f42, %f119, %f110;\n"
    "  setp.lt.f32   %p16, %f42, 0fC2A00000;\n"
    "  @%p16 bra   $L__BB0_20;\n"
    "  mul.f32   %f112, %f42, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f111, %f112;\n"
    "  add.f32   %f114, %f111, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f113, %f114;\n"
    "  mul.f32   %f139, %f42, %f113;\n"
    "$L__BB0_20:\n"
    "  cvt.rn.bf16.f32 %rs14, %f139;\n"
    "  mul.lo.s64   %rd93, %rd21, %rd9;\n"
    "  add.s64   %rd94, %rd93, %rd3;\n"
    "  shl.b64   %rd95, %rd94, 1;\n"
    "  add.s64   %rd96, %rd1, %rd95;\n"
    "  st.global.u16   [%rd96], %rs14;\n"
    "  add.s32   %r66, %r66, 4;\n"
    "  setp.lt.u32   %p17, %r66, %r5;\n"
    "  @%p17 bra   $L__BB0_12;\n"
    "$L__BB0_21:\n"
    "  setp.lt.u32   %p18, %r4, %r15;\n"
    "  @%p18 bra   $L__BB0_23;\n"
    "  mul.lo.s64   %rd97, %rd9, %rd4;\n"
    "  mul.lo.s64   %rd98, %rd97, 3;\n"
    "  add.s64   %rd99, %rd98, %rd3;\n"
    "  cvt.rn.bf16.f32 %rs15, %f140;\n"
    "  cvta.to.global.u64   %rd100, %rd24;\n"
    "  shl.b64   %rd101, %rd99, 1;\n"
    "  add.s64   %rd102, %rd100, %rd101;\n"
    "  st.global.u16   [%rd102], %rs15;\n"
    "  cvt.rn.bf16.f32 %rs16, %f141;\n"
    "  shl.b64   %rd103, %rd9, 1;\n"
    "  add.s64   %rd104, %rd102, %rd103;\n"
    "  st.global.u16   [%rd104], %rs16;\n"
    "  cvt.rn.bf16.f32 %rs17, %f142;\n"
    "  add.s64   %rd105, %rd104, %rd103;\n"
    "  st.global.u16   [%rd105], %rs17;\n"
    "$L__BB0_23:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_conv1d_silu_prefill_init(\n"
    "  .param .u64 m2_conv1d_silu_prefill_init_param_0,\n"
    "  .param .u64 m2_conv1d_silu_prefill_init_param_1,\n"
    "  .param .u64 m2_conv1d_silu_prefill_init_param_2,\n"
    "  .param .u64 m2_conv1d_silu_prefill_init_param_3,\n"
    "  .param .u64 m2_conv1d_silu_prefill_init_param_4,\n"
    "  .param .u32 m2_conv1d_silu_prefill_init_param_5,\n"
    "  .param .u32 m2_conv1d_silu_prefill_init_param_6,\n"
    "  .param .u32 m2_conv1d_silu_prefill_init_param_7,\n"
    "  .param .u32 m2_conv1d_silu_prefill_init_param_8,\n"
    "  .param .u32 m2_conv1d_silu_prefill_init_param_9\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<15>;\n"
    "  .reg .b16   %rs<15>;\n"
    "  .reg .f32   %f<134>;\n"
    "  .reg .b32   %r<57>;\n"
    "  .reg .b64   %rd<89>;\n"
    "  ld.param.u64   %rd27, [m2_conv1d_silu_prefill_init_param_0];\n"
    "  ld.param.u64   %rd24, [m2_conv1d_silu_prefill_init_param_1];\n"
    "  ld.param.u64   %rd25, [m2_conv1d_silu_prefill_init_param_2];\n"
    "  ld.param.u64   %rd26, [m2_conv1d_silu_prefill_init_param_3];\n"
    "  ld.param.u64   %rd28, [m2_conv1d_silu_prefill_init_param_4];\n"
    "  ld.param.u32   %r19, [m2_conv1d_silu_prefill_init_param_5];\n"
    "  ld.param.u32   %r12, [m2_conv1d_silu_prefill_init_param_6];\n"
    "  ld.param.u32   %r13, [m2_conv1d_silu_prefill_init_param_7];\n"
    "  ld.param.u32   %r14, [m2_conv1d_silu_prefill_init_param_8];\n"
    "  ld.param.u32   %r15, [m2_conv1d_silu_prefill_init_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd28;\n"
    "  cvta.to.global.u64   %rd2, %rd27;\n"
    "  mov.u32 %r16, %ctaid.x;\n"
    "  shl.b32   %r20, %r16, 8;\n"
    "  mov.u32 %r17, %tid.x;\n"
    "  add.s32   %r1, %r20, %r17;\n"
    "  mov.u32 %r18, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r1, %r13;\n"
    "  setp.ge.u32   %p2, %r18, %r19;\n"
    "  or.pred    %p3, %p2, %p1;\n"
    "  @%p3 bra   $L__BB1_21;\n"
    "  cvta.to.global.u64   %rd29, %rd24;\n"
    "  cvt.u64.u32   %rd3, %r1;\n"
    "  mul.wide.u32   %rd30, %r1, 4;\n"
    "  shl.b64   %rd31, %rd30, 1;\n"
    "  add.s64   %rd32, %rd29, %rd31;\n"
    "  ld.global.nc.v2.u32   {%r25, %r26}, [%rd32];\n"
    "  shl.b32   %r21, %r25, 16;\n"
    "  mov.b32 %f45, %r21;\n"
    "  and.b32    %r22, %r25, -65536;\n"
    "  mov.b32 %f46, %r22;\n"
    "  shl.b32   %r23, %r26, 16;\n"
    "  mov.b32 %f47, %r23;\n"
    "  and.b32    %r24, %r26, -65536;\n"
    "  mov.b32 %f48, %r24;\n"
    "  setp.eq.s64   %p4, %rd25, 0;\n"
    "  mov.f32   %f113, 0f00000000;\n"
    "  @%p4 bra   $L__BB1_3;\n"
    "  cvta.to.global.u64   %rd33, %rd25;\n"
    "  shl.b64   %rd34, %rd3, 1;\n"
    "  add.s64   %rd35, %rd33, %rd34;\n"
    "  ld.global.nc.u16   %rs1, [%rd35];\n"
    "  cvt.u32.u16   %r30, %rs1;\n"
    "  shl.b32   %r29, %r30, 16;\n"
    "  mov.b32 %f113, %r29;\n"
    "$L__BB1_3:\n"
    "  cvt.u64.u32   %rd4, %r13;\n"
    "  mul.wide.u32   %rd36, %r13, %r18;\n"
    "  mul.lo.s64   %rd37, %rd36, 3;\n"
    "  add.s64   %rd38, %rd37, %rd3;\n"
    "  cvta.to.global.u64   %rd39, %rd26;\n"
    "  shl.b64   %rd40, %rd38, 1;\n"
    "  add.s64   %rd5, %rd39, %rd40;\n"
    "  ld.global.u16   %r34, [%rd5];\n"
    "  shl.b32   %r31, %r34, 16;\n"
    "  mov.b32 %f122, %r31;\n"
    "  mul.wide.u32   %rd41, %r13, 2;\n"
    "  add.s64   %rd6, %rd5, %rd41;\n"
    "  ld.global.u16   %r35, [%rd6];\n"
    "  shl.b32   %r32, %r35, 16;\n"
    "  mov.b32 %f132, %r32;\n"
    "  add.s64   %rd7, %rd6, %rd41;\n"
    "  ld.global.u16   %r36, [%rd7];\n"
    "  shl.b32   %r33, %r36, 16;\n"
    "  mov.b32 %f133, %r33;\n"
    "  mul.wide.u32   %rd8, %r18, %r12;\n"
    "  cvt.u64.u32   %rd9, %r15;\n"
    "  add.s64   %rd10, %rd3, %rd9;\n"
    "  cvt.u64.u32   %rd11, %r14;\n"
    "  setp.eq.s32   %p5, %r12, 0;\n"
    "  @%p5 bra   $L__BB1_20;\n"
    "  add.s32   %r38, %r12, -1;\n"
    "  and.b32    %r56, %r12, 3;\n"
    "  setp.lt.u32   %p6, %r38, 3;\n"
    "  mov.u32   %r55, 0;\n"
    "  @%p6 bra   $L__BB1_15;\n"
    "  sub.s32   %r54, %r12, %r56;\n"
    "  mov.u32   %r55, 0;\n"
    "$L__BB1_6:\n"
    "  cvt.u64.u32   %rd42, %r55;\n"
    "  add.s64   %rd12, %rd8, %rd42;\n"
    "  mul.lo.s64   %rd43, %rd12, %rd11;\n"
    "  add.s64   %rd44, %rd10, %rd43;\n"
    "  shl.b64   %rd45, %rd44, 1;\n"
    "  add.s64   %rd46, %rd2, %rd45;\n"
    "  ld.global.nc.u16   %rs2, [%rd46];\n"
    "  cvt.u32.u16   %r41, %rs2;\n"
    "  shl.b32   %r40, %r41, 16;\n"
    "  mov.b32 %f55, %r40;\n"
    "  mul.f32   %f57, %f46, %f132;\n"
    "  fma.rn.f32   %f58, %f45, %f122, %f57;\n"
    "  fma.rn.f32   %f59, %f47, %f133, %f58;\n"
    "  fma.rn.f32   %f60, %f48, %f55, %f59;\n"
    "  add.f32   %f14, %f113, %f60;\n"
    "  setp.lt.f32   %p7, %f14, 0fC2A00000;\n"
    "  mov.f32   %f118, 0f00000000;\n"
    "  mov.f32   %f117, %f118;\n"
    "  @%p7 bra   $L__BB1_8;\n"
    "  mul.f32   %f62, %f14, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f61, %f62;\n"
    "  add.f32   %f64, %f61, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f63, %f64;\n"
    "  mul.f32   %f117, %f14, %f63;\n"
    "$L__BB1_8:\n"
    "  cvt.rn.bf16.f32 %rs3, %f117;\n"
    "  mul.lo.s64   %rd47, %rd12, %rd4;\n"
    "  add.s64   %rd48, %rd47, %rd3;\n"
    "  shl.b64   %rd49, %rd48, 1;\n"
    "  add.s64   %rd50, %rd1, %rd49;\n"
    "  st.global.u16   [%rd50], %rs3;\n"
    "  add.s32   %r43, %r55, 1;\n"
    "  cvt.u64.u32   %rd51, %r43;\n"
    "  add.s64   %rd13, %rd8, %rd51;\n"
    "  mul.lo.s64   %rd52, %rd13, %rd11;\n"
    "  add.s64   %rd53, %rd10, %rd52;\n"
    "  shl.b64   %rd54, %rd53, 1;\n"
    "  add.s64   %rd55, %rd2, %rd54;\n"
    "  ld.global.nc.u16   %rs4, [%rd55];\n"
    "  cvt.u32.u16   %r44, %rs4;\n"
    "  shl.b32   %r42, %r44, 16;\n"
    "  mov.b32 %f122, %r42;\n"
    "  mul.f32   %f68, %f46, %f133;\n"
    "  fma.rn.f32   %f69, %f45, %f132, %f68;\n"
    "  fma.rn.f32   %f70, %f47, %f55, %f69;\n"
    "  fma.rn.f32   %f71, %f48, %f122, %f70;\n"
    "  add.f32   %f18, %f113, %f71;\n"
    "  setp.lt.f32   %p8, %f18, 0fC2A00000;\n"
    "  @%p8 bra   $L__BB1_10;\n"
    "  mul.f32   %f73, %f18, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f72, %f73;\n"
    "  add.f32   %f75, %f72, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f74, %f75;\n"
    "  mul.f32   %f118, %f18, %f74;\n"
    "$L__BB1_10:\n"
    "  cvt.rn.bf16.f32 %rs5, %f118;\n"
    "  mul.lo.s64   %rd56, %rd13, %rd4;\n"
    "  add.s64   %rd57, %rd56, %rd3;\n"
    "  shl.b64   %rd58, %rd57, 1;\n"
    "  add.s64   %rd59, %rd1, %rd58;\n"
    "  st.global.u16   [%rd59], %rs5;\n"
    "  add.s32   %r46, %r55, 2;\n"
    "  cvt.u64.u32   %rd60, %r46;\n"
    "  add.s64   %rd14, %rd8, %rd60;\n"
    "  mul.lo.s64   %rd61, %rd14, %rd11;\n"
    "  add.s64   %rd62, %rd10, %rd61;\n"
    "  shl.b64   %rd63, %rd62, 1;\n"
    "  add.s64   %rd64, %rd2, %rd63;\n"
    "  ld.global.nc.u16   %rs6, [%rd64];\n"
    "  cvt.u32.u16   %r47, %rs6;\n"
    "  shl.b32   %r45, %r47, 16;\n"
    "  mov.b32 %f132, %r45;\n"
    "  mul.f32   %f79, %f46, %f55;\n"
    "  fma.rn.f32   %f80, %f45, %f133, %f79;\n"
    "  fma.rn.f32   %f81, %f47, %f122, %f80;\n"
    "  fma.rn.f32   %f82, %f48, %f132, %f81;\n"
    "  add.f32   %f22, %f113, %f82;\n"
    "  setp.lt.f32   %p9, %f22, 0fC2A00000;\n"
    "  mov.f32   %f120, 0f00000000;\n"
    "  mov.f32   %f119, %f120;\n"
    "  @%p9 bra   $L__BB1_12;\n"
    "  mul.f32   %f84, %f22, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f83, %f84;\n"
    "  add.f32   %f86, %f83, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f85, %f86;\n"
    "  mul.f32   %f119, %f22, %f85;\n"
    "$L__BB1_12:\n"
    "  cvt.rn.bf16.f32 %rs7, %f119;\n"
    "  mul.lo.s64   %rd65, %rd14, %rd4;\n"
    "  add.s64   %rd66, %rd65, %rd3;\n"
    "  shl.b64   %rd67, %rd66, 1;\n"
    "  add.s64   %rd68, %rd1, %rd67;\n"
    "  st.global.u16   [%rd68], %rs7;\n"
    "  add.s32   %r49, %r55, 3;\n"
    "  cvt.u64.u32   %rd69, %r49;\n"
    "  add.s64   %rd15, %rd8, %rd69;\n"
    "  mul.lo.s64   %rd70, %rd15, %rd11;\n"
    "  add.s64   %rd71, %rd10, %rd70;\n"
    "  shl.b64   %rd72, %rd71, 1;\n"
    "  add.s64   %rd73, %rd2, %rd72;\n"
    "  ld.global.nc.u16   %rs8, [%rd73];\n"
    "  cvt.u32.u16   %r50, %rs8;\n"
    "  shl.b32   %r48, %r50, 16;\n"
    "  mov.b32 %f133, %r48;\n"
    "  mul.f32   %f90, %f46, %f122;\n"
    "  fma.rn.f32   %f91, %f45, %f55, %f90;\n"
    "  fma.rn.f32   %f92, %f47, %f132, %f91;\n"
    "  fma.rn.f32   %f93, %f48, %f133, %f92;\n"
    "  add.f32   %f26, %f113, %f93;\n"
    "  setp.lt.f32   %p10, %f26, 0fC2A00000;\n"
    "  @%p10 bra   $L__BB1_14;\n"
    "  mul.f32   %f95, %f26, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f94, %f95;\n"
    "  add.f32   %f97, %f94, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f96, %f97;\n"
    "  mul.f32   %f120, %f26, %f96;\n"
    "$L__BB1_14:\n"
    "  cvt.rn.bf16.f32 %rs9, %f120;\n"
    "  mul.lo.s64   %rd74, %rd15, %rd4;\n"
    "  add.s64   %rd75, %rd74, %rd3;\n"
    "  shl.b64   %rd76, %rd75, 1;\n"
    "  add.s64   %rd77, %rd1, %rd76;\n"
    "  st.global.u16   [%rd77], %rs9;\n"
    "  add.s32   %r55, %r55, 4;\n"
    "  add.s32   %r54, %r54, -4;\n"
    "  setp.ne.s32   %p11, %r54, 0;\n"
    "  @%p11 bra   $L__BB1_6;\n"
    "$L__BB1_15:\n"
    "  setp.eq.s32   %p12, %r56, 0;\n"
    "  @%p12 bra   $L__BB1_20;\n"
    "  cvt.u64.u32   %rd78, %r55;\n"
    "  add.s64   %rd79, %rd8, %rd78;\n"
    "  mul.lo.s64   %rd80, %rd79, %rd4;\n"
    "  add.s64   %rd81, %rd80, %rd3;\n"
    "  shl.b64   %rd82, %rd81, 1;\n"
    "  add.s64   %rd88, %rd1, %rd82;\n"
    "  shl.b64   %rd17, %rd4, 1;\n"
    "  mul.lo.s64   %rd83, %rd79, %rd11;\n"
    "  add.s64   %rd84, %rd83, %rd9;\n"
    "  add.s64   %rd85, %rd84, %rd3;\n"
    "  shl.b64   %rd86, %rd85, 1;\n"
    "  add.s64   %rd87, %rd2, %rd86;\n"
    "  shl.b64   %rd19, %rd11, 1;\n"
    "  mov.f32   %f129, %f122;\n"
    "$L__BB1_17:\n"
    "  .pragma \"nounroll\";\n"
    "  mov.f32   %f122, %f132;\n"
    "  mov.f32   %f132, %f133;\n"
    "  ld.global.nc.u16   %rs10, [%rd87];\n"
    "  cvt.u32.u16   %r52, %rs10;\n"
    "  shl.b32   %r51, %r52, 16;\n"
    "  mov.b32 %f133, %r51;\n"
    "  mul.f32   %f101, %f46, %f122;\n"
    "  fma.rn.f32   %f102, %f45, %f129, %f101;\n"
    "  fma.rn.f32   %f103, %f47, %f132, %f102;\n"
    "  fma.rn.f32   %f104, %f48, %f133, %f103;\n"
    "  add.f32   %f39, %f113, %f104;\n"
    "  setp.lt.f32   %p13, %f39, 0fC2A00000;\n"
    "  mov.f32   %f130, 0f00000000;\n"
    "  @%p13 bra   $L__BB1_19;\n"
    "  mul.f32   %f106, %f39, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f105, %f106;\n"
    "  add.f32   %f108, %f105, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f107, %f108;\n"
    "  mul.f32   %f130, %f39, %f107;\n"
    "$L__BB1_19:\n"
    "  cvt.rn.bf16.f32 %rs11, %f130;\n"
    "  st.global.u16   [%rd88], %rs11;\n"
    "  add.s64   %rd88, %rd88, %rd17;\n"
    "  add.s64   %rd87, %rd87, %rd19;\n"
    "  add.s32   %r56, %r56, -1;\n"
    "  setp.ne.s32   %p14, %r56, 0;\n"
    "  mov.f32   %f129, %f122;\n"
    "  @%p14 bra   $L__BB1_17;\n"
    "$L__BB1_20:\n"
    "  cvt.rn.bf16.f32 %rs12, %f122;\n"
    "  st.global.u16   [%rd5], %rs12;\n"
    "  cvt.rn.bf16.f32 %rs13, %f132;\n"
    "  st.global.u16   [%rd6], %rs13;\n"
    "  cvt.rn.bf16.f32 %rs14, %f133;\n"
    "  st.global.u16   [%rd7], %rs14;\n"
    "$L__BB1_21:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_conv1d_silu_step(\n"
    "  .param .u64 m2_conv1d_silu_step_param_0,\n"
    "  .param .u64 m2_conv1d_silu_step_param_1,\n"
    "  .param .u64 m2_conv1d_silu_step_param_2,\n"
    "  .param .u64 m2_conv1d_silu_step_param_3,\n"
    "  .param .u64 m2_conv1d_silu_step_param_4,\n"
    "  .param .u32 m2_conv1d_silu_step_param_5,\n"
    "  .param .u32 m2_conv1d_silu_step_param_6,\n"
    "  .param .u32 m2_conv1d_silu_step_param_7,\n"
    "  .param .u32 m2_conv1d_silu_step_param_8\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<6>;\n"
    "  .reg .b16   %rs<6>;\n"
    "  .reg .f32   %f<32>;\n"
    "  .reg .b32   %r<29>;\n"
    "  .reg .b64   %rd<37>;\n"
    "  ld.param.u64   %rd4, [m2_conv1d_silu_step_param_0];\n"
    "  ld.param.u64   %rd5, [m2_conv1d_silu_step_param_1];\n"
    "  ld.param.u64   %rd6, [m2_conv1d_silu_step_param_2];\n"
    "  ld.param.u64   %rd7, [m2_conv1d_silu_step_param_3];\n"
    "  ld.param.u64   %rd8, [m2_conv1d_silu_step_param_4];\n"
    "  ld.param.u32   %r9, [m2_conv1d_silu_step_param_5];\n"
    "  ld.param.u32   %r3, [m2_conv1d_silu_step_param_6];\n"
    "  ld.param.u32   %r4, [m2_conv1d_silu_step_param_7];\n"
    "  ld.param.u32   %r5, [m2_conv1d_silu_step_param_8];\n"
    "  mov.u32 %r6, %ctaid.x;\n"
    "  shl.b32   %r10, %r6, 8;\n"
    "  mov.u32 %r7, %tid.x;\n"
    "  add.s32   %r1, %r10, %r7;\n"
    "  mov.u32 %r8, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r1, %r3;\n"
    "  setp.ge.u32   %p2, %r8, %r9;\n"
    "  or.pred    %p3, %p2, %p1;\n"
    "  @%p3 bra   $L__BB2_6;\n"
    "  cvta.to.global.u64   %rd9, %rd5;\n"
    "  cvt.u64.u32   %rd1, %r1;\n"
    "  mul.wide.u32   %rd10, %r1, 4;\n"
    "  shl.b64   %rd11, %rd10, 1;\n"
    "  add.s64   %rd12, %rd9, %rd11;\n"
    "  ld.global.nc.v2.u32   {%r15, %r16}, [%rd12];\n"
    "  shl.b32   %r11, %r15, 16;\n"
    "  mov.b32 %f10, %r11;\n"
    "  and.b32    %r12, %r15, -65536;\n"
    "  mov.b32 %f11, %r12;\n"
    "  shl.b32   %r13, %r16, 16;\n"
    "  mov.b32 %f12, %r13;\n"
    "  and.b32    %r14, %r16, -65536;\n"
    "  mov.b32 %f13, %r14;\n"
    "  setp.eq.s64   %p4, %rd6, 0;\n"
    "  mov.f32   %f31, 0f00000000;\n"
    "  mov.f32   %f30, %f31;\n"
    "  @%p4 bra   $L__BB2_3;\n"
    "  cvta.to.global.u64   %rd13, %rd6;\n"
    "  shl.b64   %rd14, %rd1, 1;\n"
    "  add.s64   %rd15, %rd13, %rd14;\n"
    "  ld.global.nc.u16   %rs1, [%rd15];\n"
    "  cvt.u32.u16   %r20, %rs1;\n"
    "  shl.b32   %r19, %r20, 16;\n"
    "  mov.b32 %f30, %r19;\n"
    "$L__BB2_3:\n"
    "  cvt.u64.u32   %rd2, %r3;\n"
    "  mul.wide.u32   %rd16, %r3, %r8;\n"
    "  cvt.u64.u32   %rd3, %r8;\n"
    "  mul.lo.s64   %rd17, %rd16, 3;\n"
    "  add.s64   %rd18, %rd17, %rd1;\n"
    "  cvta.to.global.u64   %rd19, %rd7;\n"
    "  shl.b64   %rd20, %rd18, 1;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  ld.global.u16   %r25, [%rd21];\n"
    "  mul.wide.u32   %rd22, %r3, 2;\n"
    "  add.s64   %rd23, %rd21, %rd22;\n"
    "  ld.global.u16   %rs2, [%rd23];\n"
    "  add.s64   %rd24, %rd23, %rd22;\n"
    "  ld.global.u16   %rs3, [%rd24];\n"
    "  mul.wide.u32   %rd25, %r8, %r4;\n"
    "  cvt.u64.u32   %rd26, %r5;\n"
    "  add.s64   %rd27, %rd1, %rd26;\n"
    "  add.s64   %rd28, %rd27, %rd25;\n"
    "  cvta.to.global.u64   %rd29, %rd4;\n"
    "  shl.b64   %rd30, %rd28, 1;\n"
    "  add.s64   %rd31, %rd29, %rd30;\n"
    "  ld.global.nc.u16   %rs4, [%rd31];\n"
    "  st.global.u16   [%rd21], %rs2;\n"
    "  st.global.u16   [%rd23], %rs3;\n"
    "  st.global.u16   [%rd24], %rs4;\n"
    "  shl.b32   %r21, %r25, 16;\n"
    "  mov.b32 %f16, %r21;\n"
    "  cvt.u32.u16   %r26, %rs2;\n"
    "  shl.b32   %r22, %r26, 16;\n"
    "  mov.b32 %f17, %r22;\n"
    "  mul.f32   %f21, %f11, %f17;\n"
    "  fma.rn.f32   %f22, %f10, %f16, %f21;\n"
    "  cvt.u32.u16   %r27, %rs3;\n"
    "  shl.b32   %r23, %r27, 16;\n"
    "  mov.b32 %f18, %r23;\n"
    "  fma.rn.f32   %f23, %f12, %f18, %f22;\n"
    "  cvt.u32.u16   %r28, %rs4;\n"
    "  shl.b32   %r24, %r28, 16;\n"
    "  mov.b32 %f19, %r24;\n"
    "  fma.rn.f32   %f24, %f13, %f19, %f23;\n"
    "  add.f32   %f7, %f30, %f24;\n"
    "  setp.lt.f32   %p5, %f7, 0fC2A00000;\n"
    "  @%p5 bra   $L__BB2_5;\n"
    "  mul.f32   %f26, %f7, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f25, %f26;\n"
    "  add.f32   %f28, %f25, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f27, %f28;\n"
    "  mul.f32   %f31, %f7, %f27;\n"
    "$L__BB2_5:\n"
    "  cvt.rn.bf16.f32 %rs5, %f31;\n"
    "  mul.lo.s64   %rd32, %rd3, %rd2;\n"
    "  add.s64   %rd33, %rd32, %rd1;\n"
    "  cvta.to.global.u64   %rd34, %rd8;\n"
    "  shl.b64   %rd35, %rd33, 1;\n"
    "  add.s64   %rd36, %rd34, %rd35;\n"
    "  st.global.u16   [%rd36], %rs5;\n"
    "$L__BB2_6:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_ssd_scan_prefill(\n"
    "  .param .u64 m2_ssd_scan_prefill_param_0,\n"
    "  .param .u64 m2_ssd_scan_prefill_param_1,\n"
    "  .param .u64 m2_ssd_scan_prefill_param_2,\n"
    "  .param .u64 m2_ssd_scan_prefill_param_3,\n"
    "  .param .u64 m2_ssd_scan_prefill_param_4,\n"
    "  .param .u64 m2_ssd_scan_prefill_param_5,\n"
    "  .param .u64 m2_ssd_scan_prefill_param_6,\n"
    "  .param .u32 m2_ssd_scan_prefill_param_7,\n"
    "  .param .u32 m2_ssd_scan_prefill_param_8,\n"
    "  .param .u32 m2_ssd_scan_prefill_param_9,\n"
    "  .param .u32 m2_ssd_scan_prefill_param_10,\n"
    "  .param .u32 m2_ssd_scan_prefill_param_11,\n"
    "  .param .u32 m2_ssd_scan_prefill_param_12,\n"
    "  .param .u32 m2_ssd_scan_prefill_param_13,\n"
    "  .param .u32 m2_ssd_scan_prefill_param_14,\n"
    "  .param .u32 m2_ssd_scan_prefill_param_15\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<51>;\n"
    "  .reg .b16   %rs<28>;\n"
    "  .reg .f32   %f<234>;\n"
    "  .reg .b32   %r<272>;\n"
    "  .reg .b64   %rd<141>;\n"
    "  .shared .align 2 .b8 _ZZ19m2_ssd_scan_prefillE3B_s[4096];\n"
    "  .shared .align 2 .b8 _ZZ19m2_ssd_scan_prefillE3C_s[4096];\n"
    "  .shared .align 4 .b8 _ZZ19m2_ssd_scan_prefillE4dt_s[64];\n"
    "  .shared .align 4 .b8 _ZZ19m2_ssd_scan_prefillE4dA_s[64];\n"
    "  .shared .align 4 .b8 _ZZ19m2_ssd_scan_prefillE3x_s[1024];\n"
    "  ld.param.u64   %rd28, [m2_ssd_scan_prefill_param_0];\n"
    "  ld.param.u64   %rd22, [m2_ssd_scan_prefill_param_1];\n"
    "  ld.param.u64   %rd23, [m2_ssd_scan_prefill_param_2];\n"
    "  ld.param.u64   %rd24, [m2_ssd_scan_prefill_param_3];\n"
    "  ld.param.u64   %rd25, [m2_ssd_scan_prefill_param_4];\n"
    "  ld.param.u64   %rd26, [m2_ssd_scan_prefill_param_5];\n"
    "  ld.param.u64   %rd27, [m2_ssd_scan_prefill_param_6];\n"
    "  ld.param.u32   %r79, [m2_ssd_scan_prefill_param_7];\n"
    "  ld.param.u32   %r68, [m2_ssd_scan_prefill_param_8];\n"
    "  ld.param.u32   %r69, [m2_ssd_scan_prefill_param_9];\n"
    "  ld.param.u32   %r70, [m2_ssd_scan_prefill_param_10];\n"
    "  ld.param.u32   %r71, [m2_ssd_scan_prefill_param_11];\n"
    "  ld.param.u32   %r72, [m2_ssd_scan_prefill_param_12];\n"
    "  ld.param.u32   %r73, [m2_ssd_scan_prefill_param_13];\n"
    "  ld.param.u32   %r74, [m2_ssd_scan_prefill_param_14];\n"
    "  ld.param.u32   %r75, [m2_ssd_scan_prefill_param_15];\n"
    "  cvta.to.global.u64   %rd1, %rd28;\n"
    "  mov.u32 %r76, %ctaid.x;\n"
    "  shl.b32   %r1, %r76, 4;\n"
    "  mov.u32 %r77, %ctaid.y;\n"
    "  mov.u32 %r78, %ctaid.z;\n"
    "  setp.ge.u32   %p2, %r77, %r69;\n"
    "  setp.ge.u32   %p3, %r78, %r79;\n"
    "  or.pred    %p4, %p2, %p3;\n"
    "  mov.f32   %f222, 0f00000000;\n"
    "  mov.f32   %f223, 0f00000000;\n"
    "  mov.f32   %f224, 0f00000000;\n"
    "  mov.f32   %f225, 0f00000000;\n"
    "  @%p4 bra   $L__BB3_84;\n"
    "  cvta.to.global.u64   %rd29, %rd26;\n"
    "  cvta.to.global.u64   %rd30, %rd23;\n"
    "  mov.u32 %r80, %tid.x;\n"
    "  cvt.u64.u32   %rd2, %r77;\n"
    "  mul.wide.u32   %rd31, %r77, 2;\n"
    "  add.s64   %rd32, %rd30, %rd31;\n"
    "  ld.global.nc.u16   %rs1, [%rd32];\n"
    "  cvt.u32.u16   %r84, %rs1;\n"
    "  shl.b32   %r81, %r84, 16;\n"
    "  mov.b32 %f82, %r81;\n"
    "  mul.f32   %f84, %f82, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f83, %f84;\n"
    "  cvta.to.global.u64   %rd33, %rd24;\n"
    "  add.s64   %rd34, %rd33, %rd31;\n"
    "  ld.global.nc.u16   %rs2, [%rd34];\n"
    "  cvt.u32.u16   %r85, %rs2;\n"
    "  shl.b32   %r82, %r85, 16;\n"
    "  mov.b32 %f85, %r82;\n"
    "  cvta.to.global.u64   %rd35, %rd25;\n"
    "  add.s64   %rd36, %rd35, %rd31;\n"
    "  ld.global.nc.u16   %rs3, [%rd36];\n"
    "  cvt.u32.u16   %r86, %rs3;\n"
    "  shl.b32   %r83, %r86, 16;\n"
    "  mov.b32 %f86, %r83;\n"
    "  shr.u32   %r87, %r80, 4;\n"
    "  and.b32    %r6, %r87, 268435454;\n"
    "  add.s32   %r7, %r6, %r1;\n"
    "  shl.b32   %r88, %r80, 2;\n"
    "  and.b32    %r8, %r88, 124;\n"
    "  cvt.u64.u32   %rd3, %r78;\n"
    "  mul.wide.u32   %rd37, %r78, %r69;\n"
    "  add.s64   %rd38, %rd37, %rd2;\n"
    "  cvt.u64.u32   %rd4, %r71;\n"
    "  cvt.u64.u32   %rd5, %r70;\n"
    "  mul.wide.u32   %rd39, %r71, %r70;\n"
    "  mul.lo.s64   %rd40, %rd39, %rd38;\n"
    "  cvt.u64.u32   %rd41, %r8;\n"
    "  mul.wide.u32   %rd42, %r7, %r71;\n"
    "  add.s64   %rd43, %rd40, %rd41;\n"
    "  add.s64   %rd44, %rd43, %rd42;\n"
    "  shl.b64   %rd45, %rd44, 2;\n"
    "  add.s64   %rd6, %rd29, %rd45;\n"
    "  add.s32   %r89, %r7, 1;\n"
    "  mul.wide.u32   %rd46, %r89, %r71;\n"
    "  add.s64   %rd47, %rd43, %rd46;\n"
    "  shl.b64   %rd48, %rd47, 2;\n"
    "  add.s64   %rd7, %rd29, %rd48;\n"
    "  setp.ne.s32   %p5, %r75, 0;\n"
    "  mov.f32   %f218, 0f00000000;\n"
    "  mov.f32   %f179, 0f00000000;\n"
    "  mov.f32   %f180, 0f00000000;\n"
    "  mov.f32   %f219, %f218;\n"
    "  mov.f32   %f220, %f218;\n"
    "  mov.f32   %f221, %f218;\n"
    "  @%p5 bra   $L__BB3_20;\n"
    "  setp.ge.u32   %p6, %r7, %r70;\n"
    "  mov.f32   %f218, 0f00000000;\n"
    "  mov.f32   %f220, %f179;\n"
    "  mov.f32   %f221, %f180;\n"
    "  @%p6 bra   $L__BB3_11;\n"
    "  add.s32   %r90, %r8, 3;\n"
    "  setp.lt.u32   %p7, %r90, %r71;\n"
    "  @%p7 bra   $L__BB3_10;\n"
    "  bra.uni   $L__BB3_4;\n"
    "$L__BB3_10:\n"
    "  ld.global.v4.f32   {%f218, %f219, %f220, %f221}, [%rd6];\n"
    "  bra.uni   $L__BB3_11;\n"
    "$L__BB3_4:\n"
    "  setp.ge.u32   %p8, %r8, %r71;\n"
    "  mov.f32   %f219, 0f00000000;\n"
    "  mov.f32   %f218, %f219;\n"
    "  @%p8 bra   $L__BB3_6;\n"
    "  ld.global.f32   %f218, [%rd6];\n"
    "$L__BB3_6:\n"
    "  add.s32   %r91, %r8, 1;\n"
    "  setp.ge.u32   %p9, %r91, %r71;\n"
    "  @%p9 bra   $L__BB3_8;\n"
    "  ld.global.f32   %f219, [%rd6+4];\n"
    "$L__BB3_8:\n"
    "  add.s32   %r92, %r8, 2;\n"
    "  setp.ge.u32   %p10, %r92, %r71;\n"
    "  mov.f32   %f220, %f179;\n"
    "  mov.f32   %f221, %f180;\n"
    "  @%p10 bra   $L__BB3_11;\n"
    "  ld.global.f32   %f220, [%rd6+8];\n"
    "  mov.f32   %f221, %f180;\n"
    "$L__BB3_11:\n"
    "  setp.ge.u32   %p11, %r89, %r70;\n"
    "  @%p11 bra   $L__BB3_20;\n"
    "  add.s32   %r94, %r8, 3;\n"
    "  setp.lt.u32   %p12, %r94, %r71;\n"
    "  @%p12 bra   $L__BB3_19;\n"
    "  bra.uni   $L__BB3_13;\n"
    "$L__BB3_19:\n"
    "  ld.global.v4.f32   {%f222, %f223, %f224, %f225}, [%rd7];\n"
    "  bra.uni   $L__BB3_20;\n"
    "$L__BB3_13:\n"
    "  setp.ge.u32   %p13, %r8, %r71;\n"
    "  mov.f32   %f223, 0f00000000;\n"
    "  mov.f32   %f222, %f223;\n"
    "  @%p13 bra   $L__BB3_15;\n"
    "  ld.global.f32   %f222, [%rd7];\n"
    "$L__BB3_15:\n"
    "  add.s32   %r95, %r8, 1;\n"
    "  setp.ge.u32   %p14, %r95, %r71;\n"
    "  @%p14 bra   $L__BB3_17;\n"
    "  ld.global.f32   %f223, [%rd7+4];\n"
    "$L__BB3_17:\n"
    "  add.s32   %r96, %r8, 2;\n"
    "  setp.ge.u32   %p15, %r96, %r71;\n"
    "  @%p15 bra   $L__BB3_20;\n"
    "  ld.global.f32   %f224, [%rd7+8];\n"
    "$L__BB3_20:\n"
    "  mul.lo.s32   %r9, %r72, %r71;\n"
    "  mul.lo.s32   %r10, %r70, %r69;\n"
    "  cvt.u64.u32   %rd49, %r68;\n"
    "  mul.lo.s64   %rd8, %rd3, %rd49;\n"
    "  div.u32   %r97, %r69, %r72;\n"
    "  div.u32   %r98, %r77, %r97;\n"
    "  cvt.u64.u32   %rd50, %r98;\n"
    "  mul.lo.s64   %rd51, %rd50, %rd4;\n"
    "  cvt.u64.u32   %rd9, %r10;\n"
    "  add.s64   %rd10, %rd51, %rd9;\n"
    "  cvt.u64.u32   %rd52, %r9;\n"
    "  add.s64   %rd11, %rd10, %rd52;\n"
    "  setp.eq.s32   %p16, %r68, 0;\n"
    "  @%p16 bra   $L__BB3_66;\n"
    "  shl.b32   %r101, %r9, 1;\n"
    "  add.s32   %r102, %r101, %r10;\n"
    "  cvt.u64.u32   %rd12, %r102;\n"
    "  cvt.u64.u32   %rd13, %r73;\n"
    "  and.b32    %r103, %r80, 15;\n"
    "  add.s32   %r11, %r103, %r1;\n"
    "  mov.u32   %r105, _ZZ19m2_ssd_scan_prefillE4dt_s;\n"
    "  add.s32   %r12, %r105, %r88;\n"
    "  mov.u32   %r106, _ZZ19m2_ssd_scan_prefillE4dA_s;\n"
    "  add.s32   %r13, %r106, %r88;\n"
    "  cvt.u64.u32   %rd53, %r103;\n"
    "  mul.lo.s64   %rd54, %rd2, %rd5;\n"
    "  cvt.u64.u32   %rd55, %r1;\n"
    "  add.s64   %rd56, %rd54, %rd55;\n"
    "  add.s64   %rd14, %rd56, %rd53;\n"
    "  shl.b32   %r107, %r87, 6;\n"
    "  mov.u32   %r108, _ZZ19m2_ssd_scan_prefillE3x_s;\n"
    "  add.s32   %r109, %r108, %r107;\n"
    "  and.b32    %r110, %r88, 60;\n"
    "  add.s32   %r15, %r109, %r110;\n"
    "  mov.u32   %r111, -129;\n"
    "  sub.s32   %r16, %r111, %r80;\n"
    "  not.b32   %r17, %r68;\n"
    "  and.b32    %r18, %r80, 127;\n"
    "  cvt.u64.u32   %rd57, %r18;\n"
    "  add.s64   %rd15, %rd10, %rd57;\n"
    "  shr.u32   %r19, %r80, 7;\n"
    "  shl.b32   %r112, %r19, 8;\n"
    "  mov.u32   %r113, _ZZ19m2_ssd_scan_prefillE3B_s;\n"
    "  add.s32   %r114, %r113, %r112;\n"
    "  shl.b32   %r115, %r80, 1;\n"
    "  and.b32    %r116, %r115, 254;\n"
    "  add.s32   %r20, %r114, %r116;\n"
    "  add.s64   %rd16, %rd11, %rd57;\n"
    "  mov.u32   %r117, _ZZ19m2_ssd_scan_prefillE3C_s;\n"
    "  add.s32   %r118, %r117, %r112;\n"
    "  add.s32   %r21, %r118, %r116;\n"
    "  add.s32   %r22, %r80, 256;\n"
    "  shr.u32   %r23, %r22, 7;\n"
    "  shl.b32   %r119, %r23, 8;\n"
    "  add.s32   %r120, %r113, %r119;\n"
    "  add.s32   %r24, %r120, %r116;\n"
    "  add.s32   %r121, %r117, %r119;\n"
    "  add.s32   %r25, %r121, %r116;\n"
    "  add.s32   %r26, %r80, 512;\n"
    "  shr.u32   %r27, %r26, 7;\n"
    "  shl.b32   %r122, %r27, 8;\n"
    "  add.s32   %r123, %r113, %r122;\n"
    "  add.s32   %r28, %r123, %r116;\n"
    "  add.s32   %r124, %r117, %r122;\n"
    "  add.s32   %r29, %r124, %r116;\n"
    "  add.s32   %r30, %r80, 768;\n"
    "  cvta.to.global.u64   %rd17, %rd22;\n"
    "  cvta.to.global.u64   %rd18, %rd27;\n"
    "  cvt.u64.u32   %rd58, %r74;\n"
    "  add.s64   %rd19, %rd2, %rd58;\n"
    "  mov.u32   %r260, 0;\n"
    "  mov.u32   %r261, %r260;\n"
    "$L__BB3_22:\n"
    "  add.s32   %r125, %r260, %r17;\n"
    "  max.u32   %r126, %r125, -17;\n"
    "  shl.b32   %r127, %r126, 7;\n"
    "  sub.s32   %r33, %r16, %r127;\n"
    "  sub.s32   %r128, %r68, %r261;\n"
    "  min.u32   %r34, %r128, 16;\n"
    "  shl.b32   %r35, %r34, 7;\n"
    "  setp.ge.u32   %p17, %r80, %r35;\n"
    "  @%p17 bra   $L__BB3_51;\n"
    "  shr.u32   %r129, %r33, 8;\n"
    "  add.s32   %r130, %r129, 1;\n"
    "  and.b32    %r36, %r130, 3;\n"
    "  setp.eq.s32   %p18, %r36, 0;\n"
    "  mov.u32   %r265, %r80;\n"
    "  @%p18 bra   $L__BB3_36;\n"
    "  setp.lt.u32   %p19, %r18, %r71;\n"
    "  @%p19 bra   $L__BB3_26;\n"
    "  bra.uni   $L__BB3_25;\n"
    "$L__BB3_26:\n"
    "  add.s32   %r132, %r19, %r261;\n"
    "  cvt.u64.u32   %rd59, %r132;\n"
    "  add.s64   %rd60, %rd8, %rd59;\n"
    "  mul.lo.s64   %rd61, %rd60, %rd12;\n"
    "  add.s64   %rd62, %rd15, %rd61;\n"
    "  shl.b64   %rd63, %rd62, 1;\n"
    "  add.s64   %rd64, %rd1, %rd63;\n"
    "  ld.global.nc.u16   %rs5, [%rd64];\n"
    "  st.shared.u16   [%r20], %rs5;\n"
    "  add.s64   %rd65, %rd16, %rd61;\n"
    "  shl.b64   %rd66, %rd65, 1;\n"
    "  add.s64   %rd67, %rd1, %rd66;\n"
    "  ld.global.nc.u16   %rs6, [%rd67];\n"
    "  cvt.u32.u16   %r262, %rs6;\n"
    "  bra.uni   $L__BB3_27;\n"
    "$L__BB3_25:\n"
    "  mov.u32   %r262, 0;\n"
    "  mov.u16   %rs4, 0;\n"
    "  st.shared.u16   [%r20], %rs4;\n"
    "$L__BB3_27:\n"
    "  st.shared.u16   [%r21], %r262;\n"
    "  setp.eq.s32   %p20, %r36, 1;\n"
    "  mov.u32   %r265, %r22;\n"
    "  @%p20 bra   $L__BB3_36;\n"
    "  @%p19 bra   $L__BB3_30;\n"
    "  bra.uni   $L__BB3_29;\n"
    "$L__BB3_30:\n"
    "  add.s32   %r134, %r23, %r261;\n"
    "  cvt.u64.u32   %rd68, %r134;\n"
    "  add.s64   %rd69, %rd8, %rd68;\n"
    "  mul.lo.s64   %rd70, %rd69, %rd12;\n"
    "  add.s64   %rd71, %rd15, %rd70;\n"
    "  shl.b64   %rd72, %rd71, 1;\n"
    "  add.s64   %rd73, %rd1, %rd72;\n"
    "  ld.global.nc.u16   %rs8, [%rd73];\n"
    "  st.shared.u16   [%r24], %rs8;\n"
    "  add.s64   %rd74, %rd16, %rd70;\n"
    "  shl.b64   %rd75, %rd74, 1;\n"
    "  add.s64   %rd76, %rd1, %rd75;\n"
    "  ld.global.nc.u16   %rs9, [%rd76];\n"
    "  cvt.u32.u16   %r263, %rs9;\n"
    "  bra.uni   $L__BB3_31;\n"
    "$L__BB3_29:\n"
    "  mov.u32   %r263, 0;\n"
    "  mov.u16   %rs7, 0;\n"
    "  st.shared.u16   [%r24], %rs7;\n"
    "$L__BB3_31:\n"
    "  st.shared.u16   [%r25], %r263;\n"
    "  setp.eq.s32   %p22, %r36, 2;\n"
    "  mov.u32   %r265, %r26;\n"
    "  @%p22 bra   $L__BB3_36;\n"
    "  @%p19 bra   $L__BB3_34;\n"
    "  bra.uni   $L__BB3_33;\n"
    "$L__BB3_34:\n"
    "  add.s32   %r136, %r27, %r261;\n"
    "  cvt.u64.u32   %rd77, %r136;\n"
    "  add.s64   %rd78, %rd8, %rd77;\n"
    "  mul.lo.s64   %rd79, %rd78, %rd12;\n"
    "  add.s64   %rd80, %rd15, %rd79;\n"
    "  shl.b64   %rd81, %rd80, 1;\n"
    "  add.s64   %rd82, %rd1, %rd81;\n"
    "  ld.global.nc.u16   %rs11, [%rd82];\n"
    "  st.shared.u16   [%r28], %rs11;\n"
    "  add.s64   %rd83, %rd16, %rd79;\n"
    "  shl.b64   %rd84, %rd83, 1;\n"
    "  add.s64   %rd85, %rd1, %rd84;\n"
    "  ld.global.nc.u16   %rs12, [%rd85];\n"
    "  cvt.u32.u16   %r264, %rs12;\n"
    "  bra.uni   $L__BB3_35;\n"
    "$L__BB3_33:\n"
    "  mov.u32   %r264, 0;\n"
    "  mov.u16   %rs10, 0;\n"
    "  st.shared.u16   [%r28], %rs10;\n"
    "$L__BB3_35:\n"
    "  st.shared.u16   [%r29], %r264;\n"
    "  mov.u32   %r265, %r30;\n"
    "$L__BB3_36:\n"
    "  setp.lt.u32   %p24, %r33, 768;\n"
    "  @%p24 bra   $L__BB3_51;\n"
    "  and.b32    %r44, %r265, 127;\n"
    "  cvt.u64.u32   %rd86, %r44;\n"
    "  add.s64   %rd20, %rd10, %rd86;\n"
    "  add.s64   %rd21, %rd11, %rd86;\n"
    "$L__BB3_38:\n"
    "  shr.u32   %r46, %r265, 7;\n"
    "  shl.b32   %r137, %r46, 8;\n"
    "  add.s32   %r139, %r113, %r137;\n"
    "  shl.b32   %r140, %r44, 1;\n"
    "  add.s32   %r47, %r139, %r140;\n"
    "  setp.lt.u32   %p25, %r44, %r71;\n"
    "  @%p25 bra   $L__BB3_40;\n"
    "  bra.uni   $L__BB3_39;\n"
    "$L__BB3_40:\n"
    "  add.s32   %r142, %r46, %r261;\n"
    "  cvt.u64.u32   %rd87, %r142;\n"
    "  add.s64   %rd88, %rd8, %rd87;\n"
    "  mul.lo.s64   %rd89, %rd88, %rd12;\n"
    "  add.s64   %rd90, %rd20, %rd89;\n"
    "  shl.b64   %rd91, %rd90, 1;\n"
    "  add.s64   %rd92, %rd1, %rd91;\n"
    "  ld.global.nc.u16   %rs14, [%rd92];\n"
    "  st.shared.u16   [%r47], %rs14;\n"
    "  add.s64   %rd93, %rd21, %rd89;\n"
    "  shl.b64   %rd94, %rd93, 1;\n"
    "  add.s64   %rd95, %rd1, %rd94;\n"
    "  ld.global.nc.u16   %rs15, [%rd95];\n"
    "  cvt.u32.u16   %r267, %rs15;\n"
    "  bra.uni   $L__BB3_41;\n"
    "$L__BB3_39:\n"
    "  mov.u32   %r267, 0;\n"
    "  mov.u16   %rs13, 0;\n"
    "  st.shared.u16   [%r47], %rs13;\n"
    "$L__BB3_41:\n"
    "  shr.u32   %r247, %r265, 7;\n"
    "  shl.b32   %r246, %r247, 8;\n"
    "  add.s32   %r145, %r117, %r246;\n"
    "  add.s32   %r147, %r145, %r140;\n"
    "  st.shared.u16   [%r147], %r267;\n"
    "  add.s32   %r148, %r265, 256;\n"
    "  shr.u32   %r50, %r148, 7;\n"
    "  shl.b32   %r149, %r50, 8;\n"
    "  add.s32   %r151, %r113, %r149;\n"
    "  add.s32   %r51, %r151, %r140;\n"
    "  @%p25 bra   $L__BB3_43;\n"
    "  bra.uni   $L__BB3_42;\n"
    "$L__BB3_43:\n"
    "  add.s32   %r153, %r50, %r261;\n"
    "  cvt.u64.u32   %rd96, %r153;\n"
    "  add.s64   %rd97, %rd8, %rd96;\n"
    "  mul.lo.s64   %rd98, %rd97, %rd12;\n"
    "  add.s64   %rd99, %rd20, %rd98;\n"
    "  shl.b64   %rd100, %rd99, 1;\n"
    "  add.s64   %rd101, %rd1, %rd100;\n"
    "  ld.global.nc.u16   %rs17, [%rd101];\n"
    "  st.shared.u16   [%r51], %rs17;\n"
    "  add.s64   %rd102, %rd21, %rd98;\n"
    "  shl.b64   %rd103, %rd102, 1;\n"
    "  add.s64   %rd104, %rd1, %rd103;\n"
    "  ld.global.nc.u16   %rs18, [%rd104];\n"
    "  cvt.u32.u16   %r268, %rs18;\n"
    "  bra.uni   $L__BB3_44;\n"
    "$L__BB3_42:\n"
    "  mov.u32   %r268, 0;\n"
    "  mov.u16   %rs16, 0;\n"
    "  st.shared.u16   [%r51], %rs16;\n"
    "$L__BB3_44:\n"
    "  add.s32   %r253, %r265, 256;\n"
    "  shr.u32   %r252, %r253, 7;\n"
    "  shl.b32   %r251, %r252, 8;\n"
    "  add.s32   %r156, %r117, %r251;\n"
    "  add.s32   %r158, %r156, %r140;\n"
    "  st.shared.u16   [%r158], %r268;\n"
    "  add.s32   %r159, %r265, 512;\n"
    "  shr.u32   %r54, %r159, 7;\n"
    "  shl.b32   %r160, %r54, 8;\n"
    "  add.s32   %r162, %r113, %r160;\n"
    "  add.s32   %r55, %r162, %r140;\n"
    "  @%p25 bra   $L__BB3_46;\n"
    "  bra.uni   $L__BB3_45;\n"
    "$L__BB3_46:\n"
    "  add.s32   %r164, %r54, %r261;\n"
    "  cvt.u64.u32   %rd105, %r164;\n"
    "  add.s64   %rd106, %rd8, %rd105;\n"
    "  mul.lo.s64   %rd107, %rd106, %rd12;\n"
    "  add.s64   %rd108, %rd20, %rd107;\n"
    "  shl.b64   %rd109, %rd108, 1;\n"
    "  add.s64   %rd110, %rd1, %rd109;\n"
    "  ld.global.nc.u16   %rs20, [%rd110];\n"
    "  st.shared.u16   [%r55], %rs20;\n"
    "  add.s64   %rd111, %rd21, %rd107;\n"
    "  shl.b64   %rd112, %rd111, 1;\n"
    "  add.s64   %rd113, %rd1, %rd112;\n"
    "  ld.global.nc.u16   %rs21, [%rd113];\n"
    "  cvt.u32.u16   %r269, %rs21;\n"
    "  bra.uni   $L__BB3_47;\n"
    "$L__BB3_45:\n"
    "  mov.u32   %r269, 0;\n"
    "  mov.u16   %rs19, 0;\n"
    "  st.shared.u16   [%r55], %rs19;\n"
    "$L__BB3_47:\n"
    "  add.s32   %r256, %r265, 512;\n"
    "  shr.u32   %r255, %r256, 7;\n"
    "  shl.b32   %r254, %r255, 8;\n"
    "  add.s32   %r167, %r117, %r254;\n"
    "  add.s32   %r169, %r167, %r140;\n"
    "  st.shared.u16   [%r169], %r269;\n"
    "  add.s32   %r170, %r265, 768;\n"
    "  shr.u32   %r58, %r170, 7;\n"
    "  shl.b32   %r171, %r58, 8;\n"
    "  add.s32   %r173, %r113, %r171;\n"
    "  add.s32   %r59, %r173, %r140;\n"
    "  @%p25 bra   $L__BB3_49;\n"
    "  bra.uni   $L__BB3_48;\n"
    "$L__BB3_49:\n"
    "  add.s32   %r175, %r58, %r261;\n"
    "  cvt.u64.u32   %rd114, %r175;\n"
    "  add.s64   %rd115, %rd8, %rd114;\n"
    "  mul.lo.s64   %rd116, %rd115, %rd12;\n"
    "  add.s64   %rd117, %rd20, %rd116;\n"
    "  shl.b64   %rd118, %rd117, 1;\n"
    "  add.s64   %rd119, %rd1, %rd118;\n"
    "  ld.global.nc.u16   %rs23, [%rd119];\n"
    "  st.shared.u16   [%r59], %rs23;\n"
    "  add.s64   %rd120, %rd21, %rd116;\n"
    "  shl.b64   %rd121, %rd120, 1;\n"
    "  add.s64   %rd122, %rd1, %rd121;\n"
    "  ld.global.nc.u16   %rs24, [%rd122];\n"
    "  cvt.u32.u16   %r270, %rs24;\n"
    "  bra.uni   $L__BB3_50;\n"
    "$L__BB3_48:\n"
    "  mov.u32   %r270, 0;\n"
    "  mov.u16   %rs22, 0;\n"
    "  st.shared.u16   [%r59], %rs22;\n"
    "$L__BB3_50:\n"
    "  add.s32   %r259, %r265, 768;\n"
    "  shr.u32   %r258, %r259, 7;\n"
    "  shl.b32   %r257, %r258, 8;\n"
    "  sub.s32   %r250, %r68, %r261;\n"
    "  min.u32   %r249, %r250, 16;\n"
    "  shl.b32   %r248, %r249, 7;\n"
    "  add.s32   %r178, %r117, %r257;\n"
    "  add.s32   %r180, %r178, %r140;\n"
    "  st.shared.u16   [%r180], %r270;\n"
    "  add.s32   %r265, %r265, 1024;\n"
    "  setp.lt.u32   %p29, %r265, %r248;\n"
    "  @%p29 bra   $L__BB3_38;\n"
    "$L__BB3_51:\n"
    "  sub.s32   %r239, %r68, %r261;\n"
    "  min.u32   %r238, %r239, 16;\n"
    "  setp.ge.u32   %p30, %r80, %r238;\n"
    "  @%p30 bra   $L__BB3_56;\n"
    "  add.s32   %r182, %r261, %r80;\n"
    "  cvt.u64.u32   %rd123, %r182;\n"
    "  add.s64   %rd124, %rd8, %rd123;\n"
    "  mul.lo.s64   %rd125, %rd124, %rd13;\n"
    "  add.s64   %rd126, %rd19, %rd125;\n"
    "  shl.b64   %rd127, %rd126, 1;\n"
    "  add.s64   %rd128, %rd17, %rd127;\n"
    "  ld.global.nc.u16   %rs25, [%rd128];\n"
    "  cvt.u32.u16   %r183, %rs25;\n"
    "  shl.b32   %r181, %r183, 16;\n"
    "  mov.b32 %f121, %r181;\n"
    "  add.f32   %f209, %f85, %f121;\n"
    "  setp.gt.f32   %p31, %f209, 0f41A00000;\n"
    "  @%p31 bra   $L__BB3_55;\n"
    "  setp.lt.f32   %p32, %f209, 0fC1A00000;\n"
    "  mul.f32   %f123, %f209, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f209, %f123;\n"
    "  @%p32 bra   $L__BB3_55;\n"
    "  add.f32   %f125, %f209, 0f3F800000;\n"
    "  lg2.approx.ftz.f32 %f124, %f125;\n"
    "  mul.f32   %f209, %f124, 0f3F317218;\n"
    "$L__BB3_55:\n"
    "  st.shared.f32   [%r12], %f209;\n"
    "  mul.f32   %f128, %f83, %f209;\n"
    "  mul.f32   %f127, %f128, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f126, %f127;\n"
    "  st.shared.f32   [%r13], %f126;\n"
    "$L__BB3_56:\n"
    "  sub.s32   %r241, %r68, %r261;\n"
    "  min.u32   %r240, %r241, 16;\n"
    "  setp.lt.u32   %p33, %r11, %r70;\n"
    "  setp.lt.u32   %p34, %r87, %r240;\n"
    "  and.pred    %p1, %p33, %p34;\n"
    "  not.pred   %p35, %p1;\n"
    "  @%p35 bra   $L__BB3_58;\n"
    "  add.s32   %r185, %r261, %r87;\n"
    "  cvt.u64.u32   %rd129, %r185;\n"
    "  add.s64   %rd130, %rd8, %rd129;\n"
    "  mul.lo.s64   %rd131, %rd130, %rd12;\n"
    "  add.s64   %rd132, %rd14, %rd131;\n"
    "  shl.b64   %rd133, %rd132, 1;\n"
    "  add.s64   %rd134, %rd1, %rd133;\n"
    "  ld.global.nc.u16   %rs26, [%rd134];\n"
    "  cvt.u32.u16   %r186, %rs26;\n"
    "  shl.b32   %r184, %r186, 16;\n"
    "  mov.b32 %f129, %r184;\n"
    "  st.shared.f32   [%r15], %f129;\n"
    "$L__BB3_58:\n"
    "  sub.s32   %r243, %r68, %r261;\n"
    "  min.u32   %r242, %r243, 16;\n"
    "  bar.sync 0;\n"
    "  setp.eq.s32   %p36, %r242, 0;\n"
    "  @%p36 bra   $L__BB3_63;\n"
    "  mov.u32   %r271, 0;\n"
    "$L__BB3_60:\n"
    "  and.b32    %r245, %r80, 31;\n"
    "  and.b32    %r244, %r87, 268435454;\n"
    "  shl.b32   %r196, %r271, 2;\n"
    "  add.s32   %r198, %r106, %r196;\n"
    "  ld.shared.f32   %f158, [%r198];\n"
    "  shl.b32   %r199, %r271, 6;\n"
    "  add.s32   %r201, %r108, %r199;\n"
    "  shl.b32   %r202, %r244, 2;\n"
    "  add.s32   %r64, %r201, %r202;\n"
    "  ld.shared.f32   %f54, [%r64];\n"
    "  add.s32   %r204, %r105, %r196;\n"
    "  ld.shared.f32   %f159, [%r204];\n"
    "  mul.f32   %f160, %f159, %f54;\n"
    "  ld.shared.f32   %f55, [%r64+4];\n"
    "  mul.f32   %f161, %f159, %f55;\n"
    "  shl.b32   %r205, %r271, 8;\n"
    "  add.s32   %r207, %r113, %r205;\n"
    "  shl.b32   %r208, %r8, 1;\n"
    "  add.s32   %r209, %r207, %r208;\n"
    "  ld.shared.v2.u32   {%r210, %r211}, [%r209];\n"
    "  add.s32   %r215, %r117, %r205;\n"
    "  add.s32   %r216, %r215, %r208;\n"
    "  ld.shared.v2.u32   {%r217, %r218}, [%r216];\n"
    "  shl.b32   %r188, %r210, 16;\n"
    "  mov.b32 %f130, %r188;\n"
    "  and.b32    %r189, %r210, -65536;\n"
    "  mov.b32 %f131, %r189;\n"
    "  shl.b32   %r190, %r211, 16;\n"
    "  mov.b32 %f132, %r190;\n"
    "  and.b32    %r191, %r211, -65536;\n"
    "  mov.b32 %f133, %r191;\n"
    "  shl.b32   %r192, %r217, 16;\n"
    "  mov.b32 %f134, %r192;\n"
    "  and.b32    %r193, %r217, -65536;\n"
    "  mov.b32 %f135, %r193;\n"
    "  shl.b32   %r194, %r218, 16;\n"
    "  mov.b32 %f136, %r194;\n"
    "  and.b32    %r195, %r218, -65536;\n"
    "  mov.b32 %f137, %r195;\n"
    "  mul.f32   %f162, %f160, %f130;\n"
    "  fma.rn.f32   %f218, %f218, %f158, %f162;\n"
    "  mul.f32   %f163, %f160, %f131;\n"
    "  fma.rn.f32   %f219, %f219, %f158, %f163;\n"
    "  mul.f32   %f164, %f160, %f132;\n"
    "  fma.rn.f32   %f220, %f220, %f158, %f164;\n"
    "  mul.f32   %f165, %f160, %f133;\n"
    "  fma.rn.f32   %f221, %f221, %f158, %f165;\n"
    "  mul.f32   %f166, %f219, %f135;\n"
    "  fma.rn.f32   %f167, %f218, %f134, %f166;\n"
    "  fma.rn.f32   %f168, %f220, %f136, %f167;\n"
    "  fma.rn.f32   %f139, %f221, %f137, %f168;\n"
    "  shfl.sync.bfly.b32 %f138, %f139, 16, 31, -1;\n"
    "  add.f32   %f141, %f138, %f139;\n"
    "  shfl.sync.bfly.b32 %f140, %f141, 8, 31, -1;\n"
    "  add.f32   %f143, %f140, %f141;\n"
    "  shfl.sync.bfly.b32 %f142, %f143, 4, 31, -1;\n"
    "  add.f32   %f145, %f142, %f143;\n"
    "  shfl.sync.bfly.b32 %f144, %f145, 2, 31, -1;\n"
    "  add.f32   %f147, %f144, %f145;\n"
    "  shfl.sync.bfly.b32 %f146, %f147, 1, 31, -1;\n"
    "  add.f32   %f60, %f146, %f147;\n"
    "  mul.f32   %f169, %f161, %f130;\n"
    "  fma.rn.f32   %f222, %f222, %f158, %f169;\n"
    "  mul.f32   %f170, %f161, %f131;\n"
    "  fma.rn.f32   %f223, %f223, %f158, %f170;\n"
    "  mul.f32   %f171, %f161, %f132;\n"
    "  fma.rn.f32   %f224, %f224, %f158, %f171;\n"
    "  mul.f32   %f172, %f161, %f133;\n"
    "  fma.rn.f32   %f225, %f225, %f158, %f172;\n"
    "  mul.f32   %f173, %f223, %f135;\n"
    "  fma.rn.f32   %f174, %f222, %f134, %f173;\n"
    "  fma.rn.f32   %f175, %f224, %f136, %f174;\n"
    "  fma.rn.f32   %f149, %f225, %f137, %f175;\n"
    "  shfl.sync.bfly.b32 %f148, %f149, 16, 31, -1;\n"
    "  add.f32   %f151, %f149, %f148;\n"
    "  shfl.sync.bfly.b32 %f150, %f151, 8, 31, -1;\n"
    "  add.f32   %f153, %f151, %f150;\n"
    "  shfl.sync.bfly.b32 %f152, %f153, 4, 31, -1;\n"
    "  add.f32   %f155, %f153, %f152;\n"
    "  shfl.sync.bfly.b32 %f154, %f155, 2, 31, -1;\n"
    "  add.f32   %f157, %f155, %f154;\n"
    "  shfl.sync.bfly.b32 %f156, %f157, 1, 31, -1;\n"
    "  add.f32   %f65, %f157, %f156;\n"
    "  bar.warp.sync  0xFFFFFFFF;\n"
    "  setp.ne.s32   %p37, %r245, 0;\n"
    "  @%p37 bra   $L__BB3_62;\n"
    "  fma.rn.f32   %f176, %f86, %f54, %f60;\n"
    "  st.shared.f32   [%r64], %f176;\n"
    "  fma.rn.f32   %f177, %f86, %f55, %f65;\n"
    "  st.shared.f32   [%r64+4], %f177;\n"
    "$L__BB3_62:\n"
    "  sub.s32   %r230, %r68, %r261;\n"
    "  min.u32   %r229, %r230, 16;\n"
    "  add.s32   %r271, %r271, 1;\n"
    "  setp.lt.u32   %p38, %r271, %r229;\n"
    "  @%p38 bra   $L__BB3_60;\n"
    "$L__BB3_63:\n"
    "  bar.sync 0;\n"
    "  @%p35 bra   $L__BB3_65;\n"
    "  ld.shared.f32   %f178, [%r15];\n"
    "  cvt.rn.bf16.f32 %rs27, %f178;\n"
    "  add.s32   %r221, %r261, %r87;\n"
    "  cvt.u64.u32   %rd135, %r221;\n"
    "  add.s64   %rd136, %rd8, %rd135;\n"
    "  mul.lo.s64   %rd137, %rd136, %rd9;\n"
    "  add.s64   %rd138, %rd14, %rd137;\n"
    "  shl.b64   %rd139, %rd138, 1;\n"
    "  add.s64   %rd140, %rd18, %rd139;\n"
    "  st.global.u16   [%rd140], %rs27;\n"
    "$L__BB3_65:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r261, %r261, 16;\n"
    "  setp.lt.u32   %p40, %r261, %r68;\n"
    "  add.s32   %r260, %r260, 16;\n"
    "  @%p40 bra   $L__BB3_22;\n"
    "$L__BB3_66:\n"
    "  shl.b32   %r233, %r76, 4;\n"
    "  and.b32    %r232, %r87, 268435454;\n"
    "  add.s32   %r231, %r232, %r233;\n"
    "  setp.ge.u32   %p41, %r231, %r70;\n"
    "  @%p41 bra   $L__BB3_75;\n"
    "  add.s32   %r222, %r8, 3;\n"
    "  setp.lt.u32   %p42, %r222, %r71;\n"
    "  @%p42 bra   $L__BB3_74;\n"
    "  bra.uni   $L__BB3_68;\n"
    "$L__BB3_74:\n"
    "  st.global.v4.f32   [%rd6], {%f218, %f219, %f220, %f221};\n"
    "  bra.uni   $L__BB3_75;\n"
    "$L__BB3_68:\n"
    "  setp.ge.u32   %p43, %r8, %r71;\n"
    "  @%p43 bra   $L__BB3_70;\n"
    "  st.global.f32   [%rd6], %f218;\n"
    "$L__BB3_70:\n"
    "  add.s32   %r223, %r8, 1;\n"
    "  setp.ge.u32   %p44, %r223, %r71;\n"
    "  @%p44 bra   $L__BB3_72;\n"
    "  st.global.f32   [%rd6+4], %f219;\n"
    "$L__BB3_72:\n"
    "  add.s32   %r224, %r8, 2;\n"
    "  setp.ge.u32   %p45, %r224, %r71;\n"
    "  @%p45 bra   $L__BB3_75;\n"
    "  st.global.f32   [%rd6+8], %f220;\n"
    "$L__BB3_75:\n"
    "  shl.b32   %r237, %r76, 4;\n"
    "  and.b32    %r236, %r87, 268435454;\n"
    "  add.s32   %r235, %r236, %r237;\n"
    "  add.s32   %r234, %r235, 1;\n"
    "  setp.ge.u32   %p46, %r234, %r70;\n"
    "  @%p46 bra   $L__BB3_84;\n"
    "  add.s32   %r226, %r8, 3;\n"
    "  setp.lt.u32   %p47, %r226, %r71;\n"
    "  @%p47 bra   $L__BB3_83;\n"
    "  bra.uni   $L__BB3_77;\n"
    "$L__BB3_83:\n"
    "  st.global.v4.f32   [%rd7], {%f222, %f223, %f224, %f225};\n"
    "  bra.uni   $L__BB3_84;\n"
    "$L__BB3_77:\n"
    "  setp.ge.u32   %p48, %r8, %r71;\n"
    "  @%p48 bra   $L__BB3_79;\n"
    "  st.global.f32   [%rd7], %f222;\n"
    "$L__BB3_79:\n"
    "  add.s32   %r227, %r8, 1;\n"
    "  setp.ge.u32   %p49, %r227, %r71;\n"
    "  @%p49 bra   $L__BB3_81;\n"
    "  st.global.f32   [%rd7+4], %f223;\n"
    "$L__BB3_81:\n"
    "  add.s32   %r228, %r8, 2;\n"
    "  setp.ge.u32   %p50, %r228, %r71;\n"
    "  @%p50 bra   $L__BB3_84;\n"
    "  st.global.f32   [%rd7+8], %f224;\n"
    "$L__BB3_84:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_group_rmsnorm_gated(\n"
    "  .param .u64 m2_group_rmsnorm_gated_param_0,\n"
    "  .param .u64 m2_group_rmsnorm_gated_param_1,\n"
    "  .param .u64 m2_group_rmsnorm_gated_param_2,\n"
    "  .param .u64 m2_group_rmsnorm_gated_param_3,\n"
    "  .param .u32 m2_group_rmsnorm_gated_param_4,\n"
    "  .param .u32 m2_group_rmsnorm_gated_param_5,\n"
    "  .param .u32 m2_group_rmsnorm_gated_param_6,\n"
    "  .param .u32 m2_group_rmsnorm_gated_param_7,\n"
    "  .param .u32 m2_group_rmsnorm_gated_param_8,\n"
    "  .param .f32 m2_group_rmsnorm_gated_param_9\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<17>;\n"
    "  .reg .b16   %rs<11>;\n"
    "  .reg .f32   %f<96>;\n"
    "  .reg .b32   %r<60>;\n"
    "  .reg .b64   %rd<55>;\n"
    "  .shared .align 4 .b8 _ZZ22m2_group_rmsnorm_gatedE6u_smem[8192];\n"
    "  .shared .align 4 .b8 _ZZ22m2_group_rmsnorm_gatedE4w_ss[32];\n"
    "  ld.param.u64   %rd9, [m2_group_rmsnorm_gated_param_0];\n"
    "  ld.param.u64   %rd10, [m2_group_rmsnorm_gated_param_1];\n"
    "  ld.param.u64   %rd11, [m2_group_rmsnorm_gated_param_2];\n"
    "  ld.param.u64   %rd12, [m2_group_rmsnorm_gated_param_3];\n"
    "  ld.param.u32   %r24, [m2_group_rmsnorm_gated_param_4];\n"
    "  ld.param.u32   %r19, [m2_group_rmsnorm_gated_param_5];\n"
    "  ld.param.u32   %r20, [m2_group_rmsnorm_gated_param_6];\n"
    "  ld.param.u32   %r21, [m2_group_rmsnorm_gated_param_7];\n"
    "  ld.param.u32   %r22, [m2_group_rmsnorm_gated_param_8];\n"
    "  ld.param.f32   %f20, [m2_group_rmsnorm_gated_param_9];\n"
    "  mov.u32 %r23, %ctaid.x;\n"
    "  div.u32   %r2, %r23, %r20;\n"
    "  setp.ge.u32   %p1, %r2, %r24;\n"
    "  @%p1 bra   $L__BB4_25;\n"
    "  mov.u32 %r57, %tid.x;\n"
    "  div.u32   %r4, %r19, %r20;\n"
    "  rem.u32   %r26, %r23, %r20;\n"
    "  mul.lo.s32   %r27, %r4, %r26;\n"
    "  mul.wide.u32   %rd13, %r2, %r19;\n"
    "  cvt.u64.u32   %rd1, %r27;\n"
    "  add.s64   %rd2, %rd13, %rd1;\n"
    "  mul.wide.u32   %rd14, %r2, %r21;\n"
    "  cvt.u64.u32   %rd15, %r22;\n"
    "  add.s64   %rd16, %rd14, %rd15;\n"
    "  add.s64   %rd3, %rd16, %rd1;\n"
    "  setp.lt.u32   %p2, %r4, 2049;\n"
    "  mov.f32   %f94, 0f00000000;\n"
    "  @%p2 bra   $L__BB4_7;\n"
    "  bra.uni   $L__BB4_2;\n"
    "$L__BB4_7:\n"
    "  setp.ge.u32   %p6, %r57, %r4;\n"
    "  @%p6 bra   $L__BB4_12;\n"
    "  shl.b32   %r32, %r57, 2;\n"
    "  mov.u32   %r33, _ZZ22m2_group_rmsnorm_gatedE6u_smem;\n"
    "  add.s32   %r55, %r33, %r32;\n"
    "  mov.f32   %f32, 0f00000000;\n"
    "  cvta.to.global.u64   %rd28, %rd9;\n"
    "  cvta.to.global.u64   %rd32, %rd10;\n"
    "  mov.u32   %r56, %r57;\n"
    "  mov.f32   %f94, %f32;\n"
    "$L__BB4_9:\n"
    "  cvt.u64.u32   %rd26, %r56;\n"
    "  add.s64   %rd27, %rd2, %rd26;\n"
    "  shl.b64   %rd29, %rd27, 1;\n"
    "  add.s64   %rd30, %rd28, %rd29;\n"
    "  ld.global.nc.u16   %rs3, [%rd30];\n"
    "  cvt.u32.u16   %r36, %rs3;\n"
    "  shl.b32   %r34, %r36, 16;\n"
    "  mov.b32 %f33, %r34;\n"
    "  add.s64   %rd31, %rd3, %rd26;\n"
    "  shl.b64   %rd33, %rd31, 1;\n"
    "  add.s64   %rd34, %rd32, %rd33;\n"
    "  ld.global.nc.u16   %rs4, [%rd34];\n"
    "  cvt.u32.u16   %r37, %rs4;\n"
    "  shl.b32   %r35, %r37, 16;\n"
    "  mov.b32 %f34, %r35;\n"
    "  setp.lt.f32   %p7, %f34, 0fC2A00000;\n"
    "  mov.f32   %f93, %f32;\n"
    "  @%p7 bra   $L__BB4_11;\n"
    "  mul.f32   %f37, %f34, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f36, %f37;\n"
    "  add.f32   %f39, %f36, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f38, %f39;\n"
    "  mul.f32   %f93, %f34, %f38;\n"
    "$L__BB4_11:\n"
    "  mul.f32   %f40, %f33, %f93;\n"
    "  st.shared.f32   [%r55], %f40;\n"
    "  fma.rn.f32   %f94, %f40, %f40, %f94;\n"
    "  add.s32   %r55, %r55, 1024;\n"
    "  add.s32   %r56, %r56, 256;\n"
    "  setp.lt.u32   %p8, %r56, %r4;\n"
    "  @%p8 bra   $L__BB4_9;\n"
    "  bra.uni   $L__BB4_12;\n"
    "$L__BB4_2:\n"
    "  setp.ge.u32   %p3, %r57, %r4;\n"
    "  @%p3 bra   $L__BB4_12;\n"
    "  mov.f32   %f22, 0f00000000;\n"
    "  cvta.to.global.u64   %rd19, %rd9;\n"
    "  cvta.to.global.u64   %rd23, %rd10;\n"
    "  mov.u32   %r54, %r57;\n"
    "  mov.f32   %f94, %f22;\n"
    "$L__BB4_4:\n"
    "  cvt.u64.u32   %rd17, %r54;\n"
    "  add.s64   %rd18, %rd2, %rd17;\n"
    "  shl.b64   %rd20, %rd18, 1;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  ld.global.nc.u16   %rs1, [%rd21];\n"
    "  cvt.u32.u16   %r30, %rs1;\n"
    "  shl.b32   %r28, %r30, 16;\n"
    "  mov.b32 %f23, %r28;\n"
    "  add.s64   %rd22, %rd3, %rd17;\n"
    "  shl.b64   %rd24, %rd22, 1;\n"
    "  add.s64   %rd25, %rd23, %rd24;\n"
    "  ld.global.nc.u16   %rs2, [%rd25];\n"
    "  cvt.u32.u16   %r31, %rs2;\n"
    "  shl.b32   %r29, %r31, 16;\n"
    "  mov.b32 %f24, %r29;\n"
    "  setp.lt.f32   %p4, %f24, 0fC2A00000;\n"
    "  mov.f32   %f91, %f22;\n"
    "  @%p4 bra   $L__BB4_6;\n"
    "  mul.f32   %f27, %f24, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f26, %f27;\n"
    "  add.f32   %f29, %f26, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f28, %f29;\n"
    "  mul.f32   %f91, %f24, %f28;\n"
    "$L__BB4_6:\n"
    "  mul.f32   %f30, %f23, %f91;\n"
    "  fma.rn.f32   %f94, %f30, %f30, %f94;\n"
    "  add.s32   %r54, %r54, 256;\n"
    "  setp.lt.u32   %p5, %r54, %r4;\n"
    "  @%p5 bra   $L__BB4_4;\n"
    "$L__BB4_12:\n"
    "  shfl.sync.bfly.b32 %f41, %f94, 16, 31, -1;\n"
    "  add.f32   %f44, %f94, %f41;\n"
    "  shfl.sync.bfly.b32 %f43, %f44, 8, 31, -1;\n"
    "  add.f32   %f46, %f44, %f43;\n"
    "  shfl.sync.bfly.b32 %f45, %f46, 4, 31, -1;\n"
    "  add.f32   %f48, %f46, %f45;\n"
    "  shfl.sync.bfly.b32 %f47, %f48, 2, 31, -1;\n"
    "  add.f32   %f50, %f48, %f47;\n"
    "  shfl.sync.bfly.b32 %f49, %f50, 1, 31, -1;\n"
    "  add.f32   %f14, %f50, %f49;\n"
    "  and.b32    %r38, %r57, 31;\n"
    "  setp.ne.s32   %p9, %r38, 0;\n"
    "  @%p9 bra   $L__BB4_14;\n"
    "  shr.u32   %r39, %r57, 3;\n"
    "  and.b32    %r40, %r39, 536870908;\n"
    "  mov.u32   %r41, _ZZ22m2_group_rmsnorm_gatedE4w_ss;\n"
    "  add.s32   %r42, %r41, %r40;\n"
    "  st.shared.f32   [%r42], %f14;\n"
    "$L__BB4_14:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p10, %r57, 0;\n"
    "  @%p10 bra   $L__BB4_16;\n"
    "  ld.shared.f32   %f53, [_ZZ22m2_group_rmsnorm_gatedE4w_ss];\n"
    "  ld.shared.f32   %f54, [_ZZ22m2_group_rmsnorm_gatedE4w_ss+4];\n"
    "  add.f32   %f55, %f53, %f54;\n"
    "  ld.shared.f32   %f56, [_ZZ22m2_group_rmsnorm_gatedE4w_ss+8];\n"
    "  add.f32   %f57, %f55, %f56;\n"
    "  ld.shared.f32   %f58, [_ZZ22m2_group_rmsnorm_gatedE4w_ss+12];\n"
    "  add.f32   %f59, %f57, %f58;\n"
    "  ld.shared.f32   %f60, [_ZZ22m2_group_rmsnorm_gatedE4w_ss+16];\n"
    "  add.f32   %f61, %f59, %f60;\n"
    "  ld.shared.f32   %f62, [_ZZ22m2_group_rmsnorm_gatedE4w_ss+20];\n"
    "  add.f32   %f63, %f61, %f62;\n"
    "  ld.shared.f32   %f64, [_ZZ22m2_group_rmsnorm_gatedE4w_ss+24];\n"
    "  add.f32   %f65, %f63, %f64;\n"
    "  ld.shared.f32   %f66, [_ZZ22m2_group_rmsnorm_gatedE4w_ss+28];\n"
    "  add.f32   %f67, %f65, %f66;\n"
    "  cvt.rn.f32.u32   %f68, %r4;\n"
    "  div.rn.f32   %f69, %f67, %f68;\n"
    "  add.f32   %f52, %f69, %f20;\n"
    "  rsqrt.approx.ftz.f32 %f51, %f52;\n"
    "  mul.f32   %f70, %f52, 0fBF000000;\n"
    "  mul.f32   %f71, %f51, %f70;\n"
    "  fma.rn.f32   %f72, %f51, %f71, 0f3FC00000;\n"
    "  mul.f32   %f73, %f51, %f72;\n"
    "  st.shared.f32   [_ZZ22m2_group_rmsnorm_gatedE4w_ss], %f73;\n"
    "$L__BB4_16:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f15, [_ZZ22m2_group_rmsnorm_gatedE4w_ss];\n"
    "  @%p2 bra   $L__BB4_22;\n"
    "  bra.uni   $L__BB4_17;\n"
    "$L__BB4_22:\n"
    "  setp.ge.u32   %p15, %r57, %r4;\n"
    "  @%p15 bra   $L__BB4_25;\n"
    "  shl.b32   %r50, %r57, 2;\n"
    "  mov.u32   %r51, _ZZ22m2_group_rmsnorm_gatedE6u_smem;\n"
    "  add.s32   %r58, %r51, %r50;\n"
    "  cvta.to.global.u64   %rd7, %rd11;\n"
    "  cvta.to.global.u64   %rd8, %rd12;\n"
    "$L__BB4_24:\n"
    "  ld.shared.f32   %f87, [%r58];\n"
    "  mul.f32   %f88, %f15, %f87;\n"
    "  cvt.u64.u32   %rd48, %r57;\n"
    "  add.s64   %rd49, %rd48, %rd1;\n"
    "  shl.b64   %rd50, %rd49, 1;\n"
    "  add.s64   %rd51, %rd7, %rd50;\n"
    "  ld.global.nc.u16   %rs10, [%rd51];\n"
    "  cvt.u32.u16   %r53, %rs10;\n"
    "  shl.b32   %r52, %r53, 16;\n"
    "  mov.b32 %f85, %r52;\n"
    "  mul.f32   %f86, %f88, %f85;\n"
    "  cvt.rn.bf16.f32 %rs9, %f86;\n"
    "  add.s64   %rd52, %rd2, %rd48;\n"
    "  shl.b64   %rd53, %rd52, 1;\n"
    "  add.s64   %rd54, %rd8, %rd53;\n"
    "  st.global.u16   [%rd54], %rs9;\n"
    "  add.s32   %r58, %r58, 1024;\n"
    "  add.s32   %r57, %r57, 256;\n"
    "  setp.lt.u32   %p16, %r57, %r4;\n"
    "  @%p16 bra   $L__BB4_24;\n"
    "  bra.uni   $L__BB4_25;\n"
    "$L__BB4_17:\n"
    "  setp.ge.u32   %p12, %r57, %r4;\n"
    "  @%p12 bra   $L__BB4_25;\n"
    "  cvta.to.global.u64   %rd4, %rd12;\n"
    "  cvta.to.global.u64   %rd35, %rd9;\n"
    "  cvta.to.global.u64   %rd39, %rd10;\n"
    "$L__BB4_19:\n"
    "  cvt.u64.u32   %rd5, %r57;\n"
    "  add.s64   %rd6, %rd2, %rd5;\n"
    "  shl.b64   %rd36, %rd6, 1;\n"
    "  add.s64   %rd37, %rd35, %rd36;\n"
    "  ld.global.nc.u16   %rs5, [%rd37];\n"
    "  cvt.u32.u16   %r45, %rs5;\n"
    "  shl.b32   %r43, %r45, 16;\n"
    "  mov.b32 %f74, %r43;\n"
    "  add.s64   %rd38, %rd3, %rd5;\n"
    "  shl.b64   %rd40, %rd38, 1;\n"
    "  add.s64   %rd41, %rd39, %rd40;\n"
    "  ld.global.nc.u16   %rs6, [%rd41];\n"
    "  cvt.u32.u16   %r46, %rs6;\n"
    "  shl.b32   %r44, %r46, 16;\n"
    "  mov.b32 %f75, %r44;\n"
    "  setp.lt.f32   %p13, %f75, 0fC2A00000;\n"
    "  mov.f32   %f95, 0f00000000;\n"
    "  @%p13 bra   $L__BB4_21;\n"
    "  mul.f32   %f78, %f75, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f77, %f78;\n"
    "  add.f32   %f80, %f77, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f79, %f80;\n"
    "  mul.f32   %f95, %f75, %f79;\n"
    "$L__BB4_21:\n"
    "  mul.f32   %f83, %f74, %f95;\n"
    "  mul.f32   %f84, %f15, %f83;\n"
    "  cvta.to.global.u64   %rd42, %rd11;\n"
    "  add.s64   %rd43, %rd5, %rd1;\n"
    "  shl.b64   %rd44, %rd43, 1;\n"
    "  add.s64   %rd45, %rd42, %rd44;\n"
    "  ld.global.nc.u16   %rs8, [%rd45];\n"
    "  cvt.u32.u16   %r48, %rs8;\n"
    "  shl.b32   %r47, %r48, 16;\n"
    "  mov.b32 %f81, %r47;\n"
    "  mul.f32   %f82, %f84, %f81;\n"
    "  cvt.rn.bf16.f32 %rs7, %f82;\n"
    "  add.s64   %rd47, %rd4, %rd36;\n"
    "  st.global.u16   [%rd47], %rs7;\n"
    "  cvt.u32.u64   %r49, %rd5;\n"
    "  add.s32   %r57, %r49, 256;\n"
    "  setp.lt.u32   %p14, %r57, %r4;\n"
    "  @%p14 bra   $L__BB4_19;\n"
    "$L__BB4_25:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_ssd_step_direct(\n"
    "  .param .u64 m2_ssd_step_direct_param_0,\n"
    "  .param .u64 m2_ssd_step_direct_param_1,\n"
    "  .param .u64 m2_ssd_step_direct_param_2,\n"
    "  .param .u64 m2_ssd_step_direct_param_3,\n"
    "  .param .u64 m2_ssd_step_direct_param_4,\n"
    "  .param .u64 m2_ssd_step_direct_param_5,\n"
    "  .param .u64 m2_ssd_step_direct_param_6,\n"
    "  .param .u64 m2_ssd_step_direct_param_7,\n"
    "  .param .u32 m2_ssd_step_direct_param_8,\n"
    "  .param .u32 m2_ssd_step_direct_param_9,\n"
    "  .param .u32 m2_ssd_step_direct_param_10,\n"
    "  .param .u32 m2_ssd_step_direct_param_11,\n"
    "  .param .u32 m2_ssd_step_direct_param_12,\n"
    "  .param .u32 m2_ssd_step_direct_param_13,\n"
    "  .param .u32 m2_ssd_step_direct_param_14,\n"
    "  .param .u32 m2_ssd_step_direct_param_15,\n"
    "  .param .f32 m2_ssd_step_direct_param_16\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<18>;\n"
    "  .reg .b16   %rs<14>;\n"
    "  .reg .f32   %f<148>;\n"
    "  .reg .b32   %r<93>;\n"
    "  .reg .b64   %rd<77>;\n"
    "  .shared .align 2 .b8 _ZZ18m2_ssd_step_directE3B_s[256];\n"
    "  .shared .align 2 .b8 _ZZ18m2_ssd_step_directE3C_s[256];\n"
    "  .shared .align 4 .b8 _ZZ18m2_ssd_step_directE6u_smem[8192];\n"
    "  .shared .align 4 .b8 _ZZ18m2_ssd_step_directE4w_ss[32];\n"
    "  ld.param.u64   %rd28, [m2_ssd_step_direct_param_0];\n"
    "  ld.param.u64   %rd29, [m2_ssd_step_direct_param_1];\n"
    "  ld.param.u64   %rd22, [m2_ssd_step_direct_param_2];\n"
    "  ld.param.u64   %rd23, [m2_ssd_step_direct_param_3];\n"
    "  ld.param.u64   %rd24, [m2_ssd_step_direct_param_4];\n"
    "  ld.param.u64   %rd26, [m2_ssd_step_direct_param_6];\n"
    "  ld.param.u32   %r29, [m2_ssd_step_direct_param_8];\n"
    "  ld.param.u32   %r21, [m2_ssd_step_direct_param_9];\n"
    "  ld.param.u32   %r22, [m2_ssd_step_direct_param_10];\n"
    "  ld.param.u32   %r23, [m2_ssd_step_direct_param_11];\n"
    "  ld.param.u32   %r24, [m2_ssd_step_direct_param_12];\n"
    "  ld.param.u32   %r25, [m2_ssd_step_direct_param_13];\n"
    "  ld.param.u32   %r26, [m2_ssd_step_direct_param_14];\n"
    "  ld.param.u32   %r27, [m2_ssd_step_direct_param_15];\n"
    "  cvta.to.global.u64   %rd1, %rd29;\n"
    "  cvta.to.global.u64   %rd2, %rd28;\n"
    "  mov.u32 %r28, %ctaid.x;\n"
    "  div.u32   %r1, %r28, %r24;\n"
    "  mul.lo.s32   %r30, %r1, %r24;\n"
    "  sub.s32   %r2, %r28, %r30;\n"
    "  setp.ge.u32   %p1, %r1, %r29;\n"
    "  @%p1 bra   $L__BB5_31;\n"
    "  mov.u32 %r92, %tid.x;\n"
    "  shr.u32   %r91, %r92, 5;\n"
    "  and.b32    %r5, %r92, 31;\n"
    "  div.u32   %r6, %r21, %r24;\n"
    "  mul.lo.s32   %r7, %r6, %r22;\n"
    "  mul.lo.s32   %r8, %r24, %r23;\n"
    "  shl.b32   %r32, %r8, 1;\n"
    "  mul.lo.s32   %r9, %r22, %r21;\n"
    "  add.s32   %r33, %r32, %r9;\n"
    "  cvt.u64.u32   %rd3, %r1;\n"
    "  mul.wide.u32   %rd4, %r1, %r33;\n"
    "  setp.gt.u32   %p2, %r92, 127;\n"
    "  @%p2 bra   $L__BB5_6;\n"
    "  setp.lt.u32   %p3, %r92, %r23;\n"
    "  shl.b32   %r34, %r92, 1;\n"
    "  mov.u32   %r35, _ZZ18m2_ssd_step_directE3B_s;\n"
    "  add.s32   %r10, %r35, %r34;\n"
    "  @%p3 bra   $L__BB5_4;\n"
    "  bra.uni   $L__BB5_3;\n"
    "$L__BB5_4:\n"
    "  cvt.u64.u32   %rd30, %r9;\n"
    "  add.s64   %rd31, %rd4, %rd30;\n"
    "  mul.wide.u32   %rd32, %r2, %r23;\n"
    "  add.s64   %rd33, %rd31, %rd32;\n"
    "  cvt.u64.u32   %rd34, %r92;\n"
    "  add.s64   %rd35, %rd33, %rd34;\n"
    "  shl.b64   %rd36, %rd35, 1;\n"
    "  add.s64   %rd37, %rd2, %rd36;\n"
    "  ld.global.nc.u16   %rs4, [%rd37];\n"
    "  st.shared.u16   [%r10], %rs4;\n"
    "  mul.wide.u32   %rd38, %r8, 2;\n"
    "  add.s64   %rd39, %rd37, %rd38;\n"
    "  ld.global.nc.u16   %rs13, [%rd39];\n"
    "  bra.uni   $L__BB5_5;\n"
    "$L__BB5_3:\n"
    "  mov.u16   %rs13, 0;\n"
    "  st.shared.u16   [%r10], %rs13;\n"
    "$L__BB5_5:\n"
    "  mov.u32   %r37, _ZZ18m2_ssd_step_directE3C_s;\n"
    "  add.s32   %r38, %r37, %r34;\n"
    "  st.shared.u16   [%r38], %rs13;\n"
    "$L__BB5_6:\n"
    "  bar.sync 0;\n"
    "  shl.b32   %r11, %r5, 2;\n"
    "  shl.b32   %r47, %r5, 3;\n"
    "  mov.u32   %r48, _ZZ18m2_ssd_step_directE3B_s;\n"
    "  add.s32   %r49, %r48, %r47;\n"
    "  ld.shared.v2.u32   {%r50, %r51}, [%r49];\n"
    "  mov.u32   %r54, _ZZ18m2_ssd_step_directE3C_s;\n"
    "  add.s32   %r55, %r54, %r47;\n"
    "  ld.shared.v2.u32   {%r56, %r57}, [%r55];\n"
    "  shl.b32   %r39, %r50, 16;\n"
    "  mov.b32 %f41, %r39;\n"
    "  and.b32    %r40, %r50, -65536;\n"
    "  mov.b32 %f42, %r40;\n"
    "  shl.b32   %r41, %r51, 16;\n"
    "  mov.b32 %f43, %r41;\n"
    "  and.b32    %r42, %r51, -65536;\n"
    "  mov.b32 %f44, %r42;\n"
    "  shl.b32   %r43, %r56, 16;\n"
    "  mov.b32 %f45, %r43;\n"
    "  and.b32    %r44, %r56, -65536;\n"
    "  mov.b32 %f46, %r44;\n"
    "  shl.b32   %r45, %r57, 16;\n"
    "  mov.b32 %f47, %r45;\n"
    "  and.b32    %r46, %r57, -65536;\n"
    "  mov.b32 %f48, %r46;\n"
    "  mul.lo.s32   %r12, %r7, %r2;\n"
    "  mul.lo.s32   %r13, %r6, %r2;\n"
    "  setp.ge.u32   %p4, %r91, %r7;\n"
    "  mov.f32   %f146, 0f00000000;\n"
    "  @%p4 bra   $L__BB5_24;\n"
    "  cvt.u64.u32   %rd40, %r25;\n"
    "  mul.lo.s64   %rd41, %rd3, %rd40;\n"
    "  cvt.u64.u32   %rd42, %r27;\n"
    "  add.s64   %rd5, %rd41, %rd42;\n"
    "  cvt.u64.u32   %rd43, %r21;\n"
    "  mul.lo.s64   %rd6, %rd3, %rd43;\n"
    "  cvt.u64.u32   %rd7, %r22;\n"
    "  cvt.u64.u32   %rd8, %r23;\n"
    "  cvt.u64.u32   %rd9, %r11;\n"
    "  add.s32   %r14, %r11, 3;\n"
    "  cvt.u64.u32   %rd44, %r26;\n"
    "  add.s64   %rd10, %rd41, %rd44;\n"
    "  add.s32   %r15, %r11, 1;\n"
    "  add.s32   %r16, %r11, 2;\n"
    "  cvta.to.global.u64   %rd11, %rd22;\n"
    "  cvta.to.global.u64   %rd12, %rd23;\n"
    "  cvta.to.global.u64   %rd13, %rd26;\n"
    "  cvta.to.global.u64   %rd14, %rd24;\n"
    "  mov.f32   %f146, 0f00000000;\n"
    "$L__BB5_8:\n"
    "  div.u32   %r63, %r91, %r22;\n"
    "  add.s32   %r64, %r63, %r13;\n"
    "  cvt.u64.u32   %rd15, %r64;\n"
    "  mul.wide.u32   %rd45, %r64, 2;\n"
    "  add.s64   %rd46, %rd11, %rd45;\n"
    "  ld.global.nc.u16   %rs5, [%rd46];\n"
    "  cvt.u32.u16   %r65, %rs5;\n"
    "  shl.b32   %r60, %r65, 16;\n"
    "  mov.b32 %f51, %r60;\n"
    "  mul.f32   %f53, %f51, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f52, %f53;\n"
    "  add.s64   %rd47, %rd5, %rd15;\n"
    "  shl.b64   %rd48, %rd47, 1;\n"
    "  add.s64   %rd49, %rd1, %rd48;\n"
    "  ld.global.nc.u16   %rs6, [%rd49];\n"
    "  cvt.u32.u16   %r66, %rs6;\n"
    "  shl.b32   %r61, %r66, 16;\n"
    "  mov.b32 %f54, %r61;\n"
    "  add.s64   %rd50, %rd12, %rd45;\n"
    "  ld.global.nc.u16   %rs7, [%rd50];\n"
    "  cvt.u32.u16   %r67, %rs7;\n"
    "  shl.b32   %r62, %r67, 16;\n"
    "  mov.b32 %f55, %r62;\n"
    "  add.f32   %f138, %f54, %f55;\n"
    "  setp.gt.f32   %p5, %f138, 0f41A00000;\n"
    "  @%p5 bra   $L__BB5_11;\n"
    "  setp.lt.f32   %p6, %f138, 0fC1A00000;\n"
    "  mul.f32   %f57, %f138, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f138, %f57;\n"
    "  @%p6 bra   $L__BB5_11;\n"
    "  add.f32   %f59, %f138, 0f3F800000;\n"
    "  lg2.approx.ftz.f32 %f58, %f59;\n"
    "  mul.f32   %f138, %f58, 0f3F317218;\n"
    "$L__BB5_11:\n"
    "  mul.f32   %f63, %f52, %f138;\n"
    "  mul.f32   %f61, %f63, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f60, %f61;\n"
    "  add.s32   %r69, %r91, %r12;\n"
    "  cvt.u64.u32   %rd16, %r69;\n"
    "  add.s64   %rd51, %rd4, %rd16;\n"
    "  shl.b64   %rd52, %rd51, 1;\n"
    "  add.s64   %rd53, %rd2, %rd52;\n"
    "  ld.global.nc.u16   %rs8, [%rd53];\n"
    "  cvt.u32.u16   %r70, %rs8;\n"
    "  shl.b32   %r68, %r70, 16;\n"
    "  mov.b32 %f62, %r68;\n"
    "  mul.f32   %f17, %f138, %f62;\n"
    "  add.s64   %rd54, %rd6, %rd15;\n"
    "  mul.lo.s64   %rd55, %rd54, %rd7;\n"
    "  rem.u32   %r71, %r91, %r22;\n"
    "  cvt.u64.u32   %rd56, %r71;\n"
    "  add.s64   %rd57, %rd55, %rd56;\n"
    "  mul.lo.s64   %rd58, %rd57, %rd8;\n"
    "  add.s64   %rd59, %rd58, %rd9;\n"
    "  shl.b64   %rd60, %rd59, 2;\n"
    "  add.s64   %rd17, %rd13, %rd60;\n"
    "  setp.lt.u32   %p7, %r14, %r23;\n"
    "  @%p7 bra   $L__BB5_18;\n"
    "  bra.uni   $L__BB5_12;\n"
    "$L__BB5_18:\n"
    "  ld.global.v4.f32   {%f75, %f76, %f77, %f78}, [%rd17];\n"
    "  mul.f32   %f83, %f60, %f75;\n"
    "  fma.rn.f32   %f141, %f41, %f17, %f83;\n"
    "  mul.f32   %f84, %f60, %f76;\n"
    "  fma.rn.f32   %f142, %f42, %f17, %f84;\n"
    "  mul.f32   %f85, %f60, %f77;\n"
    "  fma.rn.f32   %f143, %f43, %f17, %f85;\n"
    "  mul.f32   %f86, %f60, %f78;\n"
    "  fma.rn.f32   %f144, %f44, %f17, %f86;\n"
    "  st.global.v4.f32   [%rd17], {%f141, %f142, %f143, %f144};\n"
    "  bra.uni   $L__BB5_19;\n"
    "$L__BB5_12:\n"
    "  setp.ge.u32   %p8, %r11, %r23;\n"
    "  mov.f32   %f142, 0f00000000;\n"
    "  mov.f32   %f141, %f142;\n"
    "  @%p8 bra   $L__BB5_14;\n"
    "  ld.global.f32   %f65, [%rd17];\n"
    "  mul.f32   %f66, %f60, %f65;\n"
    "  fma.rn.f32   %f141, %f41, %f17, %f66;\n"
    "  st.global.f32   [%rd17], %f141;\n"
    "$L__BB5_14:\n"
    "  setp.ge.u32   %p9, %r15, %r23;\n"
    "  @%p9 bra   $L__BB5_16;\n"
    "  ld.global.f32   %f68, [%rd17+4];\n"
    "  mul.f32   %f69, %f60, %f68;\n"
    "  fma.rn.f32   %f142, %f42, %f17, %f69;\n"
    "  st.global.f32   [%rd17+4], %f142;\n"
    "$L__BB5_16:\n"
    "  setp.ge.u32   %p10, %r16, %r23;\n"
    "  mov.f32   %f143, 0f00000000;\n"
    "  mov.f32   %f144, 0f00000000;\n"
    "  @%p10 bra   $L__BB5_19;\n"
    "  ld.global.f32   %f73, [%rd17+8];\n"
    "  mul.f32   %f74, %f60, %f73;\n"
    "  fma.rn.f32   %f143, %f43, %f17, %f74;\n"
    "  st.global.f32   [%rd17+8], %f143;\n"
    "$L__BB5_19:\n"
    "  mul.f32   %f97, %f46, %f142;\n"
    "  fma.rn.f32   %f98, %f45, %f141, %f97;\n"
    "  fma.rn.f32   %f99, %f47, %f143, %f98;\n"
    "  fma.rn.f32   %f88, %f48, %f144, %f99;\n"
    "  shfl.sync.bfly.b32 %f87, %f88, 16, 31, -1;\n"
    "  add.f32   %f90, %f87, %f88;\n"
    "  shfl.sync.bfly.b32 %f89, %f90, 8, 31, -1;\n"
    "  add.f32   %f92, %f89, %f90;\n"
    "  shfl.sync.bfly.b32 %f91, %f92, 4, 31, -1;\n"
    "  add.f32   %f94, %f91, %f92;\n"
    "  shfl.sync.bfly.b32 %f93, %f94, 2, 31, -1;\n"
    "  add.f32   %f96, %f93, %f94;\n"
    "  shfl.sync.bfly.b32 %f95, %f96, 1, 31, -1;\n"
    "  add.f32   %f31, %f95, %f96;\n"
    "  setp.ne.s32   %p11, %r5, 0;\n"
    "  @%p11 bra   $L__BB5_23;\n"
    "  add.s32   %r90, %r91, %r12;\n"
    "  cvt.u64.u32   %rd76, %r90;\n"
    "  shl.b64   %rd61, %rd15, 1;\n"
    "  add.s64   %rd62, %rd14, %rd61;\n"
    "  ld.global.nc.u16   %rs9, [%rd62];\n"
    "  cvt.u32.u16   %r74, %rs9;\n"
    "  shl.b32   %r72, %r74, 16;\n"
    "  mov.b32 %f100, %r72;\n"
    "  fma.rn.f32   %f32, %f62, %f100, %f31;\n"
    "  add.s64   %rd63, %rd10, %rd76;\n"
    "  shl.b64   %rd64, %rd63, 1;\n"
    "  add.s64   %rd65, %rd1, %rd64;\n"
    "  ld.global.nc.u16   %rs10, [%rd65];\n"
    "  cvt.u32.u16   %r75, %rs10;\n"
    "  shl.b32   %r73, %r75, 16;\n"
    "  mov.b32 %f101, %r73;\n"
    "  setp.lt.f32   %p12, %f101, 0fC2A00000;\n"
    "  mov.f32   %f145, 0f00000000;\n"
    "  @%p12 bra   $L__BB5_22;\n"
    "  mul.f32   %f104, %f101, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f103, %f104;\n"
    "  add.f32   %f106, %f103, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f105, %f106;\n"
    "  mul.f32   %f145, %f101, %f105;\n"
    "$L__BB5_22:\n"
    "  shl.b32   %r76, %r91, 2;\n"
    "  mov.u32   %r77, _ZZ18m2_ssd_step_directE6u_smem;\n"
    "  add.s32   %r78, %r77, %r76;\n"
    "  mul.f32   %f107, %f32, %f145;\n"
    "  st.shared.f32   [%r78], %f107;\n"
    "  fma.rn.f32   %f146, %f107, %f107, %f146;\n"
    "$L__BB5_23:\n"
    "  add.s32   %r91, %r91, 8;\n"
    "  setp.lt.u32   %p13, %r91, %r7;\n"
    "  @%p13 bra   $L__BB5_8;\n"
    "$L__BB5_24:\n"
    "  setp.ne.s32   %p14, %r5, 0;\n"
    "  @%p14 bra   $L__BB5_26;\n"
    "  shr.u32   %r89, %r92, 5;\n"
    "  shl.b32   %r79, %r89, 2;\n"
    "  mov.u32   %r80, _ZZ18m2_ssd_step_directE4w_ss;\n"
    "  add.s32   %r81, %r80, %r79;\n"
    "  st.shared.f32   [%r81], %f146;\n"
    "$L__BB5_26:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p15, %r92, 0;\n"
    "  @%p15 bra   $L__BB5_28;\n"
    "  ld.param.f32   %f136, [m2_ssd_step_direct_param_16];\n"
    "  ld.shared.f32   %f110, [_ZZ18m2_ssd_step_directE4w_ss];\n"
    "  ld.shared.f32   %f111, [_ZZ18m2_ssd_step_directE4w_ss+4];\n"
    "  add.f32   %f112, %f110, %f111;\n"
    "  ld.shared.f32   %f113, [_ZZ18m2_ssd_step_directE4w_ss+8];\n"
    "  add.f32   %f114, %f112, %f113;\n"
    "  ld.shared.f32   %f115, [_ZZ18m2_ssd_step_directE4w_ss+12];\n"
    "  add.f32   %f116, %f114, %f115;\n"
    "  ld.shared.f32   %f117, [_ZZ18m2_ssd_step_directE4w_ss+16];\n"
    "  add.f32   %f118, %f116, %f117;\n"
    "  ld.shared.f32   %f119, [_ZZ18m2_ssd_step_directE4w_ss+20];\n"
    "  add.f32   %f120, %f118, %f119;\n"
    "  ld.shared.f32   %f121, [_ZZ18m2_ssd_step_directE4w_ss+24];\n"
    "  add.f32   %f122, %f120, %f121;\n"
    "  ld.shared.f32   %f123, [_ZZ18m2_ssd_step_directE4w_ss+28];\n"
    "  add.f32   %f124, %f122, %f123;\n"
    "  cvt.rn.f32.u32   %f125, %r7;\n"
    "  div.rn.f32   %f126, %f124, %f125;\n"
    "  add.f32   %f109, %f126, %f136;\n"
    "  rsqrt.approx.ftz.f32 %f108, %f109;\n"
    "  mul.f32   %f127, %f109, 0fBF000000;\n"
    "  mul.f32   %f128, %f108, %f127;\n"
    "  fma.rn.f32   %f129, %f108, %f128, 0f3FC00000;\n"
    "  mul.f32   %f130, %f108, %f129;\n"
    "  st.shared.f32   [_ZZ18m2_ssd_step_directE4w_ss], %f130;\n"
    "$L__BB5_28:\n"
    "  ld.param.u32   %r88, [m2_ssd_step_direct_param_9];\n"
    "  mul.lo.s32   %r87, %r22, %r88;\n"
    "  bar.sync 0;\n"
    "  cvt.u64.u32   %rd66, %r87;\n"
    "  mul.lo.s64   %rd18, %rd3, %rd66;\n"
    "  setp.ge.u32   %p16, %r92, %r7;\n"
    "  @%p16 bra   $L__BB5_31;\n"
    "  ld.param.u64   %rd75, [m2_ssd_step_direct_param_5];\n"
    "  ld.param.u64   %rd74, [m2_ssd_step_direct_param_7];\n"
    "  ld.shared.f32   %f39, [_ZZ18m2_ssd_step_directE4w_ss];\n"
    "  cvta.to.global.u64   %rd19, %rd74;\n"
    "  cvta.to.global.u64   %rd20, %rd75;\n"
    "  cvt.u64.u32   %rd21, %r12;\n"
    "$L__BB5_30:\n"
    "  shl.b32   %r83, %r92, 2;\n"
    "  mov.u32   %r84, _ZZ18m2_ssd_step_directE6u_smem;\n"
    "  add.s32   %r85, %r84, %r83;\n"
    "  ld.shared.f32   %f133, [%r85];\n"
    "  mul.f32   %f134, %f39, %f133;\n"
    "  cvt.u64.u32   %rd67, %r92;\n"
    "  add.s64   %rd68, %rd67, %rd21;\n"
    "  shl.b64   %rd69, %rd68, 1;\n"
    "  add.s64   %rd70, %rd20, %rd69;\n"
    "  ld.global.nc.u16   %rs12, [%rd70];\n"
    "  cvt.u32.u16   %r86, %rs12;\n"
    "  shl.b32   %r82, %r86, 16;\n"
    "  mov.b32 %f131, %r82;\n"
    "  mul.f32   %f132, %f134, %f131;\n"
    "  cvt.rn.bf16.f32 %rs11, %f132;\n"
    "  add.s64   %rd71, %rd68, %rd18;\n"
    "  shl.b64   %rd72, %rd71, 1;\n"
    "  add.s64   %rd73, %rd19, %rd72;\n"
    "  st.global.u16   [%rd73], %rs11;\n"
    "  add.s32   %r92, %r92, 256;\n"
    "  setp.lt.u32   %p17, %r92, %r7;\n"
    "  @%p17 bra   $L__BB5_30;\n"
    "$L__BB5_31:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_ssd_step_split(\n"
    "  .param .u64 m2_ssd_step_split_param_0,\n"
    "  .param .u64 m2_ssd_step_split_param_1,\n"
    "  .param .u64 m2_ssd_step_split_param_2,\n"
    "  .param .u64 m2_ssd_step_split_param_3,\n"
    "  .param .u64 m2_ssd_step_split_param_4,\n"
    "  .param .u64 m2_ssd_step_split_param_5,\n"
    "  .param .u64 m2_ssd_step_split_param_6,\n"
    "  .param .u64 m2_ssd_step_split_param_7,\n"
    "  .param .u64 m2_ssd_step_split_param_8,\n"
    "  .param .u64 m2_ssd_step_split_param_9,\n"
    "  .param .u32 m2_ssd_step_split_param_10,\n"
    "  .param .u32 m2_ssd_step_split_param_11,\n"
    "  .param .u32 m2_ssd_step_split_param_12,\n"
    "  .param .u32 m2_ssd_step_split_param_13,\n"
    "  .param .u32 m2_ssd_step_split_param_14,\n"
    "  .param .u32 m2_ssd_step_split_param_15,\n"
    "  .param .u32 m2_ssd_step_split_param_16,\n"
    "  .param .u32 m2_ssd_step_split_param_17,\n"
    "  .param .f32 m2_ssd_step_split_param_18\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<26>;\n"
    "  .reg .b16   %rs<14>;\n"
    "  .reg .f32   %f<173>;\n"
    "  .reg .b32   %r<114>;\n"
    "  .reg .b64   %rd<113>;\n"
    "  .shared .align 2 .b8 _ZZ17m2_ssd_step_splitE3B_s[256];\n"
    "  .shared .align 2 .b8 _ZZ17m2_ssd_step_splitE3C_s[256];\n"
    "  .shared .align 4 .b8 _ZZ17m2_ssd_step_splitE4w_ss[32];\n"
    "  .shared .align 4 .u32 _ZZ17m2_ssd_step_splitE9is_last_s;\n"
    "  ld.param.u64   %rd34, [m2_ssd_step_split_param_0];\n"
    "  ld.param.u64   %rd35, [m2_ssd_step_split_param_1];\n"
    "  ld.param.u64   %rd27, [m2_ssd_step_split_param_2];\n"
    "  ld.param.u64   %rd28, [m2_ssd_step_split_param_3];\n"
    "  ld.param.u64   %rd29, [m2_ssd_step_split_param_4];\n"
    "  ld.param.u64   %rd31, [m2_ssd_step_split_param_6];\n"
    "  ld.param.u64   %rd36, [m2_ssd_step_split_param_8];\n"
    "  ld.param.u32   %r32, [m2_ssd_step_split_param_10];\n"
    "  ld.param.u32   %r33, [m2_ssd_step_split_param_11];\n"
    "  ld.param.u32   %r34, [m2_ssd_step_split_param_12];\n"
    "  ld.param.u32   %r35, [m2_ssd_step_split_param_13];\n"
    "  ld.param.u32   %r36, [m2_ssd_step_split_param_14];\n"
    "  ld.param.u32   %r37, [m2_ssd_step_split_param_15];\n"
    "  ld.param.u32   %r38, [m2_ssd_step_split_param_16];\n"
    "  ld.param.u32   %r39, [m2_ssd_step_split_param_17];\n"
    "  cvta.to.global.u64   %rd1, %rd36;\n"
    "  cvta.to.global.u64   %rd2, %rd35;\n"
    "  cvta.to.global.u64   %rd3, %rd34;\n"
    "  mov.u32 %r40, %ctaid.x;\n"
    "  div.u32   %r1, %r40, %r33;\n"
    "  mul.lo.s32   %r41, %r1, %r33;\n"
    "  sub.s32   %r2, %r40, %r41;\n"
    "  setp.ge.u32   %p1, %r1, %r32;\n"
    "  @%p1 bra   $L__BB6_39;\n"
    "  mov.u32 %r113, %tid.x;\n"
    "  shr.u32   %r107, %r113, 5;\n"
    "  and.b32    %r5, %r113, 31;\n"
    "  div.u32   %r6, %r33, %r36;\n"
    "  div.u32   %r7, %r2, %r6;\n"
    "  mul.lo.s32   %r8, %r6, %r34;\n"
    "  mul.lo.s32   %r9, %r36, %r35;\n"
    "  shl.b32   %r43, %r9, 1;\n"
    "  mul.lo.s32   %r10, %r34, %r33;\n"
    "  add.s32   %r44, %r43, %r10;\n"
    "  cvt.u64.u32   %rd4, %r1;\n"
    "  mul.wide.u32   %rd5, %r1, %r44;\n"
    "  mul.wide.u32   %rd6, %r1, %r37;\n"
    "  setp.gt.u32   %p2, %r113, 127;\n"
    "  @%p2 bra   $L__BB6_6;\n"
    "  setp.lt.u32   %p3, %r113, %r35;\n"
    "  shl.b32   %r45, %r113, 1;\n"
    "  mov.u32   %r46, _ZZ17m2_ssd_step_splitE3B_s;\n"
    "  add.s32   %r11, %r46, %r45;\n"
    "  @%p3 bra   $L__BB6_4;\n"
    "  bra.uni   $L__BB6_3;\n"
    "$L__BB6_4:\n"
    "  cvt.u64.u32   %rd37, %r10;\n"
    "  add.s64   %rd38, %rd5, %rd37;\n"
    "  mul.wide.u32   %rd39, %r7, %r35;\n"
    "  cvt.u64.u32   %rd40, %r113;\n"
    "  add.s64   %rd41, %rd38, %rd40;\n"
    "  add.s64   %rd42, %rd41, %rd39;\n"
    "  shl.b64   %rd43, %rd42, 1;\n"
    "  add.s64   %rd44, %rd3, %rd43;\n"
    "  ld.global.nc.u16   %rs4, [%rd44];\n"
    "  st.shared.u16   [%r11], %rs4;\n"
    "  mul.wide.u32   %rd45, %r9, 2;\n"
    "  add.s64   %rd46, %rd44, %rd45;\n"
    "  ld.global.nc.u16   %rs13, [%rd46];\n"
    "  bra.uni   $L__BB6_5;\n"
    "$L__BB6_3:\n"
    "  mov.u16   %rs13, 0;\n"
    "  st.shared.u16   [%r11], %rs13;\n"
    "$L__BB6_5:\n"
    "  mov.u32   %r48, _ZZ17m2_ssd_step_splitE3C_s;\n"
    "  add.s32   %r49, %r48, %r45;\n"
    "  st.shared.u16   [%r49], %rs13;\n"
    "$L__BB6_6:\n"
    "  bar.sync 0;\n"
    "  cvt.u64.u32   %rd7, %r2;\n"
    "  cvta.to.global.u64   %rd47, %rd27;\n"
    "  mul.wide.u32   %rd48, %r2, 2;\n"
    "  add.s64   %rd49, %rd47, %rd48;\n"
    "  ld.global.nc.u16   %rs5, [%rd49];\n"
    "  cvt.u32.u16   %r53, %rs5;\n"
    "  shl.b32   %r50, %r53, 16;\n"
    "  mov.b32 %f49, %r50;\n"
    "  mul.f32   %f51, %f49, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f50, %f51;\n"
    "  cvt.u64.u32   %rd50, %r39;\n"
    "  add.s64   %rd51, %rd6, %rd50;\n"
    "  add.s64   %rd52, %rd51, %rd7;\n"
    "  shl.b64   %rd53, %rd52, 1;\n"
    "  add.s64   %rd54, %rd2, %rd53;\n"
    "  ld.global.nc.u16   %rs6, [%rd54];\n"
    "  cvt.u32.u16   %r54, %rs6;\n"
    "  shl.b32   %r51, %r54, 16;\n"
    "  mov.b32 %f52, %r51;\n"
    "  cvta.to.global.u64   %rd55, %rd28;\n"
    "  add.s64   %rd56, %rd55, %rd48;\n"
    "  ld.global.nc.u16   %rs7, [%rd56];\n"
    "  cvt.u32.u16   %r55, %rs7;\n"
    "  shl.b32   %r52, %r55, 16;\n"
    "  mov.b32 %f53, %r52;\n"
    "  add.f32   %f157, %f52, %f53;\n"
    "  setp.gt.f32   %p4, %f157, 0f41A00000;\n"
    "  @%p4 bra   $L__BB6_9;\n"
    "  setp.lt.f32   %p5, %f157, 0fC1A00000;\n"
    "  mul.f32   %f55, %f157, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f157, %f55;\n"
    "  @%p5 bra   $L__BB6_9;\n"
    "  add.f32   %f57, %f157, 0f3F800000;\n"
    "  lg2.approx.ftz.f32 %f56, %f57;\n"
    "  mul.f32   %f157, %f56, 0f3F317218;\n"
    "$L__BB6_9:\n"
    "  mul.f32   %f70, %f50, %f157;\n"
    "  mul.f32   %f59, %f70, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f58, %f59;\n"
    "  cvta.to.global.u64   %rd57, %rd29;\n"
    "  shl.b64   %rd58, %rd7, 1;\n"
    "  add.s64   %rd59, %rd57, %rd58;\n"
    "  ld.global.nc.u16   %rs8, [%rd59];\n"
    "  cvt.u32.u16   %r65, %rs8;\n"
    "  shl.b32   %r56, %r65, 16;\n"
    "  mov.b32 %f60, %r56;\n"
    "  shl.b32   %r12, %r5, 2;\n"
    "  shl.b32   %r66, %r5, 3;\n"
    "  mov.u32   %r67, _ZZ17m2_ssd_step_splitE3B_s;\n"
    "  add.s32   %r68, %r67, %r66;\n"
    "  ld.shared.v2.u32   {%r69, %r70}, [%r68];\n"
    "  mov.u32   %r73, _ZZ17m2_ssd_step_splitE3C_s;\n"
    "  add.s32   %r74, %r73, %r66;\n"
    "  ld.shared.v2.u32   {%r75, %r76}, [%r74];\n"
    "  shl.b32   %r57, %r69, 16;\n"
    "  mov.b32 %f61, %r57;\n"
    "  and.b32    %r58, %r69, -65536;\n"
    "  mov.b32 %f62, %r58;\n"
    "  shl.b32   %r59, %r70, 16;\n"
    "  mov.b32 %f63, %r59;\n"
    "  and.b32    %r60, %r70, -65536;\n"
    "  mov.b32 %f64, %r60;\n"
    "  shl.b32   %r61, %r75, 16;\n"
    "  mov.b32 %f65, %r61;\n"
    "  and.b32    %r62, %r75, -65536;\n"
    "  mov.b32 %f66, %r62;\n"
    "  shl.b32   %r63, %r76, 16;\n"
    "  mov.b32 %f67, %r63;\n"
    "  and.b32    %r64, %r76, -65536;\n"
    "  mov.b32 %f68, %r64;\n"
    "  cvt.u64.u32   %rd60, %r10;\n"
    "  mul.wide.u32   %rd8, %r10, %r32;\n"
    "  mul.lo.s64   %rd9, %rd4, %rd60;\n"
    "  cvt.u64.u32   %rd61, %r33;\n"
    "  mul.lo.s64   %rd10, %rd4, %rd61;\n"
    "  add.s64   %rd11, %rd10, %rd7;\n"
    "  setp.ge.u32   %p6, %r107, %r34;\n"
    "  mov.f32   %f166, 0f00000000;\n"
    "  @%p6 bra   $L__BB6_24;\n"
    "  cvt.u64.u32   %rd62, %r34;\n"
    "  mul.lo.s64   %rd63, %rd7, %rd62;\n"
    "  add.s64   %rd12, %rd63, %rd5;\n"
    "  cvt.u64.u32   %rd13, %r12;\n"
    "  add.s32   %r13, %r12, 3;\n"
    "  cvt.u64.u32   %rd64, %r38;\n"
    "  add.s64   %rd65, %rd6, %rd64;\n"
    "  add.s64   %rd14, %rd65, %rd63;\n"
    "  add.s32   %r14, %r12, 1;\n"
    "  add.s32   %r15, %r12, 2;\n"
    "  cvta.to.global.u64   %rd15, %rd31;\n"
    "  cvt.u64.u32   %rd16, %r35;\n"
    "  mul.lo.s64   %rd17, %rd11, %rd62;\n"
    "  add.s64   %rd18, %rd63, %rd9;\n"
    "  mov.f32   %f166, 0f00000000;\n"
    "$L__BB6_11:\n"
    "  cvt.u64.u32   %rd19, %r107;\n"
    "  add.s64   %rd66, %rd12, %rd19;\n"
    "  shl.b64   %rd67, %rd66, 1;\n"
    "  add.s64   %rd68, %rd3, %rd67;\n"
    "  ld.global.nc.u16   %rs9, [%rd68];\n"
    "  cvt.u32.u16   %r80, %rs9;\n"
    "  shl.b32   %r79, %r80, 16;\n"
    "  mov.b32 %f72, %r79;\n"
    "  mul.f32   %f18, %f157, %f72;\n"
    "  add.s64   %rd69, %rd17, %rd19;\n"
    "  mul.lo.s64   %rd70, %rd69, %rd16;\n"
    "  add.s64   %rd71, %rd70, %rd13;\n"
    "  shl.b64   %rd72, %rd71, 2;\n"
    "  add.s64   %rd20, %rd15, %rd72;\n"
    "  setp.lt.u32   %p7, %r13, %r35;\n"
    "  @%p7 bra   $L__BB6_18;\n"
    "  bra.uni   $L__BB6_12;\n"
    "$L__BB6_18:\n"
    "  ld.global.v4.f32   {%f84, %f85, %f86, %f87}, [%rd20];\n"
    "  mul.f32   %f92, %f58, %f84;\n"
    "  fma.rn.f32   %f161, %f61, %f18, %f92;\n"
    "  mul.f32   %f93, %f58, %f85;\n"
    "  fma.rn.f32   %f162, %f62, %f18, %f93;\n"
    "  mul.f32   %f94, %f58, %f86;\n"
    "  fma.rn.f32   %f163, %f63, %f18, %f94;\n"
    "  mul.f32   %f95, %f58, %f87;\n"
    "  fma.rn.f32   %f164, %f64, %f18, %f95;\n"
    "  st.global.v4.f32   [%rd20], {%f161, %f162, %f163, %f164};\n"
    "  bra.uni   $L__BB6_19;\n"
    "$L__BB6_12:\n"
    "  setp.ge.u32   %p8, %r12, %r35;\n"
    "  mov.f32   %f162, 0f00000000;\n"
    "  mov.f32   %f161, %f162;\n"
    "  @%p8 bra   $L__BB6_14;\n"
    "  ld.global.f32   %f74, [%rd20];\n"
    "  mul.f32   %f75, %f58, %f74;\n"
    "  fma.rn.f32   %f161, %f61, %f18, %f75;\n"
    "  st.global.f32   [%rd20], %f161;\n"
    "$L__BB6_14:\n"
    "  setp.ge.u32   %p9, %r14, %r35;\n"
    "  @%p9 bra   $L__BB6_16;\n"
    "  ld.global.f32   %f77, [%rd20+4];\n"
    "  mul.f32   %f78, %f58, %f77;\n"
    "  fma.rn.f32   %f162, %f62, %f18, %f78;\n"
    "  st.global.f32   [%rd20+4], %f162;\n"
    "$L__BB6_16:\n"
    "  setp.ge.u32   %p10, %r15, %r35;\n"
    "  mov.f32   %f163, 0f00000000;\n"
    "  mov.f32   %f164, 0f00000000;\n"
    "  @%p10 bra   $L__BB6_19;\n"
    "  ld.global.f32   %f82, [%rd20+8];\n"
    "  mul.f32   %f83, %f58, %f82;\n"
    "  fma.rn.f32   %f163, %f63, %f18, %f83;\n"
    "  st.global.f32   [%rd20+8], %f163;\n"
    "$L__BB6_19:\n"
    "  mul.f32   %f106, %f66, %f162;\n"
    "  fma.rn.f32   %f107, %f65, %f161, %f106;\n"
    "  fma.rn.f32   %f108, %f67, %f163, %f107;\n"
    "  fma.rn.f32   %f97, %f68, %f164, %f108;\n"
    "  shfl.sync.bfly.b32 %f96, %f97, 16, 31, -1;\n"
    "  add.f32   %f99, %f96, %f97;\n"
    "  shfl.sync.bfly.b32 %f98, %f99, 8, 31, -1;\n"
    "  add.f32   %f101, %f98, %f99;\n"
    "  shfl.sync.bfly.b32 %f100, %f101, 4, 31, -1;\n"
    "  add.f32   %f103, %f100, %f101;\n"
    "  shfl.sync.bfly.b32 %f102, %f103, 2, 31, -1;\n"
    "  add.f32   %f105, %f102, %f103;\n"
    "  shfl.sync.bfly.b32 %f104, %f105, 1, 31, -1;\n"
    "  add.f32   %f32, %f104, %f105;\n"
    "  setp.ne.s32   %p11, %r5, 0;\n"
    "  @%p11 bra   $L__BB6_23;\n"
    "  fma.rn.f32   %f33, %f60, %f72, %f32;\n"
    "  add.s64   %rd73, %rd14, %rd19;\n"
    "  shl.b64   %rd74, %rd73, 1;\n"
    "  add.s64   %rd75, %rd2, %rd74;\n"
    "  ld.global.nc.u16   %rs10, [%rd75];\n"
    "  cvt.u32.u16   %r82, %rs10;\n"
    "  shl.b32   %r81, %r82, 16;\n"
    "  mov.b32 %f109, %r81;\n"
    "  setp.lt.f32   %p12, %f109, 0fC2A00000;\n"
    "  mov.f32   %f165, 0f00000000;\n"
    "  @%p12 bra   $L__BB6_22;\n"
    "  mul.f32   %f112, %f109, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f111, %f112;\n"
    "  add.f32   %f114, %f111, 0f3F800000;\n"
    "  rcp.approx.ftz.f32 %f113, %f114;\n"
    "  mul.f32   %f165, %f109, %f113;\n"
    "$L__BB6_22:\n"
    "  add.s64   %rd76, %rd18, %rd19;\n"
    "  shl.b64   %rd77, %rd76, 2;\n"
    "  add.s64   %rd78, %rd1, %rd77;\n"
    "  mul.f32   %f115, %f33, %f165;\n"
    "  st.global.f32   [%rd78], %f115;\n"
    "  fma.rn.f32   %f166, %f115, %f115, %f166;\n"
    "$L__BB6_23:\n"
    "  cvt.u32.u64   %r83, %rd19;\n"
    "  add.s32   %r107, %r83, 8;\n"
    "  setp.lt.u32   %p13, %r107, %r34;\n"
    "  @%p13 bra   $L__BB6_11;\n"
    "$L__BB6_24:\n"
    "  setp.ne.s32   %p14, %r5, 0;\n"
    "  @%p14 bra   $L__BB6_26;\n"
    "  shr.u32   %r106, %r113, 5;\n"
    "  shl.b32   %r84, %r106, 2;\n"
    "  mov.u32   %r85, _ZZ17m2_ssd_step_splitE4w_ss;\n"
    "  add.s32   %r86, %r85, %r84;\n"
    "  st.shared.f32   [%r86], %f166;\n"
    "$L__BB6_26:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p15, %r113, 0;\n"
    "  @%p15 bra   $L__BB6_35;\n"
    "  ld.param.u64   %rd111, [m2_ssd_step_split_param_9];\n"
    "  ld.param.u32   %r103, [m2_ssd_step_split_param_14];\n"
    "  ld.shared.f32   %f116, [_ZZ17m2_ssd_step_splitE4w_ss];\n"
    "  ld.shared.f32   %f117, [_ZZ17m2_ssd_step_splitE4w_ss+4];\n"
    "  add.f32   %f118, %f116, %f117;\n"
    "  ld.shared.f32   %f119, [_ZZ17m2_ssd_step_splitE4w_ss+8];\n"
    "  add.f32   %f120, %f118, %f119;\n"
    "  ld.shared.f32   %f121, [_ZZ17m2_ssd_step_splitE4w_ss+12];\n"
    "  add.f32   %f122, %f120, %f121;\n"
    "  ld.shared.f32   %f123, [_ZZ17m2_ssd_step_splitE4w_ss+16];\n"
    "  add.f32   %f124, %f122, %f123;\n"
    "  ld.shared.f32   %f125, [_ZZ17m2_ssd_step_splitE4w_ss+20];\n"
    "  add.f32   %f126, %f124, %f125;\n"
    "  ld.shared.f32   %f127, [_ZZ17m2_ssd_step_splitE4w_ss+24];\n"
    "  add.f32   %f128, %f126, %f127;\n"
    "  ld.shared.f32   %f129, [_ZZ17m2_ssd_step_splitE4w_ss+28];\n"
    "  add.f32   %f130, %f128, %f129;\n"
    "  add.s64   %rd80, %rd11, %rd8;\n"
    "  shl.b64   %rd81, %rd80, 2;\n"
    "  add.s64   %rd82, %rd1, %rd81;\n"
    "  st.global.f32   [%rd82], %f130;\n"
    "  fence.acq_rel.gpu;\n"
    "  mad.lo.s32   %r89, %r1, %r103, %r7;\n"
    "  cvt.u64.u32   %rd21, %r89;\n"
    "  mul.wide.u32   %rd83, %r89, 4;\n"
    "  add.s64   %rd79, %rd111, %rd83;\n"
    "  mov.u32   %r88, 1;\n"
    "  atom.global.add.u32 %r87, [%rd79], %r88;\n"
    "  add.s32   %r90, %r6, -1;\n"
    "  setp.ne.s32   %p16, %r87, %r90;\n"
    "  setp.eq.s32   %p17, %r87, %r90;\n"
    "  selp.u32   %r91, 1, 0, %p17;\n"
    "  st.shared.u32   [_ZZ17m2_ssd_step_splitE9is_last_s], %r91;\n"
    "  @%p16 bra   $L__BB6_35;\n"
    "  ld.param.u64   %rd112, [m2_ssd_step_split_param_9];\n"
    "  ld.param.u32   %r105, [m2_ssd_step_split_param_14];\n"
    "  ld.param.u32   %r104, [m2_ssd_step_split_param_11];\n"
    "  cvta.to.global.u64   %rd84, %rd112;\n"
    "  shl.b64   %rd85, %rd21, 2;\n"
    "  add.s64   %rd86, %rd84, %rd85;\n"
    "  mov.u32   %r110, 0;\n"
    "  st.global.u32   [%rd86], %r110;\n"
    "  setp.gt.u32   %p18, %r105, %r104;\n"
    "  mov.f32   %f172, 0f00000000;\n"
    "  @%p18 bra   $L__BB6_34;\n"
    "  mul.lo.s32   %r94, %r7, %r6;\n"
    "  cvt.u64.u32   %rd87, %r94;\n"
    "  add.s64   %rd88, %rd10, %rd8;\n"
    "  add.s64   %rd22, %rd88, %rd87;\n"
    "  max.u32   %r18, %r6, 1;\n"
    "  add.s32   %r95, %r18, -1;\n"
    "  and.b32    %r112, %r18, 3;\n"
    "  setp.lt.u32   %p19, %r95, 3;\n"
    "  mov.f32   %f172, 0f00000000;\n"
    "  @%p19 bra   $L__BB6_32;\n"
    "  sub.s32   %r109, %r18, %r112;\n"
    "  mov.f32   %f172, 0f00000000;\n"
    "  mov.u32   %r110, 0;\n"
    "$L__BB6_31:\n"
    "  cvt.u64.u32   %rd89, %r110;\n"
    "  add.s64   %rd90, %rd22, %rd89;\n"
    "  shl.b64   %rd91, %rd90, 2;\n"
    "  add.s64   %rd92, %rd1, %rd91;\n"
    "  ld.global.f32   %f135, [%rd92];\n"
    "  add.f32   %f136, %f172, %f135;\n"
    "  ld.global.f32   %f137, [%rd92+4];\n"
    "  add.f32   %f138, %f136, %f137;\n"
    "  ld.global.f32   %f139, [%rd92+8];\n"
    "  add.f32   %f140, %f138, %f139;\n"
    "  ld.global.f32   %f141, [%rd92+12];\n"
    "  add.f32   %f172, %f140, %f141;\n"
    "  add.s32   %r110, %r110, 4;\n"
    "  add.s32   %r109, %r109, -4;\n"
    "  setp.ne.s32   %p20, %r109, 0;\n"
    "  @%p20 bra   $L__BB6_31;\n"
    "$L__BB6_32:\n"
    "  setp.eq.s32   %p21, %r112, 0;\n"
    "  @%p21 bra   $L__BB6_34;\n"
    "$L__BB6_33:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.u64.u32   %rd93, %r110;\n"
    "  add.s64   %rd94, %rd22, %rd93;\n"
    "  shl.b64   %rd95, %rd94, 2;\n"
    "  add.s64   %rd96, %rd1, %rd95;\n"
    "  ld.global.f32   %f142, [%rd96];\n"
    "  add.f32   %f172, %f172, %f142;\n"
    "  add.s32   %r110, %r110, 1;\n"
    "  add.s32   %r112, %r112, -1;\n"
    "  setp.ne.s32   %p22, %r112, 0;\n"
    "  @%p22 bra   $L__BB6_33;\n"
    "$L__BB6_34:\n"
    "  ld.param.f32   %f156, [m2_ssd_step_split_param_18];\n"
    "  cvt.rn.f32.u32   %f145, %r8;\n"
    "  div.rn.f32   %f146, %f172, %f145;\n"
    "  add.f32   %f144, %f146, %f156;\n"
    "  rsqrt.approx.ftz.f32 %f143, %f144;\n"
    "  mul.f32   %f147, %f144, 0fBF000000;\n"
    "  mul.f32   %f148, %f147, %f143;\n"
    "  fma.rn.f32   %f149, %f143, %f148, 0f3FC00000;\n"
    "  mul.f32   %f150, %f143, %f149;\n"
    "  st.shared.f32   [_ZZ17m2_ssd_step_splitE4w_ss], %f150;\n"
    "$L__BB6_35:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32   %r97, [_ZZ17m2_ssd_step_splitE9is_last_s];\n"
    "  setp.eq.s32   %p23, %r97, 0;\n"
    "  @%p23 bra   $L__BB6_39;\n"
    "  mul.lo.s32   %r98, %r7, %r8;\n"
    "  cvt.u64.u32   %rd23, %r98;\n"
    "  setp.ge.u32   %p24, %r113, %r8;\n"
    "  @%p24 bra   $L__BB6_39;\n"
    "  ld.param.u64   %rd110, [m2_ssd_step_split_param_5];\n"
    "  ld.param.u64   %rd109, [m2_ssd_step_split_param_7];\n"
    "  ld.param.u32   %r102, [m2_ssd_step_split_param_11];\n"
    "  mul.lo.s32   %r101, %r34, %r102;\n"
    "  cvt.u64.u32   %rd108, %r101;\n"
    "  cvt.u64.u32   %rd107, %r1;\n"
    "  mul.lo.s64   %rd106, %rd107, %rd108;\n"
    "  ld.shared.f32   %f47, [_ZZ17m2_ssd_step_splitE4w_ss];\n"
    "  cvta.to.global.u64   %rd24, %rd109;\n"
    "  cvta.to.global.u64   %rd25, %rd110;\n"
    "  add.s64   %rd26, %rd106, %rd23;\n"
    "$L__BB6_38:\n"
    "  cvt.u64.u32   %rd97, %r113;\n"
    "  add.s64   %rd98, %rd26, %rd97;\n"
    "  shl.b64   %rd99, %rd98, 2;\n"
    "  add.s64   %rd100, %rd1, %rd99;\n"
    "  ld.global.f32   %f153, [%rd100];\n"
    "  mul.f32   %f154, %f47, %f153;\n"
    "  add.s64   %rd101, %rd97, %rd23;\n"
    "  shl.b64   %rd102, %rd101, 1;\n"
    "  add.s64   %rd103, %rd25, %rd102;\n"
    "  ld.global.nc.u16   %rs12, [%rd103];\n"
    "  cvt.u32.u16   %r100, %rs12;\n"
    "  shl.b32   %r99, %r100, 16;\n"
    "  mov.b32 %f151, %r99;\n"
    "  mul.f32   %f152, %f154, %f151;\n"
    "  cvt.rn.bf16.f32 %rs11, %f152;\n"
    "  shl.b64   %rd104, %rd98, 1;\n"
    "  add.s64   %rd105, %rd24, %rd104;\n"
    "  st.global.u16   [%rd105], %rs11;\n"
    "  add.s32   %r113, %r113, 256;\n"
    "  setp.lt.u32   %p25, %r113, %r8;\n"
    "  @%p25 bra   $L__BB6_38;\n"
    "$L__BB6_39:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_relu2_bf16(\n"
    "  .param .u64 m2_relu2_bf16_param_0,\n"
    "  .param .u64 m2_relu2_bf16_param_1,\n"
    "  .param .u64 m2_relu2_bf16_param_2\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<14>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<28>;\n"
    "  .reg .b32   %r<26>;\n"
    "  .reg .b64   %rd<25>;\n"
    "  ld.param.u64   %rd12, [m2_relu2_bf16_param_0];\n"
    "  ld.param.u64   %rd13, [m2_relu2_bf16_param_1];\n"
    "  ld.param.u64   %rd11, [m2_relu2_bf16_param_2];\n"
    "  cvta.to.global.u64   %rd1, %rd13;\n"
    "  cvta.to.global.u64   %rd2, %rd12;\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mul.wide.u32   %rd14, %r1, 256;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32   %rd15, %r2;\n"
    "  add.s64   %rd3, %rd14, %rd15;\n"
    "  mov.u32 %r3, %nctaid.x;\n"
    "  mul.wide.u32   %rd4, %r3, 256;\n"
    "  shr.u64   %rd5, %rd11, 3;\n"
    "  setp.ge.u64   %p1, %rd3, %rd5;\n"
    "  @%p1 bra   $L__BB7_3;\n"
    "  mov.u64   %rd23, %rd3;\n"
    "$L__BB7_2:\n"
    "  shl.b64   %rd16, %rd23, 4;\n"
    "  add.s64   %rd17, %rd2, %rd16;\n"
    "  ld.global.nc.v4.u32   {%r16, %r17, %r18, %r19}, [%rd17];\n"
    "  shl.b32   %r4, %r16, 16;\n"
    "  mov.b32 %f1, %r4;\n"
    "  and.b32    %r5, %r16, -65536;\n"
    "  mov.b32 %f2, %r5;\n"
    "  setp.gt.f32   %p2, %f1, 0f00000000;\n"
    "  mul.f32   %f17, %f1, %f1;\n"
    "  selp.f32   %f4, %f17, 0f00000000, %p2;\n"
    "  setp.gt.f32   %p3, %f2, 0f00000000;\n"
    "  mul.f32   %f18, %f2, %f2;\n"
    "  selp.f32   %f3, %f18, 0f00000000, %p3;\n"
    "  shl.b32   %r7, %r17, 16;\n"
    "  mov.b32 %f5, %r7;\n"
    "  and.b32    %r8, %r17, -65536;\n"
    "  mov.b32 %f6, %r8;\n"
    "  setp.gt.f32   %p4, %f5, 0f00000000;\n"
    "  mul.f32   %f19, %f5, %f5;\n"
    "  selp.f32   %f8, %f19, 0f00000000, %p4;\n"
    "  setp.gt.f32   %p5, %f6, 0f00000000;\n"
    "  mul.f32   %f20, %f6, %f6;\n"
    "  selp.f32   %f7, %f20, 0f00000000, %p5;\n"
    "  shl.b32   %r10, %r18, 16;\n"
    "  mov.b32 %f9, %r10;\n"
    "  and.b32    %r11, %r18, -65536;\n"
    "  mov.b32 %f10, %r11;\n"
    "  setp.gt.f32   %p6, %f9, 0f00000000;\n"
    "  mul.f32   %f21, %f9, %f9;\n"
    "  selp.f32   %f12, %f21, 0f00000000, %p6;\n"
    "  setp.gt.f32   %p7, %f10, 0f00000000;\n"
    "  mul.f32   %f22, %f10, %f10;\n"
    "  selp.f32   %f11, %f22, 0f00000000, %p7;\n"
    "  shl.b32   %r13, %r19, 16;\n"
    "  mov.b32 %f13, %r13;\n"
    "  and.b32    %r14, %r19, -65536;\n"
    "  mov.b32 %f14, %r14;\n"
    "  setp.gt.f32   %p8, %f13, 0f00000000;\n"
    "  mul.f32   %f23, %f13, %f13;\n"
    "  selp.f32   %f16, %f23, 0f00000000, %p8;\n"
    "  setp.gt.f32   %p9, %f14, 0f00000000;\n"
    "  mul.f32   %f24, %f14, %f14;\n"
    "  selp.f32   %f15, %f24, 0f00000000, %p9;\n"
    "  add.s64   %rd18, %rd1, %rd16;\n"
    "  cvt.rn.bf16x2.f32 %r15, %f15, %f16;\n"
    "  cvt.rn.bf16x2.f32 %r12, %f11, %f12;\n"
    "  cvt.rn.bf16x2.f32 %r9, %f7, %f8;\n"
    "  cvt.rn.bf16x2.f32 %r6, %f3, %f4;\n"
    "  st.global.v4.u32   [%rd18], {%r6, %r9, %r12, %r15};\n"
    "  add.s64   %rd23, %rd23, %rd4;\n"
    "  setp.lt.u64   %p10, %rd23, %rd5;\n"
    "  @%p10 bra   $L__BB7_2;\n"
    "$L__BB7_3:\n"
    "  and.b64    %rd19, %rd11, -8;\n"
    "  add.s64   %rd24, %rd3, %rd19;\n"
    "  setp.ge.u64   %p11, %rd24, %rd11;\n"
    "  @%p11 bra   $L__BB7_5;\n"
    "$L__BB7_4:\n"
    "  shl.b64   %rd20, %rd24, 1;\n"
    "  add.s64   %rd21, %rd2, %rd20;\n"
    "  ld.global.nc.u16   %rs2, [%rd21];\n"
    "  cvt.u32.u16   %r25, %rs2;\n"
    "  shl.b32   %r24, %r25, 16;\n"
    "  mov.b32 %f25, %r24;\n"
    "  setp.gt.f32   %p12, %f25, 0f00000000;\n"
    "  mul.f32   %f27, %f25, %f25;\n"
    "  selp.f32   %f26, %f27, 0f00000000, %p12;\n"
    "  cvt.rn.bf16.f32 %rs1, %f26;\n"
    "  add.s64   %rd22, %rd1, %rd20;\n"
    "  st.global.u16   [%rd22], %rs1;\n"
    "  add.s64   %rd24, %rd24, %rd4;\n"
    "  setp.lt.u64   %p13, %rd24, %rd11;\n"
    "  @%p13 bra   $L__BB7_4;\n"
    "$L__BB7_5:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_nope_kv_write_bf16(\n"
    "  .param .u64 m2_nope_kv_write_bf16_param_0,\n"
    "  .param .u64 m2_nope_kv_write_bf16_param_1,\n"
    "  .param .u64 m2_nope_kv_write_bf16_param_2,\n"
    "  .param .u64 m2_nope_kv_write_bf16_param_3,\n"
    "  .param .u64 m2_nope_kv_write_bf16_param_4,\n"
    "  .param .u32 m2_nope_kv_write_bf16_param_5,\n"
    "  .param .u32 m2_nope_kv_write_bf16_param_6,\n"
    "  .param .u32 m2_nope_kv_write_bf16_param_7,\n"
    "  .param .u32 m2_nope_kv_write_bf16_param_8,\n"
    "  .param .u32 m2_nope_kv_write_bf16_param_9,\n"
    "  .param .u32 m2_nope_kv_write_bf16_param_10\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<9>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .b32   %r<31>;\n"
    "  .reg .b64   %rd<48>;\n"
    "  ld.param.u64   %rd19, [m2_nope_kv_write_bf16_param_0];\n"
    "  ld.param.u64   %rd15, [m2_nope_kv_write_bf16_param_1];\n"
    "  ld.param.u64   %rd16, [m2_nope_kv_write_bf16_param_2];\n"
    "  ld.param.u64   %rd17, [m2_nope_kv_write_bf16_param_3];\n"
    "  ld.param.u64   %rd18, [m2_nope_kv_write_bf16_param_4];\n"
    "  ld.param.u32   %r15, [m2_nope_kv_write_bf16_param_5];\n"
    "  ld.param.u32   %r9, [m2_nope_kv_write_bf16_param_6];\n"
    "  ld.param.u32   %r10, [m2_nope_kv_write_bf16_param_7];\n"
    "  ld.param.u32   %r11, [m2_nope_kv_write_bf16_param_8];\n"
    "  ld.param.u32   %r12, [m2_nope_kv_write_bf16_param_9];\n"
    "  ld.param.u32   %r13, [m2_nope_kv_write_bf16_param_10];\n"
    "  cvta.to.global.u64   %rd1, %rd19;\n"
    "  mov.u32 %r14, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r14, %r15;\n"
    "  @%p1 bra   $L__BB8_8;\n"
    "  mov.u32 %r30, %tid.x;\n"
    "  mul.lo.s32   %r3, %r11, %r10;\n"
    "  shl.b32   %r17, %r3, 1;\n"
    "  mul.lo.s32   %r18, %r11, %r9;\n"
    "  add.s32   %r19, %r17, %r18;\n"
    "  cvt.u64.u32   %rd2, %r14;\n"
    "  mul.wide.u32   %rd3, %r14, %r19;\n"
    "  cvt.u64.u32   %rd4, %r18;\n"
    "  setp.ge.u32   %p2, %r30, %r18;\n"
    "  @%p2 bra   $L__BB8_4;\n"
    "  cvta.to.global.u64   %rd5, %rd16;\n"
    "  mul.lo.s64   %rd6, %rd2, %rd4;\n"
    "  mov.u32   %r29, %r30;\n"
    "$L__BB8_3:\n"
    "  cvt.u64.u32   %rd20, %r29;\n"
    "  add.s64   %rd21, %rd3, %rd20;\n"
    "  shl.b64   %rd22, %rd21, 1;\n"
    "  add.s64   %rd23, %rd1, %rd22;\n"
    "  ld.global.nc.u16   %rs1, [%rd23];\n"
    "  add.s64   %rd24, %rd6, %rd20;\n"
    "  shl.b64   %rd25, %rd24, 1;\n"
    "  add.s64   %rd26, %rd5, %rd25;\n"
    "  st.global.u16   [%rd26], %rs1;\n"
    "  add.s32   %r29, %r29, 256;\n"
    "  cvt.u32.u64   %r20, %rd4;\n"
    "  setp.lt.u32   %p3, %r29, %r20;\n"
    "  @%p3 bra   $L__BB8_3;\n"
    "$L__BB8_4:\n"
    "  cvta.to.global.u64   %rd27, %rd15;\n"
    "  shl.b64   %rd28, %rd2, 2;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  ld.global.nc.u32   %r6, [%rd29];\n"
    "  setp.lt.s32   %p4, %r6, 0;\n"
    "  setp.ge.u32   %p5, %r6, %r13;\n"
    "  or.pred    %p6, %p4, %p5;\n"
    "  @%p6 bra   $L__BB8_8;\n"
    "  setp.ge.u32   %p7, %r30, %r3;\n"
    "  @%p7 bra   $L__BB8_8;\n"
    "  cvt.u32.u64   %r21, %rd4;\n"
    "  div.u32   %r22, %r6, %r12;\n"
    "  mul.lo.s32   %r23, %r22, %r12;\n"
    "  sub.s32   %r24, %r6, %r23;\n"
    "  cvt.u64.u32   %rd7, %r24;\n"
    "  add.s64   %rd8, %rd3, %rd4;\n"
    "  add.s32   %r25, %r21, %r3;\n"
    "  cvt.u64.u32   %rd30, %r25;\n"
    "  add.s64   %rd9, %rd3, %rd30;\n"
    "  cvta.to.global.u64   %rd10, %rd18;\n"
    "  cvta.to.global.u64   %rd11, %rd17;\n"
    "  cvt.u64.u32   %rd12, %r11;\n"
    "  mul.wide.u32   %rd13, %r22, %r10;\n"
    "  cvt.u64.u32   %rd14, %r12;\n"
    "$L__BB8_7:\n"
    "  div.u32   %r26, %r30, %r11;\n"
    "  cvt.u64.u32   %rd31, %r26;\n"
    "  add.s64   %rd32, %rd13, %rd31;\n"
    "  mul.lo.s64   %rd33, %rd32, %rd14;\n"
    "  add.s64   %rd34, %rd33, %rd7;\n"
    "  mul.lo.s64   %rd35, %rd34, %rd12;\n"
    "  mul.lo.s32   %r27, %r26, %r11;\n"
    "  sub.s32   %r28, %r30, %r27;\n"
    "  cvt.u64.u32   %rd36, %r28;\n"
    "  add.s64   %rd37, %rd35, %rd36;\n"
    "  cvt.u64.u32   %rd38, %r30;\n"
    "  add.s64   %rd39, %rd8, %rd38;\n"
    "  shl.b64   %rd40, %rd39, 1;\n"
    "  add.s64   %rd41, %rd1, %rd40;\n"
    "  ld.global.nc.u16   %rs2, [%rd41];\n"
    "  shl.b64   %rd42, %rd37, 1;\n"
    "  add.s64   %rd43, %rd11, %rd42;\n"
    "  st.global.u16   [%rd43], %rs2;\n"
    "  add.s64   %rd44, %rd9, %rd38;\n"
    "  shl.b64   %rd45, %rd44, 1;\n"
    "  add.s64   %rd46, %rd1, %rd45;\n"
    "  ld.global.nc.u16   %rs3, [%rd46];\n"
    "  add.s64   %rd47, %rd10, %rd42;\n"
    "  st.global.u16   [%rd47], %rs3;\n"
    "  add.s32   %r30, %r30, 256;\n"
    "  setp.lt.u32   %p8, %r30, %r3;\n"
    "  @%p8 bra   $L__BB8_7;\n"
    "$L__BB8_8:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_nope_prefill_qkv_bf16(\n"
    "  .param .u64 m2_nope_prefill_qkv_bf16_param_0,\n"
    "  .param .u64 m2_nope_prefill_qkv_bf16_param_1,\n"
    "  .param .u64 m2_nope_prefill_qkv_bf16_param_2,\n"
    "  .param .u64 m2_nope_prefill_qkv_bf16_param_3,\n"
    "  .param .u64 m2_nope_prefill_qkv_bf16_param_4,\n"
    "  .param .u64 m2_nope_prefill_qkv_bf16_param_5,\n"
    "  .param .u64 m2_nope_prefill_qkv_bf16_param_6,\n"
    "  .param .u32 m2_nope_prefill_qkv_bf16_param_7,\n"
    "  .param .u32 m2_nope_prefill_qkv_bf16_param_8,\n"
    "  .param .u32 m2_nope_prefill_qkv_bf16_param_9,\n"
    "  .param .u32 m2_nope_prefill_qkv_bf16_param_10,\n"
    "  .param .u32 m2_nope_prefill_qkv_bf16_param_11,\n"
    "  .param .u32 m2_nope_prefill_qkv_bf16_param_12,\n"
    "  .param .u32 m2_nope_prefill_qkv_bf16_param_13\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<11>;\n"
    "  .reg .b16   %rs<6>;\n"
    "  .reg .b32   %r<45>;\n"
    "  .reg .b64   %rd<100>;\n"
    "  ld.param.u64   %rd24, [m2_nope_prefill_qkv_bf16_param_0];\n"
    "  ld.param.u64   %rd25, [m2_nope_prefill_qkv_bf16_param_1];\n"
    "  ld.param.u64   %rd26, [m2_nope_prefill_qkv_bf16_param_2];\n"
    "  ld.param.u64   %rd29, [m2_nope_prefill_qkv_bf16_param_3];\n"
    "  ld.param.u64   %rd30, [m2_nope_prefill_qkv_bf16_param_4];\n"
    "  ld.param.u64   %rd27, [m2_nope_prefill_qkv_bf16_param_5];\n"
    "  ld.param.u64   %rd28, [m2_nope_prefill_qkv_bf16_param_6];\n"
    "  ld.param.u32   %r20, [m2_nope_prefill_qkv_bf16_param_7];\n"
    "  ld.param.u32   %r13, [m2_nope_prefill_qkv_bf16_param_8];\n"
    "  ld.param.u32   %r14, [m2_nope_prefill_qkv_bf16_param_9];\n"
    "  ld.param.u32   %r15, [m2_nope_prefill_qkv_bf16_param_10];\n"
    "  ld.param.u32   %r16, [m2_nope_prefill_qkv_bf16_param_11];\n"
    "  ld.param.u32   %r17, [m2_nope_prefill_qkv_bf16_param_12];\n"
    "  ld.param.u32   %r18, [m2_nope_prefill_qkv_bf16_param_13];\n"
    "  cvta.to.global.u64   %rd1, %rd30;\n"
    "  cvta.to.global.u64   %rd2, %rd29;\n"
    "  cvta.to.global.u64   %rd3, %rd24;\n"
    "  mov.u32 %r19, %ctaid.x;\n"
    "  mul.lo.s32   %r21, %r13, %r20;\n"
    "  setp.ge.u32   %p2, %r19, %r21;\n"
    "  @%p2 bra   $L__BB9_11;\n"
    "  div.u32   %r2, %r19, %r13;\n"
    "  mul.lo.s32   %r23, %r2, %r13;\n"
    "  sub.s32   %r3, %r19, %r23;\n"
    "  mov.u32 %r43, %tid.x;\n"
    "  mul.lo.s32   %r5, %r16, %r15;\n"
    "  shl.b32   %r24, %r5, 1;\n"
    "  mul.lo.s32   %r25, %r16, %r14;\n"
    "  add.s32   %r26, %r24, %r25;\n"
    "  cvt.u64.u32   %rd4, %r19;\n"
    "  mul.wide.u32   %rd5, %r19, %r26;\n"
    "  setp.ge.u32   %p3, %r43, %r25;\n"
    "  @%p3 bra   $L__BB9_4;\n"
    "  mul.wide.u32   %rd6, %r2, %r14;\n"
    "  cvt.u64.u32   %rd7, %r13;\n"
    "  cvt.u64.u32   %rd8, %r3;\n"
    "  cvt.u64.u32   %rd9, %r16;\n"
    "  cvta.to.global.u64   %rd42, %rd26;\n"
    "  mov.u32   %r42, %r43;\n"
    "$L__BB9_3:\n"
    "  div.u32   %r27, %r42, %r16;\n"
    "  cvt.u64.u32   %rd31, %r27;\n"
    "  add.s64   %rd32, %rd6, %rd31;\n"
    "  mul.lo.s64   %rd33, %rd32, %rd7;\n"
    "  add.s64   %rd34, %rd33, %rd8;\n"
    "  mul.lo.s64   %rd35, %rd34, %rd9;\n"
    "  mul.lo.s32   %r28, %r27, %r16;\n"
    "  sub.s32   %r29, %r42, %r28;\n"
    "  cvt.u64.u32   %rd36, %r29;\n"
    "  add.s64   %rd37, %rd35, %rd36;\n"
    "  cvt.u64.u32   %rd38, %r42;\n"
    "  add.s64   %rd39, %rd5, %rd38;\n"
    "  shl.b64   %rd40, %rd39, 1;\n"
    "  add.s64   %rd41, %rd3, %rd40;\n"
    "  ld.global.nc.u16   %rs1, [%rd41];\n"
    "  shl.b64   %rd43, %rd37, 1;\n"
    "  add.s64   %rd44, %rd42, %rd43;\n"
    "  st.global.u16   [%rd44], %rs1;\n"
    "  add.s32   %r42, %r42, 256;\n"
    "  setp.lt.u32   %p4, %r42, %r25;\n"
    "  @%p4 bra   $L__BB9_3;\n"
    "$L__BB9_4:\n"
    "  cvta.to.global.u64   %rd47, %rd25;\n"
    "  shl.b64   %rd48, %rd4, 2;\n"
    "  add.s64   %rd49, %rd47, %rd48;\n"
    "  ld.global.nc.u32   %r8, [%rd49];\n"
    "  setp.gt.s32   %p5, %r8, -1;\n"
    "  setp.lt.u32   %p6, %r8, %r18;\n"
    "  and.pred    %p1, %p5, %p6;\n"
    "  mov.u64   %rd98, 0;\n"
    "  not.pred   %p7, %p1;\n"
    "  mov.u64   %rd99, %rd98;\n"
    "  @%p7 bra   $L__BB9_6;\n"
    "  div.u32   %r31, %r8, %r17;\n"
    "  cvt.u64.u32   %rd50, %r31;\n"
    "  mul.wide.u32   %rd51, %r16, %r15;\n"
    "  cvt.u64.u32   %rd52, %r17;\n"
    "  mul.lo.s64   %rd53, %rd51, %rd52;\n"
    "  mul.lo.s64   %rd98, %rd53, %rd50;\n"
    "  mul.lo.s32   %r32, %r31, %r17;\n"
    "  sub.s32   %r33, %r8, %r32;\n"
    "  cvt.u64.u32   %rd99, %r33;\n"
    "$L__BB9_6:\n"
    "  setp.ge.u32   %p8, %r43, %r5;\n"
    "  @%p8 bra   $L__BB9_11;\n"
    "  cvt.u64.u32   %rd54, %r25;\n"
    "  add.s64   %rd14, %rd5, %rd54;\n"
    "  add.s32   %r35, %r25, %r5;\n"
    "  cvt.u64.u32   %rd55, %r35;\n"
    "  add.s64   %rd15, %rd5, %rd55;\n"
    "  mul.wide.u32   %rd16, %r2, %r15;\n"
    "  cvt.u64.u32   %rd17, %r13;\n"
    "  cvt.u64.u32   %rd18, %r3;\n"
    "  cvt.u64.u32   %rd19, %r16;\n"
    "  @%p1 bra   $L__BB9_9;\n"
    "  bra.uni   $L__BB9_8;\n"
    "$L__BB9_9:\n"
    "  cvta.to.global.u64   %rd21, %rd27;\n"
    "  cvta.to.global.u64   %rd22, %rd28;\n"
    "  cvt.u64.u32   %rd23, %r17;\n"
    "$L__BB9_10:\n"
    "  cvt.u64.u32   %rd73, %r43;\n"
    "  add.s64   %rd74, %rd14, %rd73;\n"
    "  shl.b64   %rd75, %rd74, 1;\n"
    "  add.s64   %rd76, %rd3, %rd75;\n"
    "  ld.global.nc.u16   %rs4, [%rd76];\n"
    "  add.s64   %rd77, %rd15, %rd73;\n"
    "  shl.b64   %rd78, %rd77, 1;\n"
    "  add.s64   %rd79, %rd3, %rd78;\n"
    "  ld.global.nc.u16   %rs5, [%rd79];\n"
    "  div.u32   %r39, %r43, %r16;\n"
    "  cvt.u64.u32   %rd80, %r39;\n"
    "  add.s64   %rd81, %rd16, %rd80;\n"
    "  mul.lo.s64   %rd82, %rd81, %rd17;\n"
    "  add.s64   %rd83, %rd82, %rd18;\n"
    "  mul.lo.s64   %rd84, %rd83, %rd19;\n"
    "  mul.lo.s32   %r40, %r39, %r16;\n"
    "  sub.s32   %r41, %r43, %r40;\n"
    "  cvt.u64.u32   %rd85, %r41;\n"
    "  add.s64   %rd86, %rd84, %rd85;\n"
    "  shl.b64   %rd87, %rd86, 1;\n"
    "  add.s64   %rd88, %rd2, %rd87;\n"
    "  st.global.u16   [%rd88], %rs4;\n"
    "  add.s64   %rd89, %rd1, %rd87;\n"
    "  st.global.u16   [%rd89], %rs5;\n"
    "  mul.lo.s64   %rd90, %rd80, %rd23;\n"
    "  add.s64   %rd91, %rd90, %rd99;\n"
    "  mul.lo.s64   %rd92, %rd91, %rd19;\n"
    "  add.s64   %rd93, %rd98, %rd85;\n"
    "  add.s64   %rd94, %rd93, %rd92;\n"
    "  shl.b64   %rd95, %rd94, 1;\n"
    "  add.s64   %rd96, %rd21, %rd95;\n"
    "  st.global.u16   [%rd96], %rs4;\n"
    "  add.s64   %rd97, %rd22, %rd95;\n"
    "  st.global.u16   [%rd97], %rs5;\n"
    "  add.s32   %r43, %r43, 256;\n"
    "  setp.lt.u32   %p10, %r43, %r5;\n"
    "  @%p10 bra   $L__BB9_10;\n"
    "  bra.uni   $L__BB9_11;\n"
    "$L__BB9_8:\n"
    "  cvt.u64.u32   %rd56, %r43;\n"
    "  add.s64   %rd57, %rd14, %rd56;\n"
    "  shl.b64   %rd58, %rd57, 1;\n"
    "  add.s64   %rd59, %rd3, %rd58;\n"
    "  ld.global.nc.u16   %rs2, [%rd59];\n"
    "  add.s64   %rd60, %rd15, %rd56;\n"
    "  shl.b64   %rd61, %rd60, 1;\n"
    "  add.s64   %rd62, %rd3, %rd61;\n"
    "  ld.global.nc.u16   %rs3, [%rd62];\n"
    "  div.u32   %r36, %r43, %r16;\n"
    "  cvt.u64.u32   %rd63, %r36;\n"
    "  add.s64   %rd64, %rd16, %rd63;\n"
    "  mul.lo.s64   %rd65, %rd64, %rd17;\n"
    "  add.s64   %rd66, %rd65, %rd18;\n"
    "  mul.lo.s64   %rd67, %rd66, %rd19;\n"
    "  mul.lo.s32   %r37, %r36, %r16;\n"
    "  sub.s32   %r38, %r43, %r37;\n"
    "  cvt.u64.u32   %rd68, %r38;\n"
    "  add.s64   %rd69, %rd67, %rd68;\n"
    "  shl.b64   %rd70, %rd69, 1;\n"
    "  add.s64   %rd71, %rd2, %rd70;\n"
    "  st.global.u16   [%rd71], %rs2;\n"
    "  add.s64   %rd72, %rd1, %rd70;\n"
    "  st.global.u16   [%rd72], %rs3;\n"
    "  add.s32   %r43, %r43, 256;\n"
    "  setp.lt.u32   %p9, %r43, %r5;\n"
    "  @%p9 bra   $L__BB9_8;\n"
    "$L__BB9_11:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_bhsd_to_bsd_bf16(\n"
    "  .param .u64 m2_bhsd_to_bsd_bf16_param_0,\n"
    "  .param .u64 m2_bhsd_to_bsd_bf16_param_1,\n"
    "  .param .u32 m2_bhsd_to_bsd_bf16_param_2,\n"
    "  .param .u32 m2_bhsd_to_bsd_bf16_param_3,\n"
    "  .param .u32 m2_bhsd_to_bsd_bf16_param_4,\n"
    "  .param .u32 m2_bhsd_to_bsd_bf16_param_5\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<4>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .b32   %r<20>;\n"
    "  .reg .b64   %rd<23>;\n"
    "  ld.param.u64   %rd8, [m2_bhsd_to_bsd_bf16_param_0];\n"
    "  ld.param.u64   %rd9, [m2_bhsd_to_bsd_bf16_param_1];\n"
    "  ld.param.u32   %r10, [m2_bhsd_to_bsd_bf16_param_2];\n"
    "  ld.param.u32   %r6, [m2_bhsd_to_bsd_bf16_param_3];\n"
    "  ld.param.u32   %r7, [m2_bhsd_to_bsd_bf16_param_4];\n"
    "  ld.param.u32   %r8, [m2_bhsd_to_bsd_bf16_param_5];\n"
    "  mov.u32 %r9, %ctaid.x;\n"
    "  mul.lo.s32   %r11, %r7, %r10;\n"
    "  setp.ge.u32   %p1, %r9, %r11;\n"
    "  @%p1 bra   $L__BB10_4;\n"
    "  mov.u32 %r19, %tid.x;\n"
    "  mul.lo.s32   %r3, %r8, %r6;\n"
    "  setp.ge.u32   %p2, %r19, %r3;\n"
    "  @%p2 bra   $L__BB10_4;\n"
    "  div.u32   %r13, %r9, %r7;\n"
    "  mul.wide.u32   %rd1, %r13, %r6;\n"
    "  cvt.u64.u32   %rd2, %r7;\n"
    "  mul.lo.s32   %r14, %r13, %r7;\n"
    "  sub.s32   %r15, %r9, %r14;\n"
    "  cvt.u64.u32   %rd3, %r15;\n"
    "  cvt.u64.u32   %rd4, %r8;\n"
    "  cvta.to.global.u64   %rd5, %rd9;\n"
    "  cvta.to.global.u64   %rd6, %rd8;\n"
    "  mul.wide.u32   %rd7, %r9, %r3;\n"
    "$L__BB10_3:\n"
    "  div.u32   %r16, %r19, %r8;\n"
    "  cvt.u64.u32   %rd10, %r16;\n"
    "  add.s64   %rd11, %rd1, %rd10;\n"
    "  mul.lo.s64   %rd12, %rd11, %rd2;\n"
    "  add.s64   %rd13, %rd12, %rd3;\n"
    "  mul.lo.s64   %rd14, %rd13, %rd4;\n"
    "  mul.lo.s32   %r17, %r16, %r8;\n"
    "  sub.s32   %r18, %r19, %r17;\n"
    "  cvt.u64.u32   %rd15, %r18;\n"
    "  add.s64   %rd16, %rd14, %rd15;\n"
    "  shl.b64   %rd17, %rd16, 1;\n"
    "  add.s64   %rd18, %rd6, %rd17;\n"
    "  ld.global.nc.u16   %rs1, [%rd18];\n"
    "  cvt.u64.u32   %rd19, %r19;\n"
    "  add.s64   %rd20, %rd7, %rd19;\n"
    "  shl.b64   %rd21, %rd20, 1;\n"
    "  add.s64   %rd22, %rd5, %rd21;\n"
    "  st.global.u16   [%rd22], %rs1;\n"
    "  add.s32   %r19, %r19, 256;\n"
    "  setp.lt.u32   %p3, %r19, %r3;\n"
    "  @%p3 bra   $L__BB10_3;\n"
    "$L__BB10_4:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_step_prep(\n"
    "  .param .u64 m2_step_prep_param_0,\n"
    "  .param .u64 m2_step_prep_param_1,\n"
    "  .param .u64 m2_step_prep_param_2,\n"
    "  .param .u64 m2_step_prep_param_3,\n"
    "  .param .u64 m2_step_prep_param_4,\n"
    "  .param .u32 m2_step_prep_param_5,\n"
    "  .param .u32 m2_step_prep_param_6\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<6>;\n"
    "  .reg .b32   %r<23>;\n"
    "  .reg .b64   %rd<23>;\n"
    "  ld.param.u64   %rd10, [m2_step_prep_param_0];\n"
    "  ld.param.u64   %rd11, [m2_step_prep_param_1];\n"
    "  ld.param.u64   %rd12, [m2_step_prep_param_2];\n"
    "  ld.param.u64   %rd13, [m2_step_prep_param_3];\n"
    "  ld.param.u64   %rd14, [m2_step_prep_param_4];\n"
    "  ld.param.u32   %r7, [m2_step_prep_param_5];\n"
    "  ld.param.u32   %r8, [m2_step_prep_param_6];\n"
    "  mov.u32 %r22, %tid.x;\n"
    "  setp.ge.u32   %p1, %r22, %r7;\n"
    "  @%p1 bra   $L__BB11_10;\n"
    "  cvt.u64.u32   %rd1, %r8;\n"
    "  cvta.to.global.u64   %rd2, %rd10;\n"
    "  cvta.to.global.u64   %rd3, %rd12;\n"
    "  cvta.to.global.u64   %rd4, %rd13;\n"
    "  cvta.to.global.u64   %rd5, %rd11;\n"
    "$L__BB11_2:\n"
    "  cvt.u64.u32   %rd6, %r22;\n"
    "  mul.wide.u32   %rd15, %r22, 4;\n"
    "  add.s64   %rd7, %rd2, %rd15;\n"
    "  ld.global.u32   %r3, [%rd7];\n"
    "  setp.lt.s32   %p2, %r3, 0;\n"
    "  add.s64   %rd8, %rd3, %rd15;\n"
    "  add.s64   %rd9, %rd4, %rd15;\n"
    "  @%p2 bra   $L__BB11_8;\n"
    "  shr.u32   %r4, %r3, 4;\n"
    "  setp.lt.u32   %p3, %r4, %r8;\n"
    "  @%p3 bra   $L__BB11_5;\n"
    "  bra.uni   $L__BB11_4;\n"
    "$L__BB11_5:\n"
    "  mul.lo.s64   %rd17, %rd6, %rd1;\n"
    "  cvt.u64.u32   %rd18, %r4;\n"
    "  add.s64   %rd19, %rd17, %rd18;\n"
    "  shl.b64   %rd20, %rd19, 2;\n"
    "  add.s64   %rd21, %rd5, %rd20;\n"
    "  ld.global.nc.u32   %r5, [%rd21];\n"
    "  setp.gt.u32   %p4, %r5, 134217727;\n"
    "  @%p4 bra   $L__BB11_7;\n"
    "  bra.uni   $L__BB11_6;\n"
    "$L__BB11_7:\n"
    "  mov.u32   %r16, 2;\n"
    "  red.global.or.b32 [%rd14], %r16;\n"
    "  mov.u32   %r17, -1;\n"
    "  st.global.u32   [%rd8], %r17;\n"
    "  mov.u32   %r18, 0;\n"
    "  st.global.u32   [%rd9], %r18;\n"
    "  bra.uni   $L__BB11_9;\n"
    "$L__BB11_8:\n"
    "  mov.u32   %r19, -1;\n"
    "  st.global.u32   [%rd8], %r19;\n"
    "  mov.u32   %r20, 0;\n"
    "  st.global.u32   [%rd9], %r20;\n"
    "  bra.uni   $L__BB11_9;\n"
    "$L__BB11_4:\n"
    "  mov.u32   %r10, 1;\n"
    "  red.global.or.b32 [%rd14], %r10;\n"
    "  mov.u32   %r11, -1;\n"
    "  st.global.u32   [%rd8], %r11;\n"
    "  mov.u32   %r12, 0;\n"
    "  st.global.u32   [%rd9], %r12;\n"
    "  bra.uni   $L__BB11_9;\n"
    "$L__BB11_6:\n"
    "  add.s32   %r13, %r3, 1;\n"
    "  st.global.u32   [%rd7], %r13;\n"
    "  and.b32    %r14, %r3, 15;\n"
    "  bfi.b32   %r15, %r5, %r14, 4, 28;\n"
    "  st.global.u32   [%rd8], %r15;\n"
    "  st.global.u32   [%rd9], %r13;\n"
    "$L__BB11_9:\n"
    "  cvt.u32.u64   %r21, %rd6;\n"
    "  add.s32   %r22, %r21, 256;\n"
    "  setp.lt.u32   %p5, %r22, %r7;\n"
    "  @%p5 bra   $L__BB11_2;\n"
    "$L__BB11_10:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry m2_bf16_gemv_m1(\n"
    "  .param .u64 m2_bf16_gemv_m1_param_0,\n"
    "  .param .u64 m2_bf16_gemv_m1_param_1,\n"
    "  .param .u64 m2_bf16_gemv_m1_param_2,\n"
    "  .param .u32 m2_bf16_gemv_m1_param_3,\n"
    "  .param .u32 m2_bf16_gemv_m1_param_4,\n"
    "  .param .u32 m2_bf16_gemv_m1_param_5\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<108>;\n"
    "  .reg .b32   %r<105>;\n"
    "  .reg .b64   %rd<32>;\n"
    "  ld.param.u64   %rd11, [m2_bf16_gemv_m1_param_0];\n"
    "  ld.param.u64   %rd12, [m2_bf16_gemv_m1_param_1];\n"
    "  ld.param.u64   %rd13, [m2_bf16_gemv_m1_param_2];\n"
    "  ld.param.u32   %r13, [m2_bf16_gemv_m1_param_3];\n"
    "  ld.param.u32   %r9, [m2_bf16_gemv_m1_param_4];\n"
    "  ld.param.u32   %r10, [m2_bf16_gemv_m1_param_5];\n"
    "  cvta.to.global.u64   %rd1, %rd13;\n"
    "  mov.u32 %r11, %tid.x;\n"
    "  shr.u32   %r14, %r11, 5;\n"
    "  and.b32    %r1, %r11, 31;\n"
    "  mov.u32 %r12, %ctaid.x;\n"
    "  shl.b32   %r15, %r12, 2;\n"
    "  add.s32   %r2, %r15, %r14;\n"
    "  setp.ge.u32   %p1, %r2, %r13;\n"
    "  @%p1 bra   $L__BB12_11;\n"
    "  cvta.to.global.u64   %rd2, %rd11;\n"
    "  cvt.u64.u32   %rd3, %r2;\n"
    "  mul.wide.u32   %rd4, %r2, %r9;\n"
    "  shr.u32   %r3, %r9, 3;\n"
    "  setp.ge.u32   %p2, %r1, %r3;\n"
    "  mov.f32   %f107, 0f00000000;\n"
    "  @%p2 bra   $L__BB12_7;\n"
    "  not.b32   %r16, %r1;\n"
    "  add.s32   %r4, %r3, %r16;\n"
    "  and.b32    %r17, %r4, 32;\n"
    "  setp.ne.s32   %p3, %r17, 0;\n"
    "  mov.f32   %f107, 0f00000000;\n"
    "  mov.u32   %r104, %r1;\n"
    "  @%p3 bra   $L__BB12_4;\n"
    "  shl.b64   %rd15, %rd4, 1;\n"
    "  add.s64   %rd16, %rd12, %rd15;\n"
    "  mul.wide.u32   %rd17, %r1, 16;\n"
    "  add.s64   %rd18, %rd2, %rd17;\n"
    "  ld.global.nc.v4.u32   {%r38, %r39, %r40, %r41}, [%rd18];\n"
    "  add.s64   %rd14, %rd16, %rd17;\n"
    "  ld.global.cs.v4.u32 {%r18, %r19, %r20, %r21}, [%rd14];\n"
    "  shl.b32   %r22, %r38, 16;\n"
    "  mov.b32 %f11, %r22;\n"
    "  and.b32    %r23, %r38, -65536;\n"
    "  mov.b32 %f12, %r23;\n"
    "  shl.b32   %r24, %r18, 16;\n"
    "  mov.b32 %f13, %r24;\n"
    "  and.b32    %r25, %r18, -65536;\n"
    "  mov.b32 %f14, %r25;\n"
    "  mul.f32   %f27, %f12, %f14;\n"
    "  fma.rn.f32   %f28, %f11, %f13, %f27;\n"
    "  add.f32   %f29, %f28, 0f00000000;\n"
    "  shl.b32   %r26, %r39, 16;\n"
    "  mov.b32 %f15, %r26;\n"
    "  and.b32    %r27, %r39, -65536;\n"
    "  mov.b32 %f16, %r27;\n"
    "  shl.b32   %r28, %r19, 16;\n"
    "  mov.b32 %f17, %r28;\n"
    "  and.b32    %r29, %r19, -65536;\n"
    "  mov.b32 %f18, %r29;\n"
    "  mul.f32   %f30, %f16, %f18;\n"
    "  fma.rn.f32   %f31, %f15, %f17, %f30;\n"
    "  add.f32   %f32, %f29, %f31;\n"
    "  shl.b32   %r30, %r40, 16;\n"
    "  mov.b32 %f19, %r30;\n"
    "  and.b32    %r31, %r40, -65536;\n"
    "  mov.b32 %f20, %r31;\n"
    "  shl.b32   %r32, %r20, 16;\n"
    "  mov.b32 %f21, %r32;\n"
    "  and.b32    %r33, %r20, -65536;\n"
    "  mov.b32 %f22, %r33;\n"
    "  mul.f32   %f33, %f20, %f22;\n"
    "  fma.rn.f32   %f34, %f19, %f21, %f33;\n"
    "  add.f32   %f35, %f32, %f34;\n"
    "  shl.b32   %r34, %r41, 16;\n"
    "  mov.b32 %f23, %r34;\n"
    "  and.b32    %r35, %r41, -65536;\n"
    "  mov.b32 %f24, %r35;\n"
    "  shl.b32   %r36, %r21, 16;\n"
    "  mov.b32 %f25, %r36;\n"
    "  and.b32    %r37, %r21, -65536;\n"
    "  mov.b32 %f26, %r37;\n"
    "  mul.f32   %f36, %f24, %f26;\n"
    "  fma.rn.f32   %f37, %f23, %f25, %f36;\n"
    "  add.f32   %f107, %f35, %f37;\n"
    "  or.b32    %r104, %r1, 32;\n"
    "$L__BB12_4:\n"
    "  and.b32    %r46, %r4, -32;\n"
    "  setp.eq.s32   %p4, %r46, 0;\n"
    "  @%p4 bra   $L__BB12_7;\n"
    "  mul.wide.u32   %rd19, %r104, 8;\n"
    "  shl.b64   %rd20, %rd19, 1;\n"
    "  add.s64   %rd21, %rd2, %rd20;\n"
    "  add.s64   %rd31, %rd21, 512;\n"
    "  add.s64   %rd22, %rd19, %rd4;\n"
    "  shl.b64   %rd23, %rd22, 1;\n"
    "  add.s64   %rd30, %rd12, %rd23;\n"
    "$L__BB12_6:\n"
    "  ld.global.nc.v4.u32   {%r87, %r88, %r89, %r90}, [%rd31+-512];\n"
    "  ld.global.cs.v4.u32 {%r47, %r48, %r49, %r50}, [%rd30];\n"
    "  shl.b32   %r51, %r87, 16;\n"
    "  mov.b32 %f38, %r51;\n"
    "  and.b32    %r52, %r87, -65536;\n"
    "  mov.b32 %f39, %r52;\n"
    "  shl.b32   %r53, %r47, 16;\n"
    "  mov.b32 %f40, %r53;\n"
    "  and.b32    %r54, %r47, -65536;\n"
    "  mov.b32 %f41, %r54;\n"
    "  mul.f32   %f70, %f39, %f41;\n"
    "  fma.rn.f32   %f71, %f38, %f40, %f70;\n"
    "  add.f32   %f72, %f107, %f71;\n"
    "  shl.b32   %r55, %r88, 16;\n"
    "  mov.b32 %f42, %r55;\n"
    "  and.b32    %r56, %r88, -65536;\n"
    "  mov.b32 %f43, %r56;\n"
    "  shl.b32   %r57, %r48, 16;\n"
    "  mov.b32 %f44, %r57;\n"
    "  and.b32    %r58, %r48, -65536;\n"
    "  mov.b32 %f45, %r58;\n"
    "  mul.f32   %f73, %f43, %f45;\n"
    "  fma.rn.f32   %f74, %f42, %f44, %f73;\n"
    "  add.f32   %f75, %f72, %f74;\n"
    "  shl.b32   %r59, %r89, 16;\n"
    "  mov.b32 %f46, %r59;\n"
    "  and.b32    %r60, %r89, -65536;\n"
    "  mov.b32 %f47, %r60;\n"
    "  shl.b32   %r61, %r49, 16;\n"
    "  mov.b32 %f48, %r61;\n"
    "  and.b32    %r62, %r49, -65536;\n"
    "  mov.b32 %f49, %r62;\n"
    "  mul.f32   %f76, %f47, %f49;\n"
    "  fma.rn.f32   %f77, %f46, %f48, %f76;\n"
    "  add.f32   %f78, %f75, %f77;\n"
    "  shl.b32   %r63, %r90, 16;\n"
    "  mov.b32 %f50, %r63;\n"
    "  and.b32    %r64, %r90, -65536;\n"
    "  mov.b32 %f51, %r64;\n"
    "  shl.b32   %r65, %r50, 16;\n"
    "  mov.b32 %f52, %r65;\n"
    "  and.b32    %r66, %r50, -65536;\n"
    "  mov.b32 %f53, %r66;\n"
    "  mul.f32   %f79, %f51, %f53;\n"
    "  fma.rn.f32   %f80, %f50, %f52, %f79;\n"
    "  add.f32   %f81, %f78, %f80;\n"
    "  ld.global.nc.v4.u32   {%r95, %r96, %r97, %r98}, [%rd31];\n"
    "  add.s64   %rd25, %rd30, 512;\n"
    "  ld.global.cs.v4.u32 {%r67, %r68, %r69, %r70}, [%rd25];\n"
    "  shl.b32   %r71, %r95, 16;\n"
    "  mov.b32 %f54, %r71;\n"
    "  and.b32    %r72, %r95, -65536;\n"
    "  mov.b32 %f55, %r72;\n"
    "  shl.b32   %r73, %r67, 16;\n"
    "  mov.b32 %f56, %r73;\n"
    "  and.b32    %r74, %r67, -65536;\n"
    "  mov.b32 %f57, %r74;\n"
    "  mul.f32   %f82, %f55, %f57;\n"
    "  fma.rn.f32   %f83, %f54, %f56, %f82;\n"
    "  add.f32   %f84, %f81, %f83;\n"
    "  shl.b32   %r75, %r96, 16;\n"
    "  mov.b32 %f58, %r75;\n"
    "  and.b32    %r76, %r96, -65536;\n"
    "  mov.b32 %f59, %r76;\n"
    "  shl.b32   %r77, %r68, 16;\n"
    "  mov.b32 %f60, %r77;\n"
    "  and.b32    %r78, %r68, -65536;\n"
    "  mov.b32 %f61, %r78;\n"
    "  mul.f32   %f85, %f59, %f61;\n"
    "  fma.rn.f32   %f86, %f58, %f60, %f85;\n"
    "  add.f32   %f87, %f84, %f86;\n"
    "  shl.b32   %r79, %r97, 16;\n"
    "  mov.b32 %f62, %r79;\n"
    "  and.b32    %r80, %r97, -65536;\n"
    "  mov.b32 %f63, %r80;\n"
    "  shl.b32   %r81, %r69, 16;\n"
    "  mov.b32 %f64, %r81;\n"
    "  and.b32    %r82, %r69, -65536;\n"
    "  mov.b32 %f65, %r82;\n"
    "  mul.f32   %f88, %f63, %f65;\n"
    "  fma.rn.f32   %f89, %f62, %f64, %f88;\n"
    "  add.f32   %f90, %f87, %f89;\n"
    "  shl.b32   %r83, %r98, 16;\n"
    "  mov.b32 %f66, %r83;\n"
    "  and.b32    %r84, %r98, -65536;\n"
    "  mov.b32 %f67, %r84;\n"
    "  shl.b32   %r85, %r70, 16;\n"
    "  mov.b32 %f68, %r85;\n"
    "  and.b32    %r86, %r70, -65536;\n"
    "  mov.b32 %f69, %r86;\n"
    "  mul.f32   %f91, %f67, %f69;\n"
    "  fma.rn.f32   %f92, %f66, %f68, %f91;\n"
    "  add.f32   %f107, %f90, %f92;\n"
    "  add.s64   %rd31, %rd31, 1024;\n"
    "  add.s64   %rd30, %rd30, 1024;\n"
    "  add.s32   %r104, %r104, 64;\n"
    "  setp.lt.u32   %p5, %r104, %r3;\n"
    "  @%p5 bra   $L__BB12_6;\n"
    "$L__BB12_7:\n"
    "  shfl.sync.bfly.b32 %f93, %f107, 16, 31, -1;\n"
    "  add.f32   %f96, %f107, %f93;\n"
    "  shfl.sync.bfly.b32 %f95, %f96, 8, 31, -1;\n"
    "  add.f32   %f98, %f96, %f95;\n"
    "  shfl.sync.bfly.b32 %f97, %f98, 4, 31, -1;\n"
    "  add.f32   %f100, %f98, %f97;\n"
    "  shfl.sync.bfly.b32 %f99, %f100, 2, 31, -1;\n"
    "  add.f32   %f102, %f100, %f99;\n"
    "  shfl.sync.bfly.b32 %f101, %f102, 1, 31, -1;\n"
    "  add.f32   %f7, %f102, %f101;\n"
    "  setp.ne.s32   %p6, %r1, 0;\n"
    "  @%p6 bra   $L__BB12_11;\n"
    "  setp.eq.s32   %p7, %r10, 0;\n"
    "  @%p7 bra   $L__BB12_10;\n"
    "  shl.b64   %rd26, %rd3, 2;\n"
    "  add.s64   %rd27, %rd1, %rd26;\n"
    "  st.global.f32   [%rd27], %f7;\n"
    "  bra.uni   $L__BB12_11;\n"
    "$L__BB12_10:\n"
    "  cvt.rn.bf16.f32 %rs1, %f7;\n"
    "  shl.b64   %rd28, %rd3, 1;\n"
    "  add.s64   %rd29, %rd1, %rd28;\n"
    "  st.global.u16   [%rd29], %rs1;\n"
    "$L__BB12_11:\n"
    "  ret;\n"
    "}\n";
/* END GENERATED RT_M2_PTX */

/* ---------------------------------------------------------------------------
 * Host-side validation & launch dispatch
 * ------------------------------------------------------------------------- */
enum {
    RT_M2_FN_CONV_PREFILL_Z0 = 0,
    RT_M2_FN_CONV_PREFILL_INIT,
    RT_M2_FN_CONV_STEP,
    RT_M2_FN_SSD_PREFILL,
    RT_M2_FN_GROUP_RMSNORM,
    RT_M2_FN_SSD_STEP_DIRECT,
    RT_M2_FN_SSD_STEP_SPLIT,
    RT_M2_FN_RELU2_BF16,
    RT_M2_FN_NOPE_KV_WRITE,
    RT_M2_FN_NOPE_PREFILL_QKV,
    RT_M2_FN_BHSD_TO_BSD,
    RT_M2_FN_STEP_PREP,
    RT_M2_FN_BF16_GEMV_M1,
    RT_M2_NFN
};

#define RT_M2_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)

static bool rt_m2_supported(const RtState *st) {
    int arch = 0;
    return st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           strncmp(st->sm_arch, "sm_", 3) == 0 &&
           rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
}

static bool rt_m2_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.m2_mod) return true;
    if (st->cu.is_capturing) {
        RT_M2_ERR("ERR_CAPTURE", "run M2_PREPARE before CUDA Graph capture");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_M2_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_M2_ERR("ERR_CUDA", "cuModuleLoadDataEx(mamba2) failed: %d", r);
        return false;
    }
    static const char *const names[RT_M2_NFN] = {
        "m2_conv1d_silu_prefill_z0",
        "m2_conv1d_silu_prefill_init",
        "m2_conv1d_silu_step",
        "m2_ssd_scan_prefill",
        "m2_group_rmsnorm_gated",
        "m2_ssd_step_direct",
        "m2_ssd_step_split",
        "m2_relu2_bf16",
        "m2_nope_kv_write_bf16",
        "m2_nope_prefill_qkv_bf16",
        "m2_bhsd_to_bsd_bf16",
        "m2_step_prep",
        "m2_bf16_gemv_m1"
    };
    CUfunction fn[RT_M2_NFN];
    for (int i = 0; i < RT_M2_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_M2_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    memcpy(st->cu.m2_fn, fn, sizeof(fn));
    st->cu.m2_mod = mod;
    return true;
}

static bool rt_m2_slot(RtState *st, const char *tok, bool optional, RtSlot **out) {
    uint64_t h = 0;
    *out = NULL;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) return optional;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr) return false;
    *out = s;
    return true;
}

static bool rt_m2_fits(const RtSlot *s, RtDtype dt, uint64_t numel) {
    return s && s->dtype == dt && (uint64_t)s->numel >= numel;
}

static bool rt_m2_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    CUdeviceptr a0 = a->dev_ptr, a1 = a->dev_ptr + a->nbytes;
    CUdeviceptr b0 = b->dev_ptr, b1 = b->dev_ptr + b->nbytes;
    return a0 < b1 && b0 < a1;
}

static bool rt_m2_parse_f64(const char *s, double *out) {
    if (!s || !s[0]) return false;
    errno = 0;
    char *end = NULL;
    double v = strtod(s, &end);
    if (errno != 0 || end == s || *end != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

static bool rt_m2_mul2(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_m2_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0;
    return !__builtin_mul_overflow(a, b, &t) && !__builtin_mul_overflow(t, c, out);
}

static bool rt_m2_mul4(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t *out) {
    uint64_t t1 = 0, t2 = 0;
    return !__builtin_mul_overflow(a, b, &t1) &&
           !__builtin_mul_overflow(t1, c, &t2) &&
           !__builtin_mul_overflow(t2, d, out);
}

static int rt_m2_launch(RtState *st, int fni, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                        void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.m2_fn[fni], gx, gy, gz, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_M2_ERR("ERR_CUDA", "cuLaunchKernel(mamba2 fn %d) failed: %d", fni, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* M2_CONV1D_SILU_PREFILL proj conv_w conv_b conv_state out B S C_conv proj_stride xbc_off has_init */
static int rt_m2_conv1d_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *proj, *cw, *cb, *cs, *out;
    int B = 0, S = 0, C = 0, ps = 0, xoff = 0, hinit = 0;
    if (!rt_m2_slot(st, a[0], false, &proj) || !rt_m2_slot(st, a[1], false, &cw) ||
        !rt_m2_slot(st, a[2], true, &cb) || !rt_m2_slot(st, a[3], false, &cs) ||
        !rt_m2_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &S) || !rt_parse_int(a[7], &C) ||
        !rt_parse_int(a[8], &ps) || !rt_parse_int(a[9], &xoff) || !rt_parse_int(a[10], &hinit)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: bad handles or integers");
        return -1;
    }
    if (B < 1 || B > 65535 || S < 1 || S > 4194304 || C < 1 || C > 1048576 ||
        ps < 1 || xoff < 0 || (uint64_t)xoff + (uint64_t)C > (uint64_t)ps ||
        (hinit != 0 && hinit != 1)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: invalid dims");
        return -1;
    }
    uint64_t n_proj = 0, n_cw = 0, n_cs = 0, n_out = 0;
    if (!rt_m2_mul3((uint64_t)B, (uint64_t)S, (uint64_t)ps, &n_proj) ||
        !rt_m2_mul2((uint64_t)C, 4u, &n_cw) ||
        !rt_m2_mul3((uint64_t)B, 3u, (uint64_t)C, &n_cs) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)S, (uint64_t)C, &n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: size overflow");
        return -1;
    }
    if (!rt_m2_fits(proj, DT_BF16, n_proj) || !rt_m2_fits(cw, DT_BF16, n_cw) ||
        (cb && !rt_m2_fits(cb, DT_BF16, (uint64_t)C)) ||
        !rt_m2_fits(cs, DT_BF16, n_cs) || !rt_m2_fits(out, DT_BF16, n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: bf16 slot shape mismatch");
        return -1;
    }
    if ((cw->dev_ptr & 7u) != 0u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: conv_w must be 8-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(cs, proj) || rt_m2_overlap(cs, cw) || rt_m2_overlap(cs, cb) || rt_m2_overlap(cs, out) ||
        rt_m2_overlap(out, proj) || rt_m2_overlap(out, cw) || rt_m2_overlap(out, cb)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_PREFILL: output aliasing forbidden");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pp = proj->dev_ptr, pcw = cw->dev_ptr, pcb = cb ? cb->dev_ptr : 0;
    CUdeviceptr pcs = cs->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uC = (uint32_t)C;
    uint32_t ups = (uint32_t)ps, uxoff = (uint32_t)xoff;
    void *params[] = {&pp, &pcw, &pcb, &pcs, &po, &uB, &uS, &uC, &ups, &uxoff};
    unsigned gx = (unsigned)((uC + 255u) / 256u);
    if (hinit == 0 && uS <= 65535u * 64u) {
        unsigned gz = (unsigned)((uS + 63u) / 64u);
        return rt_m2_launch(st, RT_M2_FN_CONV_PREFILL_Z0, gx, (unsigned)uB, gz, 256u, params, errcode, errbuf, errsz);
    }
    if (hinit == 0) {
        CUresult zr = st->cu.cuMemsetD8Async(cs->dev_ptr, 0, n_cs * 2u, st->cu.stream);
        if (zr != CUDA_SUCCESS) {
            RT_M2_ERR("ERR_CUDA", "M2_CONV1D_SILU_PREFILL: memset conv_state failed: %d", zr);
            return -1;
        }
    }
    return rt_m2_launch(st, RT_M2_FN_CONV_PREFILL_INIT, gx, (unsigned)uB, 1u, 256u, params, errcode, errbuf, errsz);
}

/* M2_CONV1D_SILU_STEP proj conv_w conv_b conv_state out B C_conv proj_stride xbc_off */
static int rt_m2_conv1d_step(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *proj, *cw, *cb, *cs, *out;
    int B = 0, C = 0, ps = 0, xoff = 0;
    if (!rt_m2_slot(st, a[0], false, &proj) || !rt_m2_slot(st, a[1], false, &cw) ||
        !rt_m2_slot(st, a[2], true, &cb) || !rt_m2_slot(st, a[3], false, &cs) ||
        !rt_m2_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &C) ||
        !rt_parse_int(a[7], &ps) || !rt_parse_int(a[8], &xoff)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: bad handles or integers");
        return -1;
    }
    if (B < 1 || B > 65535 || C < 1 || C > 1048576 || ps < 1 || xoff < 0 ||
        (uint64_t)xoff + (uint64_t)C > (uint64_t)ps) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: invalid dims");
        return -1;
    }
    uint64_t n_proj = 0, n_cw = 0, n_cs = 0, n_out = 0;
    if (!rt_m2_mul2((uint64_t)B, (uint64_t)ps, &n_proj) ||
        !rt_m2_mul2((uint64_t)C, 4u, &n_cw) ||
        !rt_m2_mul3((uint64_t)B, 3u, (uint64_t)C, &n_cs) ||
        !rt_m2_mul2((uint64_t)B, (uint64_t)C, &n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: size overflow");
        return -1;
    }
    if (!rt_m2_fits(proj, DT_BF16, n_proj) || !rt_m2_fits(cw, DT_BF16, n_cw) ||
        (cb && !rt_m2_fits(cb, DT_BF16, (uint64_t)C)) ||
        !rt_m2_fits(cs, DT_BF16, n_cs) || !rt_m2_fits(out, DT_BF16, n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: bf16 slot shape mismatch");
        return -1;
    }
    if ((cw->dev_ptr & 7u) != 0u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: conv_w must be 8-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(cs, proj) || rt_m2_overlap(cs, cw) || rt_m2_overlap(cs, cb) || rt_m2_overlap(cs, out) ||
        rt_m2_overlap(out, proj) || rt_m2_overlap(out, cw) || rt_m2_overlap(out, cb)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_CONV1D_SILU_STEP: output aliasing forbidden");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pp = proj->dev_ptr, pcw = cw->dev_ptr, pcb = cb ? cb->dev_ptr : 0;
    CUdeviceptr pcs = cs->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uC = (uint32_t)C, ups = (uint32_t)ps, uxoff = (uint32_t)xoff;
    void *params[] = {&pp, &pcw, &pcb, &pcs, &po, &uB, &uC, &ups, &uxoff};
    return rt_m2_launch(st, RT_M2_FN_CONV_STEP, (unsigned)((uC + 255u) / 256u), (unsigned)uB, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_SSD_SCAN_PREFILL xbc proj A_log dt_bias D_w ssm_state out_y B S H P N G proj_stride dt_off init_zero */
static int rt_m2_ssd_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *xbc, *proj, *alog, *dtb, *dw, *ssm, *outy;
    int B = 0, S = 0, H = 0, P = 0, N = 0, G = 0, ps = 0, dto = 0, iz = 0;
    if (!rt_m2_slot(st, a[0], false, &xbc) || !rt_m2_slot(st, a[1], false, &proj) ||
        !rt_m2_slot(st, a[2], false, &alog) || !rt_m2_slot(st, a[3], false, &dtb) ||
        !rt_m2_slot(st, a[4], false, &dw) || !rt_m2_slot(st, a[5], false, &ssm) ||
        !rt_m2_slot(st, a[6], false, &outy) ||
        !rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &S) || !rt_parse_int(a[9], &H) ||
        !rt_parse_int(a[10], &P) || !rt_parse_int(a[11], &N) || !rt_parse_int(a[12], &G) ||
        !rt_parse_int(a[13], &ps) || !rt_parse_int(a[14], &dto) || !rt_parse_int(a[15], &iz)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: bad handles or integers");
        return -1;
    }
    if (B < 1 || B > 65535 || S < 1 || S > 4194304 || H < 1 || H > 65535 ||
        P < 1 || P > 1024 || N < 1 || N > 128 || G < 1 || G > H || (H % G) != 0 ||
        ps < 1 || dto < 0 || (uint64_t)dto + (uint64_t)H > (uint64_t)ps || (iz != 0 && iz != 1)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: invalid dims");
        return -1;
    }
    uint64_t d_in = 0, gn = 0, c_conv = 0, n_xbc = 0, n_proj = 0, n_ssm = 0, n_y = 0;
    if (!rt_m2_mul2((uint64_t)H, (uint64_t)P, &d_in) ||
        !rt_m2_mul2((uint64_t)G, (uint64_t)N, &gn) ||
        __builtin_add_overflow(d_in, gn * 2u, &c_conv) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)S, c_conv, &n_xbc) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)S, (uint64_t)ps, &n_proj) ||
        !rt_m2_mul4((uint64_t)B, (uint64_t)H, (uint64_t)P, (uint64_t)N, &n_ssm) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)S, d_in, &n_y)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: size overflow");
        return -1;
    }
    if (!rt_m2_fits(xbc, DT_BF16, n_xbc) || !rt_m2_fits(proj, DT_BF16, n_proj) ||
        !rt_m2_fits(alog, DT_BF16, (uint64_t)H) || !rt_m2_fits(dtb, DT_BF16, (uint64_t)H) ||
        !rt_m2_fits(dw, DT_BF16, (uint64_t)H) || !rt_m2_fits(ssm, DT_F32, n_ssm) ||
        !rt_m2_fits(outy, DT_BF16, n_y)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: slot dtype or shape mismatch");
        return -1;
    }
    if ((N % 4) == 0 && (ssm->dev_ptr & 15u) != 0u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: ssm_state must be 16-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(ssm, outy) || rt_m2_overlap(ssm, xbc) || rt_m2_overlap(ssm, proj) ||
        rt_m2_overlap(ssm, alog) || rt_m2_overlap(ssm, dtb) || rt_m2_overlap(ssm, dw) ||
        rt_m2_overlap(outy, xbc) || rt_m2_overlap(outy, proj) ||
        rt_m2_overlap(outy, alog) || rt_m2_overlap(outy, dtb) || rt_m2_overlap(outy, dw)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_SCAN_PREFILL: output aliasing forbidden");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr px = xbc->dev_ptr, pp = proj->dev_ptr, pa = alog->dev_ptr;
    CUdeviceptr pdt = dtb->dev_ptr, pdw = dw->dev_ptr, pssm = ssm->dev_ptr, py = outy->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uH = (uint32_t)H, uP = (uint32_t)P;
    uint32_t uN = (uint32_t)N, uG = (uint32_t)G, ups = (uint32_t)ps, udto = (uint32_t)dto, uiz = (uint32_t)iz;
    void *params[] = {&px, &pp, &pa, &pdt, &pdw, &pssm, &py,
                      &uB, &uS, &uH, &uP, &uN, &uG, &ups, &udto, &uiz};
    unsigned gx = (unsigned)((uP + 15u) / 16u);
    return rt_m2_launch(st, RT_M2_FN_SSD_PREFILL, gx, (unsigned)uH, (unsigned)uB, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_GROUP_RMSNORM_GATED y z_src norm_w out M D_in n_groups z_stride z_off eps */
static int rt_m2_group_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *y, *zs, *nw, *out;
    int M = 0, D = 0, ng = 0, zst = 0, zoff = 0;
    double eps_d = 0.0;
    if (!rt_m2_slot(st, a[0], false, &y) || !rt_m2_slot(st, a[1], false, &zs) ||
        !rt_m2_slot(st, a[2], false, &nw) || !rt_m2_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &D) || !rt_parse_int(a[6], &ng) ||
        !rt_parse_int(a[7], &zst) || !rt_parse_int(a[8], &zoff) ||
        !rt_m2_parse_f64(a[9], &eps_d) || !(eps_d >= 0.0) || !isfinite(eps_d)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: bad args");
        return -1;
    }
    if (M < 1 || M > (1 << 24) || D < 1 || ng < 1 || (D % ng) != 0 ||
        zst < 1 || zoff < 0 || (uint64_t)zoff + (uint64_t)D > (uint64_t)zst) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: invalid dims");
        return -1;
    }
    uint64_t n_md = 0, n_z = 0, gx64 = 0;
    if (!rt_m2_mul2((uint64_t)M, (uint64_t)D, &n_md) ||
        !rt_m2_mul2((uint64_t)M, (uint64_t)zst, &n_z) ||
        !rt_m2_mul2((uint64_t)M, (uint64_t)ng, &gx64) || gx64 > 2147483647u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: size overflow");
        return -1;
    }
    if (!rt_m2_fits(y, DT_BF16, n_md) || !rt_m2_fits(zs, DT_BF16, n_z) ||
        !rt_m2_fits(nw, DT_BF16, (uint64_t)D) || !rt_m2_fits(out, DT_BF16, n_md)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: bf16 shape mismatch");
        return -1;
    }
    if ((out != y && rt_m2_overlap(out, y)) || rt_m2_overlap(out, zs) || rt_m2_overlap(out, nw)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_GROUP_RMSNORM_GATED: invalid aliasing");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr py = y->dev_ptr, pz = zs->dev_ptr, pnw = nw->dev_ptr, po = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uD = (uint32_t)D, ung = (uint32_t)ng, uzst = (uint32_t)zst, uzoff = (uint32_t)zoff;
    float eps = (float)eps_d;
    void *params[] = {&py, &pz, &pnw, &po, &uM, &uD, &ung, &uzst, &uzoff, &eps};
    return rt_m2_launch(st, RT_M2_FN_GROUP_RMSNORM, (unsigned)gx64, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_SSD_STEP xbc proj A_log dt_bias D_w norm_w ssm_state out ws sem B H P N G proj_stride z_off dt_off eps */
static int rt_m2_ssd_step(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *xbc, *proj, *alog, *dtb, *dw, *nw, *ssm, *out, *ws, *sem;
    int B = 0, H = 0, P = 0, N = 0, G = 0, ps = 0, zoff = 0, dto = 0;
    double eps_d = 0.0;
    if (!rt_m2_slot(st, a[0], false, &xbc) || !rt_m2_slot(st, a[1], false, &proj) ||
        !rt_m2_slot(st, a[2], false, &alog) || !rt_m2_slot(st, a[3], false, &dtb) ||
        !rt_m2_slot(st, a[4], false, &dw) || !rt_m2_slot(st, a[5], false, &nw) ||
        !rt_m2_slot(st, a[6], false, &ssm) || !rt_m2_slot(st, a[7], false, &out) ||
        !rt_m2_slot(st, a[8], true, &ws) || !rt_m2_slot(st, a[9], true, &sem) ||
        !rt_parse_int(a[10], &B) || !rt_parse_int(a[11], &H) || !rt_parse_int(a[12], &P) ||
        !rt_parse_int(a[13], &N) || !rt_parse_int(a[14], &G) || !rt_parse_int(a[15], &ps) ||
        !rt_parse_int(a[16], &zoff) || !rt_parse_int(a[17], &dto) ||
        !rt_m2_parse_f64(a[18], &eps_d) || !(eps_d >= 0.0) || !isfinite(eps_d)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: bad args");
        return -1;
    }
    if (B < 1 || B > 65535 || H < 1 || H > 65535 || P < 1 || P > 1024 ||
        N < 1 || N > 128 || G < 1 || G > H || (H % G) != 0 ||
        ps < 1 || zoff < 0 || dto < 0) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: invalid dims");
        return -1;
    }
    uint64_t d_in = 0, gs = 0, gn = 0, c_conv = 0, n_xbc = 0, n_proj = 0, n_ssm = 0, n_out = 0;
    if (!rt_m2_mul2((uint64_t)H, (uint64_t)P, &d_in) ||
        !rt_m2_mul2((uint64_t)(H / G), (uint64_t)P, &gs) ||
        !rt_m2_mul2((uint64_t)G, (uint64_t)N, &gn) ||
        __builtin_add_overflow(d_in, gn * 2u, &c_conv) ||
        (uint64_t)zoff + d_in > (uint64_t)ps || (uint64_t)dto + (uint64_t)H > (uint64_t)ps ||
        !rt_m2_mul2((uint64_t)B, c_conv, &n_xbc) ||
        !rt_m2_mul2((uint64_t)B, (uint64_t)ps, &n_proj) ||
        !rt_m2_mul4((uint64_t)B, (uint64_t)H, (uint64_t)P, (uint64_t)N, &n_ssm) ||
        !rt_m2_mul2((uint64_t)B, d_in, &n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: size overflow or stride bounds");
        return -1;
    }
    if (!rt_m2_fits(xbc, DT_BF16, n_xbc) || !rt_m2_fits(proj, DT_BF16, n_proj) ||
        !rt_m2_fits(alog, DT_BF16, (uint64_t)H) || !rt_m2_fits(dtb, DT_BF16, (uint64_t)H) ||
        !rt_m2_fits(dw, DT_BF16, (uint64_t)H) || !rt_m2_fits(nw, DT_BF16, d_in) ||
        !rt_m2_fits(ssm, DT_F32, n_ssm) || !rt_m2_fits(out, DT_BF16, n_out)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: slot dtype or shape mismatch");
        return -1;
    }
    if ((N % 4) == 0 && (ssm->dev_ptr & 15u) != 0u) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: ssm_state must be 16-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(ssm, out) || rt_m2_overlap(ssm, xbc) || rt_m2_overlap(ssm, proj) ||
        rt_m2_overlap(ssm, alog) || rt_m2_overlap(ssm, dtb) || rt_m2_overlap(ssm, dw) || rt_m2_overlap(ssm, nw) ||
        rt_m2_overlap(out, xbc) || rt_m2_overlap(out, proj) || rt_m2_overlap(out, alog) ||
        rt_m2_overlap(out, dtb) || rt_m2_overlap(out, dw) || rt_m2_overlap(out, nw)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: output aliasing forbidden");
        return -1;
    }

    bool use_split = ((uint64_t)B * (uint64_t)G < 64u) && (H / G > 1) && (ws != NULL) && (sem != NULL);
    if (!use_split && gs > 2048u) {
        if (ws != NULL && sem != NULL && H / G > 1) {
            use_split = true;
        } else {
            RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: group_size > 2048 requires ws and sem");
            return -1;
        }
    }
    if (use_split) {
        uint64_t n_ws = 0, n_sem = 0;
        if (!rt_m2_mul2((uint64_t)B, d_in + (uint64_t)H, &n_ws) ||
            !rt_m2_mul2((uint64_t)B, (uint64_t)G, &n_sem) ||
            !rt_m2_fits(ws, DT_F32, n_ws) ||
            !(sem->dtype == DT_I32 || sem->dtype == DT_U32) || (uint64_t)sem->numel < n_sem) {
            RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: bad ws f32[B*(D_in+H)] or sem i32/u32[B*G]");
            return -1;
        }
        if (rt_m2_overlap(ws, ssm) || rt_m2_overlap(ws, out) || rt_m2_overlap(ws, sem) ||
            rt_m2_overlap(ws, xbc) || rt_m2_overlap(ws, proj) || rt_m2_overlap(ws, alog) ||
            rt_m2_overlap(ws, dtb) || rt_m2_overlap(ws, dw) || rt_m2_overlap(ws, nw) ||
            rt_m2_overlap(sem, ssm) || rt_m2_overlap(sem, out) || rt_m2_overlap(sem, xbc) ||
            rt_m2_overlap(sem, proj) || rt_m2_overlap(sem, alog) || rt_m2_overlap(sem, dtb) ||
            rt_m2_overlap(sem, dw) || rt_m2_overlap(sem, nw)) {
            RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: ws/sem aliasing forbidden");
            return -1;
        }
    }
    if ((uint64_t)B * (uint64_t)(use_split ? H : G) > 0x7fffffffULL) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_SSD_STEP: grid overflow");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr px = xbc->dev_ptr, pp = proj->dev_ptr, pa = alog->dev_ptr;
    CUdeviceptr pdt = dtb->dev_ptr, pdw = dw->dev_ptr, pnw = nw->dev_ptr;
    CUdeviceptr pssm = ssm->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uH = (uint32_t)H, uP = (uint32_t)P, uN = (uint32_t)N, uG = (uint32_t)G;
    uint32_t ups = (uint32_t)ps, uzoff = (uint32_t)zoff, udto = (uint32_t)dto;
    float eps = (float)eps_d;

    if (use_split) {
        CUdeviceptr pws = ws->dev_ptr, psem = sem->dev_ptr;
        void *params[] = {&px, &pp, &pa, &pdt, &pdw, &pnw, &pssm, &po, &pws, &psem,
                          &uB, &uH, &uP, &uN, &uG, &ups, &uzoff, &udto, &eps};
        return rt_m2_launch(st, RT_M2_FN_SSD_STEP_SPLIT, (unsigned)(uB * uH), 1u, 1u, 256u,
                            params, errcode, errbuf, errsz);
    }
    void *params[] = {&px, &pp, &pa, &pdt, &pdw, &pnw, &pssm, &po,
                      &uB, &uH, &uP, &uN, &uG, &ups, &uzoff, &udto, &eps};
    return rt_m2_launch(st, RT_M2_FN_SSD_STEP_DIRECT, (unsigned)(uB * uG), 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_RELU2_BF16 x out numel */
static int rt_m2_relu2_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *out;
    uint64_t numel = 0;
    if (!rt_m2_slot(st, a[0], false, &x) || !rt_m2_slot(st, a[1], false, &out) ||
        !rt_parse_u64(a[2], &numel) || numel == 0 || numel > (UINT64_C(1) << 34)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_RELU2_BF16 expects x out numel>=1");
        return -1;
    }
    if (!rt_m2_fits(x, DT_BF16, numel) || !rt_m2_fits(out, DT_BF16, numel)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_RELU2_BF16: bf16 slot too small");
        return -1;
    }
    if (out != x && rt_m2_overlap(out, x)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_RELU2_BF16: partial aliasing forbidden");
        return -1;
    }
    if ((numel >= 8u) && (((x->dev_ptr & 15u) != 0u) || ((out->dev_ptr & 15u) != 0u))) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_RELU2_BF16: buffers must be 16-byte aligned");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr px = x->dev_ptr, po = out->dev_ptr;
    uint64_t blocks = ((numel + 7u) / 8u + 255u) / 256u;
    if (blocks < 1u) blocks = 1u;
    if (blocks > 65535u) blocks = 65535u;
    void *params[] = {&px, &po, &numel};
    return rt_m2_launch(st, RT_M2_FN_RELU2_BF16, (unsigned)blocks, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_NOPE_KV_WRITE_BF16 qkv slot_mapping q_out k_cache v_cache B Hq Hkv D block_size */
static int rt_m2_nope_kv_write(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *sl, *qo, *kc, *vc;
    int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    if (!rt_m2_slot(st, a[0], false, &qkv) || !rt_m2_slot(st, a[1], false, &sl) ||
        !rt_m2_slot(st, a[2], false, &qo) || !rt_m2_slot(st, a[3], false, &kc) ||
        !rt_m2_slot(st, a[4], false, &vc) ||
        !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &Hq) || !rt_parse_int(a[7], &Hkv) ||
        !rt_parse_int(a[8], &D) || !rt_parse_int(a[9], &bs)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: bad args");
        return -1;
    }
    if (B < 1 || B > 65535 || Hq < 1 || Hkv < 1 || D < 1 || bs != 16) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: invalid dims (block_size must be 16)");
        return -1;
    }
    uint64_t qw = 0, n_qkv = 0, n_qo = 0, kv_per_slot = 0, kv_per_blk = 0;
    uint64_t tot_h = (uint64_t)Hq + 2ULL * (uint64_t)Hkv;
    if (!rt_m2_mul2(tot_h, (uint64_t)D, &qw) ||
        !rt_m2_mul2((uint64_t)B, qw, &n_qkv) ||
        !rt_m2_mul3((uint64_t)B, (uint64_t)Hq, (uint64_t)D, &n_qo) ||
        !rt_m2_mul2((uint64_t)Hkv, (uint64_t)D, &kv_per_slot) ||
        !rt_m2_mul2(kv_per_slot, (uint64_t)bs, &kv_per_blk) || kv_per_blk == 0) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: size overflow");
        return -1;
    }
    uint64_t k_blks = (uint64_t)kc->numel / kv_per_blk;
    uint64_t v_blks = (uint64_t)vc->numel / kv_per_blk;
    uint64_t max_blks = v_blks < k_blks ? v_blks : k_blks;
    uint64_t max_slots = 0;
    if (!rt_m2_mul2(max_blks, (uint64_t)bs, &max_slots) || max_slots == 0 ||
        !rt_m2_fits(qkv, DT_BF16, n_qkv) || !rt_m2_fits(sl, DT_I32, (uint64_t)B) ||
        !rt_m2_fits(qo, DT_BF16, n_qo) || kc->dtype != DT_BF16 || vc->dtype != DT_BF16) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: slot shape mismatch");
        return -1;
    }
    if (rt_m2_overlap(qo, qkv) || rt_m2_overlap(qo, sl) || rt_m2_overlap(qo, kc) || rt_m2_overlap(qo, vc) ||
        rt_m2_overlap(kc, qkv) || rt_m2_overlap(kc, sl) || rt_m2_overlap(vc, qkv) || rt_m2_overlap(vc, sl) ||
        rt_m2_overlap(kc, vc)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_KV_WRITE_BF16: output aliasing forbidden");
        return -1;
    }
    if (max_slots > UINT32_MAX) max_slots = UINT32_MAX;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pqkv = qkv->dev_ptr, psl = sl->dev_ptr, pqo = qo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t uB = (uint32_t)B, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv, uD = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, ums = (uint32_t)max_slots;
    void *params[] = {&pqkv, &psl, &pqo, &pkc, &pvc, &uB, &uHq, &uHkv, &uD, &ubs, &ums};
    return rt_m2_launch(st, RT_M2_FN_NOPE_KV_WRITE, (unsigned)uB, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_NOPE_PREFILL_QKV_BF16 qkv slots q_bhsd k_bhsd v_bhsd k_cache v_cache B S Hq Hkv D block_size */
static int rt_m2_nope_prefill_qkv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *sl, *qb, *kb, *vb, *kc, *vc;
    int B = 0, S = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    if (!rt_m2_slot(st, a[0], false, &qkv) || !rt_m2_slot(st, a[1], false, &sl) ||
        !rt_m2_slot(st, a[2], false, &qb) || !rt_m2_slot(st, a[3], false, &kb) ||
        !rt_m2_slot(st, a[4], false, &vb) || !rt_m2_slot(st, a[5], false, &kc) ||
        !rt_m2_slot(st, a[6], false, &vc) ||
        !rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &S) || !rt_parse_int(a[9], &Hq) ||
        !rt_parse_int(a[10], &Hkv) || !rt_parse_int(a[11], &D) || !rt_parse_int(a[12], &bs)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: bad args");
        return -1;
    }
    if (B < 1 || B > 65535 || S < 1 || S > 4194304 || Hq < 1 || Hkv < 1 || D < 1 || bs != 16) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: invalid dims");
        return -1;
    }
    uint64_t tok = 0, qw = 0, n_qkv = 0, n_qb = 0, n_kb = 0, kv_per_slot = 0, kv_per_blk = 0;
    uint64_t tot_h = (uint64_t)Hq + 2ULL * (uint64_t)Hkv;
    if (!rt_m2_mul2((uint64_t)B, (uint64_t)S, &tok) || tok > 2147483647u ||
        !rt_m2_mul2(tot_h, (uint64_t)D, &qw) ||
        !rt_m2_mul2(tok, qw, &n_qkv) ||
        !rt_m2_mul3(tok, (uint64_t)Hq, (uint64_t)D, &n_qb) ||
        !rt_m2_mul3(tok, (uint64_t)Hkv, (uint64_t)D, &n_kb) ||
        !rt_m2_mul2((uint64_t)Hkv, (uint64_t)D, &kv_per_slot) ||
        !rt_m2_mul2(kv_per_slot, (uint64_t)bs, &kv_per_blk) || kv_per_blk == 0) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: size overflow");
        return -1;
    }
    uint64_t k_blks = (uint64_t)kc->numel / kv_per_blk;
    uint64_t v_blks = (uint64_t)vc->numel / kv_per_blk;
    uint64_t max_blks = v_blks < k_blks ? v_blks : k_blks;
    uint64_t max_slots = 0;
    if (!rt_m2_mul2(max_blks, (uint64_t)bs, &max_slots) || max_slots == 0 ||
        !rt_m2_fits(qkv, DT_BF16, n_qkv) || !rt_m2_fits(sl, DT_I32, tok) ||
        !rt_m2_fits(qb, DT_BF16, n_qb) || !rt_m2_fits(kb, DT_BF16, n_kb) || !rt_m2_fits(vb, DT_BF16, n_kb) ||
        kc->dtype != DT_BF16 || vc->dtype != DT_BF16) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: slot shape mismatch");
        return -1;
    }
    RtSlot *pouts[5] = {qb, kb, vb, kc, vc};
    for (int i = 0; i < 5; ++i) {
        if (rt_m2_overlap(pouts[i], qkv) || rt_m2_overlap(pouts[i], sl)) {
            RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: output aliasing forbidden");
            return -1;
        }
        for (int j = i + 1; j < 5; ++j) {
            if (rt_m2_overlap(pouts[i], pouts[j])) {
                RT_M2_ERR("ERR_INVALID_ARG", "M2_NOPE_PREFILL_QKV_BF16: output aliasing forbidden");
                return -1;
            }
        }
    }
    if (max_slots > UINT32_MAX) max_slots = UINT32_MAX;
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pqkv = qkv->dev_ptr, psl = sl->dev_ptr;
    CUdeviceptr pqb = qb->dev_ptr, pkb = kb->dev_ptr, pvb = vb->dev_ptr;
    CUdeviceptr pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv;
    uint32_t uD = (uint32_t)D, ubs = (uint32_t)bs, ums = (uint32_t)max_slots;
    void *params[] = {&pqkv, &psl, &pqb, &pkb, &pvb, &pkc, &pvc,
                      &uB, &uS, &uHq, &uHkv, &uD, &ubs, &ums};
    return rt_m2_launch(st, RT_M2_FN_NOPE_PREFILL_QKV, (unsigned)tok, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_BHSD_TO_BSD_BF16 src dst B H S D */
static int rt_m2_bhsd_to_bsd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *src, *dst;
    int B = 0, H = 0, S = 0, D = 0;
    if (!rt_m2_slot(st, a[0], false, &src) || !rt_m2_slot(st, a[1], false, &dst) ||
        !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &H) ||
        !rt_parse_int(a[4], &S) || !rt_parse_int(a[5], &D)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BHSD_TO_BSD_BF16: bad args");
        return -1;
    }
    if (B < 1 || H < 1 || S < 1 || D < 1) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BHSD_TO_BSD_BF16: dims must be >= 1");
        return -1;
    }
    uint64_t tok = 0, numel = 0;
    if (!rt_m2_mul2((uint64_t)B, (uint64_t)S, &tok) || tok > 2147483647u ||
        !rt_m2_mul3(tok, (uint64_t)H, (uint64_t)D, &numel)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BHSD_TO_BSD_BF16: size overflow");
        return -1;
    }
    if (!rt_m2_fits(src, DT_BF16, numel) || !rt_m2_fits(dst, DT_BF16, numel) || rt_m2_overlap(src, dst)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BHSD_TO_BSD_BF16: distinct bf16 slots required");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
    uint32_t uB = (uint32_t)B, uH = (uint32_t)H, uS = (uint32_t)S, uD = (uint32_t)D;
    void *params[] = {&ps, &pd, &uB, &uH, &uS, &uD};
    return rt_m2_launch(st, RT_M2_FN_BHSD_TO_BSD, (unsigned)tok, 1u, 1u, 256u,
                        params, errcode, errbuf, errsz);
}

/* M2_STEP_PREP ctx bt slots attn B mbps err */
static int rt_m2_step_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ctx, *bt, *slots, *attn, *err;
    int B = 0, mbps = 0;
    if (!rt_m2_slot(st, a[0], false, &ctx) || !rt_m2_slot(st, a[1], false, &bt) ||
        !rt_m2_slot(st, a[2], false, &slots) || !rt_m2_slot(st, a[3], false, &attn) ||
        !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &mbps) ||
        !rt_m2_slot(st, a[6], false, &err)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_STEP_PREP: bad args");
        return -1;
    }
    uint64_t n_bt = 0;
    if (B < 1 || B > 1024 || mbps < 1 || !rt_m2_mul2((uint64_t)B, (uint64_t)mbps, &n_bt)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_STEP_PREP: invalid B or mbps");
        return -1;
    }
    if (!rt_m2_fits(ctx, DT_I32, (uint64_t)B) || !rt_m2_fits(bt, DT_I32, n_bt) ||
        !rt_m2_fits(slots, DT_I32, (uint64_t)B) || !rt_m2_fits(attn, DT_I32, (uint64_t)B) ||
        !(err->dtype == DT_I32 || err->dtype == DT_U32) || err->numel < 1) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_STEP_PREP: i32 slot mismatch");
        return -1;
    }
    RtSlot *all[5] = {ctx, bt, slots, attn, err};
    for (int i = 0; i < 5; ++i) {
        for (int j = i + 1; j < 5; ++j) {
            if (rt_m2_overlap(all[i], all[j])) {
                RT_M2_ERR("ERR_INVALID_ARG", "M2_STEP_PREP: buffers must be distinct");
                return -1;
            }
        }
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pc = ctx->dev_ptr, pbt = bt->dev_ptr, psl = slots->dev_ptr;
    CUdeviceptr pa = attn->dev_ptr, pe = err->dev_ptr;
    uint32_t uB = (uint32_t)B, um = (uint32_t)mbps;
    void *params[] = {&pc, &pbt, &psl, &pa, &pe, &uB, &um};
    return rt_m2_launch(st, RT_M2_FN_STEP_PREP, 1u, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* M2_BF16_GEMV x w out N K (M=1; out is bf16 or f32) */
static int rt_m2_bf16_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *w, *out;
    int N = 0, K = 0;
    if (!rt_m2_slot(st, a[0], false, &x) || !rt_m2_slot(st, a[1], false, &w) ||
        !rt_m2_slot(st, a[2], false, &out) ||
        !rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: bad args");
        return -1;
    }
    uint64_t n_w = 0;
    if (N < 1 || K < 8 || (K % 8) != 0 || !rt_m2_mul2((uint64_t)N, (uint64_t)K, &n_w)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: requires N>=1, K>=8, K%%8==0");
        return -1;
    }
    bool out_f32 = (out->dtype == DT_F32);
    if (!rt_m2_fits(x, DT_BF16, (uint64_t)K) || !rt_m2_fits(w, DT_BF16, n_w) ||
        !(out->dtype == DT_BF16 || out->dtype == DT_F32) || (uint64_t)out->numel < (uint64_t)N) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: slot dtype or shape mismatch");
        return -1;
    }
    if (((x->dev_ptr & 15u) != 0u) || ((w->dev_ptr & 15u) != 0u)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: x and w must be 16-byte aligned");
        return -1;
    }
    if (rt_m2_overlap(out, x) || rt_m2_overlap(out, w)) {
        RT_M2_ERR("ERR_INVALID_ARG", "M2_BF16_GEMV: output aliasing forbidden");
        return -1;
    }
    if (!rt_m2_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, po = out->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K, uf = out_f32 ? 1u : 0u;
    void *params[] = {&px, &pw, &po, &uN, &uK, &uf};
    return rt_m2_launch(st, RT_M2_FN_BF16_GEMV_M1, (unsigned)((uN + 3u) / 4u), 1u, 1u, 128u,
                        params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not an M2_ verb. */
static int rt_cuda_mamba2_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "M2_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"M2_PREPARE", 0},
        {"M2_CONV1D_SILU_PREFILL", 11},
        {"M2_CONV1D_SILU_STEP", 9},
        {"M2_SSD_SCAN_PREFILL", 16},
        {"M2_GROUP_RMSNORM_GATED", 10},
        {"M2_SSD_STEP", 19},
        {"M2_RELU2_BF16", 3},
        {"M2_NOPE_KV_WRITE_BF16", 10},
        {"M2_NOPE_PREFILL_QKV_BF16", 13},
        {"M2_BHSD_TO_BSD_BF16", 6},
        {"M2_STEP_PREP", 7},
        {"M2_BF16_GEMV", 5},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_M2_ERR("ERR_PARSE", "unknown M2 verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_M2_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_m2_supported(st)) {
        RT_M2_ERR("ERR_UNSUPPORTED", "M2 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
    case 0: return rt_m2_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    case 1: return rt_m2_conv1d_prefill(st, a, errcode, errbuf, errsz);
    case 2: return rt_m2_conv1d_step(st, a, errcode, errbuf, errsz);
    case 3: return rt_m2_ssd_prefill(st, a, errcode, errbuf, errsz);
    case 4: return rt_m2_group_rmsnorm(st, a, errcode, errbuf, errsz);
    case 5: return rt_m2_ssd_step(st, a, errcode, errbuf, errsz);
    case 6: return rt_m2_relu2_bf16(st, a, errcode, errbuf, errsz);
    case 7: return rt_m2_nope_kv_write(st, a, errcode, errbuf, errsz);
    case 8: return rt_m2_nope_prefill_qkv(st, a, errcode, errbuf, errsz);
    case 9: return rt_m2_bhsd_to_bsd(st, a, errcode, errbuf, errsz);
    case 10: return rt_m2_step_prep(st, a, errcode, errbuf, errsz);
    case 11: return rt_m2_bf16_gemv(st, a, errcode, errbuf, errsz);
    default: return -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_MAMBA2_H */
