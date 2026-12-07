#ifndef ALIEN_ML_RT_CUDA_MXFP4_H
#define ALIEN_ML_RT_CUDA_MXFP4_H

/* -------------------------------------------------------------------------
 * Native OCP MXFP4 (E2M1 + UE8M0 block-32) + Sink-Attention + Sliding-Window
 * + Grouped MoE Clamped-SwiGLU CUDA kernels for GptOss serving.
 *
 * All kernels are stream-ordered and CUDA-Graph capturable once MXFP4_PREPARE
 * has loaded the module.
 *
 * RT_MXFP4_PTX is generated from the CUDA C reference source in the `#if 0`
 * block below (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3, ".version" pinned
 * to 7.0; ptxas -arch=sm_80/sm_90 -v: 0 stack, 0 spill stores, 0 spill loads).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>

#if 0
---- mxfp4_kernels.cu (CUDA C reference source of RT_MXFP4_PTX) ----
// Alien-ML native MXFP4 + Sink-Attention + MoE kernels (source for RT_MXFP4_PTX).

typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned char u8;
typedef unsigned long long u64;
typedef int i32;
struct __align__(16) u32x4 { u32 x, y, z, w; };

static __device__ __forceinline__ u32 tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_y() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_z() { u32 r; asm("mov.u32 %0, %%ctaid.z;" : "=r"(r)); return r; }
static __device__ __forceinline__ void bar_sync() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ float bits_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u32 f_bits(float x) { u32 r; asm("mov.b32 %0, %1;" : "=r"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float fmaf(float a, float b, float c) {
    float r; asm("fma.rn.f32 %0, %1, %2, %3;" : "=f"(r) : "f"(a), "f"(b), "f"(c)); return r;
}
static __device__ __forceinline__ float fmaxf(float a, float b) {
    float r; asm("max.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r;
}
static __device__ __forceinline__ float fminf(float a, float b) {
    float r; asm("min.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r;
}
static __device__ __forceinline__ float rsqrtf(float x) {
    float s; asm("sqrt.rn.f32 %0, %1;" : "=f"(s) : "f"(x)); return 1.0f / s;
}
static __device__ __forceinline__ float expf(float x) {
    float y = fmaxf(x, -88.0f) * 1.4426950408889634f;
    float r; asm("ex2.approx.f32 %0, %1;" : "=f"(r) : "f"(y)); return r;
}
static __device__ __forceinline__ u16 f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float bf2f(u16 h) { return bits_f(((u32)h) << 16); }
static __device__ __forceinline__ u32 pack_bf2(float lo, float hi) {
    u32 r;
    asm("cvt.rn.bf16x2.f32 %0, %1, %2;" : "=r"(r) : "f"(hi), "f"(lo));
    return r;
}
static __device__ __forceinline__ float shfl_bfly_f(float v, u32 mask) {
    float r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, 0xffffffff;" : "=f"(r) : "f"(v), "r"(mask));
    return r;
}
static __device__ __forceinline__ float warp_sum(float v) {
    v += shfl_bfly_f(v, 16u);
    v += shfl_bfly_f(v, 8u);
    v += shfl_bfly_f(v, 4u);
    v += shfl_bfly_f(v, 2u);
    v += shfl_bfly_f(v, 1u);
    return v;
}
static __device__ __forceinline__ u32x4 ld_cs_v4(const u32x4 *p) {
    u32x4 v;
    asm volatile("ld.global.cs.v4.u32 {%0, %1, %2, %3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w) : "l"(p));
    return v;
}
static __device__ __forceinline__ u32x4 ld_nc_v4(const u32x4 *p) {
    u32x4 v;
    asm volatile("ld.global.nc.v4.u32 {%0, %1, %2, %3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w) : "l"(p));
    return v;
}
static __device__ __forceinline__ u32 atom_add_smem(u32 *p, u32 v) {
    u32 o;
    asm volatile("{ .reg .u64 sp; cvta.to.shared.u64 sp, %1; atom.shared.add.u32 %0, [sp], %2; }"
                 : "=r"(o) : "l"(p), "r"(v) : "memory");
    return o;
}

// OCP UE8M0 -> f32: 2^(e - 127); e==0 -> 2^-127 (0x00400000 subnormal), e==255 -> qNaN.
static __device__ __forceinline__ float ue8m0_to_f32(u32 e) {
    u32 bits = (e == 0u) ? 0x00400000u : ((e == 255u) ? 0x7fc00000u : (e << 23));
    return bits_f(bits);
}

// OCP E2M1 nibble (0..15) -> exact f32 in {-6,-4,-3,-2,-1.5,-1,-0.5,-0,+0,+0.5,+1,+1.5,+2,+3,+4,+6}.
// Pure integer bit construction (0 cvt, 0 smem, 0 bank conflicts):
// m==0 -> 0x0000, m==1 -> 0x3F00, m>=2 -> 0x3F00 + (m << 6), shifted to f32 high-16 + sign bit.
static __device__ __forceinline__ float e2m1_val(u32 nib) {
    u32 m = nib & 7u;
    u32 bf = (m >= 2u) ? (0x3F00u + (m << 6)) : (m ? 0x3F00u : 0u);
    u32 bits = (bf << 16) | ((nib & 8u) << 28);
    return bits_f(bits);
}

// Decode 4 OCP E2M1 nibbles (bits 0..15 of w16) -> two packed bf16x2 registers via 4x 1-cycle prmt.b32!
// Zero cvt, zero smem, zero bank conflicts, 100% bit-exact OCP E2M1 magnitudes & signs!
static __device__ __forceinline__ void decode4_e2m1_bf2(u32 w16, u32 &bf01, u32 &bf23) {
    u32 sel = w16 & 0x7777u;
    u32 hi4, lo4;
    asm("prmt.b32 %0, %1, %2, %3;" : "=r"(hi4) : "r"(0x3F3F3F00u), "r"(0x40404040u), "r"(sel));
    asm("prmt.b32 %0, %1, %2, %3;" : "=r"(lo4) : "r"(0xC0800000u), "r"(0xC0804000u), "r"(sel));
    asm("prmt.b32 %0, %1, %2, 0x5140;" : "=r"(bf01) : "r"(lo4), "r"(hi4));
    asm("prmt.b32 %0, %1, %2, 0x7362;" : "=r"(bf23) : "r"(lo4), "r"(hi4));
    bf01 |= ((w16 & 0x0008u) << 12) | ((w16 & 0x0080u) << 24);
    bf23 |= ((w16 & 0x0800u) << 4)  | ((w16 & 0x8000u) << 16);
}

static __device__ __forceinline__ u32 fma_bf2(u32 a, u32 b, u32 c) {
    u32 r;
    asm("fma.rn.bf16x2 %0, %1, %2, %3;" : "=r"(r) : "r"(a), "r"(b), "r"(c));
    return r;
}

static __device__ __forceinline__ float sum_bf2(u32 v) {
    return bf2f((u16)(v & 0xFFFFu)) + bf2f((u16)(v >> 16));
}

// Fast 32-weight MXFP4 block dot product with 32 bf16 activations (4x u32x4) using prmt + fma.rn.bf16x2!
static __device__ __forceinline__ float dot32_prmt_bf2(u32x4 w, u32x4 x0, u32x4 x1, u32x4 x2, u32x4 x3) {
    u32 acc = 0u;
    u32 b0, b1;
    decode4_e2m1_bf2(w.x, b0, b1);       acc = fma_bf2(b0, x0.x, acc); acc = fma_bf2(b1, x0.y, acc);
    decode4_e2m1_bf2(w.x >> 16, b0, b1); acc = fma_bf2(b0, x0.z, acc); acc = fma_bf2(b1, x0.w, acc);
    decode4_e2m1_bf2(w.y, b0, b1);       acc = fma_bf2(b0, x1.x, acc); acc = fma_bf2(b1, x1.y, acc);
    decode4_e2m1_bf2(w.y >> 16, b0, b1); acc = fma_bf2(b0, x1.z, acc); acc = fma_bf2(b1, x1.w, acc);
    decode4_e2m1_bf2(w.z, b0, b1);       acc = fma_bf2(b0, x2.x, acc); acc = fma_bf2(b1, x2.y, acc);
    decode4_e2m1_bf2(w.z >> 16, b0, b1); acc = fma_bf2(b0, x2.z, acc); acc = fma_bf2(b1, x2.w, acc);
    decode4_e2m1_bf2(w.w, b0, b1);       acc = fma_bf2(b0, x3.x, acc); acc = fma_bf2(b1, x3.y, acc);
    decode4_e2m1_bf2(w.w >> 16, b0, b1); acc = fma_bf2(b0, x3.z, acc); acc = fma_bf2(b1, x3.w, acc);
    return sum_bf2(acc);
}

// Accumulate 8 MXFP4 nibbles (u32 w) into 1..4 bf16x2 accumulators via prmt + fma.rn.bf16x2!
static __device__ __forceinline__ void acc8_prmt_bf2_4(
    u32 w, u32 cnt,
    const u32x4 *p0, const u32x4 *p1, const u32x4 *p2, const u32x4 *p3,
    u32 &c0, u32 &c1, u32 &c2, u32 &c3)
{
    u32 b0, b1, b2, b3;
    decode4_e2m1_bf2(w, b0, b1);
    decode4_e2m1_bf2(w >> 16, b2, b3);
    {
        u32x4 xv = ld_nc_v4(p0);
        c0 = fma_bf2(b0, xv.x, c0); c0 = fma_bf2(b1, xv.y, c0);
        c0 = fma_bf2(b2, xv.z, c0); c0 = fma_bf2(b3, xv.w, c0);
    }
    if (cnt > 1u) {
        u32x4 xv = ld_nc_v4(p1);
        c1 = fma_bf2(b0, xv.x, c1); c1 = fma_bf2(b1, xv.y, c1);
        c1 = fma_bf2(b2, xv.z, c1); c1 = fma_bf2(b3, xv.w, c1);
    }
    if (cnt > 2u) {
        u32x4 xv = ld_nc_v4(p2);
        c2 = fma_bf2(b0, xv.x, c2); c2 = fma_bf2(b1, xv.y, c2);
        c2 = fma_bf2(b2, xv.z, c2); c2 = fma_bf2(b3, xv.w, c2);
    }
    if (cnt > 3u) {
        u32x4 xv = ld_nc_v4(p3);
        c3 = fma_bf2(b0, xv.x, c3); c3 = fma_bf2(b1, xv.y, c3);
        c3 = fma_bf2(b2, xv.z, c3); c3 = fma_bf2(b3, xv.w, c3);
    }
}

// 1. Bit-exact OCP MXFP4 (E2M1 + UE8M0 block-32) -> BF16 dequantization.
// Grid: ceil(total_bytes / 256), Block: 256. Each thread decodes 1 byte = 2 BF16 values.
extern "C" __global__ void mxfp4_dequant_bf16(
    const u8 *__restrict__ blocks,
    const u8 *__restrict__ scales,
    u32 *__restrict__ out_bf2,
    u64 total_bytes)
{
    u64 idx = (u64)ctaid_x() * 256ULL + (u64)tid_x();
    if (idx >= total_bytes) return;
    u64 blk_idx = idx >> 4;
    u32 b = (u32)blocks[idx];
    float sc = ue8m0_to_f32((u32)scales[blk_idx]);
    float v0 = e2m1_val(b & 0xFu) * sc;
    float v1 = e2m1_val(b >> 4) * sc;
    out_bf2[idx] = pack_bf2(v0, v1);
}

// 2. Fused QKV split + YaRN RoPE (rotate_half) + ring/full KV cache write.
// Grid: (B * T, Hq + Hkv), Block: 64 (supports D=32, 64, 128; threads cover D/2 pairs).
// If positions != 0: decode mode (T==1), pos = positions[b]; else prefill mode: pos = pos0 + t.
extern "C" __global__ void mxfp4_qkv_rope_kv(
    const u16 *__restrict__ qkv,
    const float *__restrict__ cos_tab,
    const float *__restrict__ sin_tab,
    const i32 *__restrict__ positions,
    u16 *__restrict__ q_out,
    u16 *__restrict__ k_cache,
    u16 *__restrict__ v_cache,
    u32 B, u32 T, u32 pos0, u32 max_pos, u32 cache_cap,
    u32 Hq, u32 Hkv, u32 D)
{
    u32 bt = ctaid_x();
    u32 head = ctaid_y();
    u32 half = D >> 1;
    u32 i = tid_x();
    if (bt >= B * T || i >= half) return;

    u32 b = bt / T;
    u32 t = bt - b * T;
    i32 raw_pos = positions ? positions[b] : (i32)(pos0 + t);
    u32 pos = (raw_pos < 0) ? 0u : ((u32)raw_pos >= max_pos ? (max_pos - 1u) : (u32)raw_pos);
    u32 kv_slot = pos % cache_cap;

    u64 qkv_stride = (u64)(Hq + 2u * Hkv) * (u64)D;
    const u16 *row = qkv + (u64)bt * qkv_stride;
    float c = cos_tab[(u64)pos * half + i];
    float s = sin_tab[(u64)pos * half + i];

    if (head < Hq) {
        const u16 *qp = row + (u64)head * D;
        float x1 = bf2f(qp[i]);
        float x2 = bf2f(qp[i + half]);
        u16 *qo = q_out + ((u64)bt * Hq + head) * D;
        qo[i]        = f2bf(x1 * c - x2 * s);
        qo[i + half] = f2bf(x2 * c + x1 * s);
    } else {
        u32 hkv = head - Hq;
        if (hkv >= Hkv) return;
        const u16 *kp = row + (u64)(Hq + hkv) * D;
        const u16 *vp = row + (u64)(Hq + Hkv + hkv) * D;
        float k1 = bf2f(kp[i]);
        float k2 = bf2f(kp[i + half]);
        u64 kv_off = (((u64)b * cache_cap + kv_slot) * Hkv + hkv) * D;
        k_cache[kv_off + i]        = f2bf(k1 * c - k2 * s);
        k_cache[kv_off + i + half] = f2bf(k2 * c + k1 * s);
        v_cache[kv_off + i]        = vp[i];
        v_cache[kv_off + i + half] = vp[i + half];
    }
}

// 3. Exact Sink-Attention Prefill (GQA-grouped shared K/V smem staging, causal + sliding window).
// Grid: (T, Hkv, B), Block: 256 (8 warps; supports Hq/Hkv <= 8 and D == 64 or 128).
// Stages 32 KV tokens in 8 KiB smem (for D=64) so all GQA Q heads share HBM reads!
extern "C" __global__ void mxfp4_sink_attn_prefill(
    const u16 *__restrict__ q,
    const u16 *__restrict__ k_cache,
    const u16 *__restrict__ v_cache,
    const u16 *__restrict__ sinks,
    u16 *__restrict__ out,
    u32 B, u32 T, u32 pos0, u32 cache_cap,
    u32 Hq, u32 Hkv, u32 D, u32 window)
{
    __shared__ u16 s_k[32 * 128];
    __shared__ u16 s_v[32 * 128];

    u32 t = ctaid_x();
    u32 hkv = ctaid_y();
    u32 b = ctaid_z();
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 gqa = Hq / Hkv;
    if (t >= T || hkv >= Hkv || b >= B) return;

    u32 q_pos = pos0 + t;
    u32 kv_start = (window > 0u && q_pos + 1u > window) ? (q_pos + 1u - window) : 0u;
    u32 kv_end = q_pos + 1u;

    u32 hq = hkv * gqa + warp;
    bool active = (warp < gqa);
    float scale = rsqrtf((float)D);

    float q0 = 0.0f, q1 = 0.0f, q2 = 0.0f, q3 = 0.0f;
    float o0 = 0.0f, o1 = 0.0f, o2 = 0.0f, o3 = 0.0f;
    if (active) {
        u64 q_off = (((u64)b * T + t) * Hq + hq) * D;
        q0 = bf2f(q[q_off + lane]);
        if (D > 32u) q1 = bf2f(q[q_off + lane + 32u]);
        if (D > 64u) q2 = bf2f(q[q_off + lane + 64u]);
        if (D > 96u) q3 = bf2f(q[q_off + lane + 96u]);
    }
    float m = -1e30f;
    float l = 0.0f;

    u64 kv_base = (u64)b * cache_cap * Hkv * D;
    u32 d_v4 = D >> 3; // number of 16-byte (8-bf16) chunks per head vector
    for (u32 tile = kv_start; tile < kv_end; tile += 32u) {
        u32 n_tok = kv_end - tile;
        if (n_tok > 32u) n_tok = 32u;
        // Vectorized 16-byte cooperative load of n_tok * D elements for K and V (zero division for full attn!)
        u32 total_v4 = n_tok * d_v4;
        for (u32 idx = tid; idx < total_v4; idx += 256u) {
            u32 tk = idx / d_v4;
            u32 dv = idx - tk * d_v4;
            u32 pos_k = tile + tk;
            u32 slot = (window == 0u || pos_k < cache_cap) ? pos_k : (pos_k % cache_cap);
            u64 off = kv_base + ((u64)slot * Hkv + hkv) * D + (u64)(dv << 3);
            ((u32x4 *)&s_k[tk * D])[dv] = ld_nc_v4((const u32x4 *)(k_cache + off));
            ((u32x4 *)&s_v[tk * D])[dv] = ld_nc_v4((const u32x4 *)(v_cache + off));
        }
        bar_sync();

        if (active) {
            if (D == 64u) {
                u32 tk = 0u;
                for (; tk + 3u < n_tok; tk += 4u) {
                    u32 b0 = tk * 64u, b1 = b0 + 64u, b2 = b0 + 128u, b3 = b0 + 192u;
                    float s0 = warp_sum(fmaf(q1, bf2f(s_k[b0 + lane + 32u]), q0 * bf2f(s_k[b0 + lane]))) * scale;
                    float s1 = warp_sum(fmaf(q1, bf2f(s_k[b1 + lane + 32u]), q0 * bf2f(s_k[b1 + lane]))) * scale;
                    float s2 = warp_sum(fmaf(q1, bf2f(s_k[b2 + lane + 32u]), q0 * bf2f(s_k[b2 + lane]))) * scale;
                    float s3 = warp_sum(fmaf(q1, bf2f(s_k[b3 + lane + 32u]), q0 * bf2f(s_k[b3 + lane]))) * scale;
                    float m_blk = fmaxf(fmaxf(s0, s1), fmaxf(s2, s3));
                    float m_new = fmaxf(m, m_blk);
                    float alpha = expf(m - m_new);
                    float p0 = expf(s0 - m_new), p1 = expf(s1 - m_new), p2 = expf(s2 - m_new), p3 = expf(s3 - m_new);
                    l = l * alpha + (p0 + p1 + p2 + p3);
                    o0 = fmaf(o0, alpha, fmaf(p0, bf2f(s_v[b0 + lane]), fmaf(p1, bf2f(s_v[b1 + lane]),
                         fmaf(p2, bf2f(s_v[b2 + lane]), p3 * bf2f(s_v[b3 + lane])))));
                    o1 = fmaf(o1, alpha, fmaf(p0, bf2f(s_v[b0 + lane + 32u]), fmaf(p1, bf2f(s_v[b1 + lane + 32u]),
                         fmaf(p2, bf2f(s_v[b2 + lane + 32u]), p3 * bf2f(s_v[b3 + lane + 32u])))));
                    m = m_new;
                }
                for (; tk < n_tok; ++tk) {
                    u32 base = tk * 64u;
                    float score = warp_sum(fmaf(q1, bf2f(s_k[base + lane + 32u]), q0 * bf2f(s_k[base + lane]))) * scale;
                    float m_new = fmaxf(m, score);
                    float alpha = expf(m - m_new);
                    float p = expf(score - m_new);
                    l = l * alpha + p;
                    o0 = fmaf(o0, alpha, p * bf2f(s_v[base + lane]));
                    o1 = fmaf(o1, alpha, p * bf2f(s_v[base + lane + 32u]));
                    m = m_new;
                }
            } else {
                for (u32 tk = 0u; tk < n_tok; ++tk) {
                    u32 base = tk * D;
                    float dot = q0 * bf2f(s_k[base + lane]);
                    if (D > 32u) dot = fmaf(q1, bf2f(s_k[base + lane + 32u]), dot);
                    if (D > 64u) dot = fmaf(q2, bf2f(s_k[base + lane + 64u]), dot);
                    if (D > 96u) dot = fmaf(q3, bf2f(s_k[base + lane + 96u]), dot);
                    float score = warp_sum(dot) * scale;
                    float m_new = fmaxf(m, score);
                    float alpha = expf(m - m_new);
                    float p = expf(score - m_new);
                    l = l * alpha + p;
                    o0 = fmaf(o0, alpha, p * bf2f(s_v[base + lane]));
                    if (D > 32u) o1 = fmaf(o1, alpha, p * bf2f(s_v[base + lane + 32u]));
                    if (D > 64u) o2 = fmaf(o2, alpha, p * bf2f(s_v[base + lane + 64u]));
                    if (D > 96u) o3 = fmaf(o3, alpha, p * bf2f(s_v[base + lane + 96u]));
                    m = m_new;
                }
            }
        }
        bar_sync();
    }

    if (active) {
        float sink_h = bf2f(sinks[hq]);
        float m_fin = fmaxf(m, sink_h);
        float a_kv = expf(m - m_fin);
        float l_fin = l * a_kv + expf(sink_h - m_fin);
        float inv_l = (l_fin > 0.0f) ? (a_kv / l_fin) : 0.0f;
        u64 o_off = (((u64)b * T + t) * Hq + hq) * D;
        out[o_off + lane] = f2bf(o0 * inv_l);
        if (D > 32u) out[o_off + lane + 32u] = f2bf(o1 * inv_l);
        if (D > 64u) out[o_off + lane + 64u] = f2bf(o2 * inv_l);
        if (D > 96u) out[o_off + lane + 96u] = f2bf(o3 * inv_l);
    }
}

// 4a. Exact Sink-Attention Decode (Split-K FlashDecoding, GQA-grouped shared K/V smem).
// Grid: (nsplits, Hkv, B), Block: 256 (8 warps).
// When nsplits == 1: applies sink directly and writes bf16 out.
// When nsplits > 1: writes partial (m, l) to split_ml and unnormalized o to split_o.
extern "C" __global__ void mxfp4_sink_attn_decode(
    const u16 *__restrict__ q,
    const u16 *__restrict__ k_cache,
    const u16 *__restrict__ v_cache,
    const u16 *__restrict__ sinks,
    const i32 *__restrict__ seq_lens,
    u16 *__restrict__ out,
    float *__restrict__ split_o,
    float *__restrict__ split_ml,
    u32 B, u32 cache_cap, u32 Hq, u32 Hkv, u32 D, u32 window, u32 nsplits)
{
    __shared__ u16 s_k[32 * 128];
    __shared__ u16 s_v[32 * 128];

    u32 sp = ctaid_x();
    u32 hkv = ctaid_y();
    u32 b = ctaid_z();
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 gqa = Hq / Hkv;
    if (sp >= nsplits || hkv >= Hkv || b >= B) return;

    i32 sl_raw = seq_lens[b];
    u32 sl = (sl_raw > 0) ? (u32)sl_raw : 0u;
    if (window == 0u && sl > cache_cap) sl = cache_cap;
    u32 w_start = (window > 0u && sl > window) ? (sl - window) : 0u;
    u32 total_kv = (sl > w_start) ? (sl - w_start) : 0u;
    u32 chunk = (total_kv + nsplits - 1u) / nsplits;
    u32 kv_start = w_start + sp * chunk;
    u32 kv_end = kv_start + chunk;
    if (kv_start > sl) kv_start = sl;
    if (kv_end > sl) kv_end = sl;

    u32 hq = hkv * gqa + warp;
    bool active = (warp < gqa);
    float scale = rsqrtf((float)D);

    float q0 = 0.0f, q1 = 0.0f, q2 = 0.0f, q3 = 0.0f;
    float o0 = 0.0f, o1 = 0.0f, o2 = 0.0f, o3 = 0.0f;
    if (active) {
        u64 q_off = ((u64)b * Hq + hq) * D;
        q0 = bf2f(q[q_off + lane]);
        if (D > 32u) q1 = bf2f(q[q_off + lane + 32u]);
        if (D > 64u) q2 = bf2f(q[q_off + lane + 64u]);
        if (D > 96u) q3 = bf2f(q[q_off + lane + 96u]);
    }
    float m = -1e30f;
    float l = 0.0f;

    u64 kv_base = (u64)b * cache_cap * Hkv * D;
    u32 d_v4 = D >> 3;
    for (u32 tile = kv_start; tile < kv_end; tile += 32u) {
        u32 n_tok = kv_end - tile;
        if (n_tok > 32u) n_tok = 32u;
        u32 total_v4 = n_tok * d_v4;
        for (u32 idx = tid; idx < total_v4; idx += 256u) {
            u32 tk = idx / d_v4;
            u32 dv = idx - tk * d_v4;
            u32 pos_k = tile + tk;
            u32 slot = (window == 0u || pos_k < cache_cap) ? pos_k : (pos_k % cache_cap);
            u64 off = kv_base + ((u64)slot * Hkv + hkv) * D + (u64)(dv << 3);
            ((u32x4 *)&s_k[tk * D])[dv] = ld_nc_v4((const u32x4 *)(k_cache + off));
            ((u32x4 *)&s_v[tk * D])[dv] = ld_nc_v4((const u32x4 *)(v_cache + off));
        }
        bar_sync();

        if (active) {
            if (D == 64u) {
                u32 tk = 0u;
                for (; tk + 3u < n_tok; tk += 4u) {
                    u32 b0 = tk * 64u, b1 = b0 + 64u, b2 = b0 + 128u, b3 = b0 + 192u;
                    float s0 = warp_sum(fmaf(q1, bf2f(s_k[b0 + lane + 32u]), q0 * bf2f(s_k[b0 + lane]))) * scale;
                    float s1 = warp_sum(fmaf(q1, bf2f(s_k[b1 + lane + 32u]), q0 * bf2f(s_k[b1 + lane]))) * scale;
                    float s2 = warp_sum(fmaf(q1, bf2f(s_k[b2 + lane + 32u]), q0 * bf2f(s_k[b2 + lane]))) * scale;
                    float s3 = warp_sum(fmaf(q1, bf2f(s_k[b3 + lane + 32u]), q0 * bf2f(s_k[b3 + lane]))) * scale;
                    float m_blk = fmaxf(fmaxf(s0, s1), fmaxf(s2, s3));
                    float m_new = fmaxf(m, m_blk);
                    float alpha = expf(m - m_new);
                    float p0 = expf(s0 - m_new), p1 = expf(s1 - m_new), p2 = expf(s2 - m_new), p3 = expf(s3 - m_new);
                    l = l * alpha + (p0 + p1 + p2 + p3);
                    o0 = fmaf(o0, alpha, fmaf(p0, bf2f(s_v[b0 + lane]), fmaf(p1, bf2f(s_v[b1 + lane]),
                         fmaf(p2, bf2f(s_v[b2 + lane]), p3 * bf2f(s_v[b3 + lane])))));
                    o1 = fmaf(o1, alpha, fmaf(p0, bf2f(s_v[b0 + lane + 32u]), fmaf(p1, bf2f(s_v[b1 + lane + 32u]),
                         fmaf(p2, bf2f(s_v[b2 + lane + 32u]), p3 * bf2f(s_v[b3 + lane + 32u])))));
                    m = m_new;
                }
                for (; tk < n_tok; ++tk) {
                    u32 base = tk * 64u;
                    float score = warp_sum(fmaf(q1, bf2f(s_k[base + lane + 32u]), q0 * bf2f(s_k[base + lane]))) * scale;
                    float m_new = fmaxf(m, score);
                    float alpha = expf(m - m_new);
                    float p = expf(score - m_new);
                    l = l * alpha + p;
                    o0 = fmaf(o0, alpha, p * bf2f(s_v[base + lane]));
                    o1 = fmaf(o1, alpha, p * bf2f(s_v[base + lane + 32u]));
                    m = m_new;
                }
            } else {
                for (u32 tk = 0u; tk < n_tok; ++tk) {
                    u32 base = tk * D;
                    float dot = q0 * bf2f(s_k[base + lane]);
                    if (D > 32u) dot = fmaf(q1, bf2f(s_k[base + lane + 32u]), dot);
                    if (D > 64u) dot = fmaf(q2, bf2f(s_k[base + lane + 64u]), dot);
                    if (D > 96u) dot = fmaf(q3, bf2f(s_k[base + lane + 96u]), dot);
                    float score = warp_sum(dot) * scale;
                    float m_new = fmaxf(m, score);
                    float alpha = expf(m - m_new);
                    float p = expf(score - m_new);
                    l = l * alpha + p;
                    o0 = fmaf(o0, alpha, p * bf2f(s_v[base + lane]));
                    if (D > 32u) o1 = fmaf(o1, alpha, p * bf2f(s_v[base + lane + 32u]));
                    if (D > 64u) o2 = fmaf(o2, alpha, p * bf2f(s_v[base + lane + 64u]));
                    if (D > 96u) o3 = fmaf(o3, alpha, p * bf2f(s_v[base + lane + 96u]));
                    m = m_new;
                }
            }
        }
        bar_sync();
    }

    if (!active) return;
    if (nsplits == 1u) {
        float sink_h = bf2f(sinks[hq]);
        float m_fin = fmaxf(m, sink_h);
        float a_kv = (l > 0.0f) ? expf(m - m_fin) : 0.0f;
        float l_fin = l * a_kv + expf(sink_h - m_fin);
        float inv_l = (l_fin > 0.0f) ? (a_kv / l_fin) : 0.0f;
        u64 o_off = ((u64)b * Hq + hq) * D;
        out[o_off + lane] = f2bf(o0 * inv_l);
        if (D > 32u) out[o_off + lane + 32u] = f2bf(o1 * inv_l);
        if (D > 64u) out[o_off + lane + 64u] = f2bf(o2 * inv_l);
        if (D > 96u) out[o_off + lane + 96u] = f2bf(o3 * inv_l);
    } else {
        u64 so_off = (((u64)b * Hq + hq) * nsplits + sp) * D;
        split_o[so_off + lane] = o0;
        if (D > 32u) split_o[so_off + lane + 32u] = o1;
        if (D > 64u) split_o[so_off + lane + 64u] = o2;
        if (D > 96u) split_o[so_off + lane + 96u] = o3;
        if (lane == 0u) {
            u64 ml_off = (((u64)b * Hq + hq) * nsplits + sp) * 2ULL;
            split_ml[ml_off] = m;
            split_ml[ml_off + 1ULL] = l;
        }
    }
}

// 4b. Split-K Sink-Attention Reduction (merges nsplits partials + applies learned sink).
// Grid: (Hq, B), Block: 32 (1 warp per (b, hq)).
extern "C" __global__ void mxfp4_sink_attn_reduce(
    const float *__restrict__ split_o,
    const float *__restrict__ split_ml,
    const u16 *__restrict__ sinks,
    u16 *__restrict__ out,
    u32 B, u32 Hq, u32 D, u32 nsplits)
{
    u32 hq = ctaid_x();
    u32 b = ctaid_y();
    u32 lane = tid_x();
    if (hq >= Hq || b >= B || lane >= 32u) return;

    u64 bh = (u64)b * Hq + hq;
    float m_max = bf2f(sinks[hq]);
    for (u32 sp = 0u; sp < nsplits; ++sp) {
        u64 ml_off = (bh * nsplits + sp) * 2ULL;
        float ls = split_ml[ml_off + 1ULL];
        if (ls > 0.0f) {
            float ms = split_ml[ml_off];
            m_max = fmaxf(m_max, ms);
        }
    }

    float l_tot = expf(bf2f(sinks[hq]) - m_max);
    float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f;
    for (u32 sp = 0u; sp < nsplits; ++sp) {
        u64 ml_off = (bh * nsplits + sp) * 2ULL;
        float ls = split_ml[ml_off + 1ULL];
        if (ls > 0.0f) {
            float ms = split_ml[ml_off];
            float w = expf(ms - m_max);
            l_tot += ls * w;
            u64 so_off = (bh * nsplits + sp) * D;
            a0 = fmaf(split_o[so_off + lane], w, a0);
            if (D > 32u) a1 = fmaf(split_o[so_off + lane + 32u], w, a1);
            if (D > 64u) a2 = fmaf(split_o[so_off + lane + 64u], w, a2);
            if (D > 96u) a3 = fmaf(split_o[so_off + lane + 96u], w, a3);
        }
    }
    float inv_l = (l_tot > 0.0f) ? (1.0f / l_tot) : 0.0f;
    u64 o_off = bh * D;
    out[o_off + lane] = f2bf(a0 * inv_l);
    if (D > 32u) out[o_off + lane + 32u] = f2bf(a1 * inv_l);
    if (D > 64u) out[o_off + lane + 64u] = f2bf(a2 * inv_l);
    if (D > 96u) out[o_off + lane + 96u] = f2bf(a3 * inv_l);
}

// 5. MoE Router Top-K + Softmax + Grouped Expert Task Table (1 CTA, 256 threads).
// Supports E <= 256, K_top <= 8, tile_m in 1..4, logits bf16 (is_f32==0) or f32 (is_f32==1).
extern "C" __global__ void mxfp4_moe_route_group(
    const void *__restrict__ logits_v,
    i32 *__restrict__ topk_e,
    float *__restrict__ topk_w,
    i32 *__restrict__ tok_ids,
    i32 *__restrict__ slot_ids,
    float *__restrict__ weights,
    i32 *__restrict__ task_exp,
    i32 *__restrict__ task_start,
    i32 *__restrict__ task_cnt,
    i32 *__restrict__ num_tasks,
    u32 M, u32 E, u32 K_top, u32 tile_m, u32 is_f32)
{
    __shared__ u32 s_cnt[256];
    __shared__ u32 s_cur[256];

    u32 tid = tid_x();
    if (tid < 256u) {
        s_cnt[tid] = 0u;
        s_cur[tid] = 0u;
    }
    bar_sync();

    const u16 *lg_bf = (const u16 *)logits_v;
    const float *lg_f32 = (const float *)logits_v;

    // Pass 1: per-token exact top-K (tie-break by smaller expert id) + softmax over top-K.
    for (u32 t = tid; t < M; t += 256u) {
        u64 row_off = (u64)t * E;
        // Track picked experts using 8 x 32-bit bitmask (256 experts max, all in registers).
        u32 bm0 = 0u, bm1 = 0u, bm2 = 0u, bm3 = 0u;
        u32 bm4 = 0u, bm5 = 0u, bm6 = 0u, bm7 = 0u;
        float max_v = -3.402823466e+38f;
        for (u32 k = 0u; k < K_top; ++k) {
            float best_v = -3.402823466e+38f;
            u32 best_e = 0u;
            bool found = false;
            for (u32 e = 0u; e < E; ++e) {
                u32 w = e >> 5;
                u32 bit = 1u << (e & 31u);
                u32 mask = (w == 0u) ? bm0 : (w == 1u) ? bm1 : (w == 2u) ? bm2 : (w == 3u) ? bm3
                         : (w == 4u) ? bm4 : (w == 5u) ? bm5 : (w == 6u) ? bm6 : bm7;
                if (mask & bit) continue;
                float v = is_f32 ? lg_f32[row_off + e] : bf2f(lg_bf[row_off + e]);
                if (!found || v > best_v) {
                    best_v = v;
                    best_e = e;
                    found = true;
                }
            }
            u32 bw = best_e >> 5;
            u32 bbit = 1u << (best_e & 31u);
            if (bw == 0u) bm0 |= bbit;
            else if (bw == 1u) bm1 |= bbit;
            else if (bw == 2u) bm2 |= bbit;
            else if (bw == 3u) bm3 |= bbit;
            else if (bw == 4u) bm4 |= bbit;
            else if (bw == 5u) bm5 |= bbit;
            else if (bw == 6u) bm6 |= bbit;
            else bm7 |= bbit;
            u64 slot = (u64)t * K_top + k;
            topk_e[slot] = (i32)best_e;
            topk_w[slot] = best_v;
            if (best_v > max_v) max_v = best_v;
            atom_add_smem(&s_cnt[best_e], 1u);
        }
        float sum_e = 0.0f;
        for (u32 k = 0u; k < K_top; ++k) {
            u64 slot = (u64)t * K_top + k;
            float ev = expf(topk_w[slot] - max_v);
            topk_w[slot] = ev;
            sum_e += ev;
        }
        float inv_s = (sum_e > 0.0f) ? (1.0f / sum_e) : (1.0f / (float)K_top);
        for (u32 k = 0u; k < K_top; ++k) {
            u64 slot = (u64)t * K_top + k;
            topk_w[slot] *= inv_s;
        }
    }
    bar_sync();

    // Pass 2: prefix sum + build compact task table (thread 0, E <= 256 takes < 1 us).
    if (tid == 0u) {
        u32 off = 0u;
        u32 nt = 0u;
        for (u32 e = 0u; e < E; ++e) {
            u32 c = s_cnt[e];
            s_cur[e] = off;
            u32 pos = off;
            while (c > 0u) {
                u32 take = (c > tile_m) ? tile_m : c;
                task_exp[nt] = (i32)e;
                task_start[nt] = (i32)pos;
                task_cnt[nt] = (i32)take;
                nt++;
                pos += take;
                c -= take;
            }
            off = pos;
        }
        num_tasks[0] = (i32)nt;
    }
    bar_sync();

    // Pass 3: scatter (tok_id, slot_id, weight) into expert-grouped order.
    u32 total = M * K_top;
    for (u32 s = tid; s < total; s += 256u) {
        u32 e = (u32)topk_e[s];
        u32 dst = atom_add_smem(&s_cur[e], 1u);
        tok_ids[dst] = (i32)(s / K_top);
        slot_ids[dst] = (i32)s;
        weights[dst] = topk_w[s];
    }
}

// 6. Batched Native MXFP4 MoE Gate+Up + Clamped SwiGLU (prmt.b32 + fma.rn.bf16x2, 0 smem, L1-cached x).
// Grid: (ceil(I / 4), max_tasks), Block: 128 (4 warps; 1 warp per output pair i).
extern "C" __global__ void mxfp4_moe_gate_up_swiglu(
    const u16 *__restrict__ x,
    const u8 *__restrict__ blocks,
    const u8 *__restrict__ scales,
    const u16 *__restrict__ bias,
    const i32 *__restrict__ tok_ids,
    const i32 *__restrict__ slot_ids,
    const i32 *__restrict__ task_exp,
    const i32 *__restrict__ task_start,
    const i32 *__restrict__ task_cnt,
    const i32 *__restrict__ num_tasks,
    u16 *__restrict__ out,
    u32 E, u32 I, u32 K, u32 max_tasks, u32 x_rows, float alpha, float limit)
{
    u32 task = ctaid_y();
    i32 nt_raw = num_tasks[0];
    if (nt_raw <= 0 || task >= (u32)nt_raw || task >= max_tasks) return;

    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 out_i = ctaid_x() * 4u + warp;
    if (out_i >= I) return;

    u32 e = (u32)task_exp[task];
    u32 start = (u32)task_start[task];
    u32 cnt = (u32)task_cnt[task];
    if (e >= E || cnt == 0u || cnt > 4u || start >= max_tasks || start + cnt > max_tasks) return;

    u32 nblk = K >> 5;
    u64 row_blk_stride = (u64)nblk * 16ULL;
    u64 exp_blk_base = (u64)e * (u64)(2u * I) * row_blk_stride;
    u64 exp_sc_base  = (u64)e * (u64)(2u * I) * (u64)nblk;
    u64 exp_b_base   = (u64)e * (u64)(2u * I);
    u64 g_blk_off = exp_blk_base + (u64)(2u * out_i) * row_blk_stride;
    u64 u_blk_off = g_blk_off + row_blk_stride;
    u64 g_sc_off  = exp_sc_base + (u64)(2u * out_i) * nblk;
    u64 u_sc_off  = g_sc_off + nblk;

    u32 t0 = (u32)tok_ids[start + 0u];
    u32 t1 = (cnt > 1u) ? (u32)tok_ids[start + 1u] : t0;
    u32 t2 = (cnt > 2u) ? (u32)tok_ids[start + 2u] : t0;
    u32 t3 = (cnt > 3u) ? (u32)tok_ids[start + 3u] : t0;
    if (t0 >= x_rows || t1 >= x_rows || t2 >= x_rows || t3 >= x_rows) return;

    const u32x4 *x0p = (const u32x4 *)(x + (u64)t0 * K);
    const u32x4 *x1p = (const u32x4 *)(x + (u64)t1 * K);
    const u32x4 *x2p = (const u32x4 *)(x + (u64)t2 * K);
    const u32x4 *x3p = (const u32x4 *)(x + (u64)t3 * K);

    float g0 = 0.0f, g1 = 0.0f, g2 = 0.0f, g3 = 0.0f;
    float u0 = 0.0f, u1 = 0.0f, u2 = 0.0f, u3 = 0.0f;

    #pragma unroll 1
    for (u32 b = lane; b < nblk; b += 32u) {
        u64 bx = (u64)b * 4ULL;
        {
            u32x4 gw = ld_cs_v4((const u32x4 *)(blocks + g_blk_off + (u64)b * 16ULL));
            float gsc = ue8m0_to_f32((u32)scales[g_sc_off + b]);
            u32 c0 = 0u, c1 = 0u, c2 = 0u, c3 = 0u;
            acc8_prmt_bf2_4(gw.x, cnt, x0p + bx + 0u, x1p + bx + 0u, x2p + bx + 0u, x3p + bx + 0u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(gw.y, cnt, x0p + bx + 1u, x1p + bx + 1u, x2p + bx + 1u, x3p + bx + 1u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(gw.z, cnt, x0p + bx + 2u, x1p + bx + 2u, x2p + bx + 2u, x3p + bx + 2u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(gw.w, cnt, x0p + bx + 3u, x1p + bx + 3u, x2p + bx + 3u, x3p + bx + 3u, c0, c1, c2, c3);
            g0 = fmaf(sum_bf2(c0), gsc, g0);
            if (cnt > 1u) g1 = fmaf(sum_bf2(c1), gsc, g1);
            if (cnt > 2u) g2 = fmaf(sum_bf2(c2), gsc, g2);
            if (cnt > 3u) g3 = fmaf(sum_bf2(c3), gsc, g3);
        }
        {
            u32x4 uw = ld_cs_v4((const u32x4 *)(blocks + u_blk_off + (u64)b * 16ULL));
            float usc = ue8m0_to_f32((u32)scales[u_sc_off + b]);
            u32 c0 = 0u, c1 = 0u, c2 = 0u, c3 = 0u;
            acc8_prmt_bf2_4(uw.x, cnt, x0p + bx + 0u, x1p + bx + 0u, x2p + bx + 0u, x3p + bx + 0u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(uw.y, cnt, x0p + bx + 1u, x1p + bx + 1u, x2p + bx + 1u, x3p + bx + 1u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(uw.z, cnt, x0p + bx + 2u, x1p + bx + 2u, x2p + bx + 2u, x3p + bx + 2u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(uw.w, cnt, x0p + bx + 3u, x1p + bx + 3u, x2p + bx + 3u, x3p + bx + 3u, c0, c1, c2, c3);
            u0 = fmaf(sum_bf2(c0), usc, u0);
            if (cnt > 1u) u1 = fmaf(sum_bf2(c1), usc, u1);
            if (cnt > 2u) u2 = fmaf(sum_bf2(c2), usc, u2);
            if (cnt > 3u) u3 = fmaf(sum_bf2(c3), usc, u3);
        }
    }

    g0 = warp_sum(g0); u0 = warp_sum(u0);
    if (cnt > 1u) { g1 = warp_sum(g1); u1 = warp_sum(u1); }
    if (cnt > 2u) { g2 = warp_sum(g2); u2 = warp_sum(u2); }
    if (cnt > 3u) { g3 = warp_sum(g3); u3 = warp_sum(u3); }

    if (lane == 0u) {
        float bg = bf2f(bias[exp_b_base + 2u * out_i]);
        float bu = bf2f(bias[exp_b_base + 2u * out_i + 1u]);
        {
            u32 sl0 = (u32)slot_ids[start + 0u];
            float gv = fminf(g0 + bg, limit);
            float uv = fminf(fmaxf(u0 + bu, -limit), limit);
            if (sl0 < max_tasks) out[(u64)sl0 * I + out_i] = f2bf((uv + 1.0f) * (gv / (1.0f + expf(-alpha * gv))));
        }
        if (cnt > 1u) {
            u32 sl1 = (u32)slot_ids[start + 1u];
            float gv = fminf(g1 + bg, limit);
            float uv = fminf(fmaxf(u1 + bu, -limit), limit);
            if (sl1 < max_tasks) out[(u64)sl1 * I + out_i] = f2bf((uv + 1.0f) * (gv / (1.0f + expf(-alpha * gv))));
        }
        if (cnt > 2u) {
            u32 sl2 = (u32)slot_ids[start + 2u];
            float gv = fminf(g2 + bg, limit);
            float uv = fminf(fmaxf(u2 + bu, -limit), limit);
            if (sl2 < max_tasks) out[(u64)sl2 * I + out_i] = f2bf((uv + 1.0f) * (gv / (1.0f + expf(-alpha * gv))));
        }
        if (cnt > 3u) {
            u32 sl3 = (u32)slot_ids[start + 3u];
            float gv = fminf(g3 + bg, limit);
            float uv = fminf(fmaxf(u3 + bu, -limit), limit);
            if (sl3 < max_tasks) out[(u64)sl3 * I + out_i] = f2bf((uv + 1.0f) * (gv / (1.0f + expf(-alpha * gv))));
        }
    }
}

// 7. Batched Native MXFP4 MoE Down-Proj (2 rows/warp reusing act, prmt.b32 + fma.rn.bf16x2, 0 smem).
// Grid: (ceil(N / 8), max_tasks), Block: 128 (4 warps x 2 rows = 8 output rows/CTA).
extern "C" __global__ void mxfp4_moe_down(
    const u16 *__restrict__ act,
    const u8 *__restrict__ blocks,
    const u8 *__restrict__ scales,
    const u16 *__restrict__ bias,
    const i32 *__restrict__ slot_ids,
    const float *__restrict__ weights,
    const i32 *__restrict__ task_exp,
    const i32 *__restrict__ task_start,
    const i32 *__restrict__ task_cnt,
    const i32 *__restrict__ num_tasks,
    float *__restrict__ out_slots,
    u32 E, u32 N, u32 K, u32 max_tasks)
{
    u32 task = ctaid_y();
    i32 nt_raw = num_tasks[0];
    if (nt_raw <= 0 || task >= (u32)nt_raw || task >= max_tasks) return;

    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 n0 = (ctaid_x() * 4u + warp) * 2u;
    if (n0 >= N) return;
    bool has1 = (n0 + 1u < N);

    u32 e = (u32)task_exp[task];
    u32 start = (u32)task_start[task];
    u32 cnt = (u32)task_cnt[task];
    if (e >= E || cnt == 0u || cnt > 4u || start >= max_tasks || start + cnt > max_tasks) return;

    u32 nblk = K >> 5;
    u64 rstride = (u64)nblk * 16ULL;
    u64 e_blk = (u64)e * (u64)N * rstride;
    u64 e_sc  = (u64)e * (u64)N * (u64)nblk;
    u64 e_b   = (u64)e * (u64)N;
    u64 bo0 = e_blk + (u64)n0 * rstride;
    u64 so0 = e_sc + (u64)n0 * nblk;

    u32 s0 = (u32)slot_ids[start + 0u];
    u32 s1 = (cnt > 1u) ? (u32)slot_ids[start + 1u] : s0;
    u32 s2 = (cnt > 2u) ? (u32)slot_ids[start + 2u] : s0;
    u32 s3 = (cnt > 3u) ? (u32)slot_ids[start + 3u] : s0;
    if (s0 >= max_tasks || s1 >= max_tasks || s2 >= max_tasks || s3 >= max_tasks) return;

    const u32x4 *x0p = (const u32x4 *)(act + (u64)s0 * K);
    const u32x4 *x1p = (const u32x4 *)(act + (u64)s1 * K);
    const u32x4 *x2p = (const u32x4 *)(act + (u64)s2 * K);
    const u32x4 *x3p = (const u32x4 *)(act + (u64)s3 * K);

    float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f;
    float b0 = 0.0f, b1 = 0.0f, b2 = 0.0f, b3 = 0.0f;
    #pragma unroll 1
    for (u32 b = lane; b < nblk; b += 32u) {
        u64 bx = (u64)b * 4ULL;
        u64 bo = (u64)b * 16ULL;
        {
            u32x4 dw = ld_cs_v4((const u32x4 *)(blocks + bo0 + bo));
            float sc = ue8m0_to_f32((u32)scales[so0 + b]);
            u32 c0 = 0u, c1 = 0u, c2 = 0u, c3 = 0u;
            acc8_prmt_bf2_4(dw.x, cnt, x0p + bx + 0u, x1p + bx + 0u, x2p + bx + 0u, x3p + bx + 0u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(dw.y, cnt, x0p + bx + 1u, x1p + bx + 1u, x2p + bx + 1u, x3p + bx + 1u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(dw.z, cnt, x0p + bx + 2u, x1p + bx + 2u, x2p + bx + 2u, x3p + bx + 2u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(dw.w, cnt, x0p + bx + 3u, x1p + bx + 3u, x2p + bx + 3u, x3p + bx + 3u, c0, c1, c2, c3);
            a0 = fmaf(sum_bf2(c0), sc, a0);
            if (cnt > 1u) a1 = fmaf(sum_bf2(c1), sc, a1);
            if (cnt > 2u) a2 = fmaf(sum_bf2(c2), sc, a2);
            if (cnt > 3u) a3 = fmaf(sum_bf2(c3), sc, a3);
        }
        if (has1) {
            u32x4 dw = ld_cs_v4((const u32x4 *)(blocks + bo0 + rstride + bo));
            float sc = ue8m0_to_f32((u32)scales[so0 + nblk + b]);
            u32 c0 = 0u, c1 = 0u, c2 = 0u, c3 = 0u;
            acc8_prmt_bf2_4(dw.x, cnt, x0p + bx + 0u, x1p + bx + 0u, x2p + bx + 0u, x3p + bx + 0u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(dw.y, cnt, x0p + bx + 1u, x1p + bx + 1u, x2p + bx + 1u, x3p + bx + 1u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(dw.z, cnt, x0p + bx + 2u, x1p + bx + 2u, x2p + bx + 2u, x3p + bx + 2u, c0, c1, c2, c3);
            acc8_prmt_bf2_4(dw.w, cnt, x0p + bx + 3u, x1p + bx + 3u, x2p + bx + 3u, x3p + bx + 3u, c0, c1, c2, c3);
            b0 = fmaf(sum_bf2(c0), sc, b0);
            if (cnt > 1u) b1 = fmaf(sum_bf2(c1), sc, b1);
            if (cnt > 2u) b2 = fmaf(sum_bf2(c2), sc, b2);
            if (cnt > 3u) b3 = fmaf(sum_bf2(c3), sc, b3);
        }
    }

    a0 = warp_sum(a0); if (has1) b0 = warp_sum(b0);
    if (cnt > 1u) { a1 = warp_sum(a1); if (has1) b1 = warp_sum(b1); }
    if (cnt > 2u) { a2 = warp_sum(a2); if (has1) b2 = warp_sum(b2); }
    if (cnt > 3u) { a3 = warp_sum(a3); if (has1) b3 = warp_sum(b3); }

    if (lane == 0u) {
        float bv0 = bf2f(bias[e_b + n0]);
        float w0 = weights[start + 0u];
        out_slots[(u64)s0 * N + n0] = (a0 + bv0) * w0;
        if (cnt > 1u) out_slots[(u64)s1 * N + n0] = (a1 + bv0) * weights[start + 1u];
        if (cnt > 2u) out_slots[(u64)s2 * N + n0] = (a2 + bv0) * weights[start + 2u];
        if (cnt > 3u) out_slots[(u64)s3 * N + n0] = (a3 + bv0) * weights[start + 3u];
        if (has1) {
            float bv1 = bf2f(bias[e_b + n0 + 1u]);
            out_slots[(u64)s0 * N + n0 + 1u] = (b0 + bv1) * w0;
            if (cnt > 1u) out_slots[(u64)s1 * N + n0 + 1u] = (b1 + bv1) * weights[start + 1u];
            if (cnt > 2u) out_slots[(u64)s2 * N + n0 + 1u] = (b2 + bv1) * weights[start + 2u];
            if (cnt > 3u) out_slots[(u64)s3 * N + n0 + 1u] = (b3 + bv1) * weights[start + 3u];
        }
    }
}

// 8. Deterministic MoE Top-K combine + residual add into h bf16[M, D].
// Grid: ceil(M*D / 256), Block: 256.
extern "C" __global__ void mxfp4_moe_combine_add(
    u16 *__restrict__ h,
    const float *__restrict__ out_slots,
    u32 M, u32 K_top, u32 D)
{
    u64 idx = (u64)ctaid_x() * 256ULL + (u64)tid_x();
    u64 total = (u64)M * D;
    if (idx >= total) return;
    u64 t = idx / D;
    u64 d = idx - t * D;
    float sum = 0.0f;
    for (u32 k = 0u; k < K_top; ++k) {
        sum += out_slots[((u64)t * K_top + k) * D + d];
    }
    h[idx] = f2bf(bf2f(h[idx]) + sum);
}

// 9. Fused optional residual add + RMSNorm (h += delta; out = rmsnorm(h, w, eps)).
// Grid: M, Block: 256 (8 warps).
extern "C" __global__ void mxfp4_add_rmsnorm(
    u16 *__restrict__ h,
    const u16 *__restrict__ delta,
    const u16 *__restrict__ weight,
    u16 *__restrict__ out,
    u32 M, u32 D, float eps)
{
    __shared__ float s_w[8];
    u32 row = ctaid_x();
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    if (row >= M) return;

    u64 base = (u64)row * D;
    float ss = 0.0f;
    for (u32 d = tid; d < D; d += 256u) {
        float v = bf2f(h[base + d]);
        if (delta) {
            v += bf2f(delta[base + d]);
            h[base + d] = f2bf(v);
            v = bf2f(h[base + d]);
        }
        ss = fmaf(v, v, ss);
    }
    ss = warp_sum(ss);
    if (lane == 0u) s_w[warp] = ss;
    bar_sync();
    float tot = (lane < 8u) ? s_w[lane] : 0.0f;
    tot = warp_sum(tot);
    float inv = rsqrtf(tot / (float)D + eps);
    for (u32 d = tid; d < D; d += 256u) {
        float v = bf2f(h[base + d]) * inv * bf2f(weight[d]);
        out[base + d] = f2bf(v);
    }
}

// 10. Decode step prep: positions[b] += 1; seq_lens[b] = positions[b] + 1.
extern "C" __global__ void mxfp4_step_prep(i32 *__restrict__ positions, i32 *__restrict__ seq_lens, u32 B) {
    u32 b = ctaid_x() * 64u + tid_x();
    if (b >= B) return;
    i32 p = positions[b] + 1;
    positions[b] = p;
    seq_lens[b] = p + 1;
}

// 11. Coalesced BF16 GEMV+bias for small M (1 <= M <= 4, K % 8 == 0).
// Grid: ceil(N / 4), Block: 128 (4 warps; 1 warp per output row n).
extern "C" __global__ void mxfp4_bf16_gemv_bias(
    const u16 *__restrict__ x,
    const u16 *__restrict__ w,
    const u16 *__restrict__ bias,
    u16 *__restrict__ out,
    u32 M, u32 N, u32 K)
{
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 n = ctaid_x() * 4u + warp;
    if (n >= N) return;

    u32 kv = K >> 3; // number of 8-bf16 (16-byte) chunks
    const u32x4 *wp = (const u32x4 *)(w + (u64)n * K);
    const u32x4 *x0p = (const u32x4 *)(x + 0ULL);

    if (M == 1u) {
        float a0 = 0.0f;
        for (u32 j = lane; j < kv; j += 32u) {
            u32x4 wv = ld_cs_v4(wp + j);
            u32x4 xv = ld_nc_v4(x0p + j);
            u32 c = fma_bf2(wv.x, xv.x, 0u);
            c = fma_bf2(wv.y, xv.y, c);
            c = fma_bf2(wv.z, xv.z, c);
            c = fma_bf2(wv.w, xv.w, c);
            a0 += sum_bf2(c);
        }
        a0 = warp_sum(a0);
        if (lane == 0u) {
            float bv = bias ? bf2f(bias[n]) : 0.0f;
            out[n] = f2bf(a0 + bv);
        }
        return;
    }

    const u32x4 *x1p = (M > 1u) ? (const u32x4 *)(x + (u64)K) : x0p;
    const u32x4 *x2p = (M > 2u) ? (const u32x4 *)(x + (u64)2u * K) : x0p;
    const u32x4 *x3p = (M > 3u) ? (const u32x4 *)(x + (u64)3u * K) : x0p;

    float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f;
    for (u32 j = lane; j < kv; j += 32u) {
        u32x4 wv = ld_cs_v4(wp + j);
        float w0 = bf2f((u16)(wv.x & 0xFFFFu)), w1 = bf2f((u16)(wv.x >> 16));
        float w2 = bf2f((u16)(wv.y & 0xFFFFu)), w3 = bf2f((u16)(wv.y >> 16));
        float w4 = bf2f((u16)(wv.z & 0xFFFFu)), w5 = bf2f((u16)(wv.z >> 16));
        float w6 = bf2f((u16)(wv.w & 0xFFFFu)), w7 = bf2f((u16)(wv.w >> 16));
        {
            u32x4 xv = ld_nc_v4(x0p + j);
            a0 = fmaf(w0, bf2f((u16)(xv.x & 0xFFFFu)), a0);
            a0 = fmaf(w1, bf2f((u16)(xv.x >> 16)), a0);
            a0 = fmaf(w2, bf2f((u16)(xv.y & 0xFFFFu)), a0);
            a0 = fmaf(w3, bf2f((u16)(xv.y >> 16)), a0);
            a0 = fmaf(w4, bf2f((u16)(xv.z & 0xFFFFu)), a0);
            a0 = fmaf(w5, bf2f((u16)(xv.z >> 16)), a0);
            a0 = fmaf(w6, bf2f((u16)(xv.w & 0xFFFFu)), a0);
            a0 = fmaf(w7, bf2f((u16)(xv.w >> 16)), a0);
        }
        if (M > 1u) {
            u32x4 xv = ld_nc_v4(x1p + j);
            a1 = fmaf(w0, bf2f((u16)(xv.x & 0xFFFFu)), a1);
            a1 = fmaf(w1, bf2f((u16)(xv.x >> 16)), a1);
            a1 = fmaf(w2, bf2f((u16)(xv.y & 0xFFFFu)), a1);
            a1 = fmaf(w3, bf2f((u16)(xv.y >> 16)), a1);
            a1 = fmaf(w4, bf2f((u16)(xv.z & 0xFFFFu)), a1);
            a1 = fmaf(w5, bf2f((u16)(xv.z >> 16)), a1);
            a1 = fmaf(w6, bf2f((u16)(xv.w & 0xFFFFu)), a1);
            a1 = fmaf(w7, bf2f((u16)(xv.w >> 16)), a1);
        }
        if (M > 2u) {
            u32x4 xv = ld_nc_v4(x2p + j);
            a2 = fmaf(w0, bf2f((u16)(xv.x & 0xFFFFu)), a2);
            a2 = fmaf(w1, bf2f((u16)(xv.x >> 16)), a2);
            a2 = fmaf(w2, bf2f((u16)(xv.y & 0xFFFFu)), a2);
            a2 = fmaf(w3, bf2f((u16)(xv.y >> 16)), a2);
            a2 = fmaf(w4, bf2f((u16)(xv.z & 0xFFFFu)), a2);
            a2 = fmaf(w5, bf2f((u16)(xv.z >> 16)), a2);
            a2 = fmaf(w6, bf2f((u16)(xv.w & 0xFFFFu)), a2);
            a2 = fmaf(w7, bf2f((u16)(xv.w >> 16)), a2);
        }
        if (M > 3u) {
            u32x4 xv = ld_nc_v4(x3p + j);
            a3 = fmaf(w0, bf2f((u16)(xv.x & 0xFFFFu)), a3);
            a3 = fmaf(w1, bf2f((u16)(xv.x >> 16)), a3);
            a3 = fmaf(w2, bf2f((u16)(xv.y & 0xFFFFu)), a3);
            a3 = fmaf(w3, bf2f((u16)(xv.y >> 16)), a3);
            a3 = fmaf(w4, bf2f((u16)(xv.z & 0xFFFFu)), a3);
            a3 = fmaf(w5, bf2f((u16)(xv.z >> 16)), a3);
            a3 = fmaf(w6, bf2f((u16)(xv.w & 0xFFFFu)), a3);
            a3 = fmaf(w7, bf2f((u16)(xv.w >> 16)), a3);
        }
    }
    a0 = warp_sum(a0);
    if (M > 1u) a1 = warp_sum(a1);
    if (M > 2u) a2 = warp_sum(a2);
    if (M > 3u) a3 = warp_sum(a3);
    if (lane == 0u) {
        float bv = bias ? bf2f(bias[n]) : 0.0f;
        out[0ULL * N + n] = f2bf(a0 + bv);
        if (M > 1u) out[1ULL * N + n] = f2bf(a1 + bv);
        if (M > 2u) out[2ULL * N + n] = f2bf(a2 + bv);
        if (M > 3u) out[3ULL * N + n] = f2bf(a3 + bv);
    }
}
#endif

/* BEGIN GENERATED RT_MXFP4_PTX (from mxfp4_kernels.cu above) */
static const char RT_MXFP4_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry mxfp4_dequant_bf16(\n"
    "  .param .u64 mxfp4_dequant_bf16_param_0,\n"
    "  .param .u64 mxfp4_dequant_bf16_param_1,\n"
    "  .param .u64 mxfp4_dequant_bf16_param_2,\n"
    "  .param .u64 mxfp4_dequant_bf16_param_3\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .b16   %rs<6>;\n"
    "  .reg .f32   %f<6>;\n"
    "  .reg .b32   %r<31>;\n"
    "  .reg .b64   %rd<16>;\n"
    "  ld.param.u64   %rd2, [mxfp4_dequant_bf16_param_0];\n"
    "  ld.param.u64   %rd3, [mxfp4_dequant_bf16_param_1];\n"
    "  ld.param.u64   %rd4, [mxfp4_dequant_bf16_param_2];\n"
    "  ld.param.u64   %rd5, [mxfp4_dequant_bf16_param_3];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mul.wide.u32   %rd6, %r1, 256;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32   %rd7, %r2;\n"
    "  add.s64   %rd1, %rd6, %rd7;\n"
    "  setp.ge.u64   %p1, %rd1, %rd5;\n"
    "  @%p1 bra   $L__BB0_2;\n"
    "  cvta.to.global.u64   %rd8, %rd2;\n"
    "  add.s64   %rd9, %rd8, %rd1;\n"
    "  ld.global.nc.u8   %rs1, [%rd9];\n"
    "  shr.u16   %rs2, %rs1, 4;\n"
    "  cvt.u32.u16   %r7, %rs1;\n"
    "  shr.u64   %rd10, %rd1, 4;\n"
    "  cvta.to.global.u64   %rd11, %rd3;\n"
    "  add.s64   %rd12, %rd11, %rd10;\n"
    "  ld.global.nc.u8   %rs3, [%rd12];\n"
    "  cvt.u32.u16   %r8, %rs3;\n"
    "  setp.eq.s16   %p2, %rs3, 0;\n"
    "  setp.eq.s16   %p3, %rs3, 255;\n"
    "  shl.b32   %r9, %r8, 23;\n"
    "  and.b32    %r10, %r9, 2139095040;\n"
    "  selp.b32   %r11, 2143289344, %r10, %p3;\n"
    "  selp.b32   %r3, 4194304, %r11, %p2;\n"
    "  mov.b32 %f1, %r3;\n"
    "  and.b32    %r12, %r7, 7;\n"
    "  setp.gt.u32   %p4, %r12, 1;\n"
    "  mul.wide.u16   %r13, %rs1, 64;\n"
    "  and.b32    %r14, %r13, 448;\n"
    "  add.s32   %r15, %r14, 16128;\n"
    "  setp.eq.s32   %p5, %r12, 0;\n"
    "  selp.b32   %r16, 0, 16128, %p5;\n"
    "  selp.b32   %r17, %r15, %r16, %p4;\n"
    "  shl.b32   %r18, %r17, 16;\n"
    "  shl.b32   %r19, %r7, 28;\n"
    "  and.b32    %r20, %r19, -2147483648;\n"
    "  or.b32    %r4, %r18, %r20;\n"
    "  mov.b32 %f2, %r4;\n"
    "  mul.f32   %f5, %f1, %f2;\n"
    "  cvt.u32.u16   %r21, %rs2;\n"
    "  and.b32    %r22, %r21, 7;\n"
    "  setp.gt.u32   %p6, %r22, 1;\n"
    "  mul.wide.u16   %r23, %rs1, 4;\n"
    "  and.b32    %r24, %r23, 448;\n"
    "  add.s32   %r25, %r24, 16128;\n"
    "  setp.eq.s32   %p7, %r22, 0;\n"
    "  selp.b32   %r26, 0, 16128, %p7;\n"
    "  selp.b32   %r27, %r25, %r26, %p6;\n"
    "  shl.b32   %r28, %r27, 16;\n"
    "  shl.b32   %r29, %r7, 24;\n"
    "  and.b32    %r30, %r29, -2147483648;\n"
    "  or.b32    %r5, %r28, %r30;\n"
    "  mov.b32 %f3, %r5;\n"
    "  mul.f32   %f4, %f1, %f3;\n"
    "  cvt.rn.bf16x2.f32 %r6, %f4, %f5;\n"
    "  cvta.to.global.u64   %rd13, %rd4;\n"
    "  shl.b64   %rd14, %rd1, 2;\n"
    "  add.s64   %rd15, %rd13, %rd14;\n"
    "  st.global.u32   [%rd15], %r6;\n"
    "$L__BB0_2:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_qkv_rope_kv(\n"
    "  .param .u64 mxfp4_qkv_rope_kv_param_0,\n"
    "  .param .u64 mxfp4_qkv_rope_kv_param_1,\n"
    "  .param .u64 mxfp4_qkv_rope_kv_param_2,\n"
    "  .param .u64 mxfp4_qkv_rope_kv_param_3,\n"
    "  .param .u64 mxfp4_qkv_rope_kv_param_4,\n"
    "  .param .u64 mxfp4_qkv_rope_kv_param_5,\n"
    "  .param .u64 mxfp4_qkv_rope_kv_param_6,\n"
    "  .param .u32 mxfp4_qkv_rope_kv_param_7,\n"
    "  .param .u32 mxfp4_qkv_rope_kv_param_8,\n"
    "  .param .u32 mxfp4_qkv_rope_kv_param_9,\n"
    "  .param .u32 mxfp4_qkv_rope_kv_param_10,\n"
    "  .param .u32 mxfp4_qkv_rope_kv_param_11,\n"
    "  .param .u32 mxfp4_qkv_rope_kv_param_12,\n"
    "  .param .u32 mxfp4_qkv_rope_kv_param_13,\n"
    "  .param .u32 mxfp4_qkv_rope_kv_param_14\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<9>;\n"
    "  .reg .b16   %rs<11>;\n"
    "  .reg .f32   %f<17>;\n"
    "  .reg .b32   %r<42>;\n"
    "  .reg .b64   %rd<73>;\n"
    "  ld.param.u64   %rd17, [mxfp4_qkv_rope_kv_param_0];\n"
    "  ld.param.u64   %rd11, [mxfp4_qkv_rope_kv_param_1];\n"
    "  ld.param.u64   %rd12, [mxfp4_qkv_rope_kv_param_2];\n"
    "  ld.param.u64   %rd13, [mxfp4_qkv_rope_kv_param_3];\n"
    "  ld.param.u64   %rd14, [mxfp4_qkv_rope_kv_param_4];\n"
    "  ld.param.u64   %rd15, [mxfp4_qkv_rope_kv_param_5];\n"
    "  ld.param.u64   %rd16, [mxfp4_qkv_rope_kv_param_6];\n"
    "  ld.param.u32   %r21, [mxfp4_qkv_rope_kv_param_7];\n"
    "  ld.param.u32   %r11, [mxfp4_qkv_rope_kv_param_8];\n"
    "  ld.param.u32   %r12, [mxfp4_qkv_rope_kv_param_9];\n"
    "  ld.param.u32   %r13, [mxfp4_qkv_rope_kv_param_10];\n"
    "  ld.param.u32   %r14, [mxfp4_qkv_rope_kv_param_11];\n"
    "  ld.param.u32   %r15, [mxfp4_qkv_rope_kv_param_12];\n"
    "  ld.param.u32   %r16, [mxfp4_qkv_rope_kv_param_13];\n"
    "  ld.param.u32   %r17, [mxfp4_qkv_rope_kv_param_14];\n"
    "  cvta.to.global.u64   %rd1, %rd17;\n"
    "  mov.u32 %r18, %ctaid.x;\n"
    "  mov.u32 %r19, %ctaid.y;\n"
    "  mov.u32 %r20, %tid.x;\n"
    "  mul.lo.s32   %r22, %r11, %r21;\n"
    "  setp.ge.u32   %p1, %r18, %r22;\n"
    "  shr.u32   %r4, %r17, 1;\n"
    "  setp.ge.u32   %p2, %r20, %r4;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  @%p3 bra   $L__BB1_8;\n"
    "  div.u32   %r5, %r18, %r11;\n"
    "  setp.eq.s64   %p4, %rd13, 0;\n"
    "  @%p4 bra   $L__BB1_3;\n"
    "  cvta.to.global.u64   %rd18, %rd13;\n"
    "  mul.wide.u32   %rd19, %r5, 4;\n"
    "  add.s64   %rd20, %rd18, %rd19;\n"
    "  ld.global.nc.u32   %r41, [%rd20];\n"
    "  bra.uni   $L__BB1_4;\n"
    "$L__BB1_3:\n"
    "  add.s32   %r23, %r18, %r12;\n"
    "  mul.lo.s32   %r24, %r5, %r11;\n"
    "  sub.s32   %r41, %r23, %r24;\n"
    "$L__BB1_4:\n"
    "  add.s32   %r25, %r13, -1;\n"
    "  setp.lt.u32   %p5, %r41, %r13;\n"
    "  selp.b32   %r26, %r41, %r25, %p5;\n"
    "  setp.lt.s32   %p6, %r41, 0;\n"
    "  selp.b32   %r9, 0, %r26, %p6;\n"
    "  shl.b32   %r27, %r16, 1;\n"
    "  add.s32   %r28, %r27, %r15;\n"
    "  cvt.u64.u32   %rd2, %r17;\n"
    "  mul.wide.u32   %rd21, %r28, %r17;\n"
    "  cvt.u64.u32   %rd3, %r18;\n"
    "  mul.lo.s64   %rd4, %rd21, %rd3;\n"
    "  cvt.u64.u32   %rd5, %r4;\n"
    "  mul.wide.u32   %rd22, %r9, %r4;\n"
    "  cvt.u64.u32   %rd6, %r20;\n"
    "  add.s64   %rd23, %rd22, %rd6;\n"
    "  cvta.to.global.u64   %rd24, %rd11;\n"
    "  shl.b64   %rd25, %rd23, 2;\n"
    "  add.s64   %rd26, %rd24, %rd25;\n"
    "  ld.global.nc.f32   %f1, [%rd26];\n"
    "  cvta.to.global.u64   %rd27, %rd12;\n"
    "  add.s64   %rd28, %rd27, %rd25;\n"
    "  ld.global.nc.f32   %f2, [%rd28];\n"
    "  cvt.u64.u32   %rd7, %r19;\n"
    "  mul.wide.u32   %rd29, %r19, %r17;\n"
    "  add.s64   %rd30, %rd29, %rd4;\n"
    "  add.s64   %rd31, %rd30, %rd6;\n"
    "  shl.b64   %rd32, %rd31, 1;\n"
    "  add.s64   %rd8, %rd1, %rd32;\n"
    "  add.s32   %r29, %r20, %r4;\n"
    "  cvt.u64.u32   %rd9, %r29;\n"
    "  add.s64   %rd33, %rd30, %rd9;\n"
    "  shl.b64   %rd34, %rd33, 1;\n"
    "  add.s64   %rd10, %rd1, %rd34;\n"
    "  setp.lt.u32   %p7, %r19, %r15;\n"
    "  @%p7 bra   $L__BB1_7;\n"
    "  bra.uni   $L__BB1_5;\n"
    "$L__BB1_7:\n"
    "  cvta.to.global.u64   %rd62, %rd14;\n"
    "  ld.global.nc.u16   %rs9, [%rd8];\n"
    "  cvt.u32.u16   %r39, %rs9;\n"
    "  shl.b32   %r37, %r39, 16;\n"
    "  mov.b32 %f10, %r37;\n"
    "  ld.global.nc.u16   %rs10, [%rd10];\n"
    "  cvt.u32.u16   %r40, %rs10;\n"
    "  shl.b32   %r38, %r40, 16;\n"
    "  mov.b32 %f11, %r38;\n"
    "  cvt.u64.u32   %rd63, %r15;\n"
    "  mul.lo.s64   %rd64, %rd3, %rd63;\n"
    "  add.s64   %rd65, %rd64, %rd7;\n"
    "  mul.lo.s64   %rd66, %rd65, %rd2;\n"
    "  mul.f32   %f14, %f1, %f10;\n"
    "  mul.f32   %f15, %f2, %f11;\n"
    "  sub.f32   %f12, %f14, %f15;\n"
    "  cvt.rn.bf16.f32 %rs7, %f12;\n"
    "  add.s64   %rd67, %rd66, %rd6;\n"
    "  shl.b64   %rd68, %rd67, 1;\n"
    "  add.s64   %rd69, %rd62, %rd68;\n"
    "  st.global.u16   [%rd69], %rs7;\n"
    "  mul.f32   %f16, %f1, %f11;\n"
    "  fma.rn.f32   %f13, %f2, %f10, %f16;\n"
    "  cvt.rn.bf16.f32 %rs8, %f13;\n"
    "  add.s64   %rd70, %rd66, %rd9;\n"
    "  shl.b64   %rd71, %rd70, 1;\n"
    "  add.s64   %rd72, %rd62, %rd71;\n"
    "  st.global.u16   [%rd72], %rs8;\n"
    "  bra.uni   $L__BB1_8;\n"
    "$L__BB1_5:\n"
    "  sub.s32   %r10, %r19, %r15;\n"
    "  setp.ge.u32   %p8, %r10, %r16;\n"
    "  @%p8 bra   $L__BB1_8;\n"
    "  add.s32   %r32, %r19, %r16;\n"
    "  cvt.u64.u32   %rd35, %r32;\n"
    "  mul.lo.s64   %rd36, %rd35, %rd2;\n"
    "  add.s64   %rd37, %rd36, %rd4;\n"
    "  ld.global.nc.u16   %rs3, [%rd8];\n"
    "  cvt.u32.u16   %r33, %rs3;\n"
    "  shl.b32   %r30, %r33, 16;\n"
    "  mov.b32 %f3, %r30;\n"
    "  ld.global.nc.u16   %rs4, [%rd10];\n"
    "  cvt.u32.u16   %r35, %rs4;\n"
    "  shl.b32   %r31, %r35, 16;\n"
    "  mov.b32 %f4, %r31;\n"
    "  mul.wide.u32   %rd39, %r5, %r14;\n"
    "  rem.u32   %r36, %r9, %r14;\n"
    "  cvt.u64.u32   %rd40, %r36;\n"
    "  add.s64   %rd41, %rd39, %rd40;\n"
    "  cvt.u64.u32   %rd42, %r16;\n"
    "  mul.lo.s64   %rd43, %rd41, %rd42;\n"
    "  cvt.u64.u32   %rd44, %r10;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  mul.lo.s64   %rd46, %rd45, %rd2;\n"
    "  mul.f32   %f7, %f1, %f3;\n"
    "  mul.f32   %f8, %f2, %f4;\n"
    "  sub.f32   %f5, %f7, %f8;\n"
    "  cvt.rn.bf16.f32 %rs1, %f5;\n"
    "  add.s64   %rd47, %rd46, %rd6;\n"
    "  cvta.to.global.u64   %rd48, %rd15;\n"
    "  shl.b64   %rd49, %rd47, 1;\n"
    "  add.s64   %rd50, %rd48, %rd49;\n"
    "  st.global.u16   [%rd50], %rs1;\n"
    "  mul.f32   %f9, %f1, %f4;\n"
    "  fma.rn.f32   %f6, %f2, %f3, %f9;\n"
    "  cvt.rn.bf16.f32 %rs2, %f6;\n"
    "  shl.b64   %rd51, %rd5, 1;\n"
    "  add.s64   %rd52, %rd50, %rd51;\n"
    "  st.global.u16   [%rd52], %rs2;\n"
    "  add.s64   %rd53, %rd37, %rd6;\n"
    "  shl.b64   %rd54, %rd53, 1;\n"
    "  add.s64   %rd55, %rd1, %rd54;\n"
    "  ld.global.nc.u16   %rs5, [%rd55];\n"
    "  cvta.to.global.u64   %rd56, %rd16;\n"
    "  add.s64   %rd57, %rd56, %rd49;\n"
    "  st.global.u16   [%rd57], %rs5;\n"
    "  add.s64   %rd58, %rd37, %rd9;\n"
    "  shl.b64   %rd59, %rd58, 1;\n"
    "  add.s64   %rd60, %rd1, %rd59;\n"
    "  ld.global.nc.u16   %rs6, [%rd60];\n"
    "  add.s64   %rd61, %rd57, %rd51;\n"
    "  st.global.u16   [%rd61], %rs6;\n"
    "$L__BB1_8:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_sink_attn_prefill(\n"
    "  .param .u64 mxfp4_sink_attn_prefill_param_0,\n"
    "  .param .u64 mxfp4_sink_attn_prefill_param_1,\n"
    "  .param .u64 mxfp4_sink_attn_prefill_param_2,\n"
    "  .param .u64 mxfp4_sink_attn_prefill_param_3,\n"
    "  .param .u64 mxfp4_sink_attn_prefill_param_4,\n"
    "  .param .u32 mxfp4_sink_attn_prefill_param_5,\n"
    "  .param .u32 mxfp4_sink_attn_prefill_param_6,\n"
    "  .param .u32 mxfp4_sink_attn_prefill_param_7,\n"
    "  .param .u32 mxfp4_sink_attn_prefill_param_8,\n"
    "  .param .u32 mxfp4_sink_attn_prefill_param_9,\n"
    "  .param .u32 mxfp4_sink_attn_prefill_param_10,\n"
    "  .param .u32 mxfp4_sink_attn_prefill_param_11,\n"
    "  .param .u32 mxfp4_sink_attn_prefill_param_12\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<57>;\n"
    "  .reg .b16   %rs<10>;\n"
    "  .reg .f32   %f<883>;\n"
    "  .reg .b32   %r<384>;\n"
    "  .reg .b64   %rd<58>;\n"
    "  .shared .align 2 .b8 _ZZ23mxfp4_sink_attn_prefillE3s_k[8192];\n"
    "  .shared .align 2 .b8 _ZZ23mxfp4_sink_attn_prefillE3s_v[8192];\n"
    "  ld.param.u64   %rd9, [mxfp4_sink_attn_prefill_param_0];\n"
    "  ld.param.u32   %r73, [mxfp4_sink_attn_prefill_param_5];\n"
    "  ld.param.u32   %r62, [mxfp4_sink_attn_prefill_param_6];\n"
    "  ld.param.u32   %r63, [mxfp4_sink_attn_prefill_param_7];\n"
    "  ld.param.u32   %r64, [mxfp4_sink_attn_prefill_param_8];\n"
    "  ld.param.u32   %r65, [mxfp4_sink_attn_prefill_param_9];\n"
    "  ld.param.u32   %r66, [mxfp4_sink_attn_prefill_param_10];\n"
    "  ld.param.u32   %r67, [mxfp4_sink_attn_prefill_param_11];\n"
    "  ld.param.u32   %r68, [mxfp4_sink_attn_prefill_param_12];\n"
    "  mov.u32 %r69, %ctaid.x;\n"
    "  mov.u32 %r70, %ctaid.y;\n"
    "  mov.u32 %r71, %ctaid.z;\n"
    "  mov.u32 %r72, %tid.x;\n"
    "  shr.u32   %r5, %r72, 5;\n"
    "  and.b32    %r6, %r72, 31;\n"
    "  div.u32   %r7, %r65, %r66;\n"
    "  setp.ge.u32   %p1, %r69, %r62;\n"
    "  setp.ge.u32   %p2, %r70, %r66;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  setp.ge.u32   %p4, %r71, %r73;\n"
    "  or.pred    %p5, %p3, %p4;\n"
    "  @%p5 bra   $L__BB2_80;\n"
    "  setp.ne.s32   %p6, %r68, 0;\n"
    "  add.s32   %r74, %r63, %r69;\n"
    "  add.s32   %r8, %r74, 1;\n"
    "  setp.gt.u32   %p7, %r8, %r68;\n"
    "  and.pred    %p8, %p6, %p7;\n"
    "  sub.s32   %r75, %r8, %r68;\n"
    "  selp.b32   %r372, %r75, 0, %p8;\n"
    "  mad.lo.s32   %r10, %r7, %r70, %r5;\n"
    "  cvt.rn.f32.u32   %f146, %r67;\n"
    "  sqrt.rn.f32 %f145, %f146;\n"
    "  rcp.rn.f32   %f1, %f145;\n"
    "  setp.lt.u32   %p9, %r5, %r7;\n"
    "  mov.f32   %f808, 0f00000000;\n"
    "  @%p9 bra   $L__BB2_3;\n"
    "  bra.uni   $L__BB2_2;\n"
    "$L__BB2_3:\n"
    "  mul.wide.u32   %rd14, %r71, %r62;\n"
    "  cvt.u64.u32   %rd15, %r69;\n"
    "  add.s64   %rd16, %rd14, %rd15;\n"
    "  cvt.u64.u32   %rd17, %r65;\n"
    "  mul.lo.s64   %rd18, %rd16, %rd17;\n"
    "  cvt.u64.u32   %rd19, %r10;\n"
    "  add.s64   %rd20, %rd18, %rd19;\n"
    "  cvt.u64.u32   %rd21, %r67;\n"
    "  mul.lo.s64   %rd22, %rd20, %rd21;\n"
    "  cvt.u64.u32   %rd23, %r6;\n"
    "  add.s64   %rd24, %rd22, %rd23;\n"
    "  cvta.to.global.u64   %rd25, %rd9;\n"
    "  shl.b64   %rd26, %rd24, 1;\n"
    "  add.s64   %rd1, %rd25, %rd26;\n"
    "  ld.global.nc.u16   %rs1, [%rd1];\n"
    "  cvt.u32.u16   %r77, %rs1;\n"
    "  shl.b32   %r76, %r77, 16;\n"
    "  mov.b32 %f805, %r76;\n"
    "  setp.lt.u32   %p10, %r67, 33;\n"
    "  mov.f32   %f807, 0f00000000;\n"
    "  mov.f32   %f806, %f807;\n"
    "  @%p10 bra   $L__BB2_5;\n"
    "  ld.global.nc.u16   %rs2, [%rd1+64];\n"
    "  cvt.u32.u16   %r79, %rs2;\n"
    "  shl.b32   %r78, %r79, 16;\n"
    "  mov.b32 %f806, %r78;\n"
    "$L__BB2_5:\n"
    "  setp.lt.u32   %p11, %r67, 65;\n"
    "  @%p11 bra   $L__BB2_7;\n"
    "  ld.global.nc.u16   %rs3, [%rd1+128];\n"
    "  cvt.u32.u16   %r81, %rs3;\n"
    "  shl.b32   %r80, %r81, 16;\n"
    "  mov.b32 %f807, %r80;\n"
    "$L__BB2_7:\n"
    "  setp.lt.u32   %p12, %r67, 97;\n"
    "  @%p12 bra   $L__BB2_9;\n"
    "  ld.global.nc.u16   %rs4, [%rd1+192];\n"
    "  cvt.u32.u16   %r83, %rs4;\n"
    "  shl.b32   %r82, %r83, 16;\n"
    "  mov.b32 %f808, %r82;\n"
    "  bra.uni   $L__BB2_9;\n"
    "$L__BB2_2:\n"
    "  mov.f32   %f805, 0f00000000;\n"
    "  mov.f32   %f806, %f805;\n"
    "  mov.f32   %f807, %f805;\n"
    "$L__BB2_9:\n"
    "  cvt.u64.u32   %rd2, %r67;\n"
    "  cvt.u64.u32   %rd3, %r71;\n"
    "  shr.u32   %r11, %r67, 3;\n"
    "  setp.le.u32   %p13, %r8, %r372;\n"
    "  mov.f32   %f870, 0f00000000;\n"
    "  mov.f32   %f874, 0fF149F2CA;\n"
    "  mov.f32   %f871, %f870;\n"
    "  mov.f32   %f872, %f870;\n"
    "  mov.f32   %f873, %f870;\n"
    "  mov.f32   %f875, %f870;\n"
    "  @%p13 bra   $L__BB2_71;\n"
    "  cvt.u64.u32   %rd4, %r70;\n"
    "  add.s32   %r85, %r372, -2;\n"
    "  sub.s32   %r86, %r85, %r69;\n"
    "  sub.s32   %r12, %r86, %r63;\n"
    "  shl.b32   %r87, %r6, 1;\n"
    "  or.b32    %r88, %r87, 256;\n"
    "  mov.u32   %r89, _ZZ23mxfp4_sink_attn_prefillE3s_k;\n"
    "  add.s32   %r13, %r89, %r88;\n"
    "  mov.u32   %r90, _ZZ23mxfp4_sink_attn_prefillE3s_v;\n"
    "  add.s32   %r14, %r90, %r88;\n"
    "  cvt.u64.u32   %rd27, %r64;\n"
    "  mul.lo.s64   %rd5, %rd3, %rd27;\n"
    "  cvt.u64.u32   %rd6, %r66;\n"
    "  mov.f32   %f875, 0f00000000;\n"
    "  mov.f32   %f874, 0fF149F2CA;\n"
    "  mov.u32   %r371, 0;\n"
    "  mov.f32   %f873, %f875;\n"
    "  mov.f32   %f872, %f875;\n"
    "  mov.f32   %f871, %f875;\n"
    "  mov.f32   %f870, %f875;\n"
    "$L__BB2_11:\n"
    "  add.s32   %r91, %r12, %r371;\n"
    "  max.u32   %r17, %r91, -33;\n"
    "  not.b32   %r18, %r17;\n"
    "  mul.lo.s32   %r19, %r18, %r11;\n"
    "  setp.ge.u32   %p14, %r72, %r19;\n"
    "  @%p14 bra   $L__BB2_16;\n"
    "  mov.u32   %r373, %r72;\n"
    "$L__BB2_13:\n"
    "  ld.param.u32   %r370, [mxfp4_sink_attn_prefill_param_12];\n"
    "  div.u32   %r21, %r373, %r11;\n"
    "  add.s32   %r374, %r21, %r372;\n"
    "  setp.lt.u32   %p15, %r374, %r64;\n"
    "  setp.eq.s32   %p16, %r370, 0;\n"
    "  or.pred    %p17, %p16, %p15;\n"
    "  @%p17 bra   $L__BB2_15;\n"
    "  rem.u32   %r374, %r374, %r64;\n"
    "$L__BB2_15:\n"
    "  ld.param.u64   %rd57, [mxfp4_sink_attn_prefill_param_2];\n"
    "  ld.param.u64   %rd56, [mxfp4_sink_attn_prefill_param_1];\n"
    "  mul.lo.s32   %r100, %r21, %r11;\n"
    "  sub.s32   %r101, %r373, %r100;\n"
    "  cvt.u64.u32   %rd30, %r374;\n"
    "  add.s64   %rd31, %rd5, %rd30;\n"
    "  mul.lo.s64   %rd32, %rd31, %rd6;\n"
    "  add.s64   %rd33, %rd32, %rd4;\n"
    "  mul.lo.s64   %rd34, %rd33, %rd2;\n"
    "  shl.b32   %r102, %r101, 3;\n"
    "  cvt.u64.u32   %rd35, %r102;\n"
    "  add.s64   %rd36, %rd34, %rd35;\n"
    "  shl.b64   %rd37, %rd36, 1;\n"
    "  add.s64   %rd28, %rd56, %rd37;\n"
    "  mul.lo.s32   %r103, %r21, %r67;\n"
    "  shl.b32   %r104, %r103, 1;\n"
    "  add.s32   %r106, %r89, %r104;\n"
    "  shl.b32   %r107, %r101, 4;\n"
    "  add.s32   %r108, %r106, %r107;\n"
    "  ld.global.nc.v4.u32 {%r92, %r93, %r94, %r95}, [%rd28];\n"
    "  st.shared.v4.u32   [%r108], {%r92, %r93, %r94, %r95};\n"
    "  add.s64   %rd29, %rd57, %rd37;\n"
    "  add.s32   %r110, %r90, %r104;\n"
    "  add.s32   %r111, %r110, %r107;\n"
    "  ld.global.nc.v4.u32 {%r96, %r97, %r98, %r99}, [%rd29];\n"
    "  st.shared.v4.u32   [%r111], {%r96, %r97, %r98, %r99};\n"
    "  add.s32   %r373, %r373, 256;\n"
    "  setp.lt.u32   %p18, %r373, %r19;\n"
    "  @%p18 bra   $L__BB2_13;\n"
    "$L__BB2_16:\n"
    "  setp.ge.u32   %p19, %r5, %r7;\n"
    "  bar.sync 0;\n"
    "  @%p19 bra   $L__BB2_70;\n"
    "  setp.eq.s32   %p20, %r67, 64;\n"
    "  @%p20 bra   $L__BB2_59;\n"
    "  bra.uni   $L__BB2_18;\n"
    "$L__BB2_59:\n"
    "  setp.lt.u32   %p43, %r18, 4;\n"
    "  mov.u32   %r381, 0;\n"
    "  @%p43 bra   $L__BB2_63;\n"
    "  mov.u32   %r380, 3;\n"
    "  mov.u32   %r378, %r14;\n"
    "  mov.u32   %r379, %r13;\n"
    "$L__BB2_61:\n"
    "  ld.shared.u16   %r225, [%r379+-192];\n"
    "  shl.b32   %r189, %r225, 16;\n"
    "  mov.u32   %r212, 16;\n"
    "  mov.b32 %f351, %r189;\n"
    "  ld.shared.u16   %r226, [%r379+-256];\n"
    "  shl.b32   %r190, %r226, 16;\n"
    "  mov.b32 %f352, %r190;\n"
    "  mul.f32   %f356, %f805, %f352;\n"
    "  fma.rn.f32 %f353, %f806, %f351, %f356;\n"
    "  shfl.sync.bfly.b32 %f357, %f353, %r212, 31, 0xffffffff;\n"
    "  add.f32   %f360, %f353, %f357;\n"
    "  mov.u32   %r213, 8;\n"
    "  shfl.sync.bfly.b32 %f359, %f360, %r213, 31, 0xffffffff;\n"
    "  add.f32   %f362, %f360, %f359;\n"
    "  mov.u32   %r214, 4;\n"
    "  shfl.sync.bfly.b32 %f361, %f362, %r214, 31, 0xffffffff;\n"
    "  add.f32   %f364, %f362, %f361;\n"
    "  mov.u32   %r215, 2;\n"
    "  shfl.sync.bfly.b32 %f363, %f364, %r215, 31, 0xffffffff;\n"
    "  add.f32   %f366, %f364, %f363;\n"
    "  mov.u32   %r216, 1;\n"
    "  shfl.sync.bfly.b32 %f365, %f366, %r216, 31, 0xffffffff;\n"
    "  add.f32   %f492, %f366, %f365;\n"
    "  mul.f32   %f416, %f1, %f492;\n"
    "  ld.shared.u16   %r227, [%r379+-64];\n"
    "  shl.b32   %r196, %r227, 16;\n"
    "  mov.b32 %f367, %r196;\n"
    "  ld.shared.u16   %r228, [%r379+-128];\n"
    "  shl.b32   %r197, %r228, 16;\n"
    "  mov.b32 %f368, %r197;\n"
    "  mul.f32   %f372, %f805, %f368;\n"
    "  fma.rn.f32 %f369, %f806, %f367, %f372;\n"
    "  shfl.sync.bfly.b32 %f373, %f369, %r212, 31, 0xffffffff;\n"
    "  add.f32   %f376, %f369, %f373;\n"
    "  shfl.sync.bfly.b32 %f375, %f376, %r213, 31, 0xffffffff;\n"
    "  add.f32   %f378, %f376, %f375;\n"
    "  shfl.sync.bfly.b32 %f377, %f378, %r214, 31, 0xffffffff;\n"
    "  add.f32   %f380, %f378, %f377;\n"
    "  shfl.sync.bfly.b32 %f379, %f380, %r215, 31, 0xffffffff;\n"
    "  add.f32   %f382, %f380, %f379;\n"
    "  shfl.sync.bfly.b32 %f381, %f382, %r216, 31, 0xffffffff;\n"
    "  add.f32   %f493, %f382, %f381;\n"
    "  mul.f32   %f417, %f1, %f493;\n"
    "  ld.shared.u16   %r229, [%r379+64];\n"
    "  shl.b32   %r203, %r229, 16;\n"
    "  mov.b32 %f383, %r203;\n"
    "  ld.shared.u16   %r230, [%r379];\n"
    "  shl.b32   %r204, %r230, 16;\n"
    "  mov.b32 %f384, %r204;\n"
    "  mul.f32   %f388, %f805, %f384;\n"
    "  fma.rn.f32 %f385, %f806, %f383, %f388;\n"
    "  shfl.sync.bfly.b32 %f389, %f385, %r212, 31, 0xffffffff;\n"
    "  add.f32   %f392, %f385, %f389;\n"
    "  shfl.sync.bfly.b32 %f391, %f392, %r213, 31, 0xffffffff;\n"
    "  add.f32   %f394, %f392, %f391;\n"
    "  shfl.sync.bfly.b32 %f393, %f394, %r214, 31, 0xffffffff;\n"
    "  add.f32   %f396, %f394, %f393;\n"
    "  shfl.sync.bfly.b32 %f395, %f396, %r215, 31, 0xffffffff;\n"
    "  add.f32   %f398, %f396, %f395;\n"
    "  shfl.sync.bfly.b32 %f397, %f398, %r216, 31, 0xffffffff;\n"
    "  add.f32   %f494, %f398, %f397;\n"
    "  mul.f32   %f419, %f1, %f494;\n"
    "  ld.shared.u16   %r231, [%r379+192];\n"
    "  shl.b32   %r210, %r231, 16;\n"
    "  mov.b32 %f399, %r210;\n"
    "  ld.shared.u16   %r232, [%r379+128];\n"
    "  shl.b32   %r211, %r232, 16;\n"
    "  mov.b32 %f400, %r211;\n"
    "  mul.f32   %f404, %f805, %f400;\n"
    "  fma.rn.f32 %f401, %f806, %f399, %f404;\n"
    "  shfl.sync.bfly.b32 %f405, %f401, %r212, 31, 0xffffffff;\n"
    "  add.f32   %f408, %f401, %f405;\n"
    "  shfl.sync.bfly.b32 %f407, %f408, %r213, 31, 0xffffffff;\n"
    "  add.f32   %f410, %f408, %f407;\n"
    "  shfl.sync.bfly.b32 %f409, %f410, %r214, 31, 0xffffffff;\n"
    "  add.f32   %f412, %f410, %f409;\n"
    "  shfl.sync.bfly.b32 %f411, %f412, %r215, 31, 0xffffffff;\n"
    "  add.f32   %f414, %f412, %f411;\n"
    "  shfl.sync.bfly.b32 %f413, %f414, %r216, 31, 0xffffffff;\n"
    "  add.f32   %f495, %f414, %f413;\n"
    "  mul.f32   %f420, %f1, %f495;\n"
    "  max.f32 %f415, %f416, %f417;\n"
    "  max.f32 %f418, %f419, %f420;\n"
    "  max.f32 %f421, %f415, %f418;\n"
    "  max.f32 %f424, %f874, %f421;\n"
    "  sub.f32   %f428, %f874, %f424;\n"
    "  mov.f32   %f449, 0fC2B00000;\n"
    "  max.f32 %f427, %f428, %f449;\n"
    "  mul.f32   %f431, %f427, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f430, %f431;\n"
    "  sub.f32   %f433, %f416, %f424;\n"
    "  max.f32 %f432, %f433, %f449;\n"
    "  mul.f32   %f436, %f432, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f435, %f436;\n"
    "  sub.f32   %f438, %f417, %f424;\n"
    "  max.f32 %f437, %f438, %f449;\n"
    "  mul.f32   %f441, %f437, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f440, %f441;\n"
    "  sub.f32   %f443, %f419, %f424;\n"
    "  max.f32 %f442, %f443, %f449;\n"
    "  mul.f32   %f446, %f442, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f445, %f446;\n"
    "  sub.f32   %f448, %f420, %f424;\n"
    "  max.f32 %f447, %f448, %f449;\n"
    "  mul.f32   %f451, %f447, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f450, %f451;\n"
    "  add.f32   %f496, %f435, %f440;\n"
    "  add.f32   %f497, %f496, %f445;\n"
    "  add.f32   %f498, %f497, %f450;\n"
    "  fma.rn.f32   %f875, %f875, %f430, %f498;\n"
    "  ld.shared.u16   %r233, [%r378+-256];\n"
    "  shl.b32   %r217, %r233, 16;\n"
    "  mov.b32 %f452, %r217;\n"
    "  ld.shared.u16   %r234, [%r378+-128];\n"
    "  shl.b32   %r218, %r234, 16;\n"
    "  mov.b32 %f453, %r218;\n"
    "  ld.shared.u16   %r235, [%r378];\n"
    "  shl.b32   %r219, %r235, 16;\n"
    "  mov.b32 %f454, %r219;\n"
    "  ld.shared.u16   %r236, [%r378+128];\n"
    "  shl.b32   %r220, %r236, 16;\n"
    "  mov.b32 %f455, %r220;\n"
    "  mul.f32   %f459, %f450, %f455;\n"
    "  fma.rn.f32 %f456, %f445, %f454, %f459;\n"
    "  fma.rn.f32 %f460, %f440, %f453, %f456;\n"
    "  fma.rn.f32 %f464, %f435, %f452, %f460;\n"
    "  fma.rn.f32 %f870, %f870, %f430, %f464;\n"
    "  ld.shared.u16   %r237, [%r378+-192];\n"
    "  shl.b32   %r221, %r237, 16;\n"
    "  mov.b32 %f472, %r221;\n"
    "  ld.shared.u16   %r238, [%r378+-64];\n"
    "  shl.b32   %r222, %r238, 16;\n"
    "  mov.b32 %f473, %r222;\n"
    "  ld.shared.u16   %r239, [%r378+64];\n"
    "  shl.b32   %r223, %r239, 16;\n"
    "  mov.b32 %f474, %r223;\n"
    "  ld.shared.u16   %r240, [%r378+192];\n"
    "  shl.b32   %r224, %r240, 16;\n"
    "  mov.b32 %f475, %r224;\n"
    "  mul.f32   %f479, %f450, %f475;\n"
    "  fma.rn.f32 %f476, %f445, %f474, %f479;\n"
    "  fma.rn.f32 %f480, %f440, %f473, %f476;\n"
    "  fma.rn.f32 %f484, %f435, %f472, %f480;\n"
    "  fma.rn.f32 %f871, %f871, %f430, %f484;\n"
    "  add.s32   %r379, %r379, 512;\n"
    "  add.s32   %r378, %r378, 512;\n"
    "  add.s32   %r380, %r380, 4;\n"
    "  setp.lt.u32   %p44, %r380, %r18;\n"
    "  mov.f32   %f874, %f424;\n"
    "  @%p44 bra   $L__BB2_61;\n"
    "  add.s32   %r381, %r380, -3;\n"
    "  mov.f32   %f874, %f424;\n"
    "$L__BB2_63:\n"
    "  setp.ge.u32   %p45, %r381, %r18;\n"
    "  @%p45 bra   $L__BB2_70;\n"
    "  not.b32   %r241, %r381;\n"
    "  sub.s32   %r242, %r241, %r17;\n"
    "  and.b32    %r51, %r242, 3;\n"
    "  setp.eq.s32   %p46, %r51, 0;\n"
    "  mov.u32   %r382, %r381;\n"
    "  @%p46 bra   $L__BB2_68;\n"
    "  not.b32   %r369, %r381;\n"
    "  sub.s32   %r368, %r369, %r17;\n"
    "  and.b32    %r367, %r368, 3;\n"
    "  shl.b32   %r252, %r381, 6;\n"
    "  or.b32    %r253, %r252, %r6;\n"
    "  shl.b32   %r254, %r253, 1;\n"
    "  add.s32   %r52, %r89, %r254;\n"
    "  mov.u32   %r249, 1;\n"
    "  ld.shared.u16   %r256, [%r52+64];\n"
    "  shl.b32   %r243, %r256, 16;\n"
    "  mov.u32   %r245, 16;\n"
    "  mov.b32 %f500, %r243;\n"
    "  ld.shared.u16   %r257, [%r52];\n"
    "  shl.b32   %r244, %r257, 16;\n"
    "  mov.b32 %f501, %r244;\n"
    "  mul.f32   %f505, %f805, %f501;\n"
    "  fma.rn.f32 %f502, %f806, %f500, %f505;\n"
    "  shfl.sync.bfly.b32 %f506, %f502, %r245, 31, 0xffffffff;\n"
    "  add.f32   %f509, %f502, %f506;\n"
    "  mov.u32   %r246, 8;\n"
    "  shfl.sync.bfly.b32 %f508, %f509, %r246, 31, 0xffffffff;\n"
    "  add.f32   %f511, %f509, %f508;\n"
    "  mov.u32   %r247, 4;\n"
    "  shfl.sync.bfly.b32 %f510, %f511, %r247, 31, 0xffffffff;\n"
    "  add.f32   %f513, %f511, %f510;\n"
    "  mov.u32   %r248, 2;\n"
    "  shfl.sync.bfly.b32 %f512, %f513, %r248, 31, 0xffffffff;\n"
    "  add.f32   %f515, %f513, %f512;\n"
    "  shfl.sync.bfly.b32 %f514, %f515, %r249, 31, 0xffffffff;\n"
    "  add.f32   %f539, %f515, %f514;\n"
    "  mul.f32   %f518, %f1, %f539;\n"
    "  max.f32 %f516, %f874, %f518;\n"
    "  sub.f32   %f520, %f874, %f516;\n"
    "  mov.f32   %f526, 0fC2B00000;\n"
    "  max.f32 %f519, %f520, %f526;\n"
    "  mul.f32   %f523, %f519, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f522, %f523;\n"
    "  sub.f32   %f525, %f518, %f516;\n"
    "  max.f32 %f524, %f525, %f526;\n"
    "  mul.f32   %f528, %f524, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f527, %f528;\n"
    "  fma.rn.f32   %f875, %f875, %f522, %f527;\n"
    "  add.s32   %r53, %r90, %r254;\n"
    "  ld.shared.u16   %r259, [%r53];\n"
    "  shl.b32   %r250, %r259, 16;\n"
    "  mov.b32 %f529, %r250;\n"
    "  mul.f32   %f533, %f527, %f529;\n"
    "  fma.rn.f32 %f870, %f870, %f522, %f533;\n"
    "  ld.shared.u16   %r260, [%r53+64];\n"
    "  shl.b32   %r251, %r260, 16;\n"
    "  mov.b32 %f534, %r251;\n"
    "  mul.f32   %f538, %f527, %f534;\n"
    "  fma.rn.f32 %f871, %f871, %f522, %f538;\n"
    "  add.s32   %r382, %r381, 1;\n"
    "  setp.eq.s32   %p47, %r367, 1;\n"
    "  mov.f32   %f874, %f516;\n"
    "  @%p47 bra   $L__BB2_68;\n"
    "  shl.b32   %r358, %r381, 6;\n"
    "  or.b32    %r357, %r358, %r6;\n"
    "  shl.b32   %r356, %r357, 1;\n"
    "  add.s32   %r355, %r90, %r356;\n"
    "  add.s32   %r354, %r89, %r356;\n"
    "  not.b32   %r353, %r381;\n"
    "  sub.s32   %r352, %r353, %r17;\n"
    "  and.b32    %r351, %r352, 3;\n"
    "  ld.shared.u16   %r270, [%r354+192];\n"
    "  shl.b32   %r261, %r270, 16;\n"
    "  mov.b32 %f540, %r261;\n"
    "  ld.shared.u16   %r271, [%r354+128];\n"
    "  shl.b32   %r262, %r271, 16;\n"
    "  mov.b32 %f541, %r262;\n"
    "  mul.f32   %f545, %f805, %f541;\n"
    "  fma.rn.f32 %f542, %f806, %f540, %f545;\n"
    "  shfl.sync.bfly.b32 %f546, %f542, %r245, 31, 0xffffffff;\n"
    "  add.f32   %f549, %f542, %f546;\n"
    "  shfl.sync.bfly.b32 %f548, %f549, %r246, 31, 0xffffffff;\n"
    "  add.f32   %f551, %f549, %f548;\n"
    "  shfl.sync.bfly.b32 %f550, %f551, %r247, 31, 0xffffffff;\n"
    "  add.f32   %f553, %f551, %f550;\n"
    "  shfl.sync.bfly.b32 %f552, %f553, %r248, 31, 0xffffffff;\n"
    "  add.f32   %f555, %f553, %f552;\n"
    "  shfl.sync.bfly.b32 %f554, %f555, %r249, 31, 0xffffffff;\n"
    "  add.f32   %f579, %f555, %f554;\n"
    "  mul.f32   %f558, %f1, %f579;\n"
    "  max.f32 %f874, %f516, %f558;\n"
    "  sub.f32   %f560, %f516, %f874;\n"
    "  max.f32 %f559, %f560, %f526;\n"
    "  mul.f32   %f563, %f559, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f562, %f563;\n"
    "  sub.f32   %f565, %f558, %f874;\n"
    "  max.f32 %f564, %f565, %f526;\n"
    "  mul.f32   %f568, %f564, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f567, %f568;\n"
    "  fma.rn.f32   %f875, %f875, %f562, %f567;\n"
    "  ld.shared.u16   %r272, [%r355+128];\n"
    "  shl.b32   %r268, %r272, 16;\n"
    "  mov.b32 %f569, %r268;\n"
    "  mul.f32   %f573, %f567, %f569;\n"
    "  fma.rn.f32 %f870, %f870, %f562, %f573;\n"
    "  ld.shared.u16   %r273, [%r355+192];\n"
    "  shl.b32   %r269, %r273, 16;\n"
    "  mov.b32 %f574, %r269;\n"
    "  mul.f32   %f578, %f567, %f574;\n"
    "  fma.rn.f32 %f871, %f871, %f562, %f578;\n"
    "  add.s32   %r382, %r381, 2;\n"
    "  setp.eq.s32   %p48, %r351, 2;\n"
    "  @%p48 bra   $L__BB2_68;\n"
    "  shl.b32   %r363, %r381, 6;\n"
    "  or.b32    %r362, %r363, %r6;\n"
    "  shl.b32   %r361, %r362, 1;\n"
    "  add.s32   %r360, %r90, %r361;\n"
    "  add.s32   %r359, %r89, %r361;\n"
    "  ld.shared.u16   %r283, [%r359+320];\n"
    "  shl.b32   %r274, %r283, 16;\n"
    "  mov.u32   %r276, 16;\n"
    "  mov.b32 %f580, %r274;\n"
    "  ld.shared.u16   %r284, [%r359+256];\n"
    "  shl.b32   %r275, %r284, 16;\n"
    "  mov.b32 %f581, %r275;\n"
    "  mul.f32   %f585, %f805, %f581;\n"
    "  fma.rn.f32 %f582, %f806, %f580, %f585;\n"
    "  shfl.sync.bfly.b32 %f586, %f582, %r276, 31, 0xffffffff;\n"
    "  add.f32   %f589, %f582, %f586;\n"
    "  mov.u32   %r277, 8;\n"
    "  shfl.sync.bfly.b32 %f588, %f589, %r277, 31, 0xffffffff;\n"
    "  add.f32   %f591, %f589, %f588;\n"
    "  mov.u32   %r278, 4;\n"
    "  shfl.sync.bfly.b32 %f590, %f591, %r278, 31, 0xffffffff;\n"
    "  add.f32   %f593, %f591, %f590;\n"
    "  mov.u32   %r279, 2;\n"
    "  shfl.sync.bfly.b32 %f592, %f593, %r279, 31, 0xffffffff;\n"
    "  add.f32   %f595, %f593, %f592;\n"
    "  mov.u32   %r280, 1;\n"
    "  shfl.sync.bfly.b32 %f594, %f595, %r280, 31, 0xffffffff;\n"
    "  add.f32   %f619, %f595, %f594;\n"
    "  mul.f32   %f598, %f1, %f619;\n"
    "  max.f32 %f596, %f874, %f598;\n"
    "  sub.f32   %f600, %f874, %f596;\n"
    "  mov.f32   %f606, 0fC2B00000;\n"
    "  max.f32 %f599, %f600, %f606;\n"
    "  mul.f32   %f603, %f599, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f602, %f603;\n"
    "  sub.f32   %f605, %f598, %f596;\n"
    "  max.f32 %f604, %f605, %f606;\n"
    "  mul.f32   %f608, %f604, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f607, %f608;\n"
    "  fma.rn.f32   %f875, %f875, %f602, %f607;\n"
    "  ld.shared.u16   %r285, [%r360+256];\n"
    "  shl.b32   %r281, %r285, 16;\n"
    "  mov.b32 %f609, %r281;\n"
    "  mul.f32   %f613, %f607, %f609;\n"
    "  fma.rn.f32 %f870, %f870, %f602, %f613;\n"
    "  ld.shared.u16   %r286, [%r360+320];\n"
    "  shl.b32   %r282, %r286, 16;\n"
    "  mov.b32 %f614, %r282;\n"
    "  mul.f32   %f618, %f607, %f614;\n"
    "  fma.rn.f32 %f871, %f871, %f602, %f618;\n"
    "  add.s32   %r382, %r381, 3;\n"
    "  mov.f32   %f874, %f596;\n"
    "$L__BB2_68:\n"
    "  mov.u32   %r287, -2;\n"
    "  sub.s32   %r288, %r287, %r381;\n"
    "  sub.s32   %r289, %r288, %r17;\n"
    "  setp.lt.u32   %p49, %r289, 3;\n"
    "  @%p49 bra   $L__BB2_70;\n"
    "$L__BB2_69:\n"
    "  shl.b32   %r326, %r382, 6;\n"
    "  or.b32    %r327, %r326, %r6;\n"
    "  shl.b32   %r328, %r327, 1;\n"
    "  add.s32   %r330, %r89, %r328;\n"
    "  mov.u32   %r323, 1;\n"
    "  ld.shared.u16   %r331, [%r330+64];\n"
    "  shl.b32   %r290, %r331, 16;\n"
    "  mov.u32   %r319, 16;\n"
    "  mov.b32 %f620, %r290;\n"
    "  ld.shared.u16   %r332, [%r330];\n"
    "  shl.b32   %r291, %r332, 16;\n"
    "  mov.b32 %f621, %r291;\n"
    "  mul.f32   %f625, %f805, %f621;\n"
    "  fma.rn.f32 %f622, %f806, %f620, %f625;\n"
    "  shfl.sync.bfly.b32 %f626, %f622, %r319, 31, 0xffffffff;\n"
    "  add.f32   %f629, %f622, %f626;\n"
    "  mov.u32   %r320, 8;\n"
    "  shfl.sync.bfly.b32 %f628, %f629, %r320, 31, 0xffffffff;\n"
    "  add.f32   %f631, %f629, %f628;\n"
    "  mov.u32   %r321, 4;\n"
    "  shfl.sync.bfly.b32 %f630, %f631, %r321, 31, 0xffffffff;\n"
    "  add.f32   %f633, %f631, %f630;\n"
    "  mov.u32   %r322, 2;\n"
    "  shfl.sync.bfly.b32 %f632, %f633, %r322, 31, 0xffffffff;\n"
    "  add.f32   %f635, %f633, %f632;\n"
    "  shfl.sync.bfly.b32 %f634, %f635, %r323, 31, 0xffffffff;\n"
    "  add.f32   %f776, %f635, %f634;\n"
    "  mul.f32   %f638, %f1, %f776;\n"
    "  max.f32 %f636, %f874, %f638;\n"
    "  sub.f32   %f640, %f874, %f636;\n"
    "  mov.f32   %f763, 0fC2B00000;\n"
    "  max.f32 %f639, %f640, %f763;\n"
    "  mul.f32   %f643, %f639, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f642, %f643;\n"
    "  sub.f32   %f645, %f638, %f636;\n"
    "  max.f32 %f644, %f645, %f763;\n"
    "  mul.f32   %f648, %f644, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f647, %f648;\n"
    "  fma.rn.f32   %f777, %f875, %f642, %f647;\n"
    "  add.s32   %r334, %r90, %r328;\n"
    "  ld.shared.u16   %r335, [%r334];\n"
    "  shl.b32   %r297, %r335, 16;\n"
    "  mov.b32 %f649, %r297;\n"
    "  mul.f32   %f653, %f647, %f649;\n"
    "  fma.rn.f32 %f650, %f870, %f642, %f653;\n"
    "  ld.shared.u16   %r336, [%r334+64];\n"
    "  shl.b32   %r298, %r336, 16;\n"
    "  mov.b32 %f654, %r298;\n"
    "  mul.f32   %f658, %f647, %f654;\n"
    "  fma.rn.f32 %f655, %f871, %f642, %f658;\n"
    "  ld.shared.u16   %r337, [%r330+192];\n"
    "  shl.b32   %r299, %r337, 16;\n"
    "  mov.b32 %f659, %r299;\n"
    "  ld.shared.u16   %r338, [%r330+128];\n"
    "  shl.b32   %r300, %r338, 16;\n"
    "  mov.b32 %f660, %r300;\n"
    "  mul.f32   %f664, %f805, %f660;\n"
    "  fma.rn.f32 %f661, %f806, %f659, %f664;\n"
    "  shfl.sync.bfly.b32 %f665, %f661, %r319, 31, 0xffffffff;\n"
    "  add.f32   %f668, %f661, %f665;\n"
    "  shfl.sync.bfly.b32 %f667, %f668, %r320, 31, 0xffffffff;\n"
    "  add.f32   %f670, %f668, %f667;\n"
    "  shfl.sync.bfly.b32 %f669, %f670, %r321, 31, 0xffffffff;\n"
    "  add.f32   %f672, %f670, %f669;\n"
    "  shfl.sync.bfly.b32 %f671, %f672, %r322, 31, 0xffffffff;\n"
    "  add.f32   %f674, %f672, %f671;\n"
    "  shfl.sync.bfly.b32 %f673, %f674, %r323, 31, 0xffffffff;\n"
    "  add.f32   %f778, %f674, %f673;\n"
    "  mul.f32   %f677, %f1, %f778;\n"
    "  max.f32 %f675, %f636, %f677;\n"
    "  sub.f32   %f679, %f636, %f675;\n"
    "  max.f32 %f678, %f679, %f763;\n"
    "  mul.f32   %f682, %f678, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f681, %f682;\n"
    "  sub.f32   %f684, %f677, %f675;\n"
    "  max.f32 %f683, %f684, %f763;\n"
    "  mul.f32   %f687, %f683, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f686, %f687;\n"
    "  fma.rn.f32   %f779, %f777, %f681, %f686;\n"
    "  ld.shared.u16   %r339, [%r334+128];\n"
    "  shl.b32   %r306, %r339, 16;\n"
    "  mov.b32 %f688, %r306;\n"
    "  mul.f32   %f692, %f686, %f688;\n"
    "  fma.rn.f32 %f689, %f650, %f681, %f692;\n"
    "  ld.shared.u16   %r340, [%r334+192];\n"
    "  shl.b32   %r307, %r340, 16;\n"
    "  mov.b32 %f693, %r307;\n"
    "  mul.f32   %f697, %f686, %f693;\n"
    "  fma.rn.f32 %f694, %f655, %f681, %f697;\n"
    "  ld.shared.u16   %r341, [%r330+320];\n"
    "  shl.b32   %r308, %r341, 16;\n"
    "  mov.b32 %f698, %r308;\n"
    "  ld.shared.u16   %r342, [%r330+256];\n"
    "  shl.b32   %r309, %r342, 16;\n"
    "  mov.b32 %f699, %r309;\n"
    "  mul.f32   %f703, %f805, %f699;\n"
    "  fma.rn.f32 %f700, %f806, %f698, %f703;\n"
    "  shfl.sync.bfly.b32 %f704, %f700, %r319, 31, 0xffffffff;\n"
    "  add.f32   %f707, %f700, %f704;\n"
    "  shfl.sync.bfly.b32 %f706, %f707, %r320, 31, 0xffffffff;\n"
    "  add.f32   %f709, %f707, %f706;\n"
    "  shfl.sync.bfly.b32 %f708, %f709, %r321, 31, 0xffffffff;\n"
    "  add.f32   %f711, %f709, %f708;\n"
    "  shfl.sync.bfly.b32 %f710, %f711, %r322, 31, 0xffffffff;\n"
    "  add.f32   %f713, %f711, %f710;\n"
    "  shfl.sync.bfly.b32 %f712, %f713, %r323, 31, 0xffffffff;\n"
    "  add.f32   %f780, %f713, %f712;\n"
    "  mul.f32   %f716, %f1, %f780;\n"
    "  max.f32 %f714, %f675, %f716;\n"
    "  sub.f32   %f718, %f675, %f714;\n"
    "  max.f32 %f717, %f718, %f763;\n"
    "  mul.f32   %f721, %f717, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f720, %f721;\n"
    "  sub.f32   %f723, %f716, %f714;\n"
    "  max.f32 %f722, %f723, %f763;\n"
    "  mul.f32   %f726, %f722, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f725, %f726;\n"
    "  fma.rn.f32   %f781, %f779, %f720, %f725;\n"
    "  ld.shared.u16   %r343, [%r334+256];\n"
    "  shl.b32   %r315, %r343, 16;\n"
    "  mov.b32 %f727, %r315;\n"
    "  mul.f32   %f731, %f725, %f727;\n"
    "  fma.rn.f32 %f728, %f689, %f720, %f731;\n"
    "  ld.shared.u16   %r344, [%r334+320];\n"
    "  shl.b32   %r316, %r344, 16;\n"
    "  mov.b32 %f732, %r316;\n"
    "  mul.f32   %f736, %f725, %f732;\n"
    "  fma.rn.f32 %f733, %f694, %f720, %f736;\n"
    "  ld.shared.u16   %r345, [%r330+448];\n"
    "  shl.b32   %r317, %r345, 16;\n"
    "  mov.b32 %f737, %r317;\n"
    "  ld.shared.u16   %r346, [%r330+384];\n"
    "  shl.b32   %r318, %r346, 16;\n"
    "  mov.b32 %f738, %r318;\n"
    "  mul.f32   %f742, %f805, %f738;\n"
    "  fma.rn.f32 %f739, %f806, %f737, %f742;\n"
    "  shfl.sync.bfly.b32 %f743, %f739, %r319, 31, 0xffffffff;\n"
    "  add.f32   %f746, %f739, %f743;\n"
    "  shfl.sync.bfly.b32 %f745, %f746, %r320, 31, 0xffffffff;\n"
    "  add.f32   %f748, %f746, %f745;\n"
    "  shfl.sync.bfly.b32 %f747, %f748, %r321, 31, 0xffffffff;\n"
    "  add.f32   %f750, %f748, %f747;\n"
    "  shfl.sync.bfly.b32 %f749, %f750, %r322, 31, 0xffffffff;\n"
    "  add.f32   %f752, %f750, %f749;\n"
    "  shfl.sync.bfly.b32 %f751, %f752, %r323, 31, 0xffffffff;\n"
    "  add.f32   %f782, %f752, %f751;\n"
    "  mul.f32   %f755, %f1, %f782;\n"
    "  max.f32 %f874, %f714, %f755;\n"
    "  sub.f32   %f757, %f714, %f874;\n"
    "  max.f32 %f756, %f757, %f763;\n"
    "  mul.f32   %f760, %f756, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f759, %f760;\n"
    "  sub.f32   %f762, %f755, %f874;\n"
    "  max.f32 %f761, %f762, %f763;\n"
    "  mul.f32   %f765, %f761, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f764, %f765;\n"
    "  fma.rn.f32   %f875, %f781, %f759, %f764;\n"
    "  ld.shared.u16   %r347, [%r334+384];\n"
    "  shl.b32   %r324, %r347, 16;\n"
    "  mov.b32 %f766, %r324;\n"
    "  mul.f32   %f770, %f764, %f766;\n"
    "  fma.rn.f32 %f870, %f728, %f759, %f770;\n"
    "  ld.shared.u16   %r348, [%r334+448];\n"
    "  shl.b32   %r325, %r348, 16;\n"
    "  mov.b32 %f771, %r325;\n"
    "  mul.f32   %f775, %f764, %f771;\n"
    "  fma.rn.f32 %f871, %f733, %f759, %f775;\n"
    "  add.s32   %r382, %r382, 4;\n"
    "  setp.lt.u32   %p50, %r382, %r18;\n"
    "  @%p50 bra   $L__BB2_69;\n"
    "  bra.uni   $L__BB2_70;\n"
    "$L__BB2_18:\n"
    "  setp.eq.s32   %p21, %r18, 0;\n"
    "  @%p21 bra   $L__BB2_70;\n"
    "  and.b32    %r26, %r18, 1;\n"
    "  setp.eq.s32   %p22, %r17, -2;\n"
    "  mov.u32   %r377, 0;\n"
    "  @%p22 bra   $L__BB2_46;\n"
    "  sub.s32   %r376, %r18, %r26;\n"
    "  mov.u32   %r377, 0;\n"
    "$L__BB2_21:\n"
    "  mad.lo.s32   %r30, %r377, %r67, %r6;\n"
    "  shl.b32   %r115, %r30, 1;\n"
    "  add.s32   %r31, %r89, %r115;\n"
    "  ld.shared.u16   %r117, [%r31];\n"
    "  shl.b32   %r114, %r117, 16;\n"
    "  mov.b32 %f171, %r114;\n"
    "  mul.f32   %f822, %f805, %f171;\n"
    "  setp.lt.u32   %p23, %r67, 33;\n"
    "  @%p23 bra   $L__BB2_23;\n"
    "  ld.shared.u16   %r119, [%r31+64];\n"
    "  shl.b32   %r118, %r119, 16;\n"
    "  mov.b32 %f172, %r118;\n"
    "  fma.rn.f32 %f822, %f806, %f172, %f822;\n"
    "$L__BB2_23:\n"
    "  setp.lt.u32   %p24, %r67, 65;\n"
    "  @%p24 bra   $L__BB2_25;\n"
    "  ld.shared.u16   %r121, [%r31+128];\n"
    "  shl.b32   %r120, %r121, 16;\n"
    "  mov.b32 %f177, %r120;\n"
    "  fma.rn.f32 %f822, %f807, %f177, %f822;\n"
    "$L__BB2_25:\n"
    "  setp.lt.u32   %p25, %r67, 97;\n"
    "  @%p25 bra   $L__BB2_27;\n"
    "  ld.shared.u16   %r123, [%r31+192];\n"
    "  shl.b32   %r122, %r123, 16;\n"
    "  mov.b32 %f182, %r122;\n"
    "  fma.rn.f32 %f822, %f808, %f182, %f822;\n"
    "$L__BB2_27:\n"
    "  mov.u32   %r124, 16;\n"
    "  shfl.sync.bfly.b32 %f187, %f822, %r124, 31, 0xffffffff;\n"
    "  add.f32   %f190, %f822, %f187;\n"
    "  mov.u32   %r125, 8;\n"
    "  shfl.sync.bfly.b32 %f189, %f190, %r125, 31, 0xffffffff;\n"
    "  add.f32   %f192, %f190, %f189;\n"
    "  mov.u32   %r126, 4;\n"
    "  shfl.sync.bfly.b32 %f191, %f192, %r126, 31, 0xffffffff;\n"
    "  add.f32   %f194, %f192, %f191;\n"
    "  mov.u32   %r127, 2;\n"
    "  shfl.sync.bfly.b32 %f193, %f194, %r127, 31, 0xffffffff;\n"
    "  add.f32   %f196, %f194, %f193;\n"
    "  mov.u32   %r128, 1;\n"
    "  shfl.sync.bfly.b32 %f195, %f196, %r128, 31, 0xffffffff;\n"
    "  add.f32   %f215, %f196, %f195;\n"
    "  mul.f32   %f199, %f1, %f215;\n"
    "  max.f32 %f197, %f874, %f199;\n"
    "  sub.f32   %f201, %f874, %f197;\n"
    "  mov.f32   %f207, 0fC2B00000;\n"
    "  max.f32 %f200, %f201, %f207;\n"
    "  mul.f32   %f204, %f200, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f203, %f204;\n"
    "  sub.f32   %f206, %f199, %f197;\n"
    "  max.f32 %f205, %f206, %f207;\n"
    "  mul.f32   %f209, %f205, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f208, %f209;\n"
    "  fma.rn.f32   %f34, %f875, %f203, %f208;\n"
    "  add.s32   %r32, %r90, %r115;\n"
    "  ld.shared.u16   %r132, [%r32];\n"
    "  shl.b32   %r129, %r132, 16;\n"
    "  mov.b32 %f210, %r129;\n"
    "  mul.f32   %f214, %f208, %f210;\n"
    "  fma.rn.f32 %f211, %f870, %f203, %f214;\n"
    "  @%p23 bra   $L__BB2_29;\n"
    "  ld.shared.u16   %r134, [%r32+64];\n"
    "  shl.b32   %r133, %r134, 16;\n"
    "  mov.b32 %f216, %r133;\n"
    "  mul.f32   %f220, %f208, %f216;\n"
    "  fma.rn.f32 %f871, %f871, %f203, %f220;\n"
    "$L__BB2_29:\n"
    "  @%p24 bra   $L__BB2_31;\n"
    "  ld.shared.u16   %r136, [%r32+128];\n"
    "  shl.b32   %r135, %r136, 16;\n"
    "  mov.b32 %f221, %r135;\n"
    "  mul.f32   %f225, %f208, %f221;\n"
    "  fma.rn.f32 %f872, %f872, %f203, %f225;\n"
    "$L__BB2_31:\n"
    "  @%p25 bra   $L__BB2_33;\n"
    "  ld.shared.u16   %r138, [%r32+192];\n"
    "  shl.b32   %r137, %r138, 16;\n"
    "  mov.b32 %f226, %r137;\n"
    "  mul.f32   %f230, %f208, %f226;\n"
    "  fma.rn.f32 %f873, %f873, %f203, %f230;\n"
    "$L__BB2_33:\n"
    "  shl.b32   %r140, %r67, 1;\n"
    "  add.s32   %r33, %r31, %r140;\n"
    "  ld.shared.u16   %r141, [%r33];\n"
    "  shl.b32   %r139, %r141, 16;\n"
    "  mov.b32 %f231, %r139;\n"
    "  mul.f32   %f828, %f805, %f231;\n"
    "  @%p23 bra   $L__BB2_35;\n"
    "  ld.shared.u16   %r143, [%r33+64];\n"
    "  shl.b32   %r142, %r143, 16;\n"
    "  mov.b32 %f232, %r142;\n"
    "  fma.rn.f32 %f828, %f806, %f232, %f828;\n"
    "$L__BB2_35:\n"
    "  @%p24 bra   $L__BB2_37;\n"
    "  ld.shared.u16   %r145, [%r33+128];\n"
    "  shl.b32   %r144, %r145, 16;\n"
    "  mov.b32 %f237, %r144;\n"
    "  fma.rn.f32 %f828, %f807, %f237, %f828;\n"
    "$L__BB2_37:\n"
    "  @%p25 bra   $L__BB2_39;\n"
    "  ld.shared.u16   %r147, [%r33+192];\n"
    "  shl.b32   %r146, %r147, 16;\n"
    "  mov.b32 %f242, %r146;\n"
    "  fma.rn.f32 %f828, %f808, %f242, %f828;\n"
    "$L__BB2_39:\n"
    "  mov.u32   %r148, 16;\n"
    "  shfl.sync.bfly.b32 %f247, %f828, %r148, 31, 0xffffffff;\n"
    "  add.f32   %f250, %f828, %f247;\n"
    "  mov.u32   %r149, 8;\n"
    "  shfl.sync.bfly.b32 %f249, %f250, %r149, 31, 0xffffffff;\n"
    "  add.f32   %f252, %f250, %f249;\n"
    "  mov.u32   %r150, 4;\n"
    "  shfl.sync.bfly.b32 %f251, %f252, %r150, 31, 0xffffffff;\n"
    "  add.f32   %f254, %f252, %f251;\n"
    "  mov.u32   %r151, 2;\n"
    "  shfl.sync.bfly.b32 %f253, %f254, %r151, 31, 0xffffffff;\n"
    "  add.f32   %f256, %f254, %f253;\n"
    "  mov.u32   %r152, 1;\n"
    "  shfl.sync.bfly.b32 %f255, %f256, %r152, 31, 0xffffffff;\n"
    "  add.f32   %f275, %f256, %f255;\n"
    "  mul.f32   %f259, %f1, %f275;\n"
    "  max.f32 %f874, %f197, %f259;\n"
    "  sub.f32   %f261, %f197, %f874;\n"
    "  mov.f32   %f267, 0fC2B00000;\n"
    "  max.f32 %f260, %f261, %f267;\n"
    "  mul.f32   %f264, %f260, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f263, %f264;\n"
    "  sub.f32   %f266, %f259, %f874;\n"
    "  max.f32 %f265, %f266, %f267;\n"
    "  mul.f32   %f269, %f265, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f268, %f269;\n"
    "  fma.rn.f32   %f875, %f34, %f263, %f268;\n"
    "  add.s32   %r34, %r32, %r140;\n"
    "  ld.shared.u16   %r155, [%r34];\n"
    "  shl.b32   %r153, %r155, 16;\n"
    "  mov.b32 %f270, %r153;\n"
    "  mul.f32   %f274, %f268, %f270;\n"
    "  fma.rn.f32 %f870, %f211, %f263, %f274;\n"
    "  @%p23 bra   $L__BB2_41;\n"
    "  ld.shared.u16   %r157, [%r34+64];\n"
    "  shl.b32   %r156, %r157, 16;\n"
    "  mov.b32 %f276, %r156;\n"
    "  mul.f32   %f280, %f268, %f276;\n"
    "  fma.rn.f32 %f871, %f871, %f263, %f280;\n"
    "$L__BB2_41:\n"
    "  @%p24 bra   $L__BB2_43;\n"
    "  ld.shared.u16   %r159, [%r34+128];\n"
    "  shl.b32   %r158, %r159, 16;\n"
    "  mov.b32 %f281, %r158;\n"
    "  mul.f32   %f285, %f268, %f281;\n"
    "  fma.rn.f32 %f872, %f872, %f263, %f285;\n"
    "$L__BB2_43:\n"
    "  @%p25 bra   $L__BB2_45;\n"
    "  ld.shared.u16   %r161, [%r34+192];\n"
    "  shl.b32   %r160, %r161, 16;\n"
    "  mov.b32 %f286, %r160;\n"
    "  mul.f32   %f290, %f268, %f286;\n"
    "  fma.rn.f32 %f873, %f873, %f263, %f290;\n"
    "$L__BB2_45:\n"
    "  add.s32   %r377, %r377, 2;\n"
    "  add.s32   %r376, %r376, -2;\n"
    "  setp.ne.s32   %p35, %r376, 0;\n"
    "  @%p35 bra   $L__BB2_21;\n"
    "$L__BB2_46:\n"
    "  setp.eq.s32   %p36, %r26, 0;\n"
    "  @%p36 bra   $L__BB2_70;\n"
    "  setp.lt.u32   %p37, %r67, 33;\n"
    "  mad.lo.s32   %r38, %r377, %r67, %r6;\n"
    "  shl.b32   %r163, %r38, 1;\n"
    "  add.s32   %r39, %r89, %r163;\n"
    "  ld.shared.u16   %r165, [%r39];\n"
    "  shl.b32   %r162, %r165, 16;\n"
    "  mov.b32 %f291, %r162;\n"
    "  mul.f32   %f846, %f805, %f291;\n"
    "  @%p37 bra   $L__BB2_49;\n"
    "  ld.shared.u16   %r167, [%r39+64];\n"
    "  shl.b32   %r166, %r167, 16;\n"
    "  mov.b32 %f292, %r166;\n"
    "  fma.rn.f32 %f846, %f806, %f292, %f846;\n"
    "$L__BB2_49:\n"
    "  setp.lt.u32   %p38, %r67, 65;\n"
    "  @%p38 bra   $L__BB2_51;\n"
    "  ld.shared.u16   %r169, [%r39+128];\n"
    "  shl.b32   %r168, %r169, 16;\n"
    "  mov.b32 %f297, %r168;\n"
    "  fma.rn.f32 %f846, %f807, %f297, %f846;\n"
    "$L__BB2_51:\n"
    "  setp.lt.u32   %p39, %r67, 97;\n"
    "  @%p39 bra   $L__BB2_53;\n"
    "  ld.shared.u16   %r171, [%r39+192];\n"
    "  shl.b32   %r170, %r171, 16;\n"
    "  mov.b32 %f302, %r170;\n"
    "  fma.rn.f32 %f846, %f808, %f302, %f846;\n"
    "$L__BB2_53:\n"
    "  mov.u32   %r172, 16;\n"
    "  shfl.sync.bfly.b32 %f307, %f846, %r172, 31, 0xffffffff;\n"
    "  add.f32   %f310, %f846, %f307;\n"
    "  mov.u32   %r173, 8;\n"
    "  shfl.sync.bfly.b32 %f309, %f310, %r173, 31, 0xffffffff;\n"
    "  add.f32   %f312, %f310, %f309;\n"
    "  mov.u32   %r174, 4;\n"
    "  shfl.sync.bfly.b32 %f311, %f312, %r174, 31, 0xffffffff;\n"
    "  add.f32   %f314, %f312, %f311;\n"
    "  mov.u32   %r175, 2;\n"
    "  shfl.sync.bfly.b32 %f313, %f314, %r175, 31, 0xffffffff;\n"
    "  add.f32   %f316, %f314, %f313;\n"
    "  mov.u32   %r176, 1;\n"
    "  shfl.sync.bfly.b32 %f315, %f316, %r176, 31, 0xffffffff;\n"
    "  add.f32   %f335, %f316, %f315;\n"
    "  mul.f32   %f319, %f1, %f335;\n"
    "  max.f32 %f317, %f874, %f319;\n"
    "  sub.f32   %f321, %f874, %f317;\n"
    "  mov.f32   %f327, 0fC2B00000;\n"
    "  max.f32 %f320, %f321, %f327;\n"
    "  mul.f32   %f324, %f320, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f323, %f324;\n"
    "  sub.f32   %f326, %f319, %f317;\n"
    "  max.f32 %f325, %f326, %f327;\n"
    "  mul.f32   %f329, %f325, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f328, %f329;\n"
    "  fma.rn.f32   %f875, %f875, %f323, %f328;\n"
    "  add.s32   %r40, %r90, %r163;\n"
    "  ld.shared.u16   %r180, [%r40];\n"
    "  shl.b32   %r177, %r180, 16;\n"
    "  mov.b32 %f330, %r177;\n"
    "  mul.f32   %f334, %f328, %f330;\n"
    "  fma.rn.f32 %f870, %f870, %f323, %f334;\n"
    "  @%p37 bra   $L__BB2_55;\n"
    "  ld.shared.u16   %r182, [%r40+64];\n"
    "  shl.b32   %r181, %r182, 16;\n"
    "  mov.b32 %f336, %r181;\n"
    "  mul.f32   %f340, %f328, %f336;\n"
    "  fma.rn.f32 %f871, %f871, %f323, %f340;\n"
    "$L__BB2_55:\n"
    "  @%p38 bra   $L__BB2_57;\n"
    "  ld.shared.u16   %r184, [%r40+128];\n"
    "  shl.b32   %r183, %r184, 16;\n"
    "  mov.b32 %f341, %r183;\n"
    "  mul.f32   %f345, %f328, %f341;\n"
    "  fma.rn.f32 %f872, %f872, %f323, %f345;\n"
    "$L__BB2_57:\n"
    "  mov.f32   %f874, %f317;\n"
    "  @%p39 bra   $L__BB2_70;\n"
    "  ld.shared.u16   %r186, [%r40+192];\n"
    "  shl.b32   %r185, %r186, 16;\n"
    "  mov.b32 %f346, %r185;\n"
    "  mul.f32   %f350, %f328, %f346;\n"
    "  fma.rn.f32 %f873, %f873, %f323, %f350;\n"
    "  mov.f32   %f874, %f317;\n"
    "$L__BB2_70:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r372, %r372, 32;\n"
    "  setp.gt.u32   %p51, %r8, %r372;\n"
    "  add.s32   %r371, %r371, 32;\n"
    "  @%p51 bra   $L__BB2_11;\n"
    "$L__BB2_71:\n"
    "  setp.ge.u32   %p52, %r5, %r7;\n"
    "  @%p52 bra   $L__BB2_80;\n"
    "  mad.lo.s32   %r364, %r7, %r70, %r5;\n"
    "  ld.param.u64   %rd53, [mxfp4_sink_attn_prefill_param_3];\n"
    "  cvt.u64.u32   %rd7, %r364;\n"
    "  cvta.to.global.u64   %rd38, %rd53;\n"
    "  mul.wide.u32   %rd39, %r364, 2;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  ld.global.nc.u16   %rs5, [%rd40];\n"
    "  cvt.u32.u16   %r350, %rs5;\n"
    "  shl.b32   %r349, %r350, 16;\n"
    "  mov.b32 %f783, %r349;\n"
    "  max.f32 %f784, %f874, %f783;\n"
    "  sub.f32   %f788, %f874, %f784;\n"
    "  mov.f32   %f794, 0fC2B00000;\n"
    "  max.f32 %f787, %f788, %f794;\n"
    "  mul.f32   %f791, %f787, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f790, %f791;\n"
    "  sub.f32   %f793, %f783, %f784;\n"
    "  max.f32 %f792, %f793, %f794;\n"
    "  mul.f32   %f796, %f792, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f795, %f796;\n"
    "  fma.rn.f32   %f142, %f875, %f790, %f795;\n"
    "  setp.leu.f32   %p53, %f142, 0f00000000;\n"
    "  mov.f32   %f882, 0f00000000;\n"
    "  @%p53 bra   $L__BB2_74;\n"
    "  div.rn.f32   %f882, %f790, %f142;\n"
    "$L__BB2_74:\n"
    "  cvt.u64.u32   %rd55, %r71;\n"
    "  ld.param.u64   %rd54, [mxfp4_sink_attn_prefill_param_4];\n"
    "  ld.param.u32   %r366, [mxfp4_sink_attn_prefill_param_9];\n"
    "  ld.param.u32   %r365, [mxfp4_sink_attn_prefill_param_6];\n"
    "  cvt.u64.u32   %rd41, %r365;\n"
    "  mul.lo.s64   %rd42, %rd55, %rd41;\n"
    "  cvt.u64.u32   %rd43, %r69;\n"
    "  add.s64   %rd44, %rd42, %rd43;\n"
    "  cvt.u64.u32   %rd45, %r366;\n"
    "  mul.lo.s64   %rd46, %rd44, %rd45;\n"
    "  add.s64   %rd47, %rd46, %rd7;\n"
    "  mul.lo.s64   %rd48, %rd47, %rd2;\n"
    "  mul.f32   %f798, %f870, %f882;\n"
    "  cvt.rn.bf16.f32 %rs6, %f798;\n"
    "  cvt.u64.u32   %rd49, %r6;\n"
    "  add.s64   %rd50, %rd48, %rd49;\n"
    "  cvta.to.global.u64   %rd51, %rd54;\n"
    "  shl.b64   %rd52, %rd50, 1;\n"
    "  add.s64   %rd8, %rd51, %rd52;\n"
    "  st.global.u16   [%rd8], %rs6;\n"
    "  setp.lt.u32   %p54, %r67, 33;\n"
    "  @%p54 bra   $L__BB2_76;\n"
    "  mul.f32   %f799, %f871, %f882;\n"
    "  cvt.rn.bf16.f32 %rs7, %f799;\n"
    "  st.global.u16   [%rd8+64], %rs7;\n"
    "$L__BB2_76:\n"
    "  setp.lt.u32   %p55, %r67, 65;\n"
    "  @%p55 bra   $L__BB2_78;\n"
    "  mul.f32   %f800, %f872, %f882;\n"
    "  cvt.rn.bf16.f32 %rs8, %f800;\n"
    "  st.global.u16   [%rd8+128], %rs8;\n"
    "$L__BB2_78:\n"
    "  setp.lt.u32   %p56, %r67, 97;\n"
    "  @%p56 bra   $L__BB2_80;\n"
    "  mul.f32   %f801, %f873, %f882;\n"
    "  cvt.rn.bf16.f32 %rs9, %f801;\n"
    "  st.global.u16   [%rd8+192], %rs9;\n"
    "$L__BB2_80:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_sink_attn_decode(\n"
    "  .param .u64 mxfp4_sink_attn_decode_param_0,\n"
    "  .param .u64 mxfp4_sink_attn_decode_param_1,\n"
    "  .param .u64 mxfp4_sink_attn_decode_param_2,\n"
    "  .param .u64 mxfp4_sink_attn_decode_param_3,\n"
    "  .param .u64 mxfp4_sink_attn_decode_param_4,\n"
    "  .param .u64 mxfp4_sink_attn_decode_param_5,\n"
    "  .param .u64 mxfp4_sink_attn_decode_param_6,\n"
    "  .param .u64 mxfp4_sink_attn_decode_param_7,\n"
    "  .param .u32 mxfp4_sink_attn_decode_param_8,\n"
    "  .param .u32 mxfp4_sink_attn_decode_param_9,\n"
    "  .param .u32 mxfp4_sink_attn_decode_param_10,\n"
    "  .param .u32 mxfp4_sink_attn_decode_param_11,\n"
    "  .param .u32 mxfp4_sink_attn_decode_param_12,\n"
    "  .param .u32 mxfp4_sink_attn_decode_param_13,\n"
    "  .param .u32 mxfp4_sink_attn_decode_param_14\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<66>;\n"
    "  .reg .b16   %rs<10>;\n"
    "  .reg .f32   %f<888>;\n"
    "  .reg .b32   %r<397>;\n"
    "  .reg .b64   %rd<77>;\n"
    "  .shared .align 2 .b8 _ZZ22mxfp4_sink_attn_decodeE3s_k[8192];\n"
    "  .shared .align 2 .b8 _ZZ22mxfp4_sink_attn_decodeE3s_v[8192];\n"
    "  ld.param.u64   %rd11, [mxfp4_sink_attn_decode_param_0];\n"
    "  ld.param.u64   %rd15, [mxfp4_sink_attn_decode_param_4];\n"
    "  ld.param.u32   %r76, [mxfp4_sink_attn_decode_param_8];\n"
    "  ld.param.u32   %r66, [mxfp4_sink_attn_decode_param_9];\n"
    "  ld.param.u32   %r67, [mxfp4_sink_attn_decode_param_10];\n"
    "  ld.param.u32   %r68, [mxfp4_sink_attn_decode_param_11];\n"
    "  ld.param.u32   %r69, [mxfp4_sink_attn_decode_param_12];\n"
    "  ld.param.u32   %r70, [mxfp4_sink_attn_decode_param_13];\n"
    "  ld.param.u32   %r71, [mxfp4_sink_attn_decode_param_14];\n"
    "  mov.u32 %r72, %ctaid.x;\n"
    "  mov.u32 %r73, %ctaid.y;\n"
    "  mov.u32 %r74, %ctaid.z;\n"
    "  mov.u32 %r75, %tid.x;\n"
    "  shr.u32   %r5, %r75, 5;\n"
    "  and.b32    %r6, %r75, 31;\n"
    "  div.u32   %r7, %r67, %r68;\n"
    "  setp.ge.u32   %p1, %r72, %r71;\n"
    "  setp.ge.u32   %p2, %r73, %r68;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  setp.ge.u32   %p4, %r74, %r76;\n"
    "  or.pred    %p5, %p3, %p4;\n"
    "  @%p5 bra   $L__BB3_91;\n"
    "  cvta.to.global.u64   %rd19, %rd15;\n"
    "  cvt.u64.u32   %rd1, %r74;\n"
    "  mul.wide.u32   %rd20, %r74, 4;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  ld.global.nc.u32   %r77, [%rd21];\n"
    "  max.s32   %r78, %r77, 0;\n"
    "  setp.gt.u32   %p6, %r78, %r66;\n"
    "  setp.eq.s32   %p7, %r70, 0;\n"
    "  and.pred    %p8, %p7, %p6;\n"
    "  selp.b32   %r8, %r66, %r78, %p8;\n"
    "  setp.gt.u32   %p9, %r8, %r70;\n"
    "  setp.ne.s32   %p10, %r70, 0;\n"
    "  and.pred    %p11, %p10, %p9;\n"
    "  sub.s32   %r79, %r8, %r70;\n"
    "  selp.b32   %r9, %r79, 0, %p11;\n"
    "  max.u32   %r80, %r8, %r9;\n"
    "  not.b32   %r81, %r9;\n"
    "  add.s32   %r82, %r81, %r71;\n"
    "  add.s32   %r83, %r82, %r80;\n"
    "  div.u32   %r10, %r83, %r71;\n"
    "  mul.lo.s32   %r11, %r10, %r72;\n"
    "  add.s32   %r84, %r9, %r11;\n"
    "  add.s32   %r85, %r84, %r10;\n"
    "  min.u32   %r385, %r84, %r8;\n"
    "  min.u32   %r13, %r85, %r8;\n"
    "  mad.lo.s32   %r14, %r7, %r73, %r5;\n"
    "  cvt.rn.f32.u32   %f149, %r69;\n"
    "  sqrt.rn.f32 %f148, %f149;\n"
    "  rcp.rn.f32   %f1, %f148;\n"
    "  setp.lt.u32   %p12, %r5, %r7;\n"
    "  mov.f32   %f812, 0f00000000;\n"
    "  @%p12 bra   $L__BB3_3;\n"
    "  bra.uni   $L__BB3_2;\n"
    "$L__BB3_3:\n"
    "  cvt.u64.u32   %rd22, %r67;\n"
    "  mul.lo.s64   %rd23, %rd1, %rd22;\n"
    "  cvt.u64.u32   %rd24, %r14;\n"
    "  add.s64   %rd25, %rd23, %rd24;\n"
    "  cvt.u64.u32   %rd26, %r69;\n"
    "  mul.lo.s64   %rd27, %rd25, %rd26;\n"
    "  cvt.u64.u32   %rd28, %r6;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  cvta.to.global.u64   %rd30, %rd11;\n"
    "  shl.b64   %rd31, %rd29, 1;\n"
    "  add.s64   %rd2, %rd30, %rd31;\n"
    "  ld.global.nc.u16   %rs1, [%rd2];\n"
    "  cvt.u32.u16   %r87, %rs1;\n"
    "  shl.b32   %r86, %r87, 16;\n"
    "  mov.b32 %f809, %r86;\n"
    "  setp.lt.u32   %p13, %r69, 33;\n"
    "  mov.f32   %f811, 0f00000000;\n"
    "  mov.f32   %f810, %f811;\n"
    "  @%p13 bra   $L__BB3_5;\n"
    "  ld.global.nc.u16   %rs2, [%rd2+64];\n"
    "  cvt.u32.u16   %r89, %rs2;\n"
    "  shl.b32   %r88, %r89, 16;\n"
    "  mov.b32 %f810, %r88;\n"
    "$L__BB3_5:\n"
    "  setp.lt.u32   %p14, %r69, 65;\n"
    "  @%p14 bra   $L__BB3_7;\n"
    "  ld.global.nc.u16   %rs3, [%rd2+128];\n"
    "  cvt.u32.u16   %r91, %rs3;\n"
    "  shl.b32   %r90, %r91, 16;\n"
    "  mov.b32 %f811, %r90;\n"
    "$L__BB3_7:\n"
    "  setp.lt.u32   %p15, %r69, 97;\n"
    "  @%p15 bra   $L__BB3_9;\n"
    "  ld.global.nc.u16   %rs4, [%rd2+192];\n"
    "  cvt.u32.u16   %r93, %rs4;\n"
    "  shl.b32   %r92, %r93, 16;\n"
    "  mov.b32 %f812, %r92;\n"
    "  bra.uni   $L__BB3_9;\n"
    "$L__BB3_2:\n"
    "  mov.f32   %f809, 0f00000000;\n"
    "  mov.f32   %f810, %f809;\n"
    "  mov.f32   %f811, %f809;\n"
    "$L__BB3_9:\n"
    "  cvt.u64.u32   %rd3, %r69;\n"
    "  shr.u32   %r15, %r69, 3;\n"
    "  setp.le.u32   %p16, %r13, %r385;\n"
    "  mov.f32   %f874, 0f00000000;\n"
    "  mov.f32   %f878, 0fF149F2CA;\n"
    "  mov.f32   %f875, %f874;\n"
    "  mov.f32   %f876, %f874;\n"
    "  mov.f32   %f877, %f874;\n"
    "  mov.f32   %f879, %f874;\n"
    "  @%p16 bra   $L__BB3_71;\n"
    "  cvt.u64.u32   %rd4, %r73;\n"
    "  add.s32   %r95, %r11, %r10;\n"
    "  not.b32   %r96, %r95;\n"
    "  sub.s32   %r97, %r96, %r9;\n"
    "  not.b32   %r98, %r8;\n"
    "  max.u32   %r99, %r97, %r98;\n"
    "  add.s32   %r16, %r99, %r385;\n"
    "  shl.b32   %r100, %r6, 1;\n"
    "  or.b32    %r101, %r100, 256;\n"
    "  mov.u32   %r102, _ZZ22mxfp4_sink_attn_decodeE3s_k;\n"
    "  add.s32   %r17, %r102, %r101;\n"
    "  mov.u32   %r103, _ZZ22mxfp4_sink_attn_decodeE3s_v;\n"
    "  add.s32   %r18, %r103, %r101;\n"
    "  cvt.u64.u32   %rd32, %r66;\n"
    "  mul.lo.s64   %rd5, %rd1, %rd32;\n"
    "  cvt.u64.u32   %rd6, %r68;\n"
    "  mov.f32   %f879, 0f00000000;\n"
    "  mov.f32   %f878, 0fF149F2CA;\n"
    "  mov.u32   %r384, 0;\n"
    "  mov.f32   %f877, %f879;\n"
    "  mov.f32   %f876, %f879;\n"
    "  mov.f32   %f875, %f879;\n"
    "  mov.f32   %f874, %f879;\n"
    "$L__BB3_11:\n"
    "  sub.s32   %r104, %r13, %r385;\n"
    "  min.u32   %r21, %r104, 32;\n"
    "  mul.lo.s32   %r22, %r21, %r15;\n"
    "  setp.ge.u32   %p17, %r75, %r22;\n"
    "  @%p17 bra   $L__BB3_16;\n"
    "  mov.u32   %r386, %r75;\n"
    "$L__BB3_13:\n"
    "  div.u32   %r24, %r386, %r15;\n"
    "  add.s32   %r387, %r24, %r385;\n"
    "  setp.lt.u32   %p18, %r387, %r66;\n"
    "  or.pred    %p20, %p7, %p18;\n"
    "  @%p20 bra   $L__BB3_15;\n"
    "  rem.u32   %r387, %r387, %r66;\n"
    "$L__BB3_15:\n"
    "  ld.param.u64   %rd74, [mxfp4_sink_attn_decode_param_2];\n"
    "  ld.param.u64   %rd73, [mxfp4_sink_attn_decode_param_1];\n"
    "  mul.lo.s32   %r113, %r24, %r15;\n"
    "  sub.s32   %r114, %r386, %r113;\n"
    "  cvt.u64.u32   %rd35, %r387;\n"
    "  add.s64   %rd36, %rd5, %rd35;\n"
    "  mul.lo.s64   %rd37, %rd36, %rd6;\n"
    "  add.s64   %rd38, %rd37, %rd4;\n"
    "  mul.lo.s64   %rd39, %rd38, %rd3;\n"
    "  shl.b32   %r115, %r114, 3;\n"
    "  cvt.u64.u32   %rd40, %r115;\n"
    "  add.s64   %rd41, %rd39, %rd40;\n"
    "  shl.b64   %rd42, %rd41, 1;\n"
    "  add.s64   %rd33, %rd73, %rd42;\n"
    "  mul.lo.s32   %r116, %r24, %r69;\n"
    "  shl.b32   %r117, %r116, 1;\n"
    "  add.s32   %r119, %r102, %r117;\n"
    "  shl.b32   %r120, %r114, 4;\n"
    "  add.s32   %r121, %r119, %r120;\n"
    "  ld.global.nc.v4.u32 {%r105, %r106, %r107, %r108}, [%rd33];\n"
    "  st.shared.v4.u32   [%r121], {%r105, %r106, %r107, %r108};\n"
    "  add.s64   %rd34, %rd74, %rd42;\n"
    "  add.s32   %r123, %r103, %r117;\n"
    "  add.s32   %r124, %r123, %r120;\n"
    "  ld.global.nc.v4.u32 {%r109, %r110, %r111, %r112}, [%rd34];\n"
    "  st.shared.v4.u32   [%r124], {%r109, %r110, %r111, %r112};\n"
    "  add.s32   %r386, %r386, 256;\n"
    "  setp.lt.u32   %p21, %r386, %r22;\n"
    "  @%p21 bra   $L__BB3_13;\n"
    "$L__BB3_16:\n"
    "  setp.ge.u32   %p22, %r5, %r7;\n"
    "  bar.sync 0;\n"
    "  @%p22 bra   $L__BB3_70;\n"
    "  setp.eq.s32   %p23, %r69, 64;\n"
    "  @%p23 bra   $L__BB3_59;\n"
    "  bra.uni   $L__BB3_18;\n"
    "$L__BB3_59:\n"
    "  setp.lt.u32   %p46, %r21, 4;\n"
    "  mov.u32   %r394, 0;\n"
    "  @%p46 bra   $L__BB3_63;\n"
    "  mov.u32   %r393, 3;\n"
    "  mov.u32   %r391, %r18;\n"
    "  mov.u32   %r392, %r17;\n"
    "$L__BB3_61:\n"
    "  ld.shared.u16   %r239, [%r392+-192];\n"
    "  shl.b32   %r203, %r239, 16;\n"
    "  mov.u32   %r226, 16;\n"
    "  mov.b32 %f354, %r203;\n"
    "  ld.shared.u16   %r240, [%r392+-256];\n"
    "  shl.b32   %r204, %r240, 16;\n"
    "  mov.b32 %f355, %r204;\n"
    "  mul.f32   %f359, %f809, %f355;\n"
    "  fma.rn.f32 %f356, %f810, %f354, %f359;\n"
    "  shfl.sync.bfly.b32 %f360, %f356, %r226, 31, 0xffffffff;\n"
    "  add.f32   %f363, %f356, %f360;\n"
    "  mov.u32   %r227, 8;\n"
    "  shfl.sync.bfly.b32 %f362, %f363, %r227, 31, 0xffffffff;\n"
    "  add.f32   %f365, %f363, %f362;\n"
    "  mov.u32   %r228, 4;\n"
    "  shfl.sync.bfly.b32 %f364, %f365, %r228, 31, 0xffffffff;\n"
    "  add.f32   %f367, %f365, %f364;\n"
    "  mov.u32   %r229, 2;\n"
    "  shfl.sync.bfly.b32 %f366, %f367, %r229, 31, 0xffffffff;\n"
    "  add.f32   %f369, %f367, %f366;\n"
    "  mov.u32   %r230, 1;\n"
    "  shfl.sync.bfly.b32 %f368, %f369, %r230, 31, 0xffffffff;\n"
    "  add.f32   %f495, %f369, %f368;\n"
    "  mul.f32   %f419, %f1, %f495;\n"
    "  ld.shared.u16   %r241, [%r392+-64];\n"
    "  shl.b32   %r210, %r241, 16;\n"
    "  mov.b32 %f370, %r210;\n"
    "  ld.shared.u16   %r242, [%r392+-128];\n"
    "  shl.b32   %r211, %r242, 16;\n"
    "  mov.b32 %f371, %r211;\n"
    "  mul.f32   %f375, %f809, %f371;\n"
    "  fma.rn.f32 %f372, %f810, %f370, %f375;\n"
    "  shfl.sync.bfly.b32 %f376, %f372, %r226, 31, 0xffffffff;\n"
    "  add.f32   %f379, %f372, %f376;\n"
    "  shfl.sync.bfly.b32 %f378, %f379, %r227, 31, 0xffffffff;\n"
    "  add.f32   %f381, %f379, %f378;\n"
    "  shfl.sync.bfly.b32 %f380, %f381, %r228, 31, 0xffffffff;\n"
    "  add.f32   %f383, %f381, %f380;\n"
    "  shfl.sync.bfly.b32 %f382, %f383, %r229, 31, 0xffffffff;\n"
    "  add.f32   %f385, %f383, %f382;\n"
    "  shfl.sync.bfly.b32 %f384, %f385, %r230, 31, 0xffffffff;\n"
    "  add.f32   %f496, %f385, %f384;\n"
    "  mul.f32   %f420, %f1, %f496;\n"
    "  ld.shared.u16   %r243, [%r392+64];\n"
    "  shl.b32   %r217, %r243, 16;\n"
    "  mov.b32 %f386, %r217;\n"
    "  ld.shared.u16   %r244, [%r392];\n"
    "  shl.b32   %r218, %r244, 16;\n"
    "  mov.b32 %f387, %r218;\n"
    "  mul.f32   %f391, %f809, %f387;\n"
    "  fma.rn.f32 %f388, %f810, %f386, %f391;\n"
    "  shfl.sync.bfly.b32 %f392, %f388, %r226, 31, 0xffffffff;\n"
    "  add.f32   %f395, %f388, %f392;\n"
    "  shfl.sync.bfly.b32 %f394, %f395, %r227, 31, 0xffffffff;\n"
    "  add.f32   %f397, %f395, %f394;\n"
    "  shfl.sync.bfly.b32 %f396, %f397, %r228, 31, 0xffffffff;\n"
    "  add.f32   %f399, %f397, %f396;\n"
    "  shfl.sync.bfly.b32 %f398, %f399, %r229, 31, 0xffffffff;\n"
    "  add.f32   %f401, %f399, %f398;\n"
    "  shfl.sync.bfly.b32 %f400, %f401, %r230, 31, 0xffffffff;\n"
    "  add.f32   %f497, %f401, %f400;\n"
    "  mul.f32   %f422, %f1, %f497;\n"
    "  ld.shared.u16   %r245, [%r392+192];\n"
    "  shl.b32   %r224, %r245, 16;\n"
    "  mov.b32 %f402, %r224;\n"
    "  ld.shared.u16   %r246, [%r392+128];\n"
    "  shl.b32   %r225, %r246, 16;\n"
    "  mov.b32 %f403, %r225;\n"
    "  mul.f32   %f407, %f809, %f403;\n"
    "  fma.rn.f32 %f404, %f810, %f402, %f407;\n"
    "  shfl.sync.bfly.b32 %f408, %f404, %r226, 31, 0xffffffff;\n"
    "  add.f32   %f411, %f404, %f408;\n"
    "  shfl.sync.bfly.b32 %f410, %f411, %r227, 31, 0xffffffff;\n"
    "  add.f32   %f413, %f411, %f410;\n"
    "  shfl.sync.bfly.b32 %f412, %f413, %r228, 31, 0xffffffff;\n"
    "  add.f32   %f415, %f413, %f412;\n"
    "  shfl.sync.bfly.b32 %f414, %f415, %r229, 31, 0xffffffff;\n"
    "  add.f32   %f417, %f415, %f414;\n"
    "  shfl.sync.bfly.b32 %f416, %f417, %r230, 31, 0xffffffff;\n"
    "  add.f32   %f498, %f417, %f416;\n"
    "  mul.f32   %f423, %f1, %f498;\n"
    "  max.f32 %f418, %f419, %f420;\n"
    "  max.f32 %f421, %f422, %f423;\n"
    "  max.f32 %f424, %f418, %f421;\n"
    "  max.f32 %f427, %f878, %f424;\n"
    "  sub.f32   %f431, %f878, %f427;\n"
    "  mov.f32   %f452, 0fC2B00000;\n"
    "  max.f32 %f430, %f431, %f452;\n"
    "  mul.f32   %f434, %f430, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f433, %f434;\n"
    "  sub.f32   %f436, %f419, %f427;\n"
    "  max.f32 %f435, %f436, %f452;\n"
    "  mul.f32   %f439, %f435, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f438, %f439;\n"
    "  sub.f32   %f441, %f420, %f427;\n"
    "  max.f32 %f440, %f441, %f452;\n"
    "  mul.f32   %f444, %f440, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f443, %f444;\n"
    "  sub.f32   %f446, %f422, %f427;\n"
    "  max.f32 %f445, %f446, %f452;\n"
    "  mul.f32   %f449, %f445, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f448, %f449;\n"
    "  sub.f32   %f451, %f423, %f427;\n"
    "  max.f32 %f450, %f451, %f452;\n"
    "  mul.f32   %f454, %f450, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f453, %f454;\n"
    "  add.f32   %f499, %f438, %f443;\n"
    "  add.f32   %f500, %f499, %f448;\n"
    "  add.f32   %f501, %f500, %f453;\n"
    "  fma.rn.f32   %f879, %f879, %f433, %f501;\n"
    "  ld.shared.u16   %r247, [%r391+-256];\n"
    "  shl.b32   %r231, %r247, 16;\n"
    "  mov.b32 %f455, %r231;\n"
    "  ld.shared.u16   %r248, [%r391+-128];\n"
    "  shl.b32   %r232, %r248, 16;\n"
    "  mov.b32 %f456, %r232;\n"
    "  ld.shared.u16   %r249, [%r391];\n"
    "  shl.b32   %r233, %r249, 16;\n"
    "  mov.b32 %f457, %r233;\n"
    "  ld.shared.u16   %r250, [%r391+128];\n"
    "  shl.b32   %r234, %r250, 16;\n"
    "  mov.b32 %f458, %r234;\n"
    "  mul.f32   %f462, %f453, %f458;\n"
    "  fma.rn.f32 %f459, %f448, %f457, %f462;\n"
    "  fma.rn.f32 %f463, %f443, %f456, %f459;\n"
    "  fma.rn.f32 %f467, %f438, %f455, %f463;\n"
    "  fma.rn.f32 %f874, %f874, %f433, %f467;\n"
    "  ld.shared.u16   %r251, [%r391+-192];\n"
    "  shl.b32   %r235, %r251, 16;\n"
    "  mov.b32 %f475, %r235;\n"
    "  ld.shared.u16   %r252, [%r391+-64];\n"
    "  shl.b32   %r236, %r252, 16;\n"
    "  mov.b32 %f476, %r236;\n"
    "  ld.shared.u16   %r253, [%r391+64];\n"
    "  shl.b32   %r237, %r253, 16;\n"
    "  mov.b32 %f477, %r237;\n"
    "  ld.shared.u16   %r254, [%r391+192];\n"
    "  shl.b32   %r238, %r254, 16;\n"
    "  mov.b32 %f478, %r238;\n"
    "  mul.f32   %f482, %f453, %f478;\n"
    "  fma.rn.f32 %f479, %f448, %f477, %f482;\n"
    "  fma.rn.f32 %f483, %f443, %f476, %f479;\n"
    "  fma.rn.f32 %f487, %f438, %f475, %f483;\n"
    "  fma.rn.f32 %f875, %f875, %f433, %f487;\n"
    "  add.s32   %r392, %r392, 512;\n"
    "  add.s32   %r391, %r391, 512;\n"
    "  add.s32   %r393, %r393, 4;\n"
    "  setp.lt.u32   %p47, %r393, %r21;\n"
    "  mov.f32   %f878, %f427;\n"
    "  @%p47 bra   $L__BB3_61;\n"
    "  add.s32   %r394, %r393, -3;\n"
    "  mov.f32   %f878, %f427;\n"
    "$L__BB3_63:\n"
    "  setp.ge.u32   %p48, %r394, %r21;\n"
    "  @%p48 bra   $L__BB3_70;\n"
    "  not.b32   %r255, %r394;\n"
    "  add.s32   %r256, %r16, %r384;\n"
    "  max.u32   %r54, %r256, -33;\n"
    "  sub.s32   %r257, %r255, %r54;\n"
    "  and.b32    %r55, %r257, 3;\n"
    "  setp.eq.s32   %p49, %r55, 0;\n"
    "  mov.u32   %r395, %r394;\n"
    "  @%p49 bra   $L__BB3_68;\n"
    "  shl.b32   %r267, %r394, 6;\n"
    "  or.b32    %r268, %r267, %r6;\n"
    "  shl.b32   %r269, %r268, 1;\n"
    "  add.s32   %r56, %r102, %r269;\n"
    "  mov.u32   %r264, 1;\n"
    "  ld.shared.u16   %r271, [%r56+64];\n"
    "  shl.b32   %r258, %r271, 16;\n"
    "  mov.u32   %r260, 16;\n"
    "  mov.b32 %f503, %r258;\n"
    "  ld.shared.u16   %r272, [%r56];\n"
    "  shl.b32   %r259, %r272, 16;\n"
    "  mov.b32 %f504, %r259;\n"
    "  mul.f32   %f508, %f809, %f504;\n"
    "  fma.rn.f32 %f505, %f810, %f503, %f508;\n"
    "  shfl.sync.bfly.b32 %f509, %f505, %r260, 31, 0xffffffff;\n"
    "  add.f32   %f512, %f505, %f509;\n"
    "  mov.u32   %r261, 8;\n"
    "  shfl.sync.bfly.b32 %f511, %f512, %r261, 31, 0xffffffff;\n"
    "  add.f32   %f514, %f512, %f511;\n"
    "  mov.u32   %r262, 4;\n"
    "  shfl.sync.bfly.b32 %f513, %f514, %r262, 31, 0xffffffff;\n"
    "  add.f32   %f516, %f514, %f513;\n"
    "  mov.u32   %r263, 2;\n"
    "  shfl.sync.bfly.b32 %f515, %f516, %r263, 31, 0xffffffff;\n"
    "  add.f32   %f518, %f516, %f515;\n"
    "  shfl.sync.bfly.b32 %f517, %f518, %r264, 31, 0xffffffff;\n"
    "  add.f32   %f542, %f518, %f517;\n"
    "  mul.f32   %f521, %f1, %f542;\n"
    "  max.f32 %f519, %f878, %f521;\n"
    "  sub.f32   %f523, %f878, %f519;\n"
    "  mov.f32   %f529, 0fC2B00000;\n"
    "  max.f32 %f522, %f523, %f529;\n"
    "  mul.f32   %f526, %f522, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f525, %f526;\n"
    "  sub.f32   %f528, %f521, %f519;\n"
    "  max.f32 %f527, %f528, %f529;\n"
    "  mul.f32   %f531, %f527, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f530, %f531;\n"
    "  fma.rn.f32   %f879, %f879, %f525, %f530;\n"
    "  add.s32   %r57, %r103, %r269;\n"
    "  ld.shared.u16   %r274, [%r57];\n"
    "  shl.b32   %r265, %r274, 16;\n"
    "  mov.b32 %f532, %r265;\n"
    "  mul.f32   %f536, %f530, %f532;\n"
    "  fma.rn.f32 %f874, %f874, %f525, %f536;\n"
    "  ld.shared.u16   %r275, [%r57+64];\n"
    "  shl.b32   %r266, %r275, 16;\n"
    "  mov.b32 %f537, %r266;\n"
    "  mul.f32   %f541, %f530, %f537;\n"
    "  fma.rn.f32 %f875, %f875, %f525, %f541;\n"
    "  add.s32   %r395, %r394, 1;\n"
    "  setp.eq.s32   %p50, %r55, 1;\n"
    "  mov.f32   %f878, %f519;\n"
    "  @%p50 bra   $L__BB3_68;\n"
    "  shl.b32   %r369, %r394, 6;\n"
    "  or.b32    %r368, %r369, %r6;\n"
    "  shl.b32   %r367, %r368, 1;\n"
    "  add.s32   %r366, %r102, %r367;\n"
    "  ld.shared.u16   %r285, [%r366+192];\n"
    "  shl.b32   %r276, %r285, 16;\n"
    "  mov.b32 %f543, %r276;\n"
    "  ld.shared.u16   %r286, [%r366+128];\n"
    "  shl.b32   %r277, %r286, 16;\n"
    "  mov.b32 %f544, %r277;\n"
    "  mul.f32   %f548, %f809, %f544;\n"
    "  fma.rn.f32 %f545, %f810, %f543, %f548;\n"
    "  shfl.sync.bfly.b32 %f549, %f545, %r260, 31, 0xffffffff;\n"
    "  add.f32   %f552, %f545, %f549;\n"
    "  shfl.sync.bfly.b32 %f551, %f552, %r261, 31, 0xffffffff;\n"
    "  add.f32   %f554, %f552, %f551;\n"
    "  shfl.sync.bfly.b32 %f553, %f554, %r262, 31, 0xffffffff;\n"
    "  add.f32   %f556, %f554, %f553;\n"
    "  shfl.sync.bfly.b32 %f555, %f556, %r263, 31, 0xffffffff;\n"
    "  add.f32   %f558, %f556, %f555;\n"
    "  shfl.sync.bfly.b32 %f557, %f558, %r264, 31, 0xffffffff;\n"
    "  add.f32   %f582, %f558, %f557;\n"
    "  mul.f32   %f561, %f1, %f582;\n"
    "  max.f32 %f878, %f519, %f561;\n"
    "  sub.f32   %f563, %f519, %f878;\n"
    "  max.f32 %f562, %f563, %f529;\n"
    "  mul.f32   %f566, %f562, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f565, %f566;\n"
    "  sub.f32   %f568, %f561, %f878;\n"
    "  max.f32 %f567, %f568, %f529;\n"
    "  mul.f32   %f571, %f567, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f570, %f571;\n"
    "  fma.rn.f32   %f879, %f879, %f565, %f570;\n"
    "  ld.shared.u16   %r287, [%r57+128];\n"
    "  shl.b32   %r283, %r287, 16;\n"
    "  mov.b32 %f572, %r283;\n"
    "  mul.f32   %f576, %f570, %f572;\n"
    "  fma.rn.f32 %f874, %f874, %f565, %f576;\n"
    "  ld.shared.u16   %r288, [%r57+192];\n"
    "  shl.b32   %r284, %r288, 16;\n"
    "  mov.b32 %f577, %r284;\n"
    "  mul.f32   %f581, %f570, %f577;\n"
    "  fma.rn.f32 %f875, %f875, %f565, %f581;\n"
    "  add.s32   %r395, %r394, 2;\n"
    "  setp.eq.s32   %p51, %r55, 2;\n"
    "  @%p51 bra   $L__BB3_68;\n"
    "  shl.b32   %r383, %r394, 6;\n"
    "  or.b32    %r382, %r383, %r6;\n"
    "  shl.b32   %r381, %r382, 1;\n"
    "  add.s32   %r380, %r103, %r381;\n"
    "  shl.b32   %r373, %r394, 6;\n"
    "  or.b32    %r372, %r373, %r6;\n"
    "  shl.b32   %r371, %r372, 1;\n"
    "  add.s32   %r370, %r102, %r371;\n"
    "  ld.shared.u16   %r298, [%r370+320];\n"
    "  shl.b32   %r289, %r298, 16;\n"
    "  mov.u32   %r291, 16;\n"
    "  mov.b32 %f583, %r289;\n"
    "  ld.shared.u16   %r299, [%r370+256];\n"
    "  shl.b32   %r290, %r299, 16;\n"
    "  mov.b32 %f584, %r290;\n"
    "  mul.f32   %f588, %f809, %f584;\n"
    "  fma.rn.f32 %f585, %f810, %f583, %f588;\n"
    "  shfl.sync.bfly.b32 %f589, %f585, %r291, 31, 0xffffffff;\n"
    "  add.f32   %f592, %f585, %f589;\n"
    "  mov.u32   %r292, 8;\n"
    "  shfl.sync.bfly.b32 %f591, %f592, %r292, 31, 0xffffffff;\n"
    "  add.f32   %f594, %f592, %f591;\n"
    "  mov.u32   %r293, 4;\n"
    "  shfl.sync.bfly.b32 %f593, %f594, %r293, 31, 0xffffffff;\n"
    "  add.f32   %f596, %f594, %f593;\n"
    "  mov.u32   %r294, 2;\n"
    "  shfl.sync.bfly.b32 %f595, %f596, %r294, 31, 0xffffffff;\n"
    "  add.f32   %f598, %f596, %f595;\n"
    "  mov.u32   %r295, 1;\n"
    "  shfl.sync.bfly.b32 %f597, %f598, %r295, 31, 0xffffffff;\n"
    "  add.f32   %f622, %f598, %f597;\n"
    "  mul.f32   %f601, %f1, %f622;\n"
    "  max.f32 %f599, %f878, %f601;\n"
    "  sub.f32   %f603, %f878, %f599;\n"
    "  mov.f32   %f609, 0fC2B00000;\n"
    "  max.f32 %f602, %f603, %f609;\n"
    "  mul.f32   %f606, %f602, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f605, %f606;\n"
    "  sub.f32   %f608, %f601, %f599;\n"
    "  max.f32 %f607, %f608, %f609;\n"
    "  mul.f32   %f611, %f607, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f610, %f611;\n"
    "  fma.rn.f32   %f879, %f879, %f605, %f610;\n"
    "  ld.shared.u16   %r300, [%r380+256];\n"
    "  shl.b32   %r296, %r300, 16;\n"
    "  mov.b32 %f612, %r296;\n"
    "  mul.f32   %f616, %f610, %f612;\n"
    "  fma.rn.f32 %f874, %f874, %f605, %f616;\n"
    "  ld.shared.u16   %r301, [%r380+320];\n"
    "  shl.b32   %r297, %r301, 16;\n"
    "  mov.b32 %f617, %r297;\n"
    "  mul.f32   %f621, %f610, %f617;\n"
    "  fma.rn.f32 %f875, %f875, %f605, %f621;\n"
    "  add.s32   %r395, %r394, 3;\n"
    "  mov.f32   %f878, %f599;\n"
    "$L__BB3_68:\n"
    "  mov.u32   %r302, -2;\n"
    "  sub.s32   %r303, %r302, %r394;\n"
    "  sub.s32   %r304, %r303, %r54;\n"
    "  setp.lt.u32   %p52, %r304, 3;\n"
    "  @%p52 bra   $L__BB3_70;\n"
    "$L__BB3_69:\n"
    "  shl.b32   %r341, %r395, 6;\n"
    "  or.b32    %r342, %r341, %r6;\n"
    "  shl.b32   %r343, %r342, 1;\n"
    "  add.s32   %r345, %r102, %r343;\n"
    "  mov.u32   %r338, 1;\n"
    "  ld.shared.u16   %r346, [%r345+64];\n"
    "  shl.b32   %r305, %r346, 16;\n"
    "  mov.u32   %r334, 16;\n"
    "  mov.b32 %f623, %r305;\n"
    "  ld.shared.u16   %r347, [%r345];\n"
    "  shl.b32   %r306, %r347, 16;\n"
    "  mov.b32 %f624, %r306;\n"
    "  mul.f32   %f628, %f809, %f624;\n"
    "  fma.rn.f32 %f625, %f810, %f623, %f628;\n"
    "  shfl.sync.bfly.b32 %f629, %f625, %r334, 31, 0xffffffff;\n"
    "  add.f32   %f632, %f625, %f629;\n"
    "  mov.u32   %r335, 8;\n"
    "  shfl.sync.bfly.b32 %f631, %f632, %r335, 31, 0xffffffff;\n"
    "  add.f32   %f634, %f632, %f631;\n"
    "  mov.u32   %r336, 4;\n"
    "  shfl.sync.bfly.b32 %f633, %f634, %r336, 31, 0xffffffff;\n"
    "  add.f32   %f636, %f634, %f633;\n"
    "  mov.u32   %r337, 2;\n"
    "  shfl.sync.bfly.b32 %f635, %f636, %r337, 31, 0xffffffff;\n"
    "  add.f32   %f638, %f636, %f635;\n"
    "  shfl.sync.bfly.b32 %f637, %f638, %r338, 31, 0xffffffff;\n"
    "  add.f32   %f779, %f638, %f637;\n"
    "  mul.f32   %f641, %f1, %f779;\n"
    "  max.f32 %f639, %f878, %f641;\n"
    "  sub.f32   %f643, %f878, %f639;\n"
    "  mov.f32   %f766, 0fC2B00000;\n"
    "  max.f32 %f642, %f643, %f766;\n"
    "  mul.f32   %f646, %f642, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f645, %f646;\n"
    "  sub.f32   %f648, %f641, %f639;\n"
    "  max.f32 %f647, %f648, %f766;\n"
    "  mul.f32   %f651, %f647, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f650, %f651;\n"
    "  fma.rn.f32   %f780, %f879, %f645, %f650;\n"
    "  add.s32   %r349, %r103, %r343;\n"
    "  ld.shared.u16   %r350, [%r349];\n"
    "  shl.b32   %r312, %r350, 16;\n"
    "  mov.b32 %f652, %r312;\n"
    "  mul.f32   %f656, %f650, %f652;\n"
    "  fma.rn.f32 %f653, %f874, %f645, %f656;\n"
    "  ld.shared.u16   %r351, [%r349+64];\n"
    "  shl.b32   %r313, %r351, 16;\n"
    "  mov.b32 %f657, %r313;\n"
    "  mul.f32   %f661, %f650, %f657;\n"
    "  fma.rn.f32 %f658, %f875, %f645, %f661;\n"
    "  ld.shared.u16   %r352, [%r345+192];\n"
    "  shl.b32   %r314, %r352, 16;\n"
    "  mov.b32 %f662, %r314;\n"
    "  ld.shared.u16   %r353, [%r345+128];\n"
    "  shl.b32   %r315, %r353, 16;\n"
    "  mov.b32 %f663, %r315;\n"
    "  mul.f32   %f667, %f809, %f663;\n"
    "  fma.rn.f32 %f664, %f810, %f662, %f667;\n"
    "  shfl.sync.bfly.b32 %f668, %f664, %r334, 31, 0xffffffff;\n"
    "  add.f32   %f671, %f664, %f668;\n"
    "  shfl.sync.bfly.b32 %f670, %f671, %r335, 31, 0xffffffff;\n"
    "  add.f32   %f673, %f671, %f670;\n"
    "  shfl.sync.bfly.b32 %f672, %f673, %r336, 31, 0xffffffff;\n"
    "  add.f32   %f675, %f673, %f672;\n"
    "  shfl.sync.bfly.b32 %f674, %f675, %r337, 31, 0xffffffff;\n"
    "  add.f32   %f677, %f675, %f674;\n"
    "  shfl.sync.bfly.b32 %f676, %f677, %r338, 31, 0xffffffff;\n"
    "  add.f32   %f781, %f677, %f676;\n"
    "  mul.f32   %f680, %f1, %f781;\n"
    "  max.f32 %f678, %f639, %f680;\n"
    "  sub.f32   %f682, %f639, %f678;\n"
    "  max.f32 %f681, %f682, %f766;\n"
    "  mul.f32   %f685, %f681, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f684, %f685;\n"
    "  sub.f32   %f687, %f680, %f678;\n"
    "  max.f32 %f686, %f687, %f766;\n"
    "  mul.f32   %f690, %f686, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f689, %f690;\n"
    "  fma.rn.f32   %f782, %f780, %f684, %f689;\n"
    "  ld.shared.u16   %r354, [%r349+128];\n"
    "  shl.b32   %r321, %r354, 16;\n"
    "  mov.b32 %f691, %r321;\n"
    "  mul.f32   %f695, %f689, %f691;\n"
    "  fma.rn.f32 %f692, %f653, %f684, %f695;\n"
    "  ld.shared.u16   %r355, [%r349+192];\n"
    "  shl.b32   %r322, %r355, 16;\n"
    "  mov.b32 %f696, %r322;\n"
    "  mul.f32   %f700, %f689, %f696;\n"
    "  fma.rn.f32 %f697, %f658, %f684, %f700;\n"
    "  ld.shared.u16   %r356, [%r345+320];\n"
    "  shl.b32   %r323, %r356, 16;\n"
    "  mov.b32 %f701, %r323;\n"
    "  ld.shared.u16   %r357, [%r345+256];\n"
    "  shl.b32   %r324, %r357, 16;\n"
    "  mov.b32 %f702, %r324;\n"
    "  mul.f32   %f706, %f809, %f702;\n"
    "  fma.rn.f32 %f703, %f810, %f701, %f706;\n"
    "  shfl.sync.bfly.b32 %f707, %f703, %r334, 31, 0xffffffff;\n"
    "  add.f32   %f710, %f703, %f707;\n"
    "  shfl.sync.bfly.b32 %f709, %f710, %r335, 31, 0xffffffff;\n"
    "  add.f32   %f712, %f710, %f709;\n"
    "  shfl.sync.bfly.b32 %f711, %f712, %r336, 31, 0xffffffff;\n"
    "  add.f32   %f714, %f712, %f711;\n"
    "  shfl.sync.bfly.b32 %f713, %f714, %r337, 31, 0xffffffff;\n"
    "  add.f32   %f716, %f714, %f713;\n"
    "  shfl.sync.bfly.b32 %f715, %f716, %r338, 31, 0xffffffff;\n"
    "  add.f32   %f783, %f716, %f715;\n"
    "  mul.f32   %f719, %f1, %f783;\n"
    "  max.f32 %f717, %f678, %f719;\n"
    "  sub.f32   %f721, %f678, %f717;\n"
    "  max.f32 %f720, %f721, %f766;\n"
    "  mul.f32   %f724, %f720, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f723, %f724;\n"
    "  sub.f32   %f726, %f719, %f717;\n"
    "  max.f32 %f725, %f726, %f766;\n"
    "  mul.f32   %f729, %f725, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f728, %f729;\n"
    "  fma.rn.f32   %f784, %f782, %f723, %f728;\n"
    "  ld.shared.u16   %r358, [%r349+256];\n"
    "  shl.b32   %r330, %r358, 16;\n"
    "  mov.b32 %f730, %r330;\n"
    "  mul.f32   %f734, %f728, %f730;\n"
    "  fma.rn.f32 %f731, %f692, %f723, %f734;\n"
    "  ld.shared.u16   %r359, [%r349+320];\n"
    "  shl.b32   %r331, %r359, 16;\n"
    "  mov.b32 %f735, %r331;\n"
    "  mul.f32   %f739, %f728, %f735;\n"
    "  fma.rn.f32 %f736, %f697, %f723, %f739;\n"
    "  ld.shared.u16   %r360, [%r345+448];\n"
    "  shl.b32   %r332, %r360, 16;\n"
    "  mov.b32 %f740, %r332;\n"
    "  ld.shared.u16   %r361, [%r345+384];\n"
    "  shl.b32   %r333, %r361, 16;\n"
    "  mov.b32 %f741, %r333;\n"
    "  mul.f32   %f745, %f809, %f741;\n"
    "  fma.rn.f32 %f742, %f810, %f740, %f745;\n"
    "  shfl.sync.bfly.b32 %f746, %f742, %r334, 31, 0xffffffff;\n"
    "  add.f32   %f749, %f742, %f746;\n"
    "  shfl.sync.bfly.b32 %f748, %f749, %r335, 31, 0xffffffff;\n"
    "  add.f32   %f751, %f749, %f748;\n"
    "  shfl.sync.bfly.b32 %f750, %f751, %r336, 31, 0xffffffff;\n"
    "  add.f32   %f753, %f751, %f750;\n"
    "  shfl.sync.bfly.b32 %f752, %f753, %r337, 31, 0xffffffff;\n"
    "  add.f32   %f755, %f753, %f752;\n"
    "  shfl.sync.bfly.b32 %f754, %f755, %r338, 31, 0xffffffff;\n"
    "  add.f32   %f785, %f755, %f754;\n"
    "  mul.f32   %f758, %f1, %f785;\n"
    "  max.f32 %f878, %f717, %f758;\n"
    "  sub.f32   %f760, %f717, %f878;\n"
    "  max.f32 %f759, %f760, %f766;\n"
    "  mul.f32   %f763, %f759, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f762, %f763;\n"
    "  sub.f32   %f765, %f758, %f878;\n"
    "  max.f32 %f764, %f765, %f766;\n"
    "  mul.f32   %f768, %f764, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f767, %f768;\n"
    "  fma.rn.f32   %f879, %f784, %f762, %f767;\n"
    "  ld.shared.u16   %r362, [%r349+384];\n"
    "  shl.b32   %r339, %r362, 16;\n"
    "  mov.b32 %f769, %r339;\n"
    "  mul.f32   %f773, %f767, %f769;\n"
    "  fma.rn.f32 %f874, %f731, %f762, %f773;\n"
    "  ld.shared.u16   %r363, [%r349+448];\n"
    "  shl.b32   %r340, %r363, 16;\n"
    "  mov.b32 %f774, %r340;\n"
    "  mul.f32   %f778, %f767, %f774;\n"
    "  fma.rn.f32 %f875, %f736, %f762, %f778;\n"
    "  add.s32   %r395, %r395, 4;\n"
    "  setp.lt.u32   %p53, %r395, %r21;\n"
    "  @%p53 bra   $L__BB3_69;\n"
    "  bra.uni   $L__BB3_70;\n"
    "$L__BB3_18:\n"
    "  setp.eq.s32   %p24, %r21, 0;\n"
    "  @%p24 bra   $L__BB3_70;\n"
    "  add.s32   %r126, %r16, %r384;\n"
    "  and.b32    %r29, %r21, 1;\n"
    "  setp.eq.s32   %p25, %r126, -2;\n"
    "  mov.u32   %r390, 0;\n"
    "  @%p25 bra   $L__BB3_46;\n"
    "  sub.s32   %r389, %r21, %r29;\n"
    "  mov.u32   %r390, 0;\n"
    "$L__BB3_21:\n"
    "  mad.lo.s32   %r33, %r390, %r69, %r6;\n"
    "  shl.b32   %r129, %r33, 1;\n"
    "  add.s32   %r34, %r102, %r129;\n"
    "  ld.shared.u16   %r131, [%r34];\n"
    "  shl.b32   %r128, %r131, 16;\n"
    "  mov.b32 %f174, %r128;\n"
    "  mul.f32   %f826, %f809, %f174;\n"
    "  setp.lt.u32   %p26, %r69, 33;\n"
    "  @%p26 bra   $L__BB3_23;\n"
    "  ld.shared.u16   %r133, [%r34+64];\n"
    "  shl.b32   %r132, %r133, 16;\n"
    "  mov.b32 %f175, %r132;\n"
    "  fma.rn.f32 %f826, %f810, %f175, %f826;\n"
    "$L__BB3_23:\n"
    "  setp.lt.u32   %p27, %r69, 65;\n"
    "  @%p27 bra   $L__BB3_25;\n"
    "  ld.shared.u16   %r135, [%r34+128];\n"
    "  shl.b32   %r134, %r135, 16;\n"
    "  mov.b32 %f180, %r134;\n"
    "  fma.rn.f32 %f826, %f811, %f180, %f826;\n"
    "$L__BB3_25:\n"
    "  setp.lt.u32   %p28, %r69, 97;\n"
    "  @%p28 bra   $L__BB3_27;\n"
    "  ld.shared.u16   %r137, [%r34+192];\n"
    "  shl.b32   %r136, %r137, 16;\n"
    "  mov.b32 %f185, %r136;\n"
    "  fma.rn.f32 %f826, %f812, %f185, %f826;\n"
    "$L__BB3_27:\n"
    "  mov.u32   %r138, 16;\n"
    "  shfl.sync.bfly.b32 %f190, %f826, %r138, 31, 0xffffffff;\n"
    "  add.f32   %f193, %f826, %f190;\n"
    "  mov.u32   %r139, 8;\n"
    "  shfl.sync.bfly.b32 %f192, %f193, %r139, 31, 0xffffffff;\n"
    "  add.f32   %f195, %f193, %f192;\n"
    "  mov.u32   %r140, 4;\n"
    "  shfl.sync.bfly.b32 %f194, %f195, %r140, 31, 0xffffffff;\n"
    "  add.f32   %f197, %f195, %f194;\n"
    "  mov.u32   %r141, 2;\n"
    "  shfl.sync.bfly.b32 %f196, %f197, %r141, 31, 0xffffffff;\n"
    "  add.f32   %f199, %f197, %f196;\n"
    "  mov.u32   %r142, 1;\n"
    "  shfl.sync.bfly.b32 %f198, %f199, %r142, 31, 0xffffffff;\n"
    "  add.f32   %f218, %f199, %f198;\n"
    "  mul.f32   %f202, %f1, %f218;\n"
    "  max.f32 %f200, %f878, %f202;\n"
    "  sub.f32   %f204, %f878, %f200;\n"
    "  mov.f32   %f210, 0fC2B00000;\n"
    "  max.f32 %f203, %f204, %f210;\n"
    "  mul.f32   %f207, %f203, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f206, %f207;\n"
    "  sub.f32   %f209, %f202, %f200;\n"
    "  max.f32 %f208, %f209, %f210;\n"
    "  mul.f32   %f212, %f208, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f211, %f212;\n"
    "  fma.rn.f32   %f34, %f879, %f206, %f211;\n"
    "  add.s32   %r35, %r103, %r129;\n"
    "  ld.shared.u16   %r146, [%r35];\n"
    "  shl.b32   %r143, %r146, 16;\n"
    "  mov.b32 %f213, %r143;\n"
    "  mul.f32   %f217, %f211, %f213;\n"
    "  fma.rn.f32 %f214, %f874, %f206, %f217;\n"
    "  @%p26 bra   $L__BB3_29;\n"
    "  ld.shared.u16   %r148, [%r35+64];\n"
    "  shl.b32   %r147, %r148, 16;\n"
    "  mov.b32 %f219, %r147;\n"
    "  mul.f32   %f223, %f211, %f219;\n"
    "  fma.rn.f32 %f875, %f875, %f206, %f223;\n"
    "$L__BB3_29:\n"
    "  @%p27 bra   $L__BB3_31;\n"
    "  ld.shared.u16   %r150, [%r35+128];\n"
    "  shl.b32   %r149, %r150, 16;\n"
    "  mov.b32 %f224, %r149;\n"
    "  mul.f32   %f228, %f211, %f224;\n"
    "  fma.rn.f32 %f876, %f876, %f206, %f228;\n"
    "$L__BB3_31:\n"
    "  @%p28 bra   $L__BB3_33;\n"
    "  ld.shared.u16   %r152, [%r35+192];\n"
    "  shl.b32   %r151, %r152, 16;\n"
    "  mov.b32 %f229, %r151;\n"
    "  mul.f32   %f233, %f211, %f229;\n"
    "  fma.rn.f32 %f877, %f877, %f206, %f233;\n"
    "$L__BB3_33:\n"
    "  shl.b32   %r154, %r69, 1;\n"
    "  add.s32   %r36, %r34, %r154;\n"
    "  ld.shared.u16   %r155, [%r36];\n"
    "  shl.b32   %r153, %r155, 16;\n"
    "  mov.b32 %f234, %r153;\n"
    "  mul.f32   %f832, %f809, %f234;\n"
    "  @%p26 bra   $L__BB3_35;\n"
    "  ld.shared.u16   %r157, [%r36+64];\n"
    "  shl.b32   %r156, %r157, 16;\n"
    "  mov.b32 %f235, %r156;\n"
    "  fma.rn.f32 %f832, %f810, %f235, %f832;\n"
    "$L__BB3_35:\n"
    "  @%p27 bra   $L__BB3_37;\n"
    "  ld.shared.u16   %r159, [%r36+128];\n"
    "  shl.b32   %r158, %r159, 16;\n"
    "  mov.b32 %f240, %r158;\n"
    "  fma.rn.f32 %f832, %f811, %f240, %f832;\n"
    "$L__BB3_37:\n"
    "  @%p28 bra   $L__BB3_39;\n"
    "  ld.shared.u16   %r161, [%r36+192];\n"
    "  shl.b32   %r160, %r161, 16;\n"
    "  mov.b32 %f245, %r160;\n"
    "  fma.rn.f32 %f832, %f812, %f245, %f832;\n"
    "$L__BB3_39:\n"
    "  mov.u32   %r162, 16;\n"
    "  shfl.sync.bfly.b32 %f250, %f832, %r162, 31, 0xffffffff;\n"
    "  add.f32   %f253, %f832, %f250;\n"
    "  mov.u32   %r163, 8;\n"
    "  shfl.sync.bfly.b32 %f252, %f253, %r163, 31, 0xffffffff;\n"
    "  add.f32   %f255, %f253, %f252;\n"
    "  mov.u32   %r164, 4;\n"
    "  shfl.sync.bfly.b32 %f254, %f255, %r164, 31, 0xffffffff;\n"
    "  add.f32   %f257, %f255, %f254;\n"
    "  mov.u32   %r165, 2;\n"
    "  shfl.sync.bfly.b32 %f256, %f257, %r165, 31, 0xffffffff;\n"
    "  add.f32   %f259, %f257, %f256;\n"
    "  mov.u32   %r166, 1;\n"
    "  shfl.sync.bfly.b32 %f258, %f259, %r166, 31, 0xffffffff;\n"
    "  add.f32   %f278, %f259, %f258;\n"
    "  mul.f32   %f262, %f1, %f278;\n"
    "  max.f32 %f878, %f200, %f262;\n"
    "  sub.f32   %f264, %f200, %f878;\n"
    "  mov.f32   %f270, 0fC2B00000;\n"
    "  max.f32 %f263, %f264, %f270;\n"
    "  mul.f32   %f267, %f263, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f266, %f267;\n"
    "  sub.f32   %f269, %f262, %f878;\n"
    "  max.f32 %f268, %f269, %f270;\n"
    "  mul.f32   %f272, %f268, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f271, %f272;\n"
    "  fma.rn.f32   %f879, %f34, %f266, %f271;\n"
    "  add.s32   %r37, %r35, %r154;\n"
    "  ld.shared.u16   %r169, [%r37];\n"
    "  shl.b32   %r167, %r169, 16;\n"
    "  mov.b32 %f273, %r167;\n"
    "  mul.f32   %f277, %f271, %f273;\n"
    "  fma.rn.f32 %f874, %f214, %f266, %f277;\n"
    "  @%p26 bra   $L__BB3_41;\n"
    "  ld.shared.u16   %r171, [%r37+64];\n"
    "  shl.b32   %r170, %r171, 16;\n"
    "  mov.b32 %f279, %r170;\n"
    "  mul.f32   %f283, %f271, %f279;\n"
    "  fma.rn.f32 %f875, %f875, %f266, %f283;\n"
    "$L__BB3_41:\n"
    "  @%p27 bra   $L__BB3_43;\n"
    "  ld.shared.u16   %r173, [%r37+128];\n"
    "  shl.b32   %r172, %r173, 16;\n"
    "  mov.b32 %f284, %r172;\n"
    "  mul.f32   %f288, %f271, %f284;\n"
    "  fma.rn.f32 %f876, %f876, %f266, %f288;\n"
    "$L__BB3_43:\n"
    "  @%p28 bra   $L__BB3_45;\n"
    "  ld.shared.u16   %r175, [%r37+192];\n"
    "  shl.b32   %r174, %r175, 16;\n"
    "  mov.b32 %f289, %r174;\n"
    "  mul.f32   %f293, %f271, %f289;\n"
    "  fma.rn.f32 %f877, %f877, %f266, %f293;\n"
    "$L__BB3_45:\n"
    "  add.s32   %r390, %r390, 2;\n"
    "  add.s32   %r389, %r389, -2;\n"
    "  setp.ne.s32   %p38, %r389, 0;\n"
    "  @%p38 bra   $L__BB3_21;\n"
    "$L__BB3_46:\n"
    "  setp.eq.s32   %p39, %r29, 0;\n"
    "  @%p39 bra   $L__BB3_70;\n"
    "  setp.lt.u32   %p40, %r69, 33;\n"
    "  mad.lo.s32   %r41, %r390, %r69, %r6;\n"
    "  shl.b32   %r177, %r41, 1;\n"
    "  add.s32   %r42, %r102, %r177;\n"
    "  ld.shared.u16   %r179, [%r42];\n"
    "  shl.b32   %r176, %r179, 16;\n"
    "  mov.b32 %f294, %r176;\n"
    "  mul.f32   %f850, %f809, %f294;\n"
    "  @%p40 bra   $L__BB3_49;\n"
    "  ld.shared.u16   %r181, [%r42+64];\n"
    "  shl.b32   %r180, %r181, 16;\n"
    "  mov.b32 %f295, %r180;\n"
    "  fma.rn.f32 %f850, %f810, %f295, %f850;\n"
    "$L__BB3_49:\n"
    "  setp.lt.u32   %p41, %r69, 65;\n"
    "  @%p41 bra   $L__BB3_51;\n"
    "  ld.shared.u16   %r183, [%r42+128];\n"
    "  shl.b32   %r182, %r183, 16;\n"
    "  mov.b32 %f300, %r182;\n"
    "  fma.rn.f32 %f850, %f811, %f300, %f850;\n"
    "$L__BB3_51:\n"
    "  setp.lt.u32   %p42, %r69, 97;\n"
    "  @%p42 bra   $L__BB3_53;\n"
    "  ld.shared.u16   %r185, [%r42+192];\n"
    "  shl.b32   %r184, %r185, 16;\n"
    "  mov.b32 %f305, %r184;\n"
    "  fma.rn.f32 %f850, %f812, %f305, %f850;\n"
    "$L__BB3_53:\n"
    "  mov.u32   %r186, 16;\n"
    "  shfl.sync.bfly.b32 %f310, %f850, %r186, 31, 0xffffffff;\n"
    "  add.f32   %f313, %f850, %f310;\n"
    "  mov.u32   %r187, 8;\n"
    "  shfl.sync.bfly.b32 %f312, %f313, %r187, 31, 0xffffffff;\n"
    "  add.f32   %f315, %f313, %f312;\n"
    "  mov.u32   %r188, 4;\n"
    "  shfl.sync.bfly.b32 %f314, %f315, %r188, 31, 0xffffffff;\n"
    "  add.f32   %f317, %f315, %f314;\n"
    "  mov.u32   %r189, 2;\n"
    "  shfl.sync.bfly.b32 %f316, %f317, %r189, 31, 0xffffffff;\n"
    "  add.f32   %f319, %f317, %f316;\n"
    "  mov.u32   %r190, 1;\n"
    "  shfl.sync.bfly.b32 %f318, %f319, %r190, 31, 0xffffffff;\n"
    "  add.f32   %f338, %f319, %f318;\n"
    "  mul.f32   %f322, %f1, %f338;\n"
    "  max.f32 %f320, %f878, %f322;\n"
    "  sub.f32   %f324, %f878, %f320;\n"
    "  mov.f32   %f330, 0fC2B00000;\n"
    "  max.f32 %f323, %f324, %f330;\n"
    "  mul.f32   %f327, %f323, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f326, %f327;\n"
    "  sub.f32   %f329, %f322, %f320;\n"
    "  max.f32 %f328, %f329, %f330;\n"
    "  mul.f32   %f332, %f328, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f331, %f332;\n"
    "  fma.rn.f32   %f879, %f879, %f326, %f331;\n"
    "  add.s32   %r43, %r103, %r177;\n"
    "  ld.shared.u16   %r194, [%r43];\n"
    "  shl.b32   %r191, %r194, 16;\n"
    "  mov.b32 %f333, %r191;\n"
    "  mul.f32   %f337, %f331, %f333;\n"
    "  fma.rn.f32 %f874, %f874, %f326, %f337;\n"
    "  @%p40 bra   $L__BB3_55;\n"
    "  ld.shared.u16   %r196, [%r43+64];\n"
    "  shl.b32   %r195, %r196, 16;\n"
    "  mov.b32 %f339, %r195;\n"
    "  mul.f32   %f343, %f331, %f339;\n"
    "  fma.rn.f32 %f875, %f875, %f326, %f343;\n"
    "$L__BB3_55:\n"
    "  @%p41 bra   $L__BB3_57;\n"
    "  ld.shared.u16   %r198, [%r43+128];\n"
    "  shl.b32   %r197, %r198, 16;\n"
    "  mov.b32 %f344, %r197;\n"
    "  mul.f32   %f348, %f331, %f344;\n"
    "  fma.rn.f32 %f876, %f876, %f326, %f348;\n"
    "$L__BB3_57:\n"
    "  mov.f32   %f878, %f320;\n"
    "  @%p42 bra   $L__BB3_70;\n"
    "  ld.shared.u16   %r200, [%r43+192];\n"
    "  shl.b32   %r199, %r200, 16;\n"
    "  mov.b32 %f349, %r199;\n"
    "  mul.f32   %f353, %f331, %f349;\n"
    "  fma.rn.f32 %f877, %f877, %f326, %f353;\n"
    "  mov.f32   %f878, %f320;\n"
    "$L__BB3_70:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r385, %r385, 32;\n"
    "  setp.gt.u32   %p54, %r13, %r385;\n"
    "  add.s32   %r384, %r384, 32;\n"
    "  @%p54 bra   $L__BB3_11;\n"
    "$L__BB3_71:\n"
    "  setp.ge.u32   %p55, %r5, %r7;\n"
    "  @%p55 bra   $L__BB3_91;\n"
    "  ld.param.u32   %r374, [mxfp4_sink_attn_decode_param_14];\n"
    "  setp.eq.s32   %p56, %r374, 1;\n"
    "  @%p56 bra   $L__BB3_81;\n"
    "  bra.uni   $L__BB3_73;\n"
    "$L__BB3_81:\n"
    "  mad.lo.s32   %r379, %r7, %r73, %r5;\n"
    "  ld.param.u64   %rd71, [mxfp4_sink_attn_decode_param_3];\n"
    "  cvt.u64.u32   %rd9, %r379;\n"
    "  cvta.to.global.u64   %rd58, %rd71;\n"
    "  mul.wide.u32   %rd59, %r379, 2;\n"
    "  add.s64   %rd60, %rd58, %rd59;\n"
    "  ld.global.nc.u16   %rs5, [%rd60];\n"
    "  cvt.u32.u16   %r365, %rs5;\n"
    "  shl.b32   %r364, %r365, 16;\n"
    "  mov.b32 %f786, %r364;\n"
    "  max.f32 %f787, %f878, %f786;\n"
    "  setp.leu.f32   %p61, %f879, 0f00000000;\n"
    "  mov.f32   %f887, 0f00000000;\n"
    "  mov.f32   %f886, %f887;\n"
    "  @%p61 bra   $L__BB3_83;\n"
    "  sub.f32   %f792, %f878, %f787;\n"
    "  mov.f32   %f793, 0fC2B00000;\n"
    "  max.f32 %f791, %f792, %f793;\n"
    "  mul.f32   %f795, %f791, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f886, %f795;\n"
    "$L__BB3_83:\n"
    "  sub.f32   %f797, %f786, %f787;\n"
    "  mov.f32   %f798, 0fC2B00000;\n"
    "  max.f32 %f796, %f797, %f798;\n"
    "  mul.f32   %f800, %f796, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f799, %f800;\n"
    "  fma.rn.f32   %f145, %f879, %f886, %f799;\n"
    "  setp.leu.f32   %p62, %f145, 0f00000000;\n"
    "  @%p62 bra   $L__BB3_85;\n"
    "  div.rn.f32   %f887, %f886, %f145;\n"
    "$L__BB3_85:\n"
    "  cvt.u64.u32   %rd76, %r74;\n"
    "  ld.param.u64   %rd72, [mxfp4_sink_attn_decode_param_5];\n"
    "  ld.param.u32   %r377, [mxfp4_sink_attn_decode_param_10];\n"
    "  cvt.u64.u32   %rd61, %r377;\n"
    "  mul.lo.s64   %rd62, %rd76, %rd61;\n"
    "  add.s64   %rd63, %rd62, %rd9;\n"
    "  mul.lo.s64   %rd64, %rd63, %rd3;\n"
    "  mul.f32   %f802, %f874, %f887;\n"
    "  cvt.rn.bf16.f32 %rs6, %f802;\n"
    "  cvt.u64.u32   %rd65, %r6;\n"
    "  add.s64   %rd66, %rd64, %rd65;\n"
    "  cvta.to.global.u64   %rd67, %rd72;\n"
    "  shl.b64   %rd68, %rd66, 1;\n"
    "  add.s64   %rd10, %rd67, %rd68;\n"
    "  st.global.u16   [%rd10], %rs6;\n"
    "  setp.lt.u32   %p63, %r69, 33;\n"
    "  @%p63 bra   $L__BB3_87;\n"
    "  mul.f32   %f803, %f875, %f887;\n"
    "  cvt.rn.bf16.f32 %rs7, %f803;\n"
    "  st.global.u16   [%rd10+64], %rs7;\n"
    "$L__BB3_87:\n"
    "  setp.lt.u32   %p64, %r69, 65;\n"
    "  @%p64 bra   $L__BB3_89;\n"
    "  mul.f32   %f804, %f876, %f887;\n"
    "  cvt.rn.bf16.f32 %rs8, %f804;\n"
    "  st.global.u16   [%rd10+128], %rs8;\n"
    "$L__BB3_89:\n"
    "  setp.lt.u32   %p65, %r69, 97;\n"
    "  @%p65 bra   $L__BB3_91;\n"
    "  mul.f32   %f805, %f877, %f887;\n"
    "  cvt.rn.bf16.f32 %rs9, %f805;\n"
    "  st.global.u16   [%rd10+192], %rs9;\n"
    "  bra.uni   $L__BB3_91;\n"
    "$L__BB3_73:\n"
    "  mad.lo.s32   %r378, %r7, %r73, %r5;\n"
    "  cvt.u64.u32   %rd75, %r74;\n"
    "  ld.param.u64   %rd69, [mxfp4_sink_attn_decode_param_6];\n"
    "  ld.param.u32   %r376, [mxfp4_sink_attn_decode_param_10];\n"
    "  ld.param.u32   %r375, [mxfp4_sink_attn_decode_param_14];\n"
    "  cvt.u64.u32   %rd43, %r376;\n"
    "  mul.lo.s64   %rd44, %rd75, %rd43;\n"
    "  cvt.u64.u32   %rd45, %r378;\n"
    "  add.s64   %rd46, %rd44, %rd45;\n"
    "  cvt.u64.u32   %rd47, %r375;\n"
    "  mul.lo.s64   %rd48, %rd46, %rd47;\n"
    "  cvt.u64.u32   %rd49, %r72;\n"
    "  add.s64   %rd7, %rd48, %rd49;\n"
    "  mul.lo.s64   %rd50, %rd7, %rd3;\n"
    "  cvt.u64.u32   %rd51, %r6;\n"
    "  add.s64   %rd52, %rd50, %rd51;\n"
    "  cvta.to.global.u64   %rd53, %rd69;\n"
    "  shl.b64   %rd54, %rd52, 2;\n"
    "  add.s64   %rd8, %rd53, %rd54;\n"
    "  st.global.f32   [%rd8], %f874;\n"
    "  setp.lt.u32   %p57, %r69, 33;\n"
    "  @%p57 bra   $L__BB3_75;\n"
    "  st.global.f32   [%rd8+128], %f875;\n"
    "$L__BB3_75:\n"
    "  setp.lt.u32   %p58, %r69, 65;\n"
    "  @%p58 bra   $L__BB3_77;\n"
    "  st.global.f32   [%rd8+256], %f876;\n"
    "$L__BB3_77:\n"
    "  setp.lt.u32   %p59, %r69, 97;\n"
    "  @%p59 bra   $L__BB3_79;\n"
    "  st.global.f32   [%rd8+384], %f877;\n"
    "$L__BB3_79:\n"
    "  setp.ne.s32   %p60, %r6, 0;\n"
    "  @%p60 bra   $L__BB3_91;\n"
    "  ld.param.u64   %rd70, [mxfp4_sink_attn_decode_param_7];\n"
    "  cvta.to.global.u64   %rd55, %rd70;\n"
    "  shl.b64   %rd56, %rd7, 3;\n"
    "  add.s64   %rd57, %rd55, %rd56;\n"
    "  st.global.f32   [%rd57], %f878;\n"
    "  st.global.f32   [%rd57+4], %f879;\n"
    "$L__BB3_91:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_sink_attn_reduce(\n"
    "  .param .u64 mxfp4_sink_attn_reduce_param_0,\n"
    "  .param .u64 mxfp4_sink_attn_reduce_param_1,\n"
    "  .param .u64 mxfp4_sink_attn_reduce_param_2,\n"
    "  .param .u64 mxfp4_sink_attn_reduce_param_3,\n"
    "  .param .u32 mxfp4_sink_attn_reduce_param_4,\n"
    "  .param .u32 mxfp4_sink_attn_reduce_param_5,\n"
    "  .param .u32 mxfp4_sink_attn_reduce_param_6,\n"
    "  .param .u32 mxfp4_sink_attn_reduce_param_7\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<56>;\n"
    "  .reg .b16   %rs<6>;\n"
    "  .reg .f32   %f<497>;\n"
    "  .reg .b32   %r<86>;\n"
    "  .reg .b64   %rd<126>;\n"
    "  ld.param.u64   %rd42, [mxfp4_sink_attn_reduce_param_0];\n"
    "  ld.param.u64   %rd43, [mxfp4_sink_attn_reduce_param_1];\n"
    "  ld.param.u32   %r38, [mxfp4_sink_attn_reduce_param_4];\n"
    "  ld.param.u32   %r32, [mxfp4_sink_attn_reduce_param_5];\n"
    "  ld.param.u32   %r33, [mxfp4_sink_attn_reduce_param_6];\n"
    "  cvta.to.global.u64   %rd1, %rd42;\n"
    "  cvta.to.global.u64   %rd2, %rd43;\n"
    "  mov.u32 %r35, %ctaid.x;\n"
    "  mov.u32 %r36, %ctaid.y;\n"
    "  mov.u32 %r37, %tid.x;\n"
    "  setp.ge.u32   %p1, %r35, %r32;\n"
    "  setp.ge.u32   %p2, %r36, %r38;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  setp.gt.u32   %p4, %r37, 31;\n"
    "  or.pred    %p5, %p3, %p4;\n"
    "  @%p5 bra   $L__BB4_80;\n"
    "  ld.param.u32   %r69, [mxfp4_sink_attn_reduce_param_7];\n"
    "  ld.param.u64   %rd120, [mxfp4_sink_attn_reduce_param_2];\n"
    "  cvta.to.global.u64   %rd44, %rd120;\n"
    "  mul.wide.u32   %rd45, %r36, %r32;\n"
    "  cvt.u64.u32   %rd46, %r35;\n"
    "  add.s64   %rd3, %rd45, %rd46;\n"
    "  mul.wide.u32   %rd47, %r35, 2;\n"
    "  add.s64   %rd48, %rd44, %rd47;\n"
    "  ld.global.nc.u16   %rs1, [%rd48];\n"
    "  cvt.u32.u16   %r40, %rs1;\n"
    "  shl.b32   %r39, %r40, 16;\n"
    "  mov.b32 %f405, %r39;\n"
    "  setp.eq.s32   %p6, %r69, 0;\n"
    "  @%p6 bra   $L__BB4_18;\n"
    "  ld.param.u32   %r65, [mxfp4_sink_attn_reduce_param_7];\n"
    "  cvt.u64.u32   %rd49, %r65;\n"
    "  mul.lo.s64   %rd4, %rd3, %rd49;\n"
    "  add.s32   %r42, %r65, -1;\n"
    "  setp.lt.u32   %p7, %r42, 3;\n"
    "  mov.u32   %r76, 0;\n"
    "  @%p7 bra   $L__BB4_13;\n"
    "  ld.param.u32   %r68, [mxfp4_sink_attn_reduce_param_7];\n"
    "  and.b32    %r67, %r68, 3;\n"
    "  ld.param.u32   %r66, [mxfp4_sink_attn_reduce_param_7];\n"
    "  sub.s32   %r75, %r66, %r67;\n"
    "  mov.u32   %r76, 0;\n"
    "$L__BB4_4:\n"
    "  cvt.u64.u32   %rd50, %r76;\n"
    "  add.s64   %rd51, %rd4, %rd50;\n"
    "  shl.b64   %rd52, %rd51, 3;\n"
    "  add.s64   %rd5, %rd2, %rd52;\n"
    "  ld.global.nc.f32   %f164, [%rd5+4];\n"
    "  setp.leu.f32   %p8, %f164, 0f00000000;\n"
    "  @%p8 bra   $L__BB4_6;\n"
    "  ld.global.nc.f32   %f167, [%rd5];\n"
    "  max.f32 %f405, %f405, %f167;\n"
    "$L__BB4_6:\n"
    "  ld.global.nc.f32   %f168, [%rd5+12];\n"
    "  setp.leu.f32   %p9, %f168, 0f00000000;\n"
    "  @%p9 bra   $L__BB4_8;\n"
    "  ld.global.nc.f32   %f171, [%rd5+8];\n"
    "  max.f32 %f405, %f405, %f171;\n"
    "$L__BB4_8:\n"
    "  ld.global.nc.f32   %f172, [%rd5+20];\n"
    "  setp.leu.f32   %p10, %f172, 0f00000000;\n"
    "  @%p10 bra   $L__BB4_10;\n"
    "  ld.global.nc.f32   %f175, [%rd5+16];\n"
    "  max.f32 %f405, %f405, %f175;\n"
    "$L__BB4_10:\n"
    "  ld.global.nc.f32   %f176, [%rd5+28];\n"
    "  setp.leu.f32   %p11, %f176, 0f00000000;\n"
    "  @%p11 bra   $L__BB4_12;\n"
    "  ld.global.nc.f32   %f179, [%rd5+24];\n"
    "  max.f32 %f405, %f405, %f179;\n"
    "$L__BB4_12:\n"
    "  add.s32   %r76, %r76, 4;\n"
    "  add.s32   %r75, %r75, -4;\n"
    "  setp.ne.s32   %p12, %r75, 0;\n"
    "  @%p12 bra   $L__BB4_4;\n"
    "$L__BB4_13:\n"
    "  ld.param.u32   %r56, [mxfp4_sink_attn_reduce_param_7];\n"
    "  and.b32    %r55, %r56, 3;\n"
    "  setp.eq.s32   %p13, %r55, 0;\n"
    "  @%p13 bra   $L__BB4_18;\n"
    "  ld.param.u32   %r58, [mxfp4_sink_attn_reduce_param_7];\n"
    "  and.b32    %r77, %r58, 3;\n"
    "  cvt.u64.u32   %rd53, %r76;\n"
    "  add.s64   %rd54, %rd4, %rd53;\n"
    "  shl.b64   %rd55, %rd54, 3;\n"
    "  add.s64   %rd56, %rd2, %rd55;\n"
    "  add.s64   %rd121, %rd56, 4;\n"
    "$L__BB4_15:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.f32   %f180, [%rd121];\n"
    "  setp.leu.f32   %p14, %f180, 0f00000000;\n"
    "  @%p14 bra   $L__BB4_17;\n"
    "  ld.global.nc.f32   %f183, [%rd121+-4];\n"
    "  max.f32 %f405, %f405, %f183;\n"
    "$L__BB4_17:\n"
    "  add.s64   %rd121, %rd121, 8;\n"
    "  add.s32   %r77, %r77, -1;\n"
    "  setp.ne.s32   %p15, %r77, 0;\n"
    "  @%p15 bra   $L__BB4_15;\n"
    "$L__BB4_18:\n"
    "  cvt.u32.u16   %r61, %rs1;\n"
    "  shl.b32   %r60, %r61, 16;\n"
    "  ld.param.u32   %r59, [mxfp4_sink_attn_reduce_param_7];\n"
    "  setp.eq.s32   %p55, %r59, 0;\n"
    "  mov.b32 %f184, %r60;\n"
    "  sub.f32   %f186, %f184, %f405;\n"
    "  mov.f32   %f187, 0fC2B00000;\n"
    "  max.f32 %f185, %f186, %f187;\n"
    "  mul.f32   %f189, %f185, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f491, %f189;\n"
    "  mov.f32   %f492, 0f00000000;\n"
    "  mov.f32   %f455, %f492;\n"
    "  mov.f32   %f456, %f492;\n"
    "  mov.f32   %f495, %f492;\n"
    "  @%p55 bra   $L__BB4_72;\n"
    "  ld.param.u32   %r62, [mxfp4_sink_attn_reduce_param_7];\n"
    "  cvt.u64.u32   %rd57, %r62;\n"
    "  mul.lo.s64   %rd9, %rd3, %rd57;\n"
    "  cvt.u64.u32   %rd10, %r33;\n"
    "  cvt.u64.u32   %rd11, %r37;\n"
    "  add.s32   %r14, %r62, -1;\n"
    "  and.b32    %r81, %r62, 3;\n"
    "  setp.gt.u32   %p17, %r33, 32;\n"
    "  @%p17 bra   $L__BB4_41;\n"
    "  bra.uni   $L__BB4_20;\n"
    "$L__BB4_41:\n"
    "  setp.lt.u32   %p32, %r14, 3;\n"
    "  mov.f32   %f495, 0f00000000;\n"
    "  mov.u32   %r84, 0;\n"
    "  mov.f32   %f456, %f495;\n"
    "  mov.f32   %f455, %f495;\n"
    "  mov.f32   %f492, %f495;\n"
    "  @%p32 bra   $L__BB4_64;\n"
    "  ld.param.u32   %r64, [mxfp4_sink_attn_reduce_param_7];\n"
    "  sub.s32   %r83, %r64, %r81;\n"
    "  mov.f32   %f495, 0f00000000;\n"
    "  mov.u32   %r84, 0;\n"
    "$L__BB4_43:\n"
    "  cvt.u64.u32   %rd85, %r84;\n"
    "  add.s64   %rd25, %rd9, %rd85;\n"
    "  shl.b64   %rd86, %rd25, 3;\n"
    "  add.s64   %rd26, %rd2, %rd86;\n"
    "  ld.global.nc.f32   %f75, [%rd26+4];\n"
    "  setp.leu.f32   %p33, %f75, 0f00000000;\n"
    "  mov.f32   %f447, %f491;\n"
    "  @%p33 bra   $L__BB4_48;\n"
    "  setp.lt.u32   %p34, %r33, 65;\n"
    "  ld.global.nc.f32   %f295, [%rd26];\n"
    "  sub.f32   %f283, %f295, %f405;\n"
    "  mov.f32   %f284, 0fC2B00000;\n"
    "  max.f32 %f282, %f283, %f284;\n"
    "  mul.f32   %f286, %f282, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f285, %f286;\n"
    "  mul.lo.s64   %rd87, %rd25, %rd10;\n"
    "  add.s64   %rd88, %rd87, %rd11;\n"
    "  shl.b64   %rd89, %rd88, 2;\n"
    "  add.s64   %rd27, %rd1, %rd89;\n"
    "  ld.global.nc.f32   %f288, [%rd27];\n"
    "  fma.rn.f32 %f492, %f288, %f285, %f492;\n"
    "  ld.global.nc.f32   %f292, [%rd27+128];\n"
    "  fma.rn.f32 %f455, %f292, %f285, %f455;\n"
    "  @%p34 bra   $L__BB4_46;\n"
    "  ld.global.nc.f32   %f297, [%rd27+256];\n"
    "  fma.rn.f32 %f456, %f297, %f285, %f456;\n"
    "$L__BB4_46:\n"
    "  fma.rn.f32   %f447, %f75, %f285, %f491;\n"
    "  setp.lt.u32   %p35, %r33, 97;\n"
    "  @%p35 bra   $L__BB4_48;\n"
    "  fma.rn.f32   %f447, %f75, %f285, %f491;\n"
    "  ld.global.nc.f32   %f301, [%rd27+384];\n"
    "  fma.rn.f32 %f495, %f301, %f285, %f495;\n"
    "$L__BB4_48:\n"
    "  ld.global.nc.f32   %f88, [%rd26+12];\n"
    "  setp.leu.f32   %p36, %f88, 0f00000000;\n"
    "  mov.f32   %f453, %f447;\n"
    "  @%p36 bra   $L__BB4_53;\n"
    "  setp.lt.u32   %p37, %r33, 65;\n"
    "  ld.global.nc.f32   %f317, [%rd26+8];\n"
    "  sub.f32   %f305, %f317, %f405;\n"
    "  mov.f32   %f306, 0fC2B00000;\n"
    "  max.f32 %f304, %f305, %f306;\n"
    "  mul.f32   %f308, %f304, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f307, %f308;\n"
    "  add.s32   %r52, %r84, 1;\n"
    "  cvt.u64.u32   %rd90, %r52;\n"
    "  add.s64   %rd91, %rd9, %rd90;\n"
    "  mul.lo.s64   %rd92, %rd91, %rd10;\n"
    "  add.s64   %rd93, %rd92, %rd11;\n"
    "  shl.b64   %rd94, %rd93, 2;\n"
    "  add.s64   %rd28, %rd1, %rd94;\n"
    "  ld.global.nc.f32   %f310, [%rd28];\n"
    "  fma.rn.f32 %f492, %f310, %f307, %f492;\n"
    "  ld.global.nc.f32   %f314, [%rd28+128];\n"
    "  fma.rn.f32 %f455, %f314, %f307, %f455;\n"
    "  @%p37 bra   $L__BB4_51;\n"
    "  ld.global.nc.f32   %f319, [%rd28+256];\n"
    "  fma.rn.f32 %f456, %f319, %f307, %f456;\n"
    "$L__BB4_51:\n"
    "  fma.rn.f32   %f453, %f88, %f307, %f447;\n"
    "  setp.lt.u32   %p38, %r33, 97;\n"
    "  @%p38 bra   $L__BB4_53;\n"
    "  fma.rn.f32   %f453, %f88, %f307, %f447;\n"
    "  ld.global.nc.f32   %f323, [%rd28+384];\n"
    "  fma.rn.f32 %f495, %f323, %f307, %f495;\n"
    "$L__BB4_53:\n"
    "  ld.global.nc.f32   %f101, [%rd26+20];\n"
    "  setp.leu.f32   %p39, %f101, 0f00000000;\n"
    "  mov.f32   %f491, %f453;\n"
    "  @%p39 bra   $L__BB4_58;\n"
    "  setp.lt.u32   %p40, %r33, 65;\n"
    "  ld.global.nc.f32   %f339, [%rd26+16];\n"
    "  sub.f32   %f327, %f339, %f405;\n"
    "  mov.f32   %f328, 0fC2B00000;\n"
    "  max.f32 %f326, %f327, %f328;\n"
    "  mul.f32   %f330, %f326, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f329, %f330;\n"
    "  add.s32   %r53, %r84, 2;\n"
    "  cvt.u64.u32   %rd95, %r53;\n"
    "  add.s64   %rd96, %rd9, %rd95;\n"
    "  mul.lo.s64   %rd97, %rd96, %rd10;\n"
    "  add.s64   %rd98, %rd97, %rd11;\n"
    "  shl.b64   %rd99, %rd98, 2;\n"
    "  add.s64   %rd29, %rd1, %rd99;\n"
    "  ld.global.nc.f32   %f332, [%rd29];\n"
    "  fma.rn.f32 %f492, %f332, %f329, %f492;\n"
    "  ld.global.nc.f32   %f336, [%rd29+128];\n"
    "  fma.rn.f32 %f455, %f336, %f329, %f455;\n"
    "  @%p40 bra   $L__BB4_56;\n"
    "  ld.global.nc.f32   %f341, [%rd29+256];\n"
    "  fma.rn.f32 %f456, %f341, %f329, %f456;\n"
    "$L__BB4_56:\n"
    "  fma.rn.f32   %f491, %f101, %f329, %f453;\n"
    "  setp.lt.u32   %p41, %r33, 97;\n"
    "  @%p41 bra   $L__BB4_58;\n"
    "  fma.rn.f32   %f491, %f101, %f329, %f453;\n"
    "  ld.global.nc.f32   %f345, [%rd29+384];\n"
    "  fma.rn.f32 %f495, %f345, %f329, %f495;\n"
    "$L__BB4_58:\n"
    "  ld.global.nc.f32   %f114, [%rd26+28];\n"
    "  setp.leu.f32   %p42, %f114, 0f00000000;\n"
    "  @%p42 bra   $L__BB4_63;\n"
    "  setp.lt.u32   %p43, %r33, 65;\n"
    "  ld.global.nc.f32   %f361, [%rd26+24];\n"
    "  sub.f32   %f349, %f361, %f405;\n"
    "  mov.f32   %f350, 0fC2B00000;\n"
    "  max.f32 %f348, %f349, %f350;\n"
    "  mul.f32   %f352, %f348, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f351, %f352;\n"
    "  fma.rn.f32   %f491, %f114, %f351, %f491;\n"
    "  add.s32   %r54, %r84, 3;\n"
    "  cvt.u64.u32   %rd100, %r54;\n"
    "  add.s64   %rd101, %rd9, %rd100;\n"
    "  mul.lo.s64   %rd102, %rd101, %rd10;\n"
    "  add.s64   %rd103, %rd102, %rd11;\n"
    "  shl.b64   %rd104, %rd103, 2;\n"
    "  add.s64   %rd30, %rd1, %rd104;\n"
    "  ld.global.nc.f32   %f354, [%rd30];\n"
    "  fma.rn.f32 %f492, %f354, %f351, %f492;\n"
    "  ld.global.nc.f32   %f358, [%rd30+128];\n"
    "  fma.rn.f32 %f455, %f358, %f351, %f455;\n"
    "  @%p43 bra   $L__BB4_61;\n"
    "  ld.global.nc.f32   %f363, [%rd30+256];\n"
    "  fma.rn.f32 %f456, %f363, %f351, %f456;\n"
    "$L__BB4_61:\n"
    "  setp.lt.u32   %p44, %r33, 97;\n"
    "  @%p44 bra   $L__BB4_63;\n"
    "  ld.global.nc.f32   %f367, [%rd30+384];\n"
    "  fma.rn.f32 %f495, %f367, %f351, %f495;\n"
    "$L__BB4_63:\n"
    "  add.s32   %r84, %r84, 4;\n"
    "  add.s32   %r83, %r83, -4;\n"
    "  setp.ne.s32   %p45, %r83, 0;\n"
    "  @%p45 bra   $L__BB4_43;\n"
    "$L__BB4_64:\n"
    "  ld.param.u32   %r71, [mxfp4_sink_attn_reduce_param_7];\n"
    "  and.b32    %r70, %r71, 3;\n"
    "  setp.eq.s32   %p46, %r70, 0;\n"
    "  @%p46 bra   $L__BB4_72;\n"
    "  ld.param.u32   %r73, [mxfp4_sink_attn_reduce_param_7];\n"
    "  and.b32    %r85, %r73, 3;\n"
    "  cvt.u64.u32   %rd105, %r84;\n"
    "  add.s64   %rd106, %rd9, %rd105;\n"
    "  shl.b64   %rd107, %rd106, 3;\n"
    "  add.s64   %rd108, %rd2, %rd107;\n"
    "  add.s64   %rd125, %rd108, 4;\n"
    "  mul.lo.s64   %rd109, %rd106, %rd10;\n"
    "  add.s64   %rd110, %rd109, %rd11;\n"
    "  shl.b64   %rd111, %rd110, 2;\n"
    "  add.s64   %rd112, %rd1, %rd111;\n"
    "  add.s64   %rd124, %rd112, 256;\n"
    "  shl.b64   %rd33, %rd10, 2;\n"
    "$L__BB4_66:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.f32   %f142, [%rd125];\n"
    "  setp.leu.f32   %p47, %f142, 0f00000000;\n"
    "  @%p47 bra   $L__BB4_71;\n"
    "  setp.lt.u32   %p48, %r33, 65;\n"
    "  ld.global.nc.f32   %f383, [%rd125+-4];\n"
    "  sub.f32   %f371, %f383, %f405;\n"
    "  mov.f32   %f372, 0fC2B00000;\n"
    "  max.f32 %f370, %f371, %f372;\n"
    "  mul.f32   %f374, %f370, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f373, %f374;\n"
    "  fma.rn.f32   %f491, %f142, %f373, %f491;\n"
    "  add.s64   %rd36, %rd124, -256;\n"
    "  ld.global.nc.f32   %f376, [%rd124+-256];\n"
    "  fma.rn.f32 %f492, %f376, %f373, %f492;\n"
    "  ld.global.nc.f32   %f380, [%rd124+-128];\n"
    "  fma.rn.f32 %f455, %f380, %f373, %f455;\n"
    "  @%p48 bra   $L__BB4_69;\n"
    "  ld.global.nc.f32   %f385, [%rd36+256];\n"
    "  fma.rn.f32 %f456, %f385, %f373, %f456;\n"
    "$L__BB4_69:\n"
    "  setp.lt.u32   %p49, %r33, 97;\n"
    "  @%p49 bra   $L__BB4_71;\n"
    "  ld.global.nc.f32   %f389, [%rd36+384];\n"
    "  fma.rn.f32 %f495, %f389, %f373, %f495;\n"
    "$L__BB4_71:\n"
    "  add.s64   %rd125, %rd125, 8;\n"
    "  add.s64   %rd124, %rd124, %rd33;\n"
    "  add.s32   %r85, %r85, -1;\n"
    "  setp.ne.s32   %p50, %r85, 0;\n"
    "  @%p50 bra   $L__BB4_66;\n"
    "  bra.uni   $L__BB4_72;\n"
    "$L__BB4_20:\n"
    "  setp.lt.u32   %p18, %r14, 3;\n"
    "  mov.f32   %f455, 0f00000000;\n"
    "  mov.u32   %r80, 0;\n"
    "  mov.f32   %f495, %f455;\n"
    "  mov.f32   %f492, %f455;\n"
    "  @%p18 bra   $L__BB4_35;\n"
    "  ld.param.u32   %r63, [mxfp4_sink_attn_reduce_param_7];\n"
    "  sub.s32   %r79, %r63, %r81;\n"
    "  mov.f32   %f495, 0f00000000;\n"
    "  mov.u32   %r80, 0;\n"
    "  mov.f32   %f492, %f495;\n"
    "$L__BB4_22:\n"
    "  cvt.u64.u32   %rd58, %r80;\n"
    "  add.s64   %rd12, %rd9, %rd58;\n"
    "  shl.b64   %rd59, %rd12, 3;\n"
    "  add.s64   %rd13, %rd2, %rd59;\n"
    "  ld.global.nc.f32   %f21, [%rd13+4];\n"
    "  setp.leu.f32   %p19, %f21, 0f00000000;\n"
    "  @%p19 bra   $L__BB4_25;\n"
    "  setp.lt.u32   %p20, %r33, 97;\n"
    "  ld.global.nc.f32   %f208, [%rd13];\n"
    "  sub.f32   %f200, %f208, %f405;\n"
    "  mov.f32   %f201, 0fC2B00000;\n"
    "  max.f32 %f199, %f200, %f201;\n"
    "  mul.f32   %f203, %f199, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f202, %f203;\n"
    "  fma.rn.f32   %f491, %f21, %f202, %f491;\n"
    "  mul.lo.s64   %rd60, %rd12, %rd10;\n"
    "  add.s64   %rd61, %rd60, %rd11;\n"
    "  shl.b64   %rd62, %rd61, 2;\n"
    "  add.s64   %rd14, %rd1, %rd62;\n"
    "  ld.global.nc.f32   %f205, [%rd14];\n"
    "  fma.rn.f32 %f492, %f205, %f202, %f492;\n"
    "  @%p20 bra   $L__BB4_25;\n"
    "  ld.global.nc.f32   %f210, [%rd14+384];\n"
    "  fma.rn.f32 %f495, %f210, %f202, %f495;\n"
    "$L__BB4_25:\n"
    "  ld.global.nc.f32   %f29, [%rd13+12];\n"
    "  setp.leu.f32   %p21, %f29, 0f00000000;\n"
    "  @%p21 bra   $L__BB4_28;\n"
    "  setp.lt.u32   %p22, %r33, 97;\n"
    "  ld.global.nc.f32   %f222, [%rd13+8];\n"
    "  sub.f32   %f214, %f222, %f405;\n"
    "  mov.f32   %f215, 0fC2B00000;\n"
    "  max.f32 %f213, %f214, %f215;\n"
    "  mul.f32   %f217, %f213, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f216, %f217;\n"
    "  fma.rn.f32   %f491, %f29, %f216, %f491;\n"
    "  add.s32   %r47, %r80, 1;\n"
    "  cvt.u64.u32   %rd63, %r47;\n"
    "  add.s64   %rd64, %rd9, %rd63;\n"
    "  mul.lo.s64   %rd65, %rd64, %rd10;\n"
    "  add.s64   %rd66, %rd65, %rd11;\n"
    "  shl.b64   %rd67, %rd66, 2;\n"
    "  add.s64   %rd15, %rd1, %rd67;\n"
    "  ld.global.nc.f32   %f219, [%rd15];\n"
    "  fma.rn.f32 %f492, %f219, %f216, %f492;\n"
    "  @%p22 bra   $L__BB4_28;\n"
    "  ld.global.nc.f32   %f224, [%rd15+384];\n"
    "  fma.rn.f32 %f495, %f224, %f216, %f495;\n"
    "$L__BB4_28:\n"
    "  ld.global.nc.f32   %f37, [%rd13+20];\n"
    "  setp.leu.f32   %p23, %f37, 0f00000000;\n"
    "  @%p23 bra   $L__BB4_31;\n"
    "  setp.lt.u32   %p24, %r33, 97;\n"
    "  ld.global.nc.f32   %f236, [%rd13+16];\n"
    "  sub.f32   %f228, %f236, %f405;\n"
    "  mov.f32   %f229, 0fC2B00000;\n"
    "  max.f32 %f227, %f228, %f229;\n"
    "  mul.f32   %f231, %f227, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f230, %f231;\n"
    "  fma.rn.f32   %f491, %f37, %f230, %f491;\n"
    "  add.s32   %r48, %r80, 2;\n"
    "  cvt.u64.u32   %rd68, %r48;\n"
    "  add.s64   %rd69, %rd9, %rd68;\n"
    "  mul.lo.s64   %rd70, %rd69, %rd10;\n"
    "  add.s64   %rd71, %rd70, %rd11;\n"
    "  shl.b64   %rd72, %rd71, 2;\n"
    "  add.s64   %rd16, %rd1, %rd72;\n"
    "  ld.global.nc.f32   %f233, [%rd16];\n"
    "  fma.rn.f32 %f492, %f233, %f230, %f492;\n"
    "  @%p24 bra   $L__BB4_31;\n"
    "  ld.global.nc.f32   %f238, [%rd16+384];\n"
    "  fma.rn.f32 %f495, %f238, %f230, %f495;\n"
    "$L__BB4_31:\n"
    "  ld.global.nc.f32   %f45, [%rd13+28];\n"
    "  setp.leu.f32   %p25, %f45, 0f00000000;\n"
    "  @%p25 bra   $L__BB4_34;\n"
    "  setp.lt.u32   %p26, %r33, 97;\n"
    "  ld.global.nc.f32   %f250, [%rd13+24];\n"
    "  sub.f32   %f242, %f250, %f405;\n"
    "  mov.f32   %f243, 0fC2B00000;\n"
    "  max.f32 %f241, %f242, %f243;\n"
    "  mul.f32   %f245, %f241, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f244, %f245;\n"
    "  fma.rn.f32   %f491, %f45, %f244, %f491;\n"
    "  add.s32   %r49, %r80, 3;\n"
    "  cvt.u64.u32   %rd73, %r49;\n"
    "  add.s64   %rd74, %rd9, %rd73;\n"
    "  mul.lo.s64   %rd75, %rd74, %rd10;\n"
    "  add.s64   %rd76, %rd75, %rd11;\n"
    "  shl.b64   %rd77, %rd76, 2;\n"
    "  add.s64   %rd17, %rd1, %rd77;\n"
    "  ld.global.nc.f32   %f247, [%rd17];\n"
    "  fma.rn.f32 %f492, %f247, %f244, %f492;\n"
    "  @%p26 bra   $L__BB4_34;\n"
    "  ld.global.nc.f32   %f252, [%rd17+384];\n"
    "  fma.rn.f32 %f495, %f252, %f244, %f495;\n"
    "$L__BB4_34:\n"
    "  add.s32   %r80, %r80, 4;\n"
    "  add.s32   %r79, %r79, -4;\n"
    "  setp.ne.s32   %p27, %r79, 0;\n"
    "  @%p27 bra   $L__BB4_22;\n"
    "$L__BB4_35:\n"
    "  setp.eq.s32   %p28, %r81, 0;\n"
    "  mov.f32   %f456, %f455;\n"
    "  @%p28 bra   $L__BB4_72;\n"
    "  cvt.u64.u32   %rd78, %r80;\n"
    "  add.s64   %rd79, %rd9, %rd78;\n"
    "  mul.lo.s64   %rd80, %rd79, %rd10;\n"
    "  add.s64   %rd81, %rd80, %rd11;\n"
    "  shl.b64   %rd82, %rd81, 2;\n"
    "  add.s64   %rd123, %rd1, %rd82;\n"
    "  shl.b64   %rd19, %rd10, 2;\n"
    "  shl.b64   %rd83, %rd79, 3;\n"
    "  add.s64   %rd84, %rd2, %rd83;\n"
    "  add.s64   %rd122, %rd84, 4;\n"
    "$L__BB4_37:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.f32   %f62, [%rd122];\n"
    "  setp.leu.f32   %p29, %f62, 0f00000000;\n"
    "  @%p29 bra   $L__BB4_40;\n"
    "  setp.lt.u32   %p30, %r33, 97;\n"
    "  ld.global.nc.f32   %f266, [%rd122+-4];\n"
    "  sub.f32   %f258, %f266, %f405;\n"
    "  mov.f32   %f259, 0fC2B00000;\n"
    "  max.f32 %f257, %f258, %f259;\n"
    "  mul.f32   %f261, %f257, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f260, %f261;\n"
    "  fma.rn.f32   %f491, %f62, %f260, %f491;\n"
    "  ld.global.nc.f32   %f263, [%rd123];\n"
    "  fma.rn.f32 %f492, %f263, %f260, %f492;\n"
    "  @%p30 bra   $L__BB4_40;\n"
    "  ld.global.nc.f32   %f268, [%rd123+384];\n"
    "  fma.rn.f32 %f495, %f268, %f260, %f495;\n"
    "$L__BB4_40:\n"
    "  add.s64   %rd123, %rd123, %rd19;\n"
    "  add.s64   %rd122, %rd122, 8;\n"
    "  add.s32   %r81, %r81, -1;\n"
    "  setp.eq.s32   %p31, %r81, 0;\n"
    "  mov.f32   %f456, %f455;\n"
    "  @%p31 bra   $L__BB4_72;\n"
    "  bra.uni   $L__BB4_37;\n"
    "$L__BB4_72:\n"
    "  mov.f32   %f496, 0f00000000;\n"
    "  setp.leu.f32   %p51, %f491, 0f00000000;\n"
    "  @%p51 bra   $L__BB4_74;\n"
    "  rcp.rn.f32   %f496, %f491;\n"
    "$L__BB4_74:\n"
    "  ld.param.u64   %rd119, [mxfp4_sink_attn_reduce_param_3];\n"
    "  cvt.u64.u32   %rd113, %r33;\n"
    "  mul.lo.s64   %rd114, %rd3, %rd113;\n"
    "  mul.f32   %f393, %f492, %f496;\n"
    "  cvt.rn.bf16.f32 %rs2, %f393;\n"
    "  cvt.u64.u32   %rd115, %r37;\n"
    "  add.s64   %rd116, %rd114, %rd115;\n"
    "  cvta.to.global.u64   %rd117, %rd119;\n"
    "  shl.b64   %rd118, %rd116, 1;\n"
    "  add.s64   %rd39, %rd117, %rd118;\n"
    "  st.global.u16   [%rd39], %rs2;\n"
    "  setp.lt.u32   %p52, %r33, 33;\n"
    "  @%p52 bra   $L__BB4_76;\n"
    "  mul.f32   %f394, %f455, %f496;\n"
    "  cvt.rn.bf16.f32 %rs3, %f394;\n"
    "  st.global.u16   [%rd39+64], %rs3;\n"
    "$L__BB4_76:\n"
    "  setp.lt.u32   %p53, %r33, 65;\n"
    "  @%p53 bra   $L__BB4_78;\n"
    "  mul.f32   %f395, %f456, %f496;\n"
    "  cvt.rn.bf16.f32 %rs4, %f395;\n"
    "  st.global.u16   [%rd39+128], %rs4;\n"
    "$L__BB4_78:\n"
    "  setp.lt.u32   %p54, %r33, 97;\n"
    "  @%p54 bra   $L__BB4_80;\n"
    "  mul.f32   %f396, %f495, %f496;\n"
    "  cvt.rn.bf16.f32 %rs5, %f396;\n"
    "  st.global.u16   [%rd39+192], %rs5;\n"
    "$L__BB4_80:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_moe_route_group(\n"
    "  .param .u64 mxfp4_moe_route_group_param_0,\n"
    "  .param .u64 mxfp4_moe_route_group_param_1,\n"
    "  .param .u64 mxfp4_moe_route_group_param_2,\n"
    "  .param .u64 mxfp4_moe_route_group_param_3,\n"
    "  .param .u64 mxfp4_moe_route_group_param_4,\n"
    "  .param .u64 mxfp4_moe_route_group_param_5,\n"
    "  .param .u64 mxfp4_moe_route_group_param_6,\n"
    "  .param .u64 mxfp4_moe_route_group_param_7,\n"
    "  .param .u64 mxfp4_moe_route_group_param_8,\n"
    "  .param .u64 mxfp4_moe_route_group_param_9,\n"
    "  .param .u32 mxfp4_moe_route_group_param_10,\n"
    "  .param .u32 mxfp4_moe_route_group_param_11,\n"
    "  .param .u32 mxfp4_moe_route_group_param_12,\n"
    "  .param .u32 mxfp4_moe_route_group_param_13,\n"
    "  .param .u32 mxfp4_moe_route_group_param_14\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<217>;\n"
    "  .reg .b16   %rs<70>;\n"
    "  .reg .f32   %f<162>;\n"
    "  .reg .b32   %r<542>;\n"
    "  .reg .b64   %rd<91>;\n"
    "  .shared .align 4 .b8 _ZZ21mxfp4_moe_route_groupE5s_cnt[1024];\n"
    "  .shared .align 4 .b8 _ZZ21mxfp4_moe_route_groupE5s_cur[1024];\n"
    "  ld.param.u64   %rd30, [mxfp4_moe_route_group_param_0];\n"
    "  ld.param.u64   %rd31, [mxfp4_moe_route_group_param_1];\n"
    "  ld.param.u64   %rd32, [mxfp4_moe_route_group_param_2];\n"
    "  ld.param.u32   %r160, [mxfp4_moe_route_group_param_10];\n"
    "  ld.param.u32   %r161, [mxfp4_moe_route_group_param_11];\n"
    "  ld.param.u32   %r162, [mxfp4_moe_route_group_param_12];\n"
    "  cvta.to.global.u64   %rd1, %rd30;\n"
    "  cvta.to.global.u64   %rd2, %rd32;\n"
    "  cvta.to.global.u64   %rd3, %rd31;\n"
    "  mov.u32 %r541, %tid.x;\n"
    "  setp.gt.u32   %p1, %r541, 255;\n"
    "  @%p1 bra   $L__BB5_2;\n"
    "  shl.b32   %r166, %r541, 2;\n"
    "  mov.u32   %r167, _ZZ21mxfp4_moe_route_groupE5s_cnt;\n"
    "  add.s32   %r168, %r167, %r166;\n"
    "  mov.u32   %r169, 0;\n"
    "  st.shared.u32   [%r168], %r169;\n"
    "  mov.u32   %r170, _ZZ21mxfp4_moe_route_groupE5s_cur;\n"
    "  add.s32   %r171, %r170, %r166;\n"
    "  st.shared.u32   [%r171], %r169;\n"
    "$L__BB5_2:\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p2, %r541, %r160;\n"
    "  @%p2 bra   $L__BB5_164;\n"
    "  cvt.u64.u32   %rd4, %r161;\n"
    "  cvt.u64.u32   %rd5, %r162;\n"
    "  add.s32   %r2, %r161, -1;\n"
    "  add.s32   %r3, %r162, -1;\n"
    "  and.b32    %r4, %r161, 3;\n"
    "  sub.s32   %r5, %r161, %r4;\n"
    "  and.b32    %r6, %r162, 3;\n"
    "  sub.s32   %r7, %r162, %r6;\n"
    "  mov.u32   %r469, %r541;\n"
    "$L__BB5_4:\n"
    "  cvt.u64.u32   %rd6, %r469;\n"
    "  mul.lo.s64   %rd7, %rd6, %rd4;\n"
    "  setp.eq.s32   %p3, %r162, 0;\n"
    "  mov.f32   %f157, 0fFF7FFFFF;\n"
    "  @%p3 bra   $L__BB5_147;\n"
    "  mov.u32   %r470, 0;\n"
    "  mov.f32   %f157, 0fFF7FFFFF;\n"
    "  mov.u32   %r525, %r470;\n"
    "  mov.u32   %r524, %r470;\n"
    "  mov.u32   %r523, %r470;\n"
    "  mov.u32   %r522, %r470;\n"
    "  mov.u32   %r521, %r470;\n"
    "  mov.u32   %r520, %r470;\n"
    "  mov.u32   %r519, %r470;\n"
    "  mov.u32   %r518, %r470;\n"
    "$L__BB5_6:\n"
    "  mov.u32   %r483, 0;\n"
    "  mov.f32   %f139, 0fFF7FFFFF;\n"
    "  setp.eq.s32   %p4, %r161, 0;\n"
    "  @%p4 bra   $L__BB5_132;\n"
    "  ld.param.u32   %r319, [mxfp4_moe_route_group_param_14];\n"
    "  setp.eq.s32   %p5, %r319, 0;\n"
    "  @%p5 bra   $L__BB5_70;\n"
    "  setp.lt.u32   %p6, %r2, 3;\n"
    "  mov.f32   %f139, 0fFF7FFFFF;\n"
    "  mov.u32   %r491, 0;\n"
    "  mov.u16   %rs55, 0;\n"
    "  mov.u32   %r483, %r491;\n"
    "  @%p6 bra   $L__BB5_43;\n"
    "  mov.f32   %f139, 0fFF7FFFFF;\n"
    "  mov.u32   %r491, 0;\n"
    "  mov.u16   %rs55, 0;\n"
    "  mov.u32   %r481, %r5;\n"
    "$L__BB5_10:\n"
    "  shr.u32   %r21, %r491, 5;\n"
    "  setp.gt.s32   %p7, %r21, 1;\n"
    "  @%p7 bra   $L__BB5_13;\n"
    "  shr.u32   %r335, %r491, 5;\n"
    "  setp.eq.s32   %p10, %r335, 0;\n"
    "  mov.u32   %r482, %r520;\n"
    "  @%p10 bra   $L__BB5_16;\n"
    "  shr.u32   %r336, %r491, 5;\n"
    "  setp.eq.s32   %p11, %r336, 1;\n"
    "  mov.u32   %r482, %r519;\n"
    "  @%p11 bra   $L__BB5_16;\n"
    "  bra.uni   $L__BB5_15;\n"
    "$L__BB5_13:\n"
    "  shr.u32   %r332, %r491, 5;\n"
    "  setp.eq.s32   %p8, %r332, 2;\n"
    "  mov.u32   %r482, %r518;\n"
    "  @%p8 bra   $L__BB5_16;\n"
    "  shr.u32   %r333, %r491, 5;\n"
    "  setp.ne.s32   %p9, %r333, 3;\n"
    "  mov.u32   %r482, %r521;\n"
    "  @%p9 bra   $L__BB5_15;\n"
    "  bra.uni   $L__BB5_16;\n"
    "$L__BB5_15:\n"
    "  shr.u32   %r334, %r491, 5;\n"
    "  setp.eq.s32   %p12, %r334, 4;\n"
    "  setp.eq.s32   %p13, %r334, 6;\n"
    "  selp.b32   %r187, %r524, %r525, %p13;\n"
    "  setp.eq.s32   %p14, %r334, 5;\n"
    "  selp.b32   %r188, %r523, %r187, %p14;\n"
    "  selp.b32   %r482, %r522, %r188, %p12;\n"
    "$L__BB5_16:\n"
    "  and.b32    %r189, %r491, 28;\n"
    "  mov.u32   %r190, 1;\n"
    "  shl.b32   %r191, %r190, %r189;\n"
    "  and.b32    %r192, %r482, %r191;\n"
    "  setp.ne.s32   %p15, %r192, 0;\n"
    "  cvt.u64.u32   %rd33, %r491;\n"
    "  add.s64   %rd34, %rd7, %rd33;\n"
    "  shl.b64   %rd35, %rd34, 2;\n"
    "  add.s64   %rd9, %rd1, %rd35;\n"
    "  @%p15 bra   $L__BB5_18;\n"
    "  ld.global.nc.f32   %f53, [%rd9];\n"
    "  setp.gt.f32   %p16, %f53, %f139;\n"
    "  and.b16    %rs31, %rs55, 255;\n"
    "  setp.eq.s16   %p17, %rs31, 0;\n"
    "  or.pred    %p18, %p17, %p16;\n"
    "  selp.f32   %f139, %f53, %f139, %p18;\n"
    "  selp.b32   %r483, %r491, %r483, %p18;\n"
    "  selp.b16   %rs55, 1, %rs55, %p18;\n"
    "$L__BB5_18:\n"
    "  add.s32   %r26, %r491, 1;\n"
    "  shr.u32   %r27, %r26, 5;\n"
    "  setp.gt.s32   %p19, %r27, 1;\n"
    "  @%p19 bra   $L__BB5_21;\n"
    "  add.s32   %r344, %r491, 1;\n"
    "  shr.u32   %r343, %r344, 5;\n"
    "  setp.eq.s32   %p22, %r343, 0;\n"
    "  mov.u32   %r484, %r520;\n"
    "  @%p22 bra   $L__BB5_24;\n"
    "  add.s32   %r346, %r491, 1;\n"
    "  shr.u32   %r345, %r346, 5;\n"
    "  setp.eq.s32   %p23, %r345, 1;\n"
    "  mov.u32   %r484, %r519;\n"
    "  @%p23 bra   $L__BB5_24;\n"
    "  bra.uni   $L__BB5_23;\n"
    "$L__BB5_21:\n"
    "  add.s32   %r338, %r491, 1;\n"
    "  shr.u32   %r337, %r338, 5;\n"
    "  setp.eq.s32   %p20, %r337, 2;\n"
    "  mov.u32   %r484, %r518;\n"
    "  @%p20 bra   $L__BB5_24;\n"
    "  add.s32   %r340, %r491, 1;\n"
    "  shr.u32   %r339, %r340, 5;\n"
    "  setp.ne.s32   %p21, %r339, 3;\n"
    "  mov.u32   %r484, %r521;\n"
    "  @%p21 bra   $L__BB5_23;\n"
    "  bra.uni   $L__BB5_24;\n"
    "$L__BB5_23:\n"
    "  add.s32   %r342, %r491, 1;\n"
    "  shr.u32   %r341, %r342, 5;\n"
    "  setp.eq.s32   %p24, %r341, 4;\n"
    "  setp.eq.s32   %p25, %r341, 6;\n"
    "  selp.b32   %r193, %r524, %r525, %p25;\n"
    "  setp.eq.s32   %p26, %r341, 5;\n"
    "  selp.b32   %r194, %r523, %r193, %p26;\n"
    "  selp.b32   %r484, %r522, %r194, %p24;\n"
    "$L__BB5_24:\n"
    "  add.s32   %r320, %r491, 1;\n"
    "  and.b32    %r195, %r320, 29;\n"
    "  mov.u32   %r196, 1;\n"
    "  shl.b32   %r197, %r196, %r195;\n"
    "  and.b32    %r198, %r484, %r197;\n"
    "  setp.ne.s32   %p27, %r198, 0;\n"
    "  @%p27 bra   $L__BB5_26;\n"
    "  add.s32   %r321, %r491, 1;\n"
    "  ld.global.nc.f32   %f54, [%rd9+4];\n"
    "  setp.gt.f32   %p28, %f54, %f139;\n"
    "  and.b16    %rs32, %rs55, 255;\n"
    "  setp.eq.s16   %p29, %rs32, 0;\n"
    "  or.pred    %p30, %p29, %p28;\n"
    "  selp.f32   %f139, %f54, %f139, %p30;\n"
    "  selp.b32   %r483, %r321, %r483, %p30;\n"
    "  selp.b16   %rs55, 1, %rs55, %p30;\n"
    "$L__BB5_26:\n"
    "  add.s32   %r32, %r491, 2;\n"
    "  shr.u32   %r33, %r32, 5;\n"
    "  setp.gt.s32   %p31, %r33, 1;\n"
    "  @%p31 bra   $L__BB5_29;\n"
    "  add.s32   %r354, %r491, 2;\n"
    "  shr.u32   %r353, %r354, 5;\n"
    "  setp.eq.s32   %p34, %r353, 0;\n"
    "  mov.u32   %r486, %r520;\n"
    "  @%p34 bra   $L__BB5_32;\n"
    "  add.s32   %r356, %r491, 2;\n"
    "  shr.u32   %r355, %r356, 5;\n"
    "  setp.eq.s32   %p35, %r355, 1;\n"
    "  mov.u32   %r486, %r519;\n"
    "  @%p35 bra   $L__BB5_32;\n"
    "  bra.uni   $L__BB5_31;\n"
    "$L__BB5_29:\n"
    "  add.s32   %r348, %r491, 2;\n"
    "  shr.u32   %r347, %r348, 5;\n"
    "  setp.eq.s32   %p32, %r347, 2;\n"
    "  mov.u32   %r486, %r518;\n"
    "  @%p32 bra   $L__BB5_32;\n"
    "  add.s32   %r350, %r491, 2;\n"
    "  shr.u32   %r349, %r350, 5;\n"
    "  setp.ne.s32   %p33, %r349, 3;\n"
    "  mov.u32   %r486, %r521;\n"
    "  @%p33 bra   $L__BB5_31;\n"
    "  bra.uni   $L__BB5_32;\n"
    "$L__BB5_31:\n"
    "  add.s32   %r352, %r491, 2;\n"
    "  shr.u32   %r351, %r352, 5;\n"
    "  setp.eq.s32   %p36, %r351, 4;\n"
    "  setp.eq.s32   %p37, %r351, 6;\n"
    "  selp.b32   %r199, %r524, %r525, %p37;\n"
    "  setp.eq.s32   %p38, %r351, 5;\n"
    "  selp.b32   %r200, %r523, %r199, %p38;\n"
    "  selp.b32   %r486, %r522, %r200, %p36;\n"
    "$L__BB5_32:\n"
    "  add.s32   %r322, %r491, 2;\n"
    "  and.b32    %r201, %r322, 30;\n"
    "  mov.u32   %r202, 1;\n"
    "  shl.b32   %r203, %r202, %r201;\n"
    "  and.b32    %r204, %r486, %r203;\n"
    "  setp.ne.s32   %p39, %r204, 0;\n"
    "  @%p39 bra   $L__BB5_34;\n"
    "  add.s32   %r323, %r491, 2;\n"
    "  ld.global.nc.f32   %f55, [%rd9+8];\n"
    "  setp.gt.f32   %p40, %f55, %f139;\n"
    "  and.b16    %rs33, %rs55, 255;\n"
    "  setp.eq.s16   %p41, %rs33, 0;\n"
    "  or.pred    %p42, %p41, %p40;\n"
    "  selp.f32   %f139, %f55, %f139, %p42;\n"
    "  selp.b32   %r483, %r323, %r483, %p42;\n"
    "  selp.b16   %rs55, 1, %rs55, %p42;\n"
    "$L__BB5_34:\n"
    "  add.s32   %r38, %r491, 3;\n"
    "  shr.u32   %r39, %r38, 5;\n"
    "  setp.gt.s32   %p43, %r39, 1;\n"
    "  @%p43 bra   $L__BB5_37;\n"
    "  add.s32   %r364, %r491, 3;\n"
    "  shr.u32   %r363, %r364, 5;\n"
    "  setp.eq.s32   %p46, %r363, 0;\n"
    "  mov.u32   %r488, %r520;\n"
    "  @%p46 bra   $L__BB5_40;\n"
    "  add.s32   %r366, %r491, 3;\n"
    "  shr.u32   %r365, %r366, 5;\n"
    "  setp.eq.s32   %p47, %r365, 1;\n"
    "  mov.u32   %r488, %r519;\n"
    "  @%p47 bra   $L__BB5_40;\n"
    "  bra.uni   $L__BB5_39;\n"
    "$L__BB5_37:\n"
    "  add.s32   %r358, %r491, 3;\n"
    "  shr.u32   %r357, %r358, 5;\n"
    "  setp.eq.s32   %p44, %r357, 2;\n"
    "  mov.u32   %r488, %r518;\n"
    "  @%p44 bra   $L__BB5_40;\n"
    "  add.s32   %r360, %r491, 3;\n"
    "  shr.u32   %r359, %r360, 5;\n"
    "  setp.ne.s32   %p45, %r359, 3;\n"
    "  mov.u32   %r488, %r521;\n"
    "  @%p45 bra   $L__BB5_39;\n"
    "  bra.uni   $L__BB5_40;\n"
    "$L__BB5_39:\n"
    "  add.s32   %r362, %r491, 3;\n"
    "  shr.u32   %r361, %r362, 5;\n"
    "  setp.eq.s32   %p48, %r361, 4;\n"
    "  setp.eq.s32   %p49, %r361, 6;\n"
    "  selp.b32   %r205, %r524, %r525, %p49;\n"
    "  setp.eq.s32   %p50, %r361, 5;\n"
    "  selp.b32   %r206, %r523, %r205, %p50;\n"
    "  selp.b32   %r488, %r522, %r206, %p48;\n"
    "$L__BB5_40:\n"
    "  add.s32   %r324, %r491, 3;\n"
    "  and.b32    %r207, %r324, 31;\n"
    "  mov.u32   %r208, 1;\n"
    "  shl.b32   %r209, %r208, %r207;\n"
    "  and.b32    %r210, %r488, %r209;\n"
    "  setp.ne.s32   %p51, %r210, 0;\n"
    "  @%p51 bra   $L__BB5_42;\n"
    "  add.s32   %r325, %r491, 3;\n"
    "  ld.global.nc.f32   %f56, [%rd9+12];\n"
    "  setp.gt.f32   %p52, %f56, %f139;\n"
    "  and.b16    %rs34, %rs55, 255;\n"
    "  setp.eq.s16   %p53, %rs34, 0;\n"
    "  or.pred    %p54, %p53, %p52;\n"
    "  selp.f32   %f139, %f56, %f139, %p54;\n"
    "  selp.b32   %r483, %r325, %r483, %p54;\n"
    "  selp.b16   %rs55, 1, %rs55, %p54;\n"
    "$L__BB5_42:\n"
    "  add.s32   %r491, %r491, 4;\n"
    "  add.s32   %r481, %r481, -4;\n"
    "  setp.ne.s32   %p55, %r481, 0;\n"
    "  @%p55 bra   $L__BB5_10;\n"
    "$L__BB5_43:\n"
    "  setp.eq.s32   %p56, %r4, 0;\n"
    "  @%p56 bra   $L__BB5_132;\n"
    "  shr.u32   %r49, %r491, 5;\n"
    "  setp.gt.s32   %p57, %r49, 1;\n"
    "  @%p57 bra   $L__BB5_47;\n"
    "  shr.u32   %r370, %r491, 5;\n"
    "  setp.eq.s32   %p60, %r370, 0;\n"
    "  mov.u32   %r493, %r520;\n"
    "  @%p60 bra   $L__BB5_50;\n"
    "  shr.u32   %r371, %r491, 5;\n"
    "  setp.eq.s32   %p61, %r371, 1;\n"
    "  mov.u32   %r493, %r519;\n"
    "  @%p61 bra   $L__BB5_50;\n"
    "  bra.uni   $L__BB5_49;\n"
    "$L__BB5_70:\n"
    "  setp.lt.u32   %p95, %r2, 3;\n"
    "  mov.f32   %f139, 0fFF7FFFFF;\n"
    "  mov.u32   %r510, 0;\n"
    "  mov.u16   %rs63, 0;\n"
    "  mov.u32   %r483, %r510;\n"
    "  @%p95 bra   $L__BB5_105;\n"
    "  mov.f32   %f139, 0fFF7FFFFF;\n"
    "  mov.u32   %r510, 0;\n"
    "  mov.u16   %rs63, 0;\n"
    "  mov.u32   %r500, %r5;\n"
    "$L__BB5_72:\n"
    "  shr.u32   %r68, %r510, 5;\n"
    "  setp.gt.s32   %p96, %r68, 1;\n"
    "  @%p96 bra   $L__BB5_75;\n"
    "  shr.u32   %r400, %r510, 5;\n"
    "  setp.eq.s32   %p99, %r400, 0;\n"
    "  mov.u32   %r501, %r520;\n"
    "  @%p99 bra   $L__BB5_78;\n"
    "  shr.u32   %r401, %r510, 5;\n"
    "  setp.eq.s32   %p100, %r401, 1;\n"
    "  mov.u32   %r501, %r519;\n"
    "  @%p100 bra   $L__BB5_78;\n"
    "  bra.uni   $L__BB5_77;\n"
    "$L__BB5_75:\n"
    "  shr.u32   %r397, %r510, 5;\n"
    "  setp.eq.s32   %p97, %r397, 2;\n"
    "  mov.u32   %r501, %r518;\n"
    "  @%p97 bra   $L__BB5_78;\n"
    "  shr.u32   %r398, %r510, 5;\n"
    "  setp.ne.s32   %p98, %r398, 3;\n"
    "  mov.u32   %r501, %r521;\n"
    "  @%p98 bra   $L__BB5_77;\n"
    "  bra.uni   $L__BB5_78;\n"
    "$L__BB5_77:\n"
    "  shr.u32   %r399, %r510, 5;\n"
    "  setp.eq.s32   %p101, %r399, 4;\n"
    "  setp.eq.s32   %p102, %r399, 6;\n"
    "  selp.b32   %r234, %r524, %r525, %p102;\n"
    "  setp.eq.s32   %p103, %r399, 5;\n"
    "  selp.b32   %r235, %r523, %r234, %p103;\n"
    "  selp.b32   %r501, %r522, %r235, %p101;\n"
    "$L__BB5_78:\n"
    "  and.b32    %r236, %r510, 28;\n"
    "  mov.u32   %r237, 1;\n"
    "  shl.b32   %r238, %r237, %r236;\n"
    "  and.b32    %r239, %r501, %r238;\n"
    "  setp.ne.s32   %p104, %r239, 0;\n"
    "  cvt.u64.u32   %rd39, %r510;\n"
    "  add.s64   %rd40, %rd7, %rd39;\n"
    "  shl.b64   %rd41, %rd40, 1;\n"
    "  add.s64   %rd11, %rd1, %rd41;\n"
    "  @%p104 bra   $L__BB5_80;\n"
    "  ld.global.nc.u16   %rs40, [%rd11];\n"
    "  cvt.u32.u16   %r241, %rs40;\n"
    "  shl.b32   %r240, %r241, 16;\n"
    "  mov.b32 %f63, %r240;\n"
    "  setp.gt.f32   %p105, %f63, %f139;\n"
    "  and.b16    %rs41, %rs63, 255;\n"
    "  setp.eq.s16   %p106, %rs41, 0;\n"
    "  or.pred    %p107, %p106, %p105;\n"
    "  selp.f32   %f139, %f63, %f139, %p107;\n"
    "  selp.b32   %r483, %r510, %r483, %p107;\n"
    "  selp.b16   %rs63, 1, %rs63, %p107;\n"
    "$L__BB5_80:\n"
    "  add.s32   %r73, %r510, 1;\n"
    "  shr.u32   %r74, %r73, 5;\n"
    "  setp.gt.s32   %p108, %r74, 1;\n"
    "  @%p108 bra   $L__BB5_83;\n"
    "  add.s32   %r409, %r510, 1;\n"
    "  shr.u32   %r408, %r409, 5;\n"
    "  setp.eq.s32   %p111, %r408, 0;\n"
    "  mov.u32   %r503, %r520;\n"
    "  @%p111 bra   $L__BB5_86;\n"
    "  add.s32   %r411, %r510, 1;\n"
    "  shr.u32   %r410, %r411, 5;\n"
    "  setp.eq.s32   %p112, %r410, 1;\n"
    "  mov.u32   %r503, %r519;\n"
    "  @%p112 bra   $L__BB5_86;\n"
    "  bra.uni   $L__BB5_85;\n"
    "$L__BB5_83:\n"
    "  add.s32   %r403, %r510, 1;\n"
    "  shr.u32   %r402, %r403, 5;\n"
    "  setp.eq.s32   %p109, %r402, 2;\n"
    "  mov.u32   %r503, %r518;\n"
    "  @%p109 bra   $L__BB5_86;\n"
    "  add.s32   %r405, %r510, 1;\n"
    "  shr.u32   %r404, %r405, 5;\n"
    "  setp.ne.s32   %p110, %r404, 3;\n"
    "  mov.u32   %r503, %r521;\n"
    "  @%p110 bra   $L__BB5_85;\n"
    "  bra.uni   $L__BB5_86;\n"
    "$L__BB5_85:\n"
    "  add.s32   %r407, %r510, 1;\n"
    "  shr.u32   %r406, %r407, 5;\n"
    "  setp.eq.s32   %p113, %r406, 4;\n"
    "  setp.eq.s32   %p114, %r406, 6;\n"
    "  selp.b32   %r242, %r524, %r525, %p114;\n"
    "  setp.eq.s32   %p115, %r406, 5;\n"
    "  selp.b32   %r243, %r523, %r242, %p115;\n"
    "  selp.b32   %r503, %r522, %r243, %p113;\n"
    "$L__BB5_86:\n"
    "  add.s32   %r326, %r510, 1;\n"
    "  and.b32    %r244, %r326, 29;\n"
    "  mov.u32   %r245, 1;\n"
    "  shl.b32   %r246, %r245, %r244;\n"
    "  and.b32    %r247, %r503, %r246;\n"
    "  setp.ne.s32   %p116, %r247, 0;\n"
    "  @%p116 bra   $L__BB5_88;\n"
    "  add.s32   %r327, %r510, 1;\n"
    "  ld.global.nc.u16   %rs42, [%rd11+2];\n"
    "  cvt.u32.u16   %r249, %rs42;\n"
    "  shl.b32   %r248, %r249, 16;\n"
    "  mov.b32 %f64, %r248;\n"
    "  setp.gt.f32   %p117, %f64, %f139;\n"
    "  and.b16    %rs43, %rs63, 255;\n"
    "  setp.eq.s16   %p118, %rs43, 0;\n"
    "  or.pred    %p119, %p118, %p117;\n"
    "  selp.f32   %f139, %f64, %f139, %p119;\n"
    "  selp.b32   %r483, %r327, %r483, %p119;\n"
    "  selp.b16   %rs63, 1, %rs63, %p119;\n"
    "$L__BB5_88:\n"
    "  add.s32   %r79, %r510, 2;\n"
    "  shr.u32   %r80, %r79, 5;\n"
    "  setp.gt.s32   %p120, %r80, 1;\n"
    "  @%p120 bra   $L__BB5_91;\n"
    "  add.s32   %r419, %r510, 2;\n"
    "  shr.u32   %r418, %r419, 5;\n"
    "  setp.eq.s32   %p123, %r418, 0;\n"
    "  mov.u32   %r505, %r520;\n"
    "  @%p123 bra   $L__BB5_94;\n"
    "  add.s32   %r421, %r510, 2;\n"
    "  shr.u32   %r420, %r421, 5;\n"
    "  setp.eq.s32   %p124, %r420, 1;\n"
    "  mov.u32   %r505, %r519;\n"
    "  @%p124 bra   $L__BB5_94;\n"
    "  bra.uni   $L__BB5_93;\n"
    "$L__BB5_91:\n"
    "  add.s32   %r413, %r510, 2;\n"
    "  shr.u32   %r412, %r413, 5;\n"
    "  setp.eq.s32   %p121, %r412, 2;\n"
    "  mov.u32   %r505, %r518;\n"
    "  @%p121 bra   $L__BB5_94;\n"
    "  add.s32   %r415, %r510, 2;\n"
    "  shr.u32   %r414, %r415, 5;\n"
    "  setp.ne.s32   %p122, %r414, 3;\n"
    "  mov.u32   %r505, %r521;\n"
    "  @%p122 bra   $L__BB5_93;\n"
    "  bra.uni   $L__BB5_94;\n"
    "$L__BB5_93:\n"
    "  add.s32   %r417, %r510, 2;\n"
    "  shr.u32   %r416, %r417, 5;\n"
    "  setp.eq.s32   %p125, %r416, 4;\n"
    "  setp.eq.s32   %p126, %r416, 6;\n"
    "  selp.b32   %r250, %r524, %r525, %p126;\n"
    "  setp.eq.s32   %p127, %r416, 5;\n"
    "  selp.b32   %r251, %r523, %r250, %p127;\n"
    "  selp.b32   %r505, %r522, %r251, %p125;\n"
    "$L__BB5_94:\n"
    "  add.s32   %r328, %r510, 2;\n"
    "  and.b32    %r252, %r328, 30;\n"
    "  mov.u32   %r253, 1;\n"
    "  shl.b32   %r254, %r253, %r252;\n"
    "  and.b32    %r255, %r505, %r254;\n"
    "  setp.ne.s32   %p128, %r255, 0;\n"
    "  @%p128 bra   $L__BB5_96;\n"
    "  add.s32   %r329, %r510, 2;\n"
    "  ld.global.nc.u16   %rs44, [%rd11+4];\n"
    "  cvt.u32.u16   %r257, %rs44;\n"
    "  shl.b32   %r256, %r257, 16;\n"
    "  mov.b32 %f65, %r256;\n"
    "  setp.gt.f32   %p129, %f65, %f139;\n"
    "  and.b16    %rs45, %rs63, 255;\n"
    "  setp.eq.s16   %p130, %rs45, 0;\n"
    "  or.pred    %p131, %p130, %p129;\n"
    "  selp.f32   %f139, %f65, %f139, %p131;\n"
    "  selp.b32   %r483, %r329, %r483, %p131;\n"
    "  selp.b16   %rs63, 1, %rs63, %p131;\n"
    "$L__BB5_96:\n"
    "  add.s32   %r85, %r510, 3;\n"
    "  shr.u32   %r86, %r85, 5;\n"
    "  setp.gt.s32   %p132, %r86, 1;\n"
    "  @%p132 bra   $L__BB5_99;\n"
    "  add.s32   %r429, %r510, 3;\n"
    "  shr.u32   %r428, %r429, 5;\n"
    "  setp.eq.s32   %p135, %r428, 0;\n"
    "  mov.u32   %r507, %r520;\n"
    "  @%p135 bra   $L__BB5_102;\n"
    "  add.s32   %r431, %r510, 3;\n"
    "  shr.u32   %r430, %r431, 5;\n"
    "  setp.eq.s32   %p136, %r430, 1;\n"
    "  mov.u32   %r507, %r519;\n"
    "  @%p136 bra   $L__BB5_102;\n"
    "  bra.uni   $L__BB5_101;\n"
    "$L__BB5_99:\n"
    "  add.s32   %r423, %r510, 3;\n"
    "  shr.u32   %r422, %r423, 5;\n"
    "  setp.eq.s32   %p133, %r422, 2;\n"
    "  mov.u32   %r507, %r518;\n"
    "  @%p133 bra   $L__BB5_102;\n"
    "  add.s32   %r425, %r510, 3;\n"
    "  shr.u32   %r424, %r425, 5;\n"
    "  setp.ne.s32   %p134, %r424, 3;\n"
    "  mov.u32   %r507, %r521;\n"
    "  @%p134 bra   $L__BB5_101;\n"
    "  bra.uni   $L__BB5_102;\n"
    "$L__BB5_101:\n"
    "  add.s32   %r427, %r510, 3;\n"
    "  shr.u32   %r426, %r427, 5;\n"
    "  setp.eq.s32   %p137, %r426, 4;\n"
    "  setp.eq.s32   %p138, %r426, 6;\n"
    "  selp.b32   %r258, %r524, %r525, %p138;\n"
    "  setp.eq.s32   %p139, %r426, 5;\n"
    "  selp.b32   %r259, %r523, %r258, %p139;\n"
    "  selp.b32   %r507, %r522, %r259, %p137;\n"
    "$L__BB5_102:\n"
    "  add.s32   %r330, %r510, 3;\n"
    "  and.b32    %r260, %r330, 31;\n"
    "  mov.u32   %r261, 1;\n"
    "  shl.b32   %r262, %r261, %r260;\n"
    "  and.b32    %r263, %r507, %r262;\n"
    "  setp.ne.s32   %p140, %r263, 0;\n"
    "  @%p140 bra   $L__BB5_104;\n"
    "  add.s32   %r331, %r510, 3;\n"
    "  ld.global.nc.u16   %rs46, [%rd11+6];\n"
    "  cvt.u32.u16   %r265, %rs46;\n"
    "  shl.b32   %r264, %r265, 16;\n"
    "  mov.b32 %f66, %r264;\n"
    "  setp.gt.f32   %p141, %f66, %f139;\n"
    "  and.b16    %rs47, %rs63, 255;\n"
    "  setp.eq.s16   %p142, %rs47, 0;\n"
    "  or.pred    %p143, %p142, %p141;\n"
    "  selp.f32   %f139, %f66, %f139, %p143;\n"
    "  selp.b32   %r483, %r331, %r483, %p143;\n"
    "  selp.b16   %rs63, 1, %rs63, %p143;\n"
    "$L__BB5_104:\n"
    "  add.s32   %r510, %r510, 4;\n"
    "  add.s32   %r500, %r500, -4;\n"
    "  setp.ne.s32   %p144, %r500, 0;\n"
    "  @%p144 bra   $L__BB5_72;\n"
    "$L__BB5_105:\n"
    "  setp.eq.s32   %p145, %r4, 0;\n"
    "  @%p145 bra   $L__BB5_132;\n"
    "  shr.u32   %r96, %r510, 5;\n"
    "  setp.gt.s32   %p146, %r96, 1;\n"
    "  @%p146 bra   $L__BB5_109;\n"
    "  shr.u32   %r435, %r510, 5;\n"
    "  setp.eq.s32   %p149, %r435, 0;\n"
    "  mov.u32   %r512, %r520;\n"
    "  @%p149 bra   $L__BB5_112;\n"
    "  shr.u32   %r436, %r510, 5;\n"
    "  setp.eq.s32   %p150, %r436, 1;\n"
    "  mov.u32   %r512, %r519;\n"
    "  @%p150 bra   $L__BB5_112;\n"
    "  bra.uni   $L__BB5_111;\n"
    "$L__BB5_47:\n"
    "  shr.u32   %r367, %r491, 5;\n"
    "  setp.eq.s32   %p58, %r367, 2;\n"
    "  mov.u32   %r493, %r518;\n"
    "  @%p58 bra   $L__BB5_50;\n"
    "  shr.u32   %r368, %r491, 5;\n"
    "  setp.ne.s32   %p59, %r368, 3;\n"
    "  mov.u32   %r493, %r521;\n"
    "  @%p59 bra   $L__BB5_49;\n"
    "  bra.uni   $L__BB5_50;\n"
    "$L__BB5_49:\n"
    "  shr.u32   %r369, %r491, 5;\n"
    "  setp.eq.s32   %p62, %r369, 4;\n"
    "  setp.eq.s32   %p63, %r369, 6;\n"
    "  selp.b32   %r211, %r524, %r525, %p63;\n"
    "  setp.eq.s32   %p64, %r369, 5;\n"
    "  selp.b32   %r212, %r523, %r211, %p64;\n"
    "  selp.b32   %r493, %r522, %r212, %p62;\n"
    "$L__BB5_50:\n"
    "  and.b32    %r213, %r491, 31;\n"
    "  mov.u32   %r214, 1;\n"
    "  shl.b32   %r215, %r214, %r213;\n"
    "  and.b32    %r216, %r493, %r215;\n"
    "  setp.ne.s32   %p65, %r216, 0;\n"
    "  cvt.u64.u32   %rd36, %r491;\n"
    "  add.s64   %rd37, %rd7, %rd36;\n"
    "  shl.b64   %rd38, %rd37, 2;\n"
    "  add.s64   %rd10, %rd1, %rd38;\n"
    "  @%p65 bra   $L__BB5_52;\n"
    "  ld.global.nc.f32   %f57, [%rd10];\n"
    "  setp.gt.f32   %p66, %f57, %f139;\n"
    "  and.b16    %rs35, %rs55, 255;\n"
    "  setp.eq.s16   %p67, %rs35, 0;\n"
    "  or.pred    %p68, %p67, %p66;\n"
    "  selp.f32   %f139, %f57, %f139, %p68;\n"
    "  selp.b32   %r483, %r491, %r483, %p68;\n"
    "  selp.b16   %rs55, 1, %rs55, %p68;\n"
    "$L__BB5_52:\n"
    "  setp.eq.s32   %p69, %r4, 1;\n"
    "  @%p69 bra   $L__BB5_132;\n"
    "  add.s32   %r372, %r491, 1;\n"
    "  shr.u32   %r55, %r372, 5;\n"
    "  setp.gt.s32   %p70, %r55, 1;\n"
    "  @%p70 bra   $L__BB5_56;\n"
    "  add.s32   %r382, %r491, 1;\n"
    "  shr.u32   %r381, %r382, 5;\n"
    "  setp.eq.s32   %p73, %r381, 0;\n"
    "  mov.u32   %r495, %r520;\n"
    "  @%p73 bra   $L__BB5_59;\n"
    "  add.s32   %r384, %r491, 1;\n"
    "  shr.u32   %r383, %r384, 5;\n"
    "  setp.eq.s32   %p74, %r383, 1;\n"
    "  mov.u32   %r495, %r519;\n"
    "  @%p74 bra   $L__BB5_59;\n"
    "  bra.uni   $L__BB5_58;\n"
    "$L__BB5_109:\n"
    "  shr.u32   %r432, %r510, 5;\n"
    "  setp.eq.s32   %p147, %r432, 2;\n"
    "  mov.u32   %r512, %r518;\n"
    "  @%p147 bra   $L__BB5_112;\n"
    "  shr.u32   %r433, %r510, 5;\n"
    "  setp.ne.s32   %p148, %r433, 3;\n"
    "  mov.u32   %r512, %r521;\n"
    "  @%p148 bra   $L__BB5_111;\n"
    "  bra.uni   $L__BB5_112;\n"
    "$L__BB5_111:\n"
    "  shr.u32   %r434, %r510, 5;\n"
    "  setp.eq.s32   %p151, %r434, 4;\n"
    "  setp.eq.s32   %p152, %r434, 6;\n"
    "  selp.b32   %r266, %r524, %r525, %p152;\n"
    "  setp.eq.s32   %p153, %r434, 5;\n"
    "  selp.b32   %r267, %r523, %r266, %p153;\n"
    "  selp.b32   %r512, %r522, %r267, %p151;\n"
    "$L__BB5_112:\n"
    "  and.b32    %r268, %r510, 31;\n"
    "  mov.u32   %r269, 1;\n"
    "  shl.b32   %r270, %r269, %r268;\n"
    "  and.b32    %r271, %r512, %r270;\n"
    "  setp.ne.s32   %p154, %r271, 0;\n"
    "  cvt.u64.u32   %rd42, %r510;\n"
    "  add.s64   %rd43, %rd7, %rd42;\n"
    "  shl.b64   %rd44, %rd43, 1;\n"
    "  add.s64   %rd12, %rd1, %rd44;\n"
    "  @%p154 bra   $L__BB5_114;\n"
    "  ld.global.nc.u16   %rs48, [%rd12];\n"
    "  cvt.u32.u16   %r273, %rs48;\n"
    "  shl.b32   %r272, %r273, 16;\n"
    "  mov.b32 %f67, %r272;\n"
    "  setp.gt.f32   %p155, %f67, %f139;\n"
    "  and.b16    %rs49, %rs63, 255;\n"
    "  setp.eq.s16   %p156, %rs49, 0;\n"
    "  or.pred    %p157, %p156, %p155;\n"
    "  selp.f32   %f139, %f67, %f139, %p157;\n"
    "  selp.b32   %r483, %r510, %r483, %p157;\n"
    "  selp.b16   %rs63, 1, %rs63, %p157;\n"
    "$L__BB5_114:\n"
    "  setp.eq.s32   %p158, %r4, 1;\n"
    "  @%p158 bra   $L__BB5_132;\n"
    "  add.s32   %r437, %r510, 1;\n"
    "  shr.u32   %r102, %r437, 5;\n"
    "  setp.gt.s32   %p159, %r102, 1;\n"
    "  @%p159 bra   $L__BB5_118;\n"
    "  add.s32   %r447, %r510, 1;\n"
    "  shr.u32   %r446, %r447, 5;\n"
    "  setp.eq.s32   %p162, %r446, 0;\n"
    "  mov.u32   %r514, %r520;\n"
    "  @%p162 bra   $L__BB5_121;\n"
    "  add.s32   %r449, %r510, 1;\n"
    "  shr.u32   %r448, %r449, 5;\n"
    "  setp.eq.s32   %p163, %r448, 1;\n"
    "  mov.u32   %r514, %r519;\n"
    "  @%p163 bra   $L__BB5_121;\n"
    "  bra.uni   $L__BB5_120;\n"
    "$L__BB5_56:\n"
    "  add.s32   %r376, %r491, 1;\n"
    "  shr.u32   %r375, %r376, 5;\n"
    "  setp.eq.s32   %p71, %r375, 2;\n"
    "  mov.u32   %r495, %r518;\n"
    "  @%p71 bra   $L__BB5_59;\n"
    "  add.s32   %r378, %r491, 1;\n"
    "  shr.u32   %r377, %r378, 5;\n"
    "  setp.ne.s32   %p72, %r377, 3;\n"
    "  mov.u32   %r495, %r521;\n"
    "  @%p72 bra   $L__BB5_58;\n"
    "  bra.uni   $L__BB5_59;\n"
    "$L__BB5_58:\n"
    "  add.s32   %r380, %r491, 1;\n"
    "  shr.u32   %r379, %r380, 5;\n"
    "  setp.eq.s32   %p75, %r379, 4;\n"
    "  setp.eq.s32   %p76, %r379, 6;\n"
    "  selp.b32   %r217, %r524, %r525, %p76;\n"
    "  setp.eq.s32   %p77, %r379, 5;\n"
    "  selp.b32   %r218, %r523, %r217, %p77;\n"
    "  selp.b32   %r495, %r522, %r218, %p75;\n"
    "$L__BB5_59:\n"
    "  add.s32   %r373, %r491, 1;\n"
    "  and.b32    %r219, %r373, 31;\n"
    "  mov.u32   %r220, 1;\n"
    "  shl.b32   %r221, %r220, %r219;\n"
    "  and.b32    %r222, %r495, %r221;\n"
    "  setp.ne.s32   %p78, %r222, 0;\n"
    "  @%p78 bra   $L__BB5_61;\n"
    "  add.s32   %r374, %r491, 1;\n"
    "  ld.global.nc.f32   %f58, [%rd10+4];\n"
    "  setp.gt.f32   %p79, %f58, %f139;\n"
    "  and.b16    %rs36, %rs55, 255;\n"
    "  setp.eq.s16   %p80, %rs36, 0;\n"
    "  or.pred    %p81, %p80, %p79;\n"
    "  selp.f32   %f139, %f58, %f139, %p81;\n"
    "  selp.b32   %r483, %r374, %r483, %p81;\n"
    "  selp.b16   %rs55, 1, %rs55, %p81;\n"
    "$L__BB5_61:\n"
    "  add.s32   %r60, %r491, 2;\n"
    "  setp.eq.s32   %p82, %r4, 2;\n"
    "  @%p82 bra   $L__BB5_132;\n"
    "  shr.u32   %r61, %r60, 5;\n"
    "  setp.gt.s32   %p83, %r61, 1;\n"
    "  @%p83 bra   $L__BB5_65;\n"
    "  add.s32   %r394, %r491, 2;\n"
    "  shr.u32   %r393, %r394, 5;\n"
    "  setp.eq.s32   %p86, %r393, 0;\n"
    "  mov.u32   %r497, %r520;\n"
    "  @%p86 bra   $L__BB5_68;\n"
    "  add.s32   %r396, %r491, 2;\n"
    "  shr.u32   %r395, %r396, 5;\n"
    "  setp.eq.s32   %p87, %r395, 1;\n"
    "  mov.u32   %r497, %r519;\n"
    "  @%p87 bra   $L__BB5_68;\n"
    "  bra.uni   $L__BB5_67;\n"
    "$L__BB5_118:\n"
    "  add.s32   %r441, %r510, 1;\n"
    "  shr.u32   %r440, %r441, 5;\n"
    "  setp.eq.s32   %p160, %r440, 2;\n"
    "  mov.u32   %r514, %r518;\n"
    "  @%p160 bra   $L__BB5_121;\n"
    "  add.s32   %r443, %r510, 1;\n"
    "  shr.u32   %r442, %r443, 5;\n"
    "  setp.ne.s32   %p161, %r442, 3;\n"
    "  mov.u32   %r514, %r521;\n"
    "  @%p161 bra   $L__BB5_120;\n"
    "  bra.uni   $L__BB5_121;\n"
    "$L__BB5_120:\n"
    "  add.s32   %r445, %r510, 1;\n"
    "  shr.u32   %r444, %r445, 5;\n"
    "  setp.eq.s32   %p164, %r444, 4;\n"
    "  setp.eq.s32   %p165, %r444, 6;\n"
    "  selp.b32   %r274, %r524, %r525, %p165;\n"
    "  setp.eq.s32   %p166, %r444, 5;\n"
    "  selp.b32   %r275, %r523, %r274, %p166;\n"
    "  selp.b32   %r514, %r522, %r275, %p164;\n"
    "$L__BB5_121:\n"
    "  add.s32   %r438, %r510, 1;\n"
    "  and.b32    %r276, %r438, 31;\n"
    "  mov.u32   %r277, 1;\n"
    "  shl.b32   %r278, %r277, %r276;\n"
    "  and.b32    %r279, %r514, %r278;\n"
    "  setp.ne.s32   %p167, %r279, 0;\n"
    "  @%p167 bra   $L__BB5_123;\n"
    "  add.s32   %r439, %r510, 1;\n"
    "  ld.global.nc.u16   %rs50, [%rd12+2];\n"
    "  cvt.u32.u16   %r281, %rs50;\n"
    "  shl.b32   %r280, %r281, 16;\n"
    "  mov.b32 %f68, %r280;\n"
    "  setp.gt.f32   %p168, %f68, %f139;\n"
    "  and.b16    %rs51, %rs63, 255;\n"
    "  setp.eq.s16   %p169, %rs51, 0;\n"
    "  or.pred    %p170, %p169, %p168;\n"
    "  selp.f32   %f139, %f68, %f139, %p170;\n"
    "  selp.b32   %r483, %r439, %r483, %p170;\n"
    "  selp.b16   %rs63, 1, %rs63, %p170;\n"
    "$L__BB5_123:\n"
    "  add.s32   %r107, %r510, 2;\n"
    "  setp.eq.s32   %p171, %r4, 2;\n"
    "  @%p171 bra   $L__BB5_132;\n"
    "  shr.u32   %r108, %r107, 5;\n"
    "  setp.gt.s32   %p172, %r108, 1;\n"
    "  @%p172 bra   $L__BB5_127;\n"
    "  add.s32   %r459, %r510, 2;\n"
    "  shr.u32   %r458, %r459, 5;\n"
    "  setp.eq.s32   %p175, %r458, 0;\n"
    "  mov.u32   %r516, %r520;\n"
    "  @%p175 bra   $L__BB5_130;\n"
    "  add.s32   %r461, %r510, 2;\n"
    "  shr.u32   %r460, %r461, 5;\n"
    "  setp.eq.s32   %p176, %r460, 1;\n"
    "  mov.u32   %r516, %r519;\n"
    "  @%p176 bra   $L__BB5_130;\n"
    "  bra.uni   $L__BB5_129;\n"
    "$L__BB5_65:\n"
    "  add.s32   %r386, %r491, 2;\n"
    "  shr.u32   %r385, %r386, 5;\n"
    "  setp.eq.s32   %p84, %r385, 2;\n"
    "  mov.u32   %r497, %r518;\n"
    "  @%p84 bra   $L__BB5_68;\n"
    "  add.s32   %r388, %r491, 2;\n"
    "  shr.u32   %r387, %r388, 5;\n"
    "  setp.ne.s32   %p85, %r387, 3;\n"
    "  mov.u32   %r497, %r521;\n"
    "  @%p85 bra   $L__BB5_67;\n"
    "  bra.uni   $L__BB5_68;\n"
    "$L__BB5_67:\n"
    "  add.s32   %r390, %r491, 2;\n"
    "  shr.u32   %r389, %r390, 5;\n"
    "  setp.eq.s32   %p88, %r389, 4;\n"
    "  setp.eq.s32   %p89, %r389, 6;\n"
    "  selp.b32   %r223, %r524, %r525, %p89;\n"
    "  setp.eq.s32   %p90, %r389, 5;\n"
    "  selp.b32   %r224, %r523, %r223, %p90;\n"
    "  selp.b32   %r497, %r522, %r224, %p88;\n"
    "$L__BB5_68:\n"
    "  add.s32   %r391, %r491, 2;\n"
    "  and.b32    %r225, %r391, 31;\n"
    "  mov.u32   %r226, 1;\n"
    "  shl.b32   %r227, %r226, %r225;\n"
    "  and.b32    %r228, %r497, %r227;\n"
    "  setp.ne.s32   %p91, %r228, 0;\n"
    "  @%p91 bra   $L__BB5_132;\n"
    "  add.s32   %r392, %r491, 2;\n"
    "  ld.global.nc.f32   %f59, [%rd10+8];\n"
    "  setp.gt.f32   %p92, %f59, %f139;\n"
    "  and.b16    %rs37, %rs55, 255;\n"
    "  setp.eq.s16   %p93, %rs37, 0;\n"
    "  or.pred    %p94, %p93, %p92;\n"
    "  selp.f32   %f139, %f59, %f139, %p94;\n"
    "  selp.b32   %r483, %r392, %r483, %p94;\n"
    "  bra.uni   $L__BB5_132;\n"
    "$L__BB5_127:\n"
    "  add.s32   %r451, %r510, 2;\n"
    "  shr.u32   %r450, %r451, 5;\n"
    "  setp.eq.s32   %p173, %r450, 2;\n"
    "  mov.u32   %r516, %r518;\n"
    "  @%p173 bra   $L__BB5_130;\n"
    "  add.s32   %r453, %r510, 2;\n"
    "  shr.u32   %r452, %r453, 5;\n"
    "  setp.ne.s32   %p174, %r452, 3;\n"
    "  mov.u32   %r516, %r521;\n"
    "  @%p174 bra   $L__BB5_129;\n"
    "  bra.uni   $L__BB5_130;\n"
    "$L__BB5_129:\n"
    "  add.s32   %r455, %r510, 2;\n"
    "  shr.u32   %r454, %r455, 5;\n"
    "  setp.eq.s32   %p177, %r454, 4;\n"
    "  setp.eq.s32   %p178, %r454, 6;\n"
    "  selp.b32   %r282, %r524, %r525, %p178;\n"
    "  setp.eq.s32   %p179, %r454, 5;\n"
    "  selp.b32   %r283, %r523, %r282, %p179;\n"
    "  selp.b32   %r516, %r522, %r283, %p177;\n"
    "$L__BB5_130:\n"
    "  add.s32   %r456, %r510, 2;\n"
    "  and.b32    %r284, %r456, 31;\n"
    "  mov.u32   %r285, 1;\n"
    "  shl.b32   %r286, %r285, %r284;\n"
    "  and.b32    %r287, %r516, %r286;\n"
    "  setp.ne.s32   %p180, %r287, 0;\n"
    "  @%p180 bra   $L__BB5_132;\n"
    "  add.s32   %r457, %r510, 2;\n"
    "  ld.global.nc.u16   %rs52, [%rd12+4];\n"
    "  cvt.u32.u16   %r289, %rs52;\n"
    "  shl.b32   %r288, %r289, 16;\n"
    "  mov.b32 %f69, %r288;\n"
    "  setp.gt.f32   %p181, %f69, %f139;\n"
    "  and.b16    %rs53, %rs63, 255;\n"
    "  setp.eq.s16   %p182, %rs53, 0;\n"
    "  or.pred    %p183, %p182, %p181;\n"
    "  selp.f32   %f139, %f69, %f139, %p183;\n"
    "  selp.b32   %r483, %r457, %r483, %p183;\n"
    "$L__BB5_132:\n"
    "  and.b32    %r290, %r483, 31;\n"
    "  mov.u32   %r291, 1;\n"
    "  shl.b32   %r113, %r291, %r290;\n"
    "  shr.u32   %r114, %r483, 5;\n"
    "  setp.gt.s32   %p184, %r114, 2;\n"
    "  @%p184 bra   $L__BB5_137;\n"
    "  shr.u32   %r466, %r483, 5;\n"
    "  setp.eq.s32   %p188, %r466, 0;\n"
    "  @%p188 bra   $L__BB5_144;\n"
    "  shr.u32   %r467, %r483, 5;\n"
    "  setp.eq.s32   %p189, %r467, 1;\n"
    "  @%p189 bra   $L__BB5_143;\n"
    "  shr.u32   %r468, %r483, 5;\n"
    "  setp.eq.s32   %p190, %r468, 2;\n"
    "  @%p190 bra   $L__BB5_136;\n"
    "  bra.uni   $L__BB5_145;\n"
    "$L__BB5_136:\n"
    "  or.b32    %r518, %r113, %r518;\n"
    "  bra.uni   $L__BB5_146;\n"
    "$L__BB5_137:\n"
    "  shr.u32   %r462, %r483, 5;\n"
    "  setp.eq.s32   %p185, %r462, 3;\n"
    "  @%p185 bra   $L__BB5_142;\n"
    "  shr.u32   %r463, %r483, 5;\n"
    "  setp.eq.s32   %p186, %r463, 4;\n"
    "  @%p186 bra   $L__BB5_141;\n"
    "  shr.u32   %r464, %r483, 5;\n"
    "  setp.ne.s32   %p187, %r464, 5;\n"
    "  @%p187 bra   $L__BB5_145;\n"
    "  or.b32    %r523, %r113, %r523;\n"
    "  bra.uni   $L__BB5_146;\n"
    "$L__BB5_144:\n"
    "  or.b32    %r520, %r113, %r520;\n"
    "  bra.uni   $L__BB5_146;\n"
    "$L__BB5_143:\n"
    "  or.b32    %r519, %r113, %r519;\n"
    "  bra.uni   $L__BB5_146;\n"
    "$L__BB5_142:\n"
    "  or.b32    %r521, %r113, %r521;\n"
    "  bra.uni   $L__BB5_146;\n"
    "$L__BB5_141:\n"
    "  or.b32    %r522, %r113, %r522;\n"
    "  bra.uni   $L__BB5_146;\n"
    "$L__BB5_145:\n"
    "  shr.u32   %r465, %r483, 5;\n"
    "  setp.eq.s32   %p191, %r465, 6;\n"
    "  selp.b32   %r292, %r113, 0, %p191;\n"
    "  or.b32    %r524, %r292, %r524;\n"
    "  selp.b32   %r293, 0, %r113, %p191;\n"
    "  or.b32    %r525, %r293, %r525;\n"
    "$L__BB5_146:\n"
    "  cvt.u64.u32   %rd90, %r469;\n"
    "  mul.lo.s64   %rd89, %rd90, %rd5;\n"
    "  cvt.u64.u32   %rd46, %r470;\n"
    "  add.s64   %rd47, %rd89, %rd46;\n"
    "  shl.b64   %rd48, %rd47, 2;\n"
    "  add.s64   %rd49, %rd3, %rd48;\n"
    "  st.global.u32   [%rd49], %r483;\n"
    "  add.s64   %rd50, %rd2, %rd48;\n"
    "  st.global.f32   [%rd50], %f139;\n"
    "  setp.gt.f32   %p192, %f139, %f157;\n"
    "  selp.f32   %f157, %f139, %f157, %p192;\n"
    "  mul.wide.u32   %rd51, %r483, 4;\n"
    "  mov.u32   %r296, _ZZ21mxfp4_moe_route_groupE5s_cnt;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r296;\n"
    "    cvta.shared.u64   %rd52, %tmp; }\n"
    "  add.s64   %rd45, %rd52, %rd51;\n"
    "  mov.u32   %r295, 1;\n"
    "  { .reg .u64 sp; cvta.to.shared.u64 sp, %rd45; atom.shared.add.u32 %r294, [sp], %r295; }\n"
    "  add.s32   %r470, %r470, 1;\n"
    "  setp.lt.u32   %p193, %r470, %r162;\n"
    "  @%p193 bra   $L__BB5_6;\n"
    "$L__BB5_147:\n"
    "  setp.eq.s32   %p215, %r162, 0;\n"
    "  mov.f32   %f161, 0f00000000;\n"
    "  @%p215 bra   $L__BB5_155;\n"
    "  setp.lt.u32   %p195, %r3, 3;\n"
    "  mul.lo.s64   %rd13, %rd6, %rd5;\n"
    "  mov.f32   %f161, 0f00000000;\n"
    "  mov.u32   %r528, 0;\n"
    "  @%p195 bra   $L__BB5_151;\n"
    "  mov.f32   %f161, 0f00000000;\n"
    "  mov.u32   %r528, 0;\n"
    "  mov.u32   %r527, %r7;\n"
    "$L__BB5_150:\n"
    "  cvt.u64.u32   %rd53, %r528;\n"
    "  add.s64   %rd54, %rd13, %rd53;\n"
    "  shl.b64   %rd55, %rd54, 2;\n"
    "  add.s64   %rd56, %rd2, %rd55;\n"
    "  ld.global.f32   %f94, [%rd56];\n"
    "  sub.f32   %f75, %f94, %f157;\n"
    "  mov.f32   %f91, 0fC2B00000;\n"
    "  max.f32 %f74, %f75, %f91;\n"
    "  mul.f32   %f78, %f74, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f77, %f78;\n"
    "  st.global.f32   [%rd56], %f77;\n"
    "  add.f32   %f95, %f161, %f77;\n"
    "  ld.global.f32   %f96, [%rd56+4];\n"
    "  sub.f32   %f80, %f96, %f157;\n"
    "  max.f32 %f79, %f80, %f91;\n"
    "  mul.f32   %f83, %f79, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f82, %f83;\n"
    "  st.global.f32   [%rd56+4], %f82;\n"
    "  add.f32   %f97, %f95, %f82;\n"
    "  ld.global.f32   %f98, [%rd56+8];\n"
    "  sub.f32   %f85, %f98, %f157;\n"
    "  max.f32 %f84, %f85, %f91;\n"
    "  mul.f32   %f88, %f84, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f87, %f88;\n"
    "  st.global.f32   [%rd56+8], %f87;\n"
    "  add.f32   %f99, %f97, %f87;\n"
    "  ld.global.f32   %f100, [%rd56+12];\n"
    "  sub.f32   %f90, %f100, %f157;\n"
    "  max.f32 %f89, %f90, %f91;\n"
    "  mul.f32   %f93, %f89, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f92, %f93;\n"
    "  st.global.f32   [%rd56+12], %f92;\n"
    "  add.f32   %f161, %f99, %f92;\n"
    "  add.s32   %r528, %r528, 4;\n"
    "  add.s32   %r527, %r527, -4;\n"
    "  setp.ne.s32   %p196, %r527, 0;\n"
    "  @%p196 bra   $L__BB5_150;\n"
    "$L__BB5_151:\n"
    "  setp.eq.s32   %p197, %r6, 0;\n"
    "  @%p197 bra   $L__BB5_155;\n"
    "  setp.eq.s32   %p198, %r6, 1;\n"
    "  cvt.u64.u32   %rd57, %r528;\n"
    "  add.s64   %rd58, %rd13, %rd57;\n"
    "  shl.b64   %rd59, %rd58, 2;\n"
    "  add.s64   %rd14, %rd2, %rd59;\n"
    "  ld.global.f32   %f106, [%rd14];\n"
    "  sub.f32   %f102, %f106, %f157;\n"
    "  mov.f32   %f103, 0fC2B00000;\n"
    "  max.f32 %f101, %f102, %f103;\n"
    "  mul.f32   %f105, %f101, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f104, %f105;\n"
    "  st.global.f32   [%rd14], %f104;\n"
    "  add.f32   %f161, %f161, %f104;\n"
    "  @%p198 bra   $L__BB5_155;\n"
    "  setp.eq.s32   %p199, %r6, 2;\n"
    "  ld.global.f32   %f112, [%rd14+4];\n"
    "  sub.f32   %f108, %f112, %f157;\n"
    "  max.f32 %f107, %f108, %f103;\n"
    "  mul.f32   %f111, %f107, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f110, %f111;\n"
    "  st.global.f32   [%rd14+4], %f110;\n"
    "  add.f32   %f161, %f161, %f110;\n"
    "  @%p199 bra   $L__BB5_155;\n"
    "  ld.global.f32   %f118, [%rd14+8];\n"
    "  sub.f32   %f114, %f118, %f157;\n"
    "  mov.f32   %f115, 0fC2B00000;\n"
    "  max.f32 %f113, %f114, %f115;\n"
    "  mul.f32   %f117, %f113, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f116, %f117;\n"
    "  st.global.f32   [%rd14+8], %f116;\n"
    "  add.f32   %f161, %f161, %f116;\n"
    "$L__BB5_155:\n"
    "  setp.eq.s32   %p216, %r162, 0;\n"
    "  cvt.rn.f32.u32   %f135, %r162;\n"
    "  setp.gt.f32   %p200, %f161, 0f00000000;\n"
    "  selp.f32   %f119, %f161, %f135, %p200;\n"
    "  rcp.rn.f32   %f46, %f119;\n"
    "  @%p216 bra   $L__BB5_163;\n"
    "  setp.lt.u32   %p202, %r3, 3;\n"
    "  mul.lo.s64   %rd15, %rd6, %rd5;\n"
    "  mov.u32   %r531, 0;\n"
    "  @%p202 bra   $L__BB5_159;\n"
    "  mov.u32   %r531, 0;\n"
    "  mov.u32   %r530, %r7;\n"
    "$L__BB5_158:\n"
    "  cvt.u64.u32   %rd60, %r531;\n"
    "  add.s64   %rd61, %rd15, %rd60;\n"
    "  shl.b64   %rd62, %rd61, 2;\n"
    "  add.s64   %rd63, %rd2, %rd62;\n"
    "  ld.global.f32   %f120, [%rd63];\n"
    "  mul.f32   %f121, %f46, %f120;\n"
    "  st.global.f32   [%rd63], %f121;\n"
    "  ld.global.f32   %f122, [%rd63+4];\n"
    "  mul.f32   %f123, %f46, %f122;\n"
    "  st.global.f32   [%rd63+4], %f123;\n"
    "  ld.global.f32   %f124, [%rd63+8];\n"
    "  mul.f32   %f125, %f46, %f124;\n"
    "  st.global.f32   [%rd63+8], %f125;\n"
    "  ld.global.f32   %f126, [%rd63+12];\n"
    "  mul.f32   %f127, %f46, %f126;\n"
    "  st.global.f32   [%rd63+12], %f127;\n"
    "  add.s32   %r531, %r531, 4;\n"
    "  add.s32   %r530, %r530, -4;\n"
    "  setp.ne.s32   %p203, %r530, 0;\n"
    "  @%p203 bra   $L__BB5_158;\n"
    "$L__BB5_159:\n"
    "  setp.eq.s32   %p204, %r6, 0;\n"
    "  @%p204 bra   $L__BB5_163;\n"
    "  setp.eq.s32   %p205, %r6, 1;\n"
    "  cvt.u64.u32   %rd64, %r531;\n"
    "  add.s64   %rd65, %rd15, %rd64;\n"
    "  shl.b64   %rd66, %rd65, 2;\n"
    "  add.s64   %rd16, %rd2, %rd66;\n"
    "  ld.global.f32   %f128, [%rd16];\n"
    "  mul.f32   %f129, %f46, %f128;\n"
    "  st.global.f32   [%rd16], %f129;\n"
    "  @%p205 bra   $L__BB5_163;\n"
    "  setp.eq.s32   %p206, %r6, 2;\n"
    "  ld.global.f32   %f130, [%rd16+4];\n"
    "  mul.f32   %f131, %f46, %f130;\n"
    "  st.global.f32   [%rd16+4], %f131;\n"
    "  @%p206 bra   $L__BB5_163;\n"
    "  ld.global.f32   %f132, [%rd16+8];\n"
    "  mul.f32   %f133, %f46, %f132;\n"
    "  st.global.f32   [%rd16+8], %f133;\n"
    "$L__BB5_163:\n"
    "  cvt.u32.u64   %r301, %rd6;\n"
    "  add.s32   %r469, %r301, 256;\n"
    "  setp.lt.u32   %p207, %r469, %r160;\n"
    "  @%p207 bra   $L__BB5_4;\n"
    "$L__BB5_164:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p208, %r541, 0;\n"
    "  @%p208 bra   $L__BB5_171;\n"
    "  setp.eq.s32   %p209, %r161, 0;\n"
    "  mov.u32   %r538, 0;\n"
    "  @%p209 bra   $L__BB5_170;\n"
    "  ld.param.u64   %rd87, [mxfp4_moe_route_group_param_6];\n"
    "  ld.param.u64   %rd86, [mxfp4_moe_route_group_param_7];\n"
    "  ld.param.u64   %rd85, [mxfp4_moe_route_group_param_8];\n"
    "  cvta.to.global.u64   %rd17, %rd85;\n"
    "  cvta.to.global.u64   %rd18, %rd86;\n"
    "  cvta.to.global.u64   %rd19, %rd87;\n"
    "  mov.u32   %r532, 0;\n"
    "  mov.u32   %r307, _ZZ21mxfp4_moe_route_groupE5s_cnt;\n"
    "  mov.u32   %r538, %r532;\n"
    "  mov.u32   %r539, %r532;\n"
    "$L__BB5_167:\n"
    "  shl.b32   %r306, %r532, 2;\n"
    "  add.s32   %r308, %r307, %r306;\n"
    "  ld.shared.u32   %r536, [%r308];\n"
    "  mov.u32   %r309, _ZZ21mxfp4_moe_route_groupE5s_cur;\n"
    "  add.s32   %r310, %r309, %r306;\n"
    "  st.shared.u32   [%r310], %r539;\n"
    "  setp.eq.s32   %p210, %r536, 0;\n"
    "  @%p210 bra   $L__BB5_169;\n"
    "$L__BB5_168:\n"
    "  ld.param.u32   %r317, [mxfp4_moe_route_group_param_13];\n"
    "  min.u32   %r311, %r536, %r317;\n"
    "  mul.wide.u32   %rd67, %r538, 4;\n"
    "  add.s64   %rd68, %rd19, %rd67;\n"
    "  st.global.u32   [%rd68], %r532;\n"
    "  add.s64   %rd69, %rd18, %rd67;\n"
    "  st.global.u32   [%rd69], %r539;\n"
    "  add.s64   %rd70, %rd17, %rd67;\n"
    "  st.global.u32   [%rd70], %r311;\n"
    "  add.s32   %r538, %r538, 1;\n"
    "  add.s32   %r539, %r311, %r539;\n"
    "  sub.s32   %r536, %r536, %r311;\n"
    "  setp.ne.s32   %p211, %r536, 0;\n"
    "  @%p211 bra   $L__BB5_168;\n"
    "$L__BB5_169:\n"
    "  add.s32   %r532, %r532, 1;\n"
    "  setp.lt.u32   %p212, %r532, %r161;\n"
    "  @%p212 bra   $L__BB5_167;\n"
    "$L__BB5_170:\n"
    "  ld.param.u64   %rd88, [mxfp4_moe_route_group_param_9];\n"
    "  cvta.to.global.u64   %rd71, %rd88;\n"
    "  st.global.u32   [%rd71], %r538;\n"
    "$L__BB5_171:\n"
    "  bar.sync 0;\n"
    "  mul.lo.s32   %r157, %r162, %r160;\n"
    "  setp.ge.u32   %p213, %r541, %r157;\n"
    "  @%p213 bra   $L__BB5_174;\n"
    "  ld.param.u64   %rd84, [mxfp4_moe_route_group_param_3];\n"
    "  ld.param.u64   %rd83, [mxfp4_moe_route_group_param_4];\n"
    "  ld.param.u64   %rd82, [mxfp4_moe_route_group_param_5];\n"
    "  cvta.to.global.u64   %rd20, %rd82;\n"
    "  cvta.to.global.u64   %rd21, %rd83;\n"
    "  cvta.to.global.u64   %rd22, %rd84;\n"
    "$L__BB5_173:\n"
    "  mul.wide.u32   %rd73, %r541, 4;\n"
    "  add.s64   %rd74, %rd3, %rd73;\n"
    "  ld.global.u32   %r314, [%rd74];\n"
    "  mul.wide.u32   %rd75, %r314, 4;\n"
    "  mov.u32   %r315, _ZZ21mxfp4_moe_route_groupE5s_cur;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r315;\n"
    "    cvta.shared.u64   %rd76, %tmp; }\n"
    "  add.s64   %rd72, %rd76, %rd75;\n"
    "  mov.u32   %r313, 1;\n"
    "  { .reg .u64 sp; cvta.to.shared.u64 sp, %rd72; atom.shared.add.u32 %r312, [sp], %r313; }\n"
    "  mul.wide.u32   %rd77, %r312, 4;\n"
    "  add.s64   %rd78, %rd22, %rd77;\n"
    "  div.u32   %r316, %r541, %r162;\n"
    "  add.s64   %rd79, %rd21, %rd77;\n"
    "  st.global.u32   [%rd78], %r316;\n"
    "  st.global.u32   [%rd79], %r541;\n"
    "  add.s64   %rd80, %rd2, %rd73;\n"
    "  ld.global.f32   %f134, [%rd80];\n"
    "  add.s64   %rd81, %rd20, %rd77;\n"
    "  st.global.f32   [%rd81], %f134;\n"
    "  add.s32   %r541, %r541, 256;\n"
    "  setp.lt.u32   %p214, %r541, %r157;\n"
    "  @%p214 bra   $L__BB5_173;\n"
    "$L__BB5_174:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_moe_gate_up_swiglu(\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_0,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_1,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_2,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_3,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_4,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_5,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_6,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_7,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_8,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_9,\n"
    "  .param .u64 mxfp4_moe_gate_up_swiglu_param_10,\n"
    "  .param .u32 mxfp4_moe_gate_up_swiglu_param_11,\n"
    "  .param .u32 mxfp4_moe_gate_up_swiglu_param_12,\n"
    "  .param .u32 mxfp4_moe_gate_up_swiglu_param_13,\n"
    "  .param .u32 mxfp4_moe_gate_up_swiglu_param_14,\n"
    "  .param .u32 mxfp4_moe_gate_up_swiglu_param_15,\n"
    "  .param .f32 mxfp4_moe_gate_up_swiglu_param_16,\n"
    "  .param .f32 mxfp4_moe_gate_up_swiglu_param_17\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<71>;\n"
    "  .reg .b16   %rs<11>;\n"
    "  .reg .f32   %f<320>;\n"
    "  .reg .b32   %r<1293>;\n"
    "  .reg .b64   %rd<212>;\n"
    "  ld.param.u64   %rd207, [mxfp4_moe_gate_up_swiglu_param_0];\n"
    "  ld.param.u64   %rd58, [mxfp4_moe_gate_up_swiglu_param_1];\n"
    "  ld.param.u64   %rd59, [mxfp4_moe_gate_up_swiglu_param_2];\n"
    "  ld.param.u64   %rd64, [mxfp4_moe_gate_up_swiglu_param_4];\n"
    "  ld.param.u64   %rd65, [mxfp4_moe_gate_up_swiglu_param_5];\n"
    "  ld.param.u64   %rd61, [mxfp4_moe_gate_up_swiglu_param_6];\n"
    "  ld.param.u64   %rd62, [mxfp4_moe_gate_up_swiglu_param_7];\n"
    "  ld.param.u64   %rd63, [mxfp4_moe_gate_up_swiglu_param_8];\n"
    "  ld.param.u64   %rd66, [mxfp4_moe_gate_up_swiglu_param_9];\n"
    "  ld.param.u64   %rd67, [mxfp4_moe_gate_up_swiglu_param_10];\n"
    "  ld.param.u32   %r117, [mxfp4_moe_gate_up_swiglu_param_11];\n"
    "  ld.param.u32   %r118, [mxfp4_moe_gate_up_swiglu_param_12];\n"
    "  ld.param.u32   %r119, [mxfp4_moe_gate_up_swiglu_param_13];\n"
    "  ld.param.u32   %r120, [mxfp4_moe_gate_up_swiglu_param_14];\n"
    "  ld.param.u32   %r121, [mxfp4_moe_gate_up_swiglu_param_15];\n"
    "  cvta.to.global.u64   %rd1, %rd67;\n"
    "  cvta.to.global.u64   %rd2, %rd65;\n"
    "  cvta.to.global.u64   %rd3, %rd64;\n"
    "  mov.u32 %r122, %ctaid.y;\n"
    "  cvta.to.global.u64   %rd68, %rd66;\n"
    "  ld.global.nc.u32   %r123, [%rd68];\n"
    "  setp.lt.s32   %p1, %r123, 1;\n"
    "  setp.ge.u32   %p2, %r122, %r123;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  setp.ge.u32   %p4, %r122, %r120;\n"
    "  or.pred    %p5, %p4, %p3;\n"
    "  @%p5 bra   $L__BB6_91;\n"
    "  mov.u32 %r124, %tid.x;\n"
    "  shr.u32   %r126, %r124, 5;\n"
    "  and.b32    %r3, %r124, 31;\n"
    "  mov.u32 %r125, %ctaid.x;\n"
    "  shl.b32   %r127, %r125, 2;\n"
    "  add.s32   %r4, %r127, %r126;\n"
    "  setp.ge.u32   %p6, %r4, %r118;\n"
    "  @%p6 bra   $L__BB6_91;\n"
    "  cvta.to.global.u64   %rd69, %rd61;\n"
    "  mul.wide.u32   %rd70, %r122, 4;\n"
    "  add.s64   %rd71, %rd69, %rd70;\n"
    "  ld.global.nc.u32   %r5, [%rd71];\n"
    "  cvta.to.global.u64   %rd72, %rd62;\n"
    "  add.s64   %rd73, %rd72, %rd70;\n"
    "  ld.global.nc.u32   %r128, [%rd73];\n"
    "  cvt.u64.u32   %rd4, %r128;\n"
    "  cvta.to.global.u64   %rd74, %rd63;\n"
    "  add.s64   %rd75, %rd74, %rd70;\n"
    "  setp.ge.u32   %p7, %r5, %r117;\n"
    "  ld.global.nc.u32   %r6, [%rd75];\n"
    "  add.s32   %r129, %r6, -1;\n"
    "  setp.gt.u32   %p8, %r129, 3;\n"
    "  or.pred    %p9, %p7, %p8;\n"
    "  setp.ge.u32   %p10, %r128, %r120;\n"
    "  or.pred    %p11, %p10, %p9;\n"
    "  add.s32   %r130, %r6, %r128;\n"
    "  setp.gt.u32   %p12, %r130, %r120;\n"
    "  or.pred    %p13, %p12, %p11;\n"
    "  @%p13 bra   $L__BB6_91;\n"
    "  shr.u32   %r7, %r119, 5;\n"
    "  shl.b32   %r131, %r118, 1;\n"
    "  mul.wide.u32   %rd76, %r5, %r131;\n"
    "  cvt.u64.u32   %rd5, %r7;\n"
    "  shl.b32   %r132, %r4, 1;\n"
    "  cvt.u64.u32   %rd77, %r132;\n"
    "  add.s64   %rd6, %rd76, %rd77;\n"
    "  shl.b64   %rd78, %rd4, 2;\n"
    "  add.s64   %rd79, %rd3, %rd78;\n"
    "  ld.global.nc.u32   %r8, [%rd79];\n"
    "  setp.lt.u32   %p14, %r6, 2;\n"
    "  mov.u32   %r1265, %r8;\n"
    "  @%p14 bra   $L__BB6_5;\n"
    "  cvt.u32.u64   %r133, %rd4;\n"
    "  add.s32   %r134, %r133, 1;\n"
    "  mul.wide.u32   %rd80, %r134, 4;\n"
    "  add.s64   %rd81, %rd3, %rd80;\n"
    "  ld.global.nc.u32   %r1265, [%rd81];\n"
    "$L__BB6_5:\n"
    "  setp.lt.u32   %p15, %r6, 3;\n"
    "  mov.u32   %r1266, %r8;\n"
    "  @%p15 bra   $L__BB6_7;\n"
    "  cvt.u32.u64   %r135, %rd4;\n"
    "  add.s32   %r136, %r135, 2;\n"
    "  mul.wide.u32   %rd82, %r136, 4;\n"
    "  add.s64   %rd83, %rd3, %rd82;\n"
    "  ld.global.nc.u32   %r1266, [%rd83];\n"
    "$L__BB6_7:\n"
    "  setp.lt.u32   %p16, %r6, 4;\n"
    "  mov.u32   %r1267, %r8;\n"
    "  @%p16 bra   $L__BB6_9;\n"
    "  cvt.u32.u64   %r137, %rd4;\n"
    "  add.s32   %r138, %r137, 3;\n"
    "  mul.wide.u32   %rd84, %r138, 4;\n"
    "  add.s64   %rd85, %rd3, %rd84;\n"
    "  ld.global.nc.u32   %r1267, [%rd85];\n"
    "$L__BB6_9:\n"
    "  setp.ge.u32   %p17, %r1265, %r121;\n"
    "  setp.ge.u32   %p18, %r8, %r121;\n"
    "  or.pred    %p19, %p18, %p17;\n"
    "  setp.ge.u32   %p20, %r1266, %r121;\n"
    "  or.pred    %p21, %p19, %p20;\n"
    "  setp.ge.u32   %p22, %r1267, %r121;\n"
    "  or.pred    %p23, %p21, %p22;\n"
    "  @%p23 bra   $L__BB6_91;\n"
    "  cvt.u32.u64   %r139, %rd5;\n"
    "  setp.ge.u32   %p24, %r3, %r139;\n"
    "  mov.f32   %f306, 0f00000000;\n"
    "  mov.f32   %f300, %f306;\n"
    "  mov.f32   %f301, %f306;\n"
    "  mov.f32   %f302, %f306;\n"
    "  mov.f32   %f310, %f306;\n"
    "  mov.f32   %f303, %f306;\n"
    "  mov.f32   %f304, %f306;\n"
    "  mov.f32   %f305, %f306;\n"
    "  @%p24 bra   $L__BB6_73;\n"
    "  cvta.to.global.u64   %rd86, %rd59;\n"
    "  add.s64   %rd87, %rd6, 1;\n"
    "  mul.lo.s64   %rd88, %rd5, %rd87;\n"
    "  cvt.u64.u32   %rd89, %r124;\n"
    "  and.b64    %rd90, %rd89, 31;\n"
    "  add.s64   %rd91, %rd88, %rd90;\n"
    "  add.s64   %rd211, %rd86, %rd91;\n"
    "  mul.lo.s64   %rd92, %rd6, %rd5;\n"
    "  add.s64   %rd93, %rd92, %rd90;\n"
    "  add.s64   %rd210, %rd86, %rd93;\n"
    "  and.b32    %r140, %r124, 31;\n"
    "  mul.wide.u32   %rd94, %r140, 16;\n"
    "  shl.b64   %rd95, %rd6, 4;\n"
    "  add.s64   %rd96, %rd95, 16;\n"
    "  mul.lo.s64   %rd97, %rd5, %rd96;\n"
    "  add.s64   %rd98, %rd94, %rd97;\n"
    "  add.s64   %rd209, %rd58, %rd98;\n"
    "  shl.b32   %r141, %r7, 4;\n"
    "  cvt.u64.u32   %rd99, %r141;\n"
    "  mul.lo.s64   %rd100, %rd6, %rd99;\n"
    "  add.s64   %rd101, %rd100, %rd94;\n"
    "  add.s64   %rd208, %rd58, %rd101;\n"
    "  mul.wide.u32   %rd102, %r1267, %r119;\n"
    "  shl.b64   %rd103, %rd102, 1;\n"
    "  mul.wide.u32   %rd104, %r140, 64;\n"
    "  add.s64   %rd11, %rd103, %rd104;\n"
    "  add.s64   %rd12, %rd11, 48;\n"
    "  add.s64   %rd13, %rd11, 32;\n"
    "  add.s64   %rd14, %rd11, 16;\n"
    "  mul.wide.u32   %rd105, %r1266, %r119;\n"
    "  shl.b64   %rd106, %rd105, 1;\n"
    "  add.s64   %rd15, %rd106, %rd104;\n"
    "  add.s64   %rd16, %rd15, 48;\n"
    "  add.s64   %rd17, %rd15, 32;\n"
    "  add.s64   %rd18, %rd15, 16;\n"
    "  mul.wide.u32   %rd107, %r1265, %r119;\n"
    "  shl.b64   %rd108, %rd107, 1;\n"
    "  add.s64   %rd19, %rd108, %rd104;\n"
    "  add.s64   %rd20, %rd19, 48;\n"
    "  add.s64   %rd21, %rd19, 32;\n"
    "  add.s64   %rd22, %rd19, 16;\n"
    "  mul.wide.u32   %rd109, %r8, %r119;\n"
    "  shl.b64   %rd110, %rd109, 1;\n"
    "  add.s64   %rd23, %rd110, %rd104;\n"
    "  add.s64   %rd24, %rd23, 48;\n"
    "  add.s64   %rd25, %rd23, 32;\n"
    "  add.s64   %rd26, %rd23, 16;\n"
    "  mov.f32   %f305, 0f00000000;\n"
    "  mov.u32   %r1268, %r3;\n"
    "  mov.f32   %f304, %f305;\n"
    "  mov.f32   %f303, %f305;\n"
    "  mov.f32   %f310, %f305;\n"
    "  mov.f32   %f302, %f305;\n"
    "  mov.f32   %f301, %f305;\n"
    "  mov.f32   %f300, %f305;\n"
    "  mov.f32   %f306, %f305;\n"
    "$L__BB6_12:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.cs.v4.u32 {%r142, %r143, %r144, %r145}, [%rd208];\n"
    "  ld.global.nc.u8   %rs1, [%rd210];\n"
    "  cvt.u32.u16   %r196, %rs1;\n"
    "  setp.eq.s16   %p25, %rs1, 0;\n"
    "  setp.eq.s16   %p26, %rs1, 255;\n"
    "  shl.b32   %r197, %r196, 23;\n"
    "  and.b32    %r198, %r197, 2139095040;\n"
    "  selp.b32   %r199, 2143289344, %r198, %p26;\n"
    "  selp.b32   %r146, 4194304, %r199, %p25;\n"
    "  mov.b32 %f76, %r146;\n"
    "  add.s64   %rd112, %rd207, %rd23;\n"
    "  and.b32    %r154, %r142, 30583;\n"
    "  mov.u32   %r162, 1061109504;\n"
    "  mov.u32   %r163, 1077952576;\n"
    "  prmt.b32 %r147, %r162, %r163, %r154;\n"
    "  mov.u32   %r166, -1065353216;\n"
    "  mov.u32   %r167, -1065336832;\n"
    "  prmt.b32 %r151, %r166, %r167, %r154;\n"
    "  prmt.b32 %r155, %r151, %r147, 0x5140;\n"
    "  prmt.b32 %r158, %r151, %r147, 0x7362;\n"
    "  shl.b32   %r200, %r142, 12;\n"
    "  and.b32    %r201, %r200, 32768;\n"
    "  shl.b32   %r202, %r142, 24;\n"
    "  and.b32    %r203, %r202, -2147483648;\n"
    "  or.b32    %r204, %r201, %r203;\n"
    "  or.b32    %r180, %r204, %r155;\n"
    "  shl.b32   %r205, %r142, 4;\n"
    "  and.b32    %r206, %r205, 32768;\n"
    "  shl.b32   %r207, %r142, 16;\n"
    "  and.b32    %r208, %r207, -2147483648;\n"
    "  or.b32    %r209, %r206, %r208;\n"
    "  or.b32    %r184, %r209, %r158;\n"
    "  shr.u32   %r210, %r142, 16;\n"
    "  and.b32    %r168, %r210, 30583;\n"
    "  prmt.b32 %r161, %r162, %r163, %r168;\n"
    "  prmt.b32 %r165, %r166, %r167, %r168;\n"
    "  prmt.b32 %r169, %r165, %r161, 0x5140;\n"
    "  prmt.b32 %r172, %r165, %r161, 0x7362;\n"
    "  shr.u32   %r211, %r142, 4;\n"
    "  and.b32    %r212, %r211, 32768;\n"
    "  shl.b32   %r213, %r142, 8;\n"
    "  and.b32    %r214, %r213, -2147483648;\n"
    "  or.b32    %r215, %r212, %r214;\n"
    "  or.b32    %r188, %r215, %r169;\n"
    "  shr.u32   %r216, %r142, 12;\n"
    "  and.b32    %r217, %r216, 32768;\n"
    "  and.b32    %r218, %r142, -2147483648;\n"
    "  or.b32    %r219, %r217, %r218;\n"
    "  or.b32    %r192, %r219, %r172;\n"
    "  ld.global.nc.v4.u32 {%r175, %r176, %r177, %r178}, [%rd112];\n"
    "  mov.u32   %r1273, 0;\n"
    "  fma.rn.bf16x2 %r179, %r180, %r175, %r1273;\n"
    "  fma.rn.bf16x2 %r183, %r184, %r176, %r179;\n"
    "  fma.rn.bf16x2 %r187, %r188, %r177, %r183;\n"
    "  fma.rn.bf16x2 %r191, %r192, %r178, %r187;\n"
    "  mov.u32   %r1272, %r1273;\n"
    "  @%p14 bra   $L__BB6_14;\n"
    "  add.s64   %rd202, %rd207, %rd19;\n"
    "  ld.global.nc.v4.u32 {%r220, %r221, %r222, %r223}, [%rd202];\n"
    "  mov.u32   %r227, 0;\n"
    "  fma.rn.bf16x2 %r224, %r180, %r220, %r227;\n"
    "  fma.rn.bf16x2 %r228, %r184, %r221, %r224;\n"
    "  fma.rn.bf16x2 %r232, %r188, %r222, %r228;\n"
    "  fma.rn.bf16x2 %r1272, %r192, %r223, %r232;\n"
    "$L__BB6_14:\n"
    "  @%p15 bra   $L__BB6_16;\n"
    "  add.s64   %rd203, %rd207, %rd15;\n"
    "  ld.global.nc.v4.u32 {%r241, %r242, %r243, %r244}, [%rd203];\n"
    "  mov.u32   %r248, 0;\n"
    "  fma.rn.bf16x2 %r245, %r180, %r241, %r248;\n"
    "  fma.rn.bf16x2 %r249, %r184, %r242, %r245;\n"
    "  fma.rn.bf16x2 %r253, %r188, %r243, %r249;\n"
    "  fma.rn.bf16x2 %r1273, %r192, %r244, %r253;\n"
    "$L__BB6_16:\n"
    "  mov.u32   %r1274, 0;\n"
    "  @%p16 bra   $L__BB6_18;\n"
    "  add.s64   %rd204, %rd207, %rd11;\n"
    "  ld.global.nc.v4.u32 {%r262, %r263, %r264, %r265}, [%rd204];\n"
    "  mov.u32   %r269, 0;\n"
    "  fma.rn.bf16x2 %r266, %r180, %r262, %r269;\n"
    "  fma.rn.bf16x2 %r270, %r184, %r263, %r266;\n"
    "  fma.rn.bf16x2 %r274, %r188, %r264, %r270;\n"
    "  fma.rn.bf16x2 %r1274, %r192, %r265, %r274;\n"
    "$L__BB6_18:\n"
    "  add.s64   %rd116, %rd207, %rd26;\n"
    "  and.b32    %r289, %r143, 30583;\n"
    "  mov.u32   %r297, 1061109504;\n"
    "  mov.u32   %r298, 1077952576;\n"
    "  prmt.b32 %r282, %r297, %r298, %r289;\n"
    "  mov.u32   %r301, -1065353216;\n"
    "  mov.u32   %r302, -1065336832;\n"
    "  prmt.b32 %r286, %r301, %r302, %r289;\n"
    "  prmt.b32 %r290, %r286, %r282, 0x5140;\n"
    "  prmt.b32 %r293, %r286, %r282, 0x7362;\n"
    "  shl.b32   %r330, %r143, 12;\n"
    "  and.b32    %r331, %r330, 32768;\n"
    "  shl.b32   %r332, %r143, 24;\n"
    "  and.b32    %r333, %r332, -2147483648;\n"
    "  or.b32    %r334, %r331, %r333;\n"
    "  or.b32    %r315, %r334, %r290;\n"
    "  shl.b32   %r335, %r143, 4;\n"
    "  and.b32    %r336, %r335, 32768;\n"
    "  shl.b32   %r337, %r143, 16;\n"
    "  and.b32    %r338, %r337, -2147483648;\n"
    "  or.b32    %r339, %r336, %r338;\n"
    "  or.b32    %r319, %r339, %r293;\n"
    "  shr.u32   %r340, %r143, 16;\n"
    "  and.b32    %r303, %r340, 30583;\n"
    "  prmt.b32 %r296, %r297, %r298, %r303;\n"
    "  prmt.b32 %r300, %r301, %r302, %r303;\n"
    "  prmt.b32 %r304, %r300, %r296, 0x5140;\n"
    "  prmt.b32 %r307, %r300, %r296, 0x7362;\n"
    "  shr.u32   %r341, %r143, 4;\n"
    "  and.b32    %r342, %r341, 32768;\n"
    "  shl.b32   %r343, %r143, 8;\n"
    "  and.b32    %r344, %r343, -2147483648;\n"
    "  or.b32    %r345, %r342, %r344;\n"
    "  or.b32    %r323, %r345, %r304;\n"
    "  shr.u32   %r346, %r143, 12;\n"
    "  and.b32    %r347, %r346, 32768;\n"
    "  and.b32    %r348, %r143, -2147483648;\n"
    "  or.b32    %r349, %r347, %r348;\n"
    "  or.b32    %r327, %r349, %r307;\n"
    "  ld.global.nc.v4.u32 {%r310, %r311, %r312, %r313}, [%rd116];\n"
    "  fma.rn.bf16x2 %r314, %r315, %r310, %r191;\n"
    "  fma.rn.bf16x2 %r318, %r319, %r311, %r314;\n"
    "  fma.rn.bf16x2 %r322, %r323, %r312, %r318;\n"
    "  fma.rn.bf16x2 %r326, %r327, %r313, %r322;\n"
    "  @%p14 bra   $L__BB6_20;\n"
    "  add.s64   %rd201, %rd207, %rd22;\n"
    "  ld.global.nc.v4.u32 {%r350, %r351, %r352, %r353}, [%rd201];\n"
    "  fma.rn.bf16x2 %r354, %r315, %r350, %r1272;\n"
    "  fma.rn.bf16x2 %r358, %r319, %r351, %r354;\n"
    "  fma.rn.bf16x2 %r362, %r323, %r352, %r358;\n"
    "  fma.rn.bf16x2 %r1272, %r327, %r353, %r362;\n"
    "$L__BB6_20:\n"
    "  @%p15 bra   $L__BB6_22;\n"
    "  add.s64   %rd205, %rd207, %rd18;\n"
    "  ld.global.nc.v4.u32 {%r370, %r371, %r372, %r373}, [%rd205];\n"
    "  fma.rn.bf16x2 %r374, %r315, %r370, %r1273;\n"
    "  fma.rn.bf16x2 %r378, %r319, %r371, %r374;\n"
    "  fma.rn.bf16x2 %r382, %r323, %r372, %r378;\n"
    "  fma.rn.bf16x2 %r1273, %r327, %r373, %r382;\n"
    "$L__BB6_22:\n"
    "  @%p16 bra   $L__BB6_24;\n"
    "  add.s64   %rd206, %rd207, %rd14;\n"
    "  ld.global.nc.v4.u32 {%r390, %r391, %r392, %r393}, [%rd206];\n"
    "  fma.rn.bf16x2 %r394, %r315, %r390, %r1274;\n"
    "  fma.rn.bf16x2 %r398, %r319, %r391, %r394;\n"
    "  fma.rn.bf16x2 %r402, %r323, %r392, %r398;\n"
    "  fma.rn.bf16x2 %r1274, %r327, %r393, %r402;\n"
    "$L__BB6_24:\n"
    "  add.s64   %rd120, %rd207, %rd25;\n"
    "  and.b32    %r417, %r144, 30583;\n"
    "  mov.u32   %r425, 1061109504;\n"
    "  mov.u32   %r426, 1077952576;\n"
    "  prmt.b32 %r410, %r425, %r426, %r417;\n"
    "  mov.u32   %r429, -1065353216;\n"
    "  mov.u32   %r430, -1065336832;\n"
    "  prmt.b32 %r414, %r429, %r430, %r417;\n"
    "  prmt.b32 %r418, %r414, %r410, 0x5140;\n"
    "  prmt.b32 %r421, %r414, %r410, 0x7362;\n"
    "  shl.b32   %r458, %r144, 12;\n"
    "  and.b32    %r459, %r458, 32768;\n"
    "  shl.b32   %r460, %r144, 24;\n"
    "  and.b32    %r461, %r460, -2147483648;\n"
    "  or.b32    %r462, %r459, %r461;\n"
    "  or.b32    %r443, %r462, %r418;\n"
    "  shl.b32   %r463, %r144, 4;\n"
    "  and.b32    %r464, %r463, 32768;\n"
    "  shl.b32   %r465, %r144, 16;\n"
    "  and.b32    %r466, %r465, -2147483648;\n"
    "  or.b32    %r467, %r464, %r466;\n"
    "  or.b32    %r447, %r467, %r421;\n"
    "  shr.u32   %r468, %r144, 16;\n"
    "  and.b32    %r431, %r468, 30583;\n"
    "  prmt.b32 %r424, %r425, %r426, %r431;\n"
    "  prmt.b32 %r428, %r429, %r430, %r431;\n"
    "  prmt.b32 %r432, %r428, %r424, 0x5140;\n"
    "  prmt.b32 %r435, %r428, %r424, 0x7362;\n"
    "  shr.u32   %r469, %r144, 4;\n"
    "  and.b32    %r470, %r469, 32768;\n"
    "  shl.b32   %r471, %r144, 8;\n"
    "  and.b32    %r472, %r471, -2147483648;\n"
    "  or.b32    %r473, %r470, %r472;\n"
    "  or.b32    %r451, %r473, %r432;\n"
    "  shr.u32   %r474, %r144, 12;\n"
    "  and.b32    %r475, %r474, 32768;\n"
    "  and.b32    %r476, %r144, -2147483648;\n"
    "  or.b32    %r477, %r475, %r476;\n"
    "  or.b32    %r455, %r477, %r435;\n"
    "  ld.global.nc.v4.u32 {%r438, %r439, %r440, %r441}, [%rd120];\n"
    "  fma.rn.bf16x2 %r442, %r443, %r438, %r326;\n"
    "  fma.rn.bf16x2 %r446, %r447, %r439, %r442;\n"
    "  fma.rn.bf16x2 %r450, %r451, %r440, %r446;\n"
    "  fma.rn.bf16x2 %r454, %r455, %r441, %r450;\n"
    "  @%p14 bra   $L__BB6_26;\n"
    "  add.s64   %rd192, %rd207, %rd21;\n"
    "  ld.global.nc.v4.u32 {%r478, %r479, %r480, %r481}, [%rd192];\n"
    "  fma.rn.bf16x2 %r482, %r443, %r478, %r1272;\n"
    "  fma.rn.bf16x2 %r486, %r447, %r479, %r482;\n"
    "  fma.rn.bf16x2 %r490, %r451, %r480, %r486;\n"
    "  fma.rn.bf16x2 %r1272, %r455, %r481, %r490;\n"
    "$L__BB6_26:\n"
    "  @%p15 bra   $L__BB6_28;\n"
    "  add.s64   %rd197, %rd207, %rd17;\n"
    "  ld.global.nc.v4.u32 {%r498, %r499, %r500, %r501}, [%rd197];\n"
    "  fma.rn.bf16x2 %r502, %r443, %r498, %r1273;\n"
    "  fma.rn.bf16x2 %r506, %r447, %r499, %r502;\n"
    "  fma.rn.bf16x2 %r510, %r451, %r500, %r506;\n"
    "  fma.rn.bf16x2 %r1273, %r455, %r501, %r510;\n"
    "$L__BB6_28:\n"
    "  @%p16 bra   $L__BB6_30;\n"
    "  add.s64   %rd196, %rd207, %rd13;\n"
    "  ld.global.nc.v4.u32 {%r518, %r519, %r520, %r521}, [%rd196];\n"
    "  fma.rn.bf16x2 %r522, %r443, %r518, %r1274;\n"
    "  fma.rn.bf16x2 %r526, %r447, %r519, %r522;\n"
    "  fma.rn.bf16x2 %r530, %r451, %r520, %r526;\n"
    "  fma.rn.bf16x2 %r1274, %r455, %r521, %r530;\n"
    "$L__BB6_30:\n"
    "  add.s64   %rd124, %rd207, %rd24;\n"
    "  and.b32    %r545, %r145, 30583;\n"
    "  mov.u32   %r553, 1061109504;\n"
    "  mov.u32   %r554, 1077952576;\n"
    "  prmt.b32 %r538, %r553, %r554, %r545;\n"
    "  mov.u32   %r557, -1065353216;\n"
    "  mov.u32   %r558, -1065336832;\n"
    "  prmt.b32 %r542, %r557, %r558, %r545;\n"
    "  prmt.b32 %r546, %r542, %r538, 0x5140;\n"
    "  prmt.b32 %r549, %r542, %r538, 0x7362;\n"
    "  shl.b32   %r586, %r145, 12;\n"
    "  and.b32    %r587, %r586, 32768;\n"
    "  shl.b32   %r588, %r145, 24;\n"
    "  and.b32    %r589, %r588, -2147483648;\n"
    "  or.b32    %r590, %r587, %r589;\n"
    "  or.b32    %r571, %r590, %r546;\n"
    "  shl.b32   %r591, %r145, 4;\n"
    "  and.b32    %r592, %r591, 32768;\n"
    "  shl.b32   %r593, %r145, 16;\n"
    "  and.b32    %r594, %r593, -2147483648;\n"
    "  or.b32    %r595, %r592, %r594;\n"
    "  or.b32    %r575, %r595, %r549;\n"
    "  shr.u32   %r596, %r145, 16;\n"
    "  and.b32    %r559, %r596, 30583;\n"
    "  prmt.b32 %r552, %r553, %r554, %r559;\n"
    "  prmt.b32 %r556, %r557, %r558, %r559;\n"
    "  prmt.b32 %r560, %r556, %r552, 0x5140;\n"
    "  prmt.b32 %r563, %r556, %r552, 0x7362;\n"
    "  shr.u32   %r597, %r145, 4;\n"
    "  and.b32    %r598, %r597, 32768;\n"
    "  shl.b32   %r599, %r145, 8;\n"
    "  and.b32    %r600, %r599, -2147483648;\n"
    "  or.b32    %r601, %r598, %r600;\n"
    "  or.b32    %r579, %r601, %r560;\n"
    "  shr.u32   %r602, %r145, 12;\n"
    "  and.b32    %r603, %r602, 32768;\n"
    "  and.b32    %r604, %r145, -2147483648;\n"
    "  or.b32    %r605, %r603, %r604;\n"
    "  or.b32    %r583, %r605, %r563;\n"
    "  ld.global.nc.v4.u32 {%r566, %r567, %r568, %r569}, [%rd124];\n"
    "  fma.rn.bf16x2 %r570, %r571, %r566, %r454;\n"
    "  fma.rn.bf16x2 %r574, %r575, %r567, %r570;\n"
    "  fma.rn.bf16x2 %r578, %r579, %r568, %r574;\n"
    "  fma.rn.bf16x2 %r582, %r583, %r569, %r578;\n"
    "  @%p14 bra   $L__BB6_32;\n"
    "  add.s64   %rd198, %rd207, %rd20;\n"
    "  ld.global.nc.v4.u32 {%r606, %r607, %r608, %r609}, [%rd198];\n"
    "  fma.rn.bf16x2 %r610, %r571, %r606, %r1272;\n"
    "  fma.rn.bf16x2 %r614, %r575, %r607, %r610;\n"
    "  fma.rn.bf16x2 %r618, %r579, %r608, %r614;\n"
    "  fma.rn.bf16x2 %r1272, %r583, %r609, %r618;\n"
    "$L__BB6_32:\n"
    "  @%p15 bra   $L__BB6_34;\n"
    "  add.s64   %rd199, %rd207, %rd16;\n"
    "  ld.global.nc.v4.u32 {%r626, %r627, %r628, %r629}, [%rd199];\n"
    "  fma.rn.bf16x2 %r630, %r571, %r626, %r1273;\n"
    "  fma.rn.bf16x2 %r634, %r575, %r627, %r630;\n"
    "  fma.rn.bf16x2 %r638, %r579, %r628, %r634;\n"
    "  fma.rn.bf16x2 %r1273, %r583, %r629, %r638;\n"
    "$L__BB6_34:\n"
    "  @%p16 bra   $L__BB6_36;\n"
    "  add.s64   %rd200, %rd207, %rd12;\n"
    "  ld.global.nc.v4.u32 {%r646, %r647, %r648, %r649}, [%rd200];\n"
    "  fma.rn.bf16x2 %r650, %r571, %r646, %r1274;\n"
    "  fma.rn.bf16x2 %r654, %r575, %r647, %r650;\n"
    "  fma.rn.bf16x2 %r658, %r579, %r648, %r654;\n"
    "  fma.rn.bf16x2 %r1274, %r583, %r649, %r658;\n"
    "$L__BB6_36:\n"
    "  shl.b32   %r666, %r582, 16;\n"
    "  mov.b32 %f77, %r666;\n"
    "  and.b32    %r667, %r582, -65536;\n"
    "  mov.b32 %f78, %r667;\n"
    "  add.f32   %f80, %f77, %f78;\n"
    "  fma.rn.f32 %f306, %f80, %f76, %f306;\n"
    "  @%p14 bra   $L__BB6_38;\n"
    "  shl.b32   %r668, %r1272, 16;\n"
    "  mov.b32 %f83, %r668;\n"
    "  and.b32    %r669, %r1272, -65536;\n"
    "  mov.b32 %f84, %r669;\n"
    "  add.f32   %f86, %f83, %f84;\n"
    "  fma.rn.f32 %f300, %f86, %f76, %f300;\n"
    "$L__BB6_38:\n"
    "  @%p15 bra   $L__BB6_40;\n"
    "  shl.b32   %r670, %r1273, 16;\n"
    "  mov.b32 %f89, %r670;\n"
    "  and.b32    %r671, %r1273, -65536;\n"
    "  mov.b32 %f90, %r671;\n"
    "  add.f32   %f92, %f89, %f90;\n"
    "  fma.rn.f32 %f301, %f92, %f76, %f301;\n"
    "$L__BB6_40:\n"
    "  @%p16 bra   $L__BB6_42;\n"
    "  shl.b32   %r672, %r1274, 16;\n"
    "  mov.b32 %f95, %r672;\n"
    "  and.b32    %r673, %r1274, -65536;\n"
    "  mov.b32 %f96, %r673;\n"
    "  add.f32   %f98, %f95, %f96;\n"
    "  fma.rn.f32 %f302, %f98, %f76, %f302;\n"
    "$L__BB6_42:\n"
    "  add.s64   %rd188, %rd207, %rd23;\n"
    "  ld.global.cs.v4.u32 {%r674, %r675, %r676, %r677}, [%rd209];\n"
    "  ld.global.nc.u8   %rs3, [%rd211];\n"
    "  cvt.u32.u16   %r728, %rs3;\n"
    "  setp.eq.s16   %p42, %rs3, 0;\n"
    "  setp.eq.s16   %p43, %rs3, 255;\n"
    "  shl.b32   %r729, %r728, 23;\n"
    "  and.b32    %r730, %r729, 2139095040;\n"
    "  selp.b32   %r731, 2143289344, %r730, %p43;\n"
    "  selp.b32   %r678, 4194304, %r731, %p42;\n"
    "  mov.b32 %f101, %r678;\n"
    "  and.b32    %r686, %r674, 30583;\n"
    "  mov.u32   %r694, 1061109504;\n"
    "  mov.u32   %r695, 1077952576;\n"
    "  prmt.b32 %r679, %r694, %r695, %r686;\n"
    "  mov.u32   %r698, -1065353216;\n"
    "  mov.u32   %r699, -1065336832;\n"
    "  prmt.b32 %r683, %r698, %r699, %r686;\n"
    "  prmt.b32 %r687, %r683, %r679, 0x5140;\n"
    "  prmt.b32 %r690, %r683, %r679, 0x7362;\n"
    "  shl.b32   %r732, %r674, 12;\n"
    "  and.b32    %r733, %r732, 32768;\n"
    "  shl.b32   %r734, %r674, 24;\n"
    "  and.b32    %r735, %r734, -2147483648;\n"
    "  or.b32    %r736, %r733, %r735;\n"
    "  or.b32    %r712, %r736, %r687;\n"
    "  shl.b32   %r737, %r674, 4;\n"
    "  and.b32    %r738, %r737, 32768;\n"
    "  shl.b32   %r739, %r674, 16;\n"
    "  and.b32    %r740, %r739, -2147483648;\n"
    "  or.b32    %r741, %r738, %r740;\n"
    "  or.b32    %r716, %r741, %r690;\n"
    "  shr.u32   %r742, %r674, 16;\n"
    "  and.b32    %r700, %r742, 30583;\n"
    "  prmt.b32 %r693, %r694, %r695, %r700;\n"
    "  prmt.b32 %r697, %r698, %r699, %r700;\n"
    "  prmt.b32 %r701, %r697, %r693, 0x5140;\n"
    "  prmt.b32 %r704, %r697, %r693, 0x7362;\n"
    "  shr.u32   %r743, %r674, 4;\n"
    "  and.b32    %r744, %r743, 32768;\n"
    "  shl.b32   %r745, %r674, 8;\n"
    "  and.b32    %r746, %r745, -2147483648;\n"
    "  or.b32    %r747, %r744, %r746;\n"
    "  or.b32    %r720, %r747, %r701;\n"
    "  shr.u32   %r748, %r674, 12;\n"
    "  and.b32    %r749, %r748, 32768;\n"
    "  and.b32    %r750, %r674, -2147483648;\n"
    "  or.b32    %r751, %r749, %r750;\n"
    "  or.b32    %r724, %r751, %r704;\n"
    "  ld.global.nc.v4.u32 {%r707, %r708, %r709, %r710}, [%rd188];\n"
    "  mov.u32   %r1285, 0;\n"
    "  fma.rn.bf16x2 %r711, %r712, %r707, %r1285;\n"
    "  fma.rn.bf16x2 %r715, %r716, %r708, %r711;\n"
    "  fma.rn.bf16x2 %r719, %r720, %r709, %r715;\n"
    "  fma.rn.bf16x2 %r723, %r724, %r710, %r719;\n"
    "  mov.u32   %r1284, %r1285;\n"
    "  @%p14 bra   $L__BB6_44;\n"
    "  add.s64   %rd191, %rd207, %rd19;\n"
    "  ld.global.nc.v4.u32 {%r752, %r753, %r754, %r755}, [%rd191];\n"
    "  mov.u32   %r759, 0;\n"
    "  fma.rn.bf16x2 %r756, %r712, %r752, %r759;\n"
    "  fma.rn.bf16x2 %r760, %r716, %r753, %r756;\n"
    "  fma.rn.bf16x2 %r764, %r720, %r754, %r760;\n"
    "  fma.rn.bf16x2 %r1284, %r724, %r755, %r764;\n"
    "$L__BB6_44:\n"
    "  @%p15 bra   $L__BB6_46;\n"
    "  add.s64   %rd190, %rd207, %rd15;\n"
    "  ld.global.nc.v4.u32 {%r773, %r774, %r775, %r776}, [%rd190];\n"
    "  mov.u32   %r780, 0;\n"
    "  fma.rn.bf16x2 %r777, %r712, %r773, %r780;\n"
    "  fma.rn.bf16x2 %r781, %r716, %r774, %r777;\n"
    "  fma.rn.bf16x2 %r785, %r720, %r775, %r781;\n"
    "  fma.rn.bf16x2 %r1285, %r724, %r776, %r785;\n"
    "$L__BB6_46:\n"
    "  mov.u32   %r1286, 0;\n"
    "  @%p16 bra   $L__BB6_48;\n"
    "  add.s64   %rd189, %rd207, %rd11;\n"
    "  ld.global.nc.v4.u32 {%r794, %r795, %r796, %r797}, [%rd189];\n"
    "  mov.u32   %r801, 0;\n"
    "  fma.rn.bf16x2 %r798, %r712, %r794, %r801;\n"
    "  fma.rn.bf16x2 %r802, %r716, %r795, %r798;\n"
    "  fma.rn.bf16x2 %r806, %r720, %r796, %r802;\n"
    "  fma.rn.bf16x2 %r1286, %r724, %r797, %r806;\n"
    "$L__BB6_48:\n"
    "  add.s64   %rd176, %rd207, %rd26;\n"
    "  and.b32    %r821, %r675, 30583;\n"
    "  mov.u32   %r829, 1061109504;\n"
    "  mov.u32   %r830, 1077952576;\n"
    "  prmt.b32 %r814, %r829, %r830, %r821;\n"
    "  mov.u32   %r833, -1065353216;\n"
    "  mov.u32   %r834, -1065336832;\n"
    "  prmt.b32 %r818, %r833, %r834, %r821;\n"
    "  prmt.b32 %r822, %r818, %r814, 0x5140;\n"
    "  prmt.b32 %r825, %r818, %r814, 0x7362;\n"
    "  shl.b32   %r862, %r675, 12;\n"
    "  and.b32    %r863, %r862, 32768;\n"
    "  shl.b32   %r864, %r675, 24;\n"
    "  and.b32    %r865, %r864, -2147483648;\n"
    "  or.b32    %r866, %r863, %r865;\n"
    "  or.b32    %r847, %r866, %r822;\n"
    "  shl.b32   %r867, %r675, 4;\n"
    "  and.b32    %r868, %r867, 32768;\n"
    "  shl.b32   %r869, %r675, 16;\n"
    "  and.b32    %r870, %r869, -2147483648;\n"
    "  or.b32    %r871, %r868, %r870;\n"
    "  or.b32    %r851, %r871, %r825;\n"
    "  shr.u32   %r872, %r675, 16;\n"
    "  and.b32    %r835, %r872, 30583;\n"
    "  prmt.b32 %r828, %r829, %r830, %r835;\n"
    "  prmt.b32 %r832, %r833, %r834, %r835;\n"
    "  prmt.b32 %r836, %r832, %r828, 0x5140;\n"
    "  prmt.b32 %r839, %r832, %r828, 0x7362;\n"
    "  shr.u32   %r873, %r675, 4;\n"
    "  and.b32    %r874, %r873, 32768;\n"
    "  shl.b32   %r875, %r675, 8;\n"
    "  and.b32    %r876, %r875, -2147483648;\n"
    "  or.b32    %r877, %r874, %r876;\n"
    "  or.b32    %r855, %r877, %r836;\n"
    "  shr.u32   %r878, %r675, 12;\n"
    "  and.b32    %r879, %r878, 32768;\n"
    "  and.b32    %r880, %r675, -2147483648;\n"
    "  or.b32    %r881, %r879, %r880;\n"
    "  or.b32    %r859, %r881, %r839;\n"
    "  ld.global.nc.v4.u32 {%r842, %r843, %r844, %r845}, [%rd176];\n"
    "  fma.rn.bf16x2 %r846, %r847, %r842, %r723;\n"
    "  fma.rn.bf16x2 %r850, %r851, %r843, %r846;\n"
    "  fma.rn.bf16x2 %r854, %r855, %r844, %r850;\n"
    "  fma.rn.bf16x2 %r858, %r859, %r845, %r854;\n"
    "  @%p14 bra   $L__BB6_50;\n"
    "  add.s64   %rd187, %rd207, %rd22;\n"
    "  ld.global.nc.v4.u32 {%r882, %r883, %r884, %r885}, [%rd187];\n"
    "  fma.rn.bf16x2 %r886, %r847, %r882, %r1284;\n"
    "  fma.rn.bf16x2 %r890, %r851, %r883, %r886;\n"
    "  fma.rn.bf16x2 %r894, %r855, %r884, %r890;\n"
    "  fma.rn.bf16x2 %r1284, %r859, %r885, %r894;\n"
    "$L__BB6_50:\n"
    "  @%p15 bra   $L__BB6_52;\n"
    "  add.s64   %rd186, %rd207, %rd18;\n"
    "  ld.global.nc.v4.u32 {%r902, %r903, %r904, %r905}, [%rd186];\n"
    "  fma.rn.bf16x2 %r906, %r847, %r902, %r1285;\n"
    "  fma.rn.bf16x2 %r910, %r851, %r903, %r906;\n"
    "  fma.rn.bf16x2 %r914, %r855, %r904, %r910;\n"
    "  fma.rn.bf16x2 %r1285, %r859, %r905, %r914;\n"
    "$L__BB6_52:\n"
    "  @%p16 bra   $L__BB6_54;\n"
    "  add.s64   %rd185, %rd207, %rd14;\n"
    "  ld.global.nc.v4.u32 {%r922, %r923, %r924, %r925}, [%rd185];\n"
    "  fma.rn.bf16x2 %r926, %r847, %r922, %r1286;\n"
    "  fma.rn.bf16x2 %r930, %r851, %r923, %r926;\n"
    "  fma.rn.bf16x2 %r934, %r855, %r924, %r930;\n"
    "  fma.rn.bf16x2 %r1286, %r859, %r925, %r934;\n"
    "$L__BB6_54:\n"
    "  add.s64   %rd177, %rd207, %rd25;\n"
    "  and.b32    %r949, %r676, 30583;\n"
    "  mov.u32   %r957, 1061109504;\n"
    "  mov.u32   %r958, 1077952576;\n"
    "  prmt.b32 %r942, %r957, %r958, %r949;\n"
    "  mov.u32   %r961, -1065353216;\n"
    "  mov.u32   %r962, -1065336832;\n"
    "  prmt.b32 %r946, %r961, %r962, %r949;\n"
    "  prmt.b32 %r950, %r946, %r942, 0x5140;\n"
    "  prmt.b32 %r953, %r946, %r942, 0x7362;\n"
    "  shl.b32   %r990, %r676, 12;\n"
    "  and.b32    %r991, %r990, 32768;\n"
    "  shl.b32   %r992, %r676, 24;\n"
    "  and.b32    %r993, %r992, -2147483648;\n"
    "  or.b32    %r994, %r991, %r993;\n"
    "  or.b32    %r975, %r994, %r950;\n"
    "  shl.b32   %r995, %r676, 4;\n"
    "  and.b32    %r996, %r995, 32768;\n"
    "  shl.b32   %r997, %r676, 16;\n"
    "  and.b32    %r998, %r997, -2147483648;\n"
    "  or.b32    %r999, %r996, %r998;\n"
    "  or.b32    %r979, %r999, %r953;\n"
    "  shr.u32   %r1000, %r676, 16;\n"
    "  and.b32    %r963, %r1000, 30583;\n"
    "  prmt.b32 %r956, %r957, %r958, %r963;\n"
    "  prmt.b32 %r960, %r961, %r962, %r963;\n"
    "  prmt.b32 %r964, %r960, %r956, 0x5140;\n"
    "  prmt.b32 %r967, %r960, %r956, 0x7362;\n"
    "  shr.u32   %r1001, %r676, 4;\n"
    "  and.b32    %r1002, %r1001, 32768;\n"
    "  shl.b32   %r1003, %r676, 8;\n"
    "  and.b32    %r1004, %r1003, -2147483648;\n"
    "  or.b32    %r1005, %r1002, %r1004;\n"
    "  or.b32    %r983, %r1005, %r964;\n"
    "  shr.u32   %r1006, %r676, 12;\n"
    "  and.b32    %r1007, %r1006, 32768;\n"
    "  and.b32    %r1008, %r676, -2147483648;\n"
    "  or.b32    %r1009, %r1007, %r1008;\n"
    "  or.b32    %r987, %r1009, %r967;\n"
    "  ld.global.nc.v4.u32 {%r970, %r971, %r972, %r973}, [%rd177];\n"
    "  fma.rn.bf16x2 %r974, %r975, %r970, %r858;\n"
    "  fma.rn.bf16x2 %r978, %r979, %r971, %r974;\n"
    "  fma.rn.bf16x2 %r982, %r983, %r972, %r978;\n"
    "  fma.rn.bf16x2 %r986, %r987, %r973, %r982;\n"
    "  @%p14 bra   $L__BB6_56;\n"
    "  add.s64   %rd184, %rd207, %rd21;\n"
    "  ld.global.nc.v4.u32 {%r1010, %r1011, %r1012, %r1013}, [%rd184];\n"
    "  fma.rn.bf16x2 %r1014, %r975, %r1010, %r1284;\n"
    "  fma.rn.bf16x2 %r1018, %r979, %r1011, %r1014;\n"
    "  fma.rn.bf16x2 %r1022, %r983, %r1012, %r1018;\n"
    "  fma.rn.bf16x2 %r1284, %r987, %r1013, %r1022;\n"
    "$L__BB6_56:\n"
    "  @%p15 bra   $L__BB6_58;\n"
    "  add.s64   %rd183, %rd207, %rd17;\n"
    "  ld.global.nc.v4.u32 {%r1030, %r1031, %r1032, %r1033}, [%rd183];\n"
    "  fma.rn.bf16x2 %r1034, %r975, %r1030, %r1285;\n"
    "  fma.rn.bf16x2 %r1038, %r979, %r1031, %r1034;\n"
    "  fma.rn.bf16x2 %r1042, %r983, %r1032, %r1038;\n"
    "  fma.rn.bf16x2 %r1285, %r987, %r1033, %r1042;\n"
    "$L__BB6_58:\n"
    "  @%p16 bra   $L__BB6_60;\n"
    "  add.s64   %rd182, %rd207, %rd13;\n"
    "  ld.global.nc.v4.u32 {%r1050, %r1051, %r1052, %r1053}, [%rd182];\n"
    "  fma.rn.bf16x2 %r1054, %r975, %r1050, %r1286;\n"
    "  fma.rn.bf16x2 %r1058, %r979, %r1051, %r1054;\n"
    "  fma.rn.bf16x2 %r1062, %r983, %r1052, %r1058;\n"
    "  fma.rn.bf16x2 %r1286, %r987, %r1053, %r1062;\n"
    "$L__BB6_60:\n"
    "  add.s64   %rd178, %rd207, %rd24;\n"
    "  and.b32    %r1077, %r677, 30583;\n"
    "  mov.u32   %r1085, 1061109504;\n"
    "  mov.u32   %r1086, 1077952576;\n"
    "  prmt.b32 %r1070, %r1085, %r1086, %r1077;\n"
    "  mov.u32   %r1089, -1065353216;\n"
    "  mov.u32   %r1090, -1065336832;\n"
    "  prmt.b32 %r1074, %r1089, %r1090, %r1077;\n"
    "  prmt.b32 %r1078, %r1074, %r1070, 0x5140;\n"
    "  prmt.b32 %r1081, %r1074, %r1070, 0x7362;\n"
    "  shl.b32   %r1118, %r677, 12;\n"
    "  and.b32    %r1119, %r1118, 32768;\n"
    "  shl.b32   %r1120, %r677, 24;\n"
    "  and.b32    %r1121, %r1120, -2147483648;\n"
    "  or.b32    %r1122, %r1119, %r1121;\n"
    "  or.b32    %r1103, %r1122, %r1078;\n"
    "  shl.b32   %r1123, %r677, 4;\n"
    "  and.b32    %r1124, %r1123, 32768;\n"
    "  shl.b32   %r1125, %r677, 16;\n"
    "  and.b32    %r1126, %r1125, -2147483648;\n"
    "  or.b32    %r1127, %r1124, %r1126;\n"
    "  or.b32    %r1107, %r1127, %r1081;\n"
    "  shr.u32   %r1128, %r677, 16;\n"
    "  and.b32    %r1091, %r1128, 30583;\n"
    "  prmt.b32 %r1084, %r1085, %r1086, %r1091;\n"
    "  prmt.b32 %r1088, %r1089, %r1090, %r1091;\n"
    "  prmt.b32 %r1092, %r1088, %r1084, 0x5140;\n"
    "  prmt.b32 %r1095, %r1088, %r1084, 0x7362;\n"
    "  shr.u32   %r1129, %r677, 4;\n"
    "  and.b32    %r1130, %r1129, 32768;\n"
    "  shl.b32   %r1131, %r677, 8;\n"
    "  and.b32    %r1132, %r1131, -2147483648;\n"
    "  or.b32    %r1133, %r1130, %r1132;\n"
    "  or.b32    %r1111, %r1133, %r1092;\n"
    "  shr.u32   %r1134, %r677, 12;\n"
    "  and.b32    %r1135, %r1134, 32768;\n"
    "  and.b32    %r1136, %r677, -2147483648;\n"
    "  or.b32    %r1137, %r1135, %r1136;\n"
    "  or.b32    %r1115, %r1137, %r1095;\n"
    "  ld.global.nc.v4.u32 {%r1098, %r1099, %r1100, %r1101}, [%rd178];\n"
    "  fma.rn.bf16x2 %r1102, %r1103, %r1098, %r986;\n"
    "  fma.rn.bf16x2 %r1106, %r1107, %r1099, %r1102;\n"
    "  fma.rn.bf16x2 %r1110, %r1111, %r1100, %r1106;\n"
    "  fma.rn.bf16x2 %r1114, %r1115, %r1101, %r1110;\n"
    "  @%p14 bra   $L__BB6_62;\n"
    "  add.s64   %rd181, %rd207, %rd20;\n"
    "  ld.global.nc.v4.u32 {%r1138, %r1139, %r1140, %r1141}, [%rd181];\n"
    "  fma.rn.bf16x2 %r1142, %r1103, %r1138, %r1284;\n"
    "  fma.rn.bf16x2 %r1146, %r1107, %r1139, %r1142;\n"
    "  fma.rn.bf16x2 %r1150, %r1111, %r1140, %r1146;\n"
    "  fma.rn.bf16x2 %r1284, %r1115, %r1141, %r1150;\n"
    "$L__BB6_62:\n"
    "  @%p15 bra   $L__BB6_64;\n"
    "  add.s64   %rd180, %rd207, %rd16;\n"
    "  ld.global.nc.v4.u32 {%r1158, %r1159, %r1160, %r1161}, [%rd180];\n"
    "  fma.rn.bf16x2 %r1162, %r1103, %r1158, %r1285;\n"
    "  fma.rn.bf16x2 %r1166, %r1107, %r1159, %r1162;\n"
    "  fma.rn.bf16x2 %r1170, %r1111, %r1160, %r1166;\n"
    "  fma.rn.bf16x2 %r1285, %r1115, %r1161, %r1170;\n"
    "$L__BB6_64:\n"
    "  @%p16 bra   $L__BB6_66;\n"
    "  add.s64   %rd179, %rd207, %rd12;\n"
    "  ld.global.nc.v4.u32 {%r1178, %r1179, %r1180, %r1181}, [%rd179];\n"
    "  fma.rn.bf16x2 %r1182, %r1103, %r1178, %r1286;\n"
    "  fma.rn.bf16x2 %r1186, %r1107, %r1179, %r1182;\n"
    "  fma.rn.bf16x2 %r1190, %r1111, %r1180, %r1186;\n"
    "  fma.rn.bf16x2 %r1286, %r1115, %r1181, %r1190;\n"
    "$L__BB6_66:\n"
    "  shl.b32   %r1198, %r1114, 16;\n"
    "  mov.b32 %f102, %r1198;\n"
    "  and.b32    %r1199, %r1114, -65536;\n"
    "  mov.b32 %f103, %r1199;\n"
    "  add.f32   %f105, %f102, %f103;\n"
    "  fma.rn.f32 %f310, %f105, %f101, %f310;\n"
    "  @%p14 bra   $L__BB6_68;\n"
    "  shl.b32   %r1200, %r1284, 16;\n"
    "  mov.b32 %f108, %r1200;\n"
    "  and.b32    %r1201, %r1284, -65536;\n"
    "  mov.b32 %f109, %r1201;\n"
    "  add.f32   %f111, %f108, %f109;\n"
    "  fma.rn.f32 %f303, %f111, %f101, %f303;\n"
    "$L__BB6_68:\n"
    "  @%p15 bra   $L__BB6_70;\n"
    "  shl.b32   %r1202, %r1285, 16;\n"
    "  mov.b32 %f114, %r1202;\n"
    "  and.b32    %r1203, %r1285, -65536;\n"
    "  mov.b32 %f115, %r1203;\n"
    "  add.f32   %f117, %f114, %f115;\n"
    "  fma.rn.f32 %f304, %f117, %f101, %f304;\n"
    "$L__BB6_70:\n"
    "  @%p16 bra   $L__BB6_72;\n"
    "  shl.b32   %r1204, %r1286, 16;\n"
    "  mov.b32 %f120, %r1204;\n"
    "  and.b32    %r1205, %r1286, -65536;\n"
    "  mov.b32 %f121, %r1205;\n"
    "  add.f32   %f123, %f120, %f121;\n"
    "  fma.rn.f32 %f305, %f123, %f101, %f305;\n"
    "$L__BB6_72:\n"
    "  add.s64   %rd211, %rd211, 32;\n"
    "  add.s64   %rd210, %rd210, 32;\n"
    "  add.s64   %rd209, %rd209, 512;\n"
    "  add.s64   %rd208, %rd208, 512;\n"
    "  add.s64   %rd207, %rd207, 2048;\n"
    "  add.s32   %r1268, %r1268, 32;\n"
    "  setp.lt.u32   %p59, %r1268, %r139;\n"
    "  @%p59 bra   $L__BB6_12;\n"
    "$L__BB6_73:\n"
    "  mov.u32   %r1212, 16;\n"
    "  shfl.sync.bfly.b32 %f126, %f306, %r1212, 31, 0xffffffff;\n"
    "  add.f32   %f129, %f306, %f126;\n"
    "  mov.u32   %r1213, 8;\n"
    "  shfl.sync.bfly.b32 %f128, %f129, %r1213, 31, 0xffffffff;\n"
    "  add.f32   %f131, %f129, %f128;\n"
    "  mov.u32   %r1214, 4;\n"
    "  shfl.sync.bfly.b32 %f130, %f131, %r1214, 31, 0xffffffff;\n"
    "  add.f32   %f133, %f131, %f130;\n"
    "  mov.u32   %r1215, 2;\n"
    "  shfl.sync.bfly.b32 %f132, %f133, %r1215, 31, 0xffffffff;\n"
    "  add.f32   %f135, %f133, %f132;\n"
    "  mov.u32   %r1216, 1;\n"
    "  shfl.sync.bfly.b32 %f134, %f135, %r1216, 31, 0xffffffff;\n"
    "  add.f32   %f33, %f135, %f134;\n"
    "  shfl.sync.bfly.b32 %f136, %f310, %r1212, 31, 0xffffffff;\n"
    "  add.f32   %f139, %f310, %f136;\n"
    "  shfl.sync.bfly.b32 %f138, %f139, %r1213, 31, 0xffffffff;\n"
    "  add.f32   %f141, %f139, %f138;\n"
    "  shfl.sync.bfly.b32 %f140, %f141, %r1214, 31, 0xffffffff;\n"
    "  add.f32   %f143, %f141, %f140;\n"
    "  shfl.sync.bfly.b32 %f142, %f143, %r1215, 31, 0xffffffff;\n"
    "  add.f32   %f145, %f143, %f142;\n"
    "  shfl.sync.bfly.b32 %f144, %f145, %r1216, 31, 0xffffffff;\n"
    "  add.f32   %f34, %f145, %f144;\n"
    "  @%p14 bra   $L__BB6_75;\n"
    "  shfl.sync.bfly.b32 %f146, %f300, %r1212, 31, 0xffffffff;\n"
    "  add.f32   %f149, %f300, %f146;\n"
    "  shfl.sync.bfly.b32 %f148, %f149, %r1213, 31, 0xffffffff;\n"
    "  add.f32   %f151, %f149, %f148;\n"
    "  shfl.sync.bfly.b32 %f150, %f151, %r1214, 31, 0xffffffff;\n"
    "  add.f32   %f153, %f151, %f150;\n"
    "  shfl.sync.bfly.b32 %f152, %f153, %r1215, 31, 0xffffffff;\n"
    "  add.f32   %f155, %f153, %f152;\n"
    "  shfl.sync.bfly.b32 %f154, %f155, %r1216, 31, 0xffffffff;\n"
    "  add.f32   %f300, %f155, %f154;\n"
    "  shfl.sync.bfly.b32 %f156, %f303, %r1212, 31, 0xffffffff;\n"
    "  add.f32   %f159, %f303, %f156;\n"
    "  shfl.sync.bfly.b32 %f158, %f159, %r1213, 31, 0xffffffff;\n"
    "  add.f32   %f161, %f159, %f158;\n"
    "  shfl.sync.bfly.b32 %f160, %f161, %r1214, 31, 0xffffffff;\n"
    "  add.f32   %f163, %f161, %f160;\n"
    "  shfl.sync.bfly.b32 %f162, %f163, %r1215, 31, 0xffffffff;\n"
    "  add.f32   %f165, %f163, %f162;\n"
    "  shfl.sync.bfly.b32 %f164, %f165, %r1216, 31, 0xffffffff;\n"
    "  add.f32   %f303, %f165, %f164;\n"
    "$L__BB6_75:\n"
    "  @%p15 bra   $L__BB6_77;\n"
    "  mov.u32   %r1232, 16;\n"
    "  shfl.sync.bfly.b32 %f166, %f301, %r1232, 31, 0xffffffff;\n"
    "  add.f32   %f169, %f301, %f166;\n"
    "  mov.u32   %r1233, 8;\n"
    "  shfl.sync.bfly.b32 %f168, %f169, %r1233, 31, 0xffffffff;\n"
    "  add.f32   %f171, %f169, %f168;\n"
    "  mov.u32   %r1234, 4;\n"
    "  shfl.sync.bfly.b32 %f170, %f171, %r1234, 31, 0xffffffff;\n"
    "  add.f32   %f173, %f171, %f170;\n"
    "  mov.u32   %r1235, 2;\n"
    "  shfl.sync.bfly.b32 %f172, %f173, %r1235, 31, 0xffffffff;\n"
    "  add.f32   %f175, %f173, %f172;\n"
    "  mov.u32   %r1236, 1;\n"
    "  shfl.sync.bfly.b32 %f174, %f175, %r1236, 31, 0xffffffff;\n"
    "  add.f32   %f301, %f175, %f174;\n"
    "  shfl.sync.bfly.b32 %f176, %f304, %r1232, 31, 0xffffffff;\n"
    "  add.f32   %f179, %f304, %f176;\n"
    "  shfl.sync.bfly.b32 %f178, %f179, %r1233, 31, 0xffffffff;\n"
    "  add.f32   %f181, %f179, %f178;\n"
    "  shfl.sync.bfly.b32 %f180, %f181, %r1234, 31, 0xffffffff;\n"
    "  add.f32   %f183, %f181, %f180;\n"
    "  shfl.sync.bfly.b32 %f182, %f183, %r1235, 31, 0xffffffff;\n"
    "  add.f32   %f185, %f183, %f182;\n"
    "  shfl.sync.bfly.b32 %f184, %f185, %r1236, 31, 0xffffffff;\n"
    "  add.f32   %f304, %f185, %f184;\n"
    "$L__BB6_77:\n"
    "  @%p16 bra   $L__BB6_79;\n"
    "  mov.u32   %r1242, 16;\n"
    "  shfl.sync.bfly.b32 %f186, %f302, %r1242, 31, 0xffffffff;\n"
    "  add.f32   %f189, %f302, %f186;\n"
    "  mov.u32   %r1243, 8;\n"
    "  shfl.sync.bfly.b32 %f188, %f189, %r1243, 31, 0xffffffff;\n"
    "  add.f32   %f191, %f189, %f188;\n"
    "  mov.u32   %r1244, 4;\n"
    "  shfl.sync.bfly.b32 %f190, %f191, %r1244, 31, 0xffffffff;\n"
    "  add.f32   %f193, %f191, %f190;\n"
    "  mov.u32   %r1245, 2;\n"
    "  shfl.sync.bfly.b32 %f192, %f193, %r1245, 31, 0xffffffff;\n"
    "  add.f32   %f195, %f193, %f192;\n"
    "  mov.u32   %r1246, 1;\n"
    "  shfl.sync.bfly.b32 %f194, %f195, %r1246, 31, 0xffffffff;\n"
    "  add.f32   %f302, %f195, %f194;\n"
    "  shfl.sync.bfly.b32 %f196, %f305, %r1242, 31, 0xffffffff;\n"
    "  add.f32   %f199, %f305, %f196;\n"
    "  shfl.sync.bfly.b32 %f198, %f199, %r1243, 31, 0xffffffff;\n"
    "  add.f32   %f201, %f199, %f198;\n"
    "  shfl.sync.bfly.b32 %f200, %f201, %r1244, 31, 0xffffffff;\n"
    "  add.f32   %f203, %f201, %f200;\n"
    "  shfl.sync.bfly.b32 %f202, %f203, %r1245, 31, 0xffffffff;\n"
    "  add.f32   %f205, %f203, %f202;\n"
    "  shfl.sync.bfly.b32 %f204, %f205, %r1246, 31, 0xffffffff;\n"
    "  add.f32   %f305, %f205, %f204;\n"
    "$L__BB6_79:\n"
    "  setp.ne.s32   %p63, %r3, 0;\n"
    "  @%p63 bra   $L__BB6_91;\n"
    "  ld.param.f32   %f284, [mxfp4_moe_gate_up_swiglu_param_17];\n"
    "  ld.param.u32   %r1261, [mxfp4_moe_gate_up_swiglu_param_14];\n"
    "  cvt.u64.u32   %rd195, %r128;\n"
    "  shl.b64   %rd194, %rd195, 2;\n"
    "  ld.param.u64   %rd193, [mxfp4_moe_gate_up_swiglu_param_3];\n"
    "  cvta.to.global.u64   %rd145, %rd193;\n"
    "  shl.b64   %rd146, %rd6, 1;\n"
    "  add.s64   %rd147, %rd145, %rd146;\n"
    "  ld.global.nc.u16   %rs5, [%rd147];\n"
    "  cvt.u32.u16   %r1249, %rs5;\n"
    "  shl.b32   %r1247, %r1249, 16;\n"
    "  mov.b32 %f206, %r1247;\n"
    "  ld.global.nc.u16   %rs6, [%rd147+2];\n"
    "  cvt.u32.u16   %r1250, %rs6;\n"
    "  shl.b32   %r1248, %r1250, 16;\n"
    "  mov.b32 %f207, %r1248;\n"
    "  add.s64   %rd149, %rd2, %rd194;\n"
    "  ld.global.nc.u32   %r113, [%rd149];\n"
    "  add.f32   %f209, %f33, %f206;\n"
    "  min.f32 %f208, %f209, %f284;\n"
    "  add.f32   %f212, %f34, %f207;\n"
    "  neg.f32   %f213, %f284;\n"
    "  max.f32 %f211, %f212, %f213;\n"
    "  min.f32 %f214, %f211, %f284;\n"
    "  setp.ge.u32   %p64, %r113, %r1261;\n"
    "  @%p64 bra   $L__BB6_82;\n"
    "  ld.param.f32   %f291, [mxfp4_moe_gate_up_swiglu_param_16];\n"
    "  ld.param.u32   %r1260, [mxfp4_moe_gate_up_swiglu_param_12];\n"
    "  add.f32   %f223, %f214, 0f3F800000;\n"
    "  mul.f32   %f224, %f208, %f291;\n"
    "  neg.f32   %f218, %f224;\n"
    "  mov.f32   %f219, 0fC2B00000;\n"
    "  max.f32 %f217, %f218, %f219;\n"
    "  mul.f32   %f221, %f217, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f220, %f221;\n"
    "  add.f32   %f225, %f220, 0f3F800000;\n"
    "  div.rn.f32   %f226, %f208, %f225;\n"
    "  mul.f32   %f222, %f223, %f226;\n"
    "  cvt.rn.bf16.f32 %rs7, %f222;\n"
    "  mul.wide.u32   %rd150, %r113, %r1260;\n"
    "  cvt.u64.u32   %rd151, %r4;\n"
    "  add.s64   %rd152, %rd150, %rd151;\n"
    "  shl.b64   %rd153, %rd152, 1;\n"
    "  add.s64   %rd154, %rd1, %rd153;\n"
    "  st.global.u16   [%rd154], %rs7;\n"
    "$L__BB6_82:\n"
    "  @%p14 bra   $L__BB6_85;\n"
    "  ld.param.f32   %f289, [mxfp4_moe_gate_up_swiglu_param_17];\n"
    "  ld.param.u32   %r1264, [mxfp4_moe_gate_up_swiglu_param_14];\n"
    "  cvt.u32.u64   %r1251, %rd4;\n"
    "  add.s32   %r1252, %r1251, 1;\n"
    "  mul.wide.u32   %rd155, %r1252, 4;\n"
    "  add.s64   %rd156, %rd2, %rd155;\n"
    "  ld.global.nc.u32   %r114, [%rd156];\n"
    "  add.f32   %f228, %f300, %f206;\n"
    "  min.f32 %f227, %f228, %f289;\n"
    "  add.f32   %f231, %f303, %f207;\n"
    "  max.f32 %f230, %f231, %f213;\n"
    "  min.f32 %f233, %f230, %f289;\n"
    "  setp.ge.u32   %p66, %r114, %r1264;\n"
    "  @%p66 bra   $L__BB6_85;\n"
    "  ld.param.f32   %f290, [mxfp4_moe_gate_up_swiglu_param_16];\n"
    "  ld.param.u32   %r1259, [mxfp4_moe_gate_up_swiglu_param_12];\n"
    "  add.f32   %f242, %f233, 0f3F800000;\n"
    "  mul.f32   %f243, %f227, %f290;\n"
    "  neg.f32   %f237, %f243;\n"
    "  mov.f32   %f238, 0fC2B00000;\n"
    "  max.f32 %f236, %f237, %f238;\n"
    "  mul.f32   %f240, %f236, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f239, %f240;\n"
    "  add.f32   %f244, %f239, 0f3F800000;\n"
    "  div.rn.f32   %f245, %f227, %f244;\n"
    "  mul.f32   %f241, %f242, %f245;\n"
    "  cvt.rn.bf16.f32 %rs8, %f241;\n"
    "  mul.wide.u32   %rd157, %r114, %r1259;\n"
    "  cvt.u64.u32   %rd158, %r4;\n"
    "  add.s64   %rd159, %rd157, %rd158;\n"
    "  shl.b64   %rd160, %rd159, 1;\n"
    "  add.s64   %rd161, %rd1, %rd160;\n"
    "  st.global.u16   [%rd161], %rs8;\n"
    "$L__BB6_85:\n"
    "  @%p15 bra   $L__BB6_88;\n"
    "  ld.param.f32   %f287, [mxfp4_moe_gate_up_swiglu_param_17];\n"
    "  ld.param.u32   %r1263, [mxfp4_moe_gate_up_swiglu_param_14];\n"
    "  cvt.u32.u64   %r1253, %rd4;\n"
    "  add.s32   %r1254, %r1253, 2;\n"
    "  mul.wide.u32   %rd162, %r1254, 4;\n"
    "  add.s64   %rd163, %rd2, %rd162;\n"
    "  ld.global.nc.u32   %r115, [%rd163];\n"
    "  add.f32   %f247, %f301, %f206;\n"
    "  min.f32 %f246, %f247, %f287;\n"
    "  add.f32   %f250, %f304, %f207;\n"
    "  max.f32 %f249, %f250, %f213;\n"
    "  min.f32 %f252, %f249, %f287;\n"
    "  setp.ge.u32   %p68, %r115, %r1263;\n"
    "  @%p68 bra   $L__BB6_88;\n"
    "  ld.param.f32   %f288, [mxfp4_moe_gate_up_swiglu_param_16];\n"
    "  ld.param.u32   %r1258, [mxfp4_moe_gate_up_swiglu_param_12];\n"
    "  add.f32   %f261, %f252, 0f3F800000;\n"
    "  mul.f32   %f262, %f246, %f288;\n"
    "  neg.f32   %f256, %f262;\n"
    "  mov.f32   %f257, 0fC2B00000;\n"
    "  max.f32 %f255, %f256, %f257;\n"
    "  mul.f32   %f259, %f255, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f258, %f259;\n"
    "  add.f32   %f263, %f258, 0f3F800000;\n"
    "  div.rn.f32   %f264, %f246, %f263;\n"
    "  mul.f32   %f260, %f261, %f264;\n"
    "  cvt.rn.bf16.f32 %rs9, %f260;\n"
    "  mul.wide.u32   %rd164, %r115, %r1258;\n"
    "  cvt.u64.u32   %rd165, %r4;\n"
    "  add.s64   %rd166, %rd164, %rd165;\n"
    "  shl.b64   %rd167, %rd166, 1;\n"
    "  add.s64   %rd168, %rd1, %rd167;\n"
    "  st.global.u16   [%rd168], %rs9;\n"
    "$L__BB6_88:\n"
    "  @%p16 bra   $L__BB6_91;\n"
    "  ld.param.f32   %f285, [mxfp4_moe_gate_up_swiglu_param_17];\n"
    "  ld.param.u32   %r1262, [mxfp4_moe_gate_up_swiglu_param_14];\n"
    "  cvt.u32.u64   %r1255, %rd4;\n"
    "  add.s32   %r1256, %r1255, 3;\n"
    "  mul.wide.u32   %rd169, %r1256, 4;\n"
    "  add.s64   %rd170, %rd2, %rd169;\n"
    "  ld.global.nc.u32   %r116, [%rd170];\n"
    "  add.f32   %f266, %f302, %f206;\n"
    "  min.f32 %f265, %f266, %f285;\n"
    "  add.f32   %f269, %f305, %f207;\n"
    "  max.f32 %f268, %f269, %f213;\n"
    "  min.f32 %f271, %f268, %f285;\n"
    "  setp.ge.u32   %p70, %r116, %r1262;\n"
    "  @%p70 bra   $L__BB6_91;\n"
    "  ld.param.f32   %f286, [mxfp4_moe_gate_up_swiglu_param_16];\n"
    "  ld.param.u32   %r1257, [mxfp4_moe_gate_up_swiglu_param_12];\n"
    "  add.f32   %f280, %f271, 0f3F800000;\n"
    "  mul.f32   %f281, %f265, %f286;\n"
    "  neg.f32   %f275, %f281;\n"
    "  mov.f32   %f276, 0fC2B00000;\n"
    "  max.f32 %f274, %f275, %f276;\n"
    "  mul.f32   %f278, %f274, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f277, %f278;\n"
    "  add.f32   %f282, %f277, 0f3F800000;\n"
    "  div.rn.f32   %f283, %f265, %f282;\n"
    "  mul.f32   %f279, %f280, %f283;\n"
    "  cvt.rn.bf16.f32 %rs10, %f279;\n"
    "  mul.wide.u32   %rd171, %r116, %r1257;\n"
    "  cvt.u64.u32   %rd172, %r4;\n"
    "  add.s64   %rd173, %rd171, %rd172;\n"
    "  shl.b64   %rd174, %rd173, 1;\n"
    "  add.s64   %rd175, %rd1, %rd174;\n"
    "  st.global.u16   [%rd175], %rs10;\n"
    "$L__BB6_91:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_moe_down(\n"
    "  .param .u64 mxfp4_moe_down_param_0,\n"
    "  .param .u64 mxfp4_moe_down_param_1,\n"
    "  .param .u64 mxfp4_moe_down_param_2,\n"
    "  .param .u64 mxfp4_moe_down_param_3,\n"
    "  .param .u64 mxfp4_moe_down_param_4,\n"
    "  .param .u64 mxfp4_moe_down_param_5,\n"
    "  .param .u64 mxfp4_moe_down_param_6,\n"
    "  .param .u64 mxfp4_moe_down_param_7,\n"
    "  .param .u64 mxfp4_moe_down_param_8,\n"
    "  .param .u64 mxfp4_moe_down_param_9,\n"
    "  .param .u64 mxfp4_moe_down_param_10,\n"
    "  .param .u32 mxfp4_moe_down_param_11,\n"
    "  .param .u32 mxfp4_moe_down_param_12,\n"
    "  .param .u32 mxfp4_moe_down_param_13,\n"
    "  .param .u32 mxfp4_moe_down_param_14\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<76>;\n"
    "  .reg .b16   %rs<7>;\n"
    "  .reg .f32   %f<256>;\n"
    "  .reg .b32   %r<1280>;\n"
    "  .reg .b64   %rd<226>;\n"
    "  ld.param.u64   %rd221, [mxfp4_moe_down_param_0];\n"
    "  ld.param.u64   %rd72, [mxfp4_moe_down_param_1];\n"
    "  ld.param.u64   %rd73, [mxfp4_moe_down_param_2];\n"
    "  ld.param.u64   %rd78, [mxfp4_moe_down_param_4];\n"
    "  ld.param.u64   %rd75, [mxfp4_moe_down_param_6];\n"
    "  ld.param.u64   %rd76, [mxfp4_moe_down_param_7];\n"
    "  ld.param.u64   %rd77, [mxfp4_moe_down_param_8];\n"
    "  ld.param.u64   %rd80, [mxfp4_moe_down_param_9];\n"
    "  ld.param.u32   %r114, [mxfp4_moe_down_param_11];\n"
    "  ld.param.u32   %r115, [mxfp4_moe_down_param_12];\n"
    "  ld.param.u32   %r116, [mxfp4_moe_down_param_13];\n"
    "  ld.param.u32   %r117, [mxfp4_moe_down_param_14];\n"
    "  cvta.to.global.u64   %rd3, %rd78;\n"
    "  mov.u32 %r118, %ctaid.y;\n"
    "  cvta.to.global.u64   %rd82, %rd80;\n"
    "  ld.global.nc.u32   %r119, [%rd82];\n"
    "  setp.lt.s32   %p1, %r119, 1;\n"
    "  setp.ge.u32   %p2, %r118, %r119;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  setp.ge.u32   %p4, %r118, %r117;\n"
    "  or.pred    %p5, %p4, %p3;\n"
    "  @%p5 bra   $L__BB7_99;\n"
    "  mov.u32 %r120, %tid.x;\n"
    "  shr.u32   %r122, %r120, 5;\n"
    "  and.b32    %r3, %r120, 31;\n"
    "  mov.u32 %r121, %ctaid.x;\n"
    "  shl.b32   %r123, %r121, 2;\n"
    "  add.s32   %r124, %r123, %r122;\n"
    "  shl.b32   %r4, %r124, 1;\n"
    "  setp.ge.u32   %p6, %r4, %r115;\n"
    "  @%p6 bra   $L__BB7_99;\n"
    "  add.s32   %r5, %r4, 1;\n"
    "  cvta.to.global.u64   %rd83, %rd75;\n"
    "  mul.wide.u32   %rd84, %r118, 4;\n"
    "  add.s64   %rd85, %rd83, %rd84;\n"
    "  ld.global.nc.u32   %r6, [%rd85];\n"
    "  cvta.to.global.u64   %rd86, %rd76;\n"
    "  add.s64   %rd87, %rd86, %rd84;\n"
    "  ld.global.nc.u32   %r125, [%rd87];\n"
    "  cvt.u64.u32   %rd4, %r125;\n"
    "  cvta.to.global.u64   %rd88, %rd77;\n"
    "  add.s64   %rd89, %rd88, %rd84;\n"
    "  setp.ge.u32   %p7, %r6, %r114;\n"
    "  ld.global.nc.u32   %r7, [%rd89];\n"
    "  add.s32   %r126, %r7, -1;\n"
    "  setp.gt.u32   %p8, %r126, 3;\n"
    "  or.pred    %p9, %p7, %p8;\n"
    "  setp.ge.u32   %p10, %r125, %r117;\n"
    "  or.pred    %p11, %p10, %p9;\n"
    "  add.s32   %r127, %r7, %r125;\n"
    "  setp.gt.u32   %p12, %r127, %r117;\n"
    "  or.pred    %p13, %p12, %p11;\n"
    "  @%p13 bra   $L__BB7_99;\n"
    "  shr.u32   %r8, %r116, 5;\n"
    "  cvt.u64.u32   %rd5, %r115;\n"
    "  mul.wide.u32   %rd90, %r6, %r115;\n"
    "  cvt.u64.u32   %rd6, %r8;\n"
    "  cvt.u64.u32   %rd7, %r4;\n"
    "  add.s64   %rd8, %rd90, %rd7;\n"
    "  shl.b64   %rd91, %rd4, 2;\n"
    "  add.s64   %rd92, %rd3, %rd91;\n"
    "  ld.global.nc.u32   %r9, [%rd92];\n"
    "  cvt.u64.u32   %rd9, %r9;\n"
    "  setp.lt.u32   %p14, %r7, 2;\n"
    "  mov.u32   %r1252, %r9;\n"
    "  @%p14 bra   $L__BB7_5;\n"
    "  cvt.u32.u64   %r128, %rd4;\n"
    "  add.s32   %r129, %r128, 1;\n"
    "  mul.wide.u32   %rd93, %r129, 4;\n"
    "  add.s64   %rd94, %rd3, %rd93;\n"
    "  ld.global.nc.u32   %r1252, [%rd94];\n"
    "$L__BB7_5:\n"
    "  setp.lt.u32   %p15, %r7, 3;\n"
    "  mov.u32   %r1253, %r9;\n"
    "  @%p15 bra   $L__BB7_7;\n"
    "  cvt.u32.u64   %r130, %rd4;\n"
    "  add.s32   %r131, %r130, 2;\n"
    "  mul.wide.u32   %rd95, %r131, 4;\n"
    "  add.s64   %rd96, %rd3, %rd95;\n"
    "  ld.global.nc.u32   %r1253, [%rd96];\n"
    "$L__BB7_7:\n"
    "  setp.lt.u32   %p16, %r7, 4;\n"
    "  mov.u32   %r1254, %r9;\n"
    "  @%p16 bra   $L__BB7_9;\n"
    "  cvt.u32.u64   %r132, %rd4;\n"
    "  add.s32   %r133, %r132, 3;\n"
    "  mul.wide.u32   %rd97, %r133, 4;\n"
    "  add.s64   %rd98, %rd3, %rd97;\n"
    "  ld.global.nc.u32   %r1254, [%rd98];\n"
    "$L__BB7_9:\n"
    "  setp.ge.u32   %p17, %r1252, %r117;\n"
    "  setp.ge.u32   %p18, %r9, %r117;\n"
    "  or.pred    %p19, %p18, %p17;\n"
    "  setp.ge.u32   %p20, %r1253, %r117;\n"
    "  or.pred    %p21, %p19, %p20;\n"
    "  setp.ge.u32   %p22, %r1254, %r117;\n"
    "  or.pred    %p23, %p21, %p22;\n"
    "  @%p23 bra   $L__BB7_99;\n"
    "  cvt.u32.u64   %r134, %rd6;\n"
    "  cvt.u64.u32   %rd10, %r1252;\n"
    "  cvt.u64.u32   %rd11, %r1253;\n"
    "  cvt.u64.u32   %rd12, %r1254;\n"
    "  setp.ge.u32   %p24, %r3, %r134;\n"
    "  mov.f32   %f241, 0f00000000;\n"
    "  mov.f32   %f242, %f241;\n"
    "  mov.f32   %f243, %f241;\n"
    "  mov.f32   %f244, %f241;\n"
    "  mov.f32   %f237, %f241;\n"
    "  mov.f32   %f238, %f241;\n"
    "  mov.f32   %f239, %f241;\n"
    "  mov.f32   %f240, %f241;\n"
    "  @%p24 bra   $L__BB7_74;\n"
    "  cvta.to.global.u64   %rd99, %rd73;\n"
    "  cvt.u64.u32   %rd100, %r116;\n"
    "  add.s64   %rd101, %rd8, 1;\n"
    "  mul.lo.s64   %rd102, %rd6, %rd101;\n"
    "  cvt.u64.u32   %rd103, %r120;\n"
    "  and.b64    %rd104, %rd103, 31;\n"
    "  add.s64   %rd105, %rd102, %rd104;\n"
    "  add.s64   %rd225, %rd99, %rd105;\n"
    "  mul.lo.s64   %rd106, %rd8, %rd6;\n"
    "  add.s64   %rd107, %rd106, %rd104;\n"
    "  add.s64   %rd224, %rd99, %rd107;\n"
    "  and.b32    %r135, %r120, 31;\n"
    "  mul.wide.u32   %rd108, %r135, 16;\n"
    "  shl.b64   %rd109, %rd8, 4;\n"
    "  add.s64   %rd110, %rd109, 16;\n"
    "  mul.lo.s64   %rd111, %rd6, %rd110;\n"
    "  add.s64   %rd112, %rd108, %rd111;\n"
    "  add.s64   %rd223, %rd72, %rd112;\n"
    "  shl.b32   %r136, %r8, 4;\n"
    "  cvt.u64.u32   %rd113, %r136;\n"
    "  mul.lo.s64   %rd114, %rd8, %rd113;\n"
    "  add.s64   %rd115, %rd114, %rd108;\n"
    "  add.s64   %rd222, %rd72, %rd115;\n"
    "  mul.lo.s64   %rd116, %rd12, %rd100;\n"
    "  shl.b64   %rd117, %rd116, 1;\n"
    "  mul.wide.u32   %rd118, %r135, 64;\n"
    "  add.s64   %rd17, %rd117, %rd118;\n"
    "  add.s64   %rd18, %rd17, 48;\n"
    "  add.s64   %rd19, %rd17, 32;\n"
    "  add.s64   %rd20, %rd17, 16;\n"
    "  mul.lo.s64   %rd119, %rd11, %rd100;\n"
    "  shl.b64   %rd120, %rd119, 1;\n"
    "  add.s64   %rd21, %rd120, %rd118;\n"
    "  add.s64   %rd22, %rd21, 48;\n"
    "  add.s64   %rd23, %rd21, 32;\n"
    "  add.s64   %rd24, %rd21, 16;\n"
    "  mul.lo.s64   %rd121, %rd10, %rd100;\n"
    "  shl.b64   %rd122, %rd121, 1;\n"
    "  add.s64   %rd25, %rd122, %rd118;\n"
    "  add.s64   %rd26, %rd25, 48;\n"
    "  add.s64   %rd27, %rd25, 32;\n"
    "  add.s64   %rd28, %rd25, 16;\n"
    "  mul.lo.s64   %rd123, %rd9, %rd100;\n"
    "  shl.b64   %rd124, %rd123, 1;\n"
    "  add.s64   %rd29, %rd124, %rd118;\n"
    "  add.s64   %rd30, %rd29, 48;\n"
    "  add.s64   %rd31, %rd29, 32;\n"
    "  add.s64   %rd32, %rd29, 16;\n"
    "  mov.f32   %f240, 0f00000000;\n"
    "  mov.u32   %r1255, %r3;\n"
    "  mov.f32   %f239, %f240;\n"
    "  mov.f32   %f238, %f240;\n"
    "  mov.f32   %f237, %f240;\n"
    "  mov.f32   %f244, %f240;\n"
    "  mov.f32   %f243, %f240;\n"
    "  mov.f32   %f242, %f240;\n"
    "  mov.f32   %f241, %f240;\n"
    "$L__BB7_12:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.cs.v4.u32 {%r137, %r138, %r139, %r140}, [%rd222];\n"
    "  ld.global.nc.u8   %rs1, [%rd224];\n"
    "  cvt.u32.u16   %r191, %rs1;\n"
    "  setp.eq.s16   %p25, %rs1, 0;\n"
    "  setp.eq.s16   %p26, %rs1, 255;\n"
    "  shl.b32   %r192, %r191, 23;\n"
    "  and.b32    %r193, %r192, 2139095040;\n"
    "  selp.b32   %r194, 2143289344, %r193, %p26;\n"
    "  selp.b32   %r141, 4194304, %r194, %p25;\n"
    "  mov.b32 %f70, %r141;\n"
    "  add.s64   %rd126, %rd221, %rd29;\n"
    "  and.b32    %r149, %r137, 30583;\n"
    "  mov.u32   %r157, 1061109504;\n"
    "  mov.u32   %r158, 1077952576;\n"
    "  prmt.b32 %r142, %r157, %r158, %r149;\n"
    "  mov.u32   %r161, -1065353216;\n"
    "  mov.u32   %r162, -1065336832;\n"
    "  prmt.b32 %r146, %r161, %r162, %r149;\n"
    "  prmt.b32 %r150, %r146, %r142, 0x5140;\n"
    "  prmt.b32 %r153, %r146, %r142, 0x7362;\n"
    "  shl.b32   %r195, %r137, 12;\n"
    "  and.b32    %r196, %r195, 32768;\n"
    "  shl.b32   %r197, %r137, 24;\n"
    "  and.b32    %r198, %r197, -2147483648;\n"
    "  or.b32    %r199, %r196, %r198;\n"
    "  or.b32    %r175, %r199, %r150;\n"
    "  shl.b32   %r200, %r137, 4;\n"
    "  and.b32    %r201, %r200, 32768;\n"
    "  shl.b32   %r202, %r137, 16;\n"
    "  and.b32    %r203, %r202, -2147483648;\n"
    "  or.b32    %r204, %r201, %r203;\n"
    "  or.b32    %r179, %r204, %r153;\n"
    "  shr.u32   %r205, %r137, 16;\n"
    "  and.b32    %r163, %r205, 30583;\n"
    "  prmt.b32 %r156, %r157, %r158, %r163;\n"
    "  prmt.b32 %r160, %r161, %r162, %r163;\n"
    "  prmt.b32 %r164, %r160, %r156, 0x5140;\n"
    "  prmt.b32 %r167, %r160, %r156, 0x7362;\n"
    "  shr.u32   %r206, %r137, 4;\n"
    "  and.b32    %r207, %r206, 32768;\n"
    "  shl.b32   %r208, %r137, 8;\n"
    "  and.b32    %r209, %r208, -2147483648;\n"
    "  or.b32    %r210, %r207, %r209;\n"
    "  or.b32    %r183, %r210, %r164;\n"
    "  shr.u32   %r211, %r137, 12;\n"
    "  and.b32    %r212, %r211, 32768;\n"
    "  and.b32    %r213, %r137, -2147483648;\n"
    "  or.b32    %r214, %r212, %r213;\n"
    "  or.b32    %r187, %r214, %r167;\n"
    "  ld.global.nc.v4.u32 {%r170, %r171, %r172, %r173}, [%rd126];\n"
    "  mov.u32   %r1260, 0;\n"
    "  fma.rn.bf16x2 %r174, %r175, %r170, %r1260;\n"
    "  fma.rn.bf16x2 %r178, %r179, %r171, %r174;\n"
    "  fma.rn.bf16x2 %r182, %r183, %r172, %r178;\n"
    "  fma.rn.bf16x2 %r186, %r187, %r173, %r182;\n"
    "  mov.u32   %r1259, %r1260;\n"
    "  @%p14 bra   $L__BB7_14;\n"
    "  add.s64   %rd196, %rd221, %rd25;\n"
    "  ld.global.nc.v4.u32 {%r215, %r216, %r217, %r218}, [%rd196];\n"
    "  mov.u32   %r222, 0;\n"
    "  fma.rn.bf16x2 %r219, %r175, %r215, %r222;\n"
    "  fma.rn.bf16x2 %r223, %r179, %r216, %r219;\n"
    "  fma.rn.bf16x2 %r227, %r183, %r217, %r223;\n"
    "  fma.rn.bf16x2 %r1259, %r187, %r218, %r227;\n"
    "$L__BB7_14:\n"
    "  @%p15 bra   $L__BB7_16;\n"
    "  add.s64   %rd217, %rd221, %rd21;\n"
    "  ld.global.nc.v4.u32 {%r236, %r237, %r238, %r239}, [%rd217];\n"
    "  mov.u32   %r243, 0;\n"
    "  fma.rn.bf16x2 %r240, %r175, %r236, %r243;\n"
    "  fma.rn.bf16x2 %r244, %r179, %r237, %r240;\n"
    "  fma.rn.bf16x2 %r248, %r183, %r238, %r244;\n"
    "  fma.rn.bf16x2 %r1260, %r187, %r239, %r248;\n"
    "$L__BB7_16:\n"
    "  mov.u32   %r1261, 0;\n"
    "  @%p16 bra   $L__BB7_18;\n"
    "  add.s64   %rd218, %rd221, %rd17;\n"
    "  ld.global.nc.v4.u32 {%r257, %r258, %r259, %r260}, [%rd218];\n"
    "  mov.u32   %r264, 0;\n"
    "  fma.rn.bf16x2 %r261, %r175, %r257, %r264;\n"
    "  fma.rn.bf16x2 %r265, %r179, %r258, %r261;\n"
    "  fma.rn.bf16x2 %r269, %r183, %r259, %r265;\n"
    "  fma.rn.bf16x2 %r1261, %r187, %r260, %r269;\n"
    "$L__BB7_18:\n"
    "  add.s64   %rd130, %rd221, %rd32;\n"
    "  and.b32    %r284, %r138, 30583;\n"
    "  mov.u32   %r292, 1061109504;\n"
    "  mov.u32   %r293, 1077952576;\n"
    "  prmt.b32 %r277, %r292, %r293, %r284;\n"
    "  mov.u32   %r296, -1065353216;\n"
    "  mov.u32   %r297, -1065336832;\n"
    "  prmt.b32 %r281, %r296, %r297, %r284;\n"
    "  prmt.b32 %r285, %r281, %r277, 0x5140;\n"
    "  prmt.b32 %r288, %r281, %r277, 0x7362;\n"
    "  shl.b32   %r325, %r138, 12;\n"
    "  and.b32    %r326, %r325, 32768;\n"
    "  shl.b32   %r327, %r138, 24;\n"
    "  and.b32    %r328, %r327, -2147483648;\n"
    "  or.b32    %r329, %r326, %r328;\n"
    "  or.b32    %r310, %r329, %r285;\n"
    "  shl.b32   %r330, %r138, 4;\n"
    "  and.b32    %r331, %r330, 32768;\n"
    "  shl.b32   %r332, %r138, 16;\n"
    "  and.b32    %r333, %r332, -2147483648;\n"
    "  or.b32    %r334, %r331, %r333;\n"
    "  or.b32    %r314, %r334, %r288;\n"
    "  shr.u32   %r335, %r138, 16;\n"
    "  and.b32    %r298, %r335, 30583;\n"
    "  prmt.b32 %r291, %r292, %r293, %r298;\n"
    "  prmt.b32 %r295, %r296, %r297, %r298;\n"
    "  prmt.b32 %r299, %r295, %r291, 0x5140;\n"
    "  prmt.b32 %r302, %r295, %r291, 0x7362;\n"
    "  shr.u32   %r336, %r138, 4;\n"
    "  and.b32    %r337, %r336, 32768;\n"
    "  shl.b32   %r338, %r138, 8;\n"
    "  and.b32    %r339, %r338, -2147483648;\n"
    "  or.b32    %r340, %r337, %r339;\n"
    "  or.b32    %r318, %r340, %r299;\n"
    "  shr.u32   %r341, %r138, 12;\n"
    "  and.b32    %r342, %r341, 32768;\n"
    "  and.b32    %r343, %r138, -2147483648;\n"
    "  or.b32    %r344, %r342, %r343;\n"
    "  or.b32    %r322, %r344, %r302;\n"
    "  ld.global.nc.v4.u32 {%r305, %r306, %r307, %r308}, [%rd130];\n"
    "  fma.rn.bf16x2 %r309, %r310, %r305, %r186;\n"
    "  fma.rn.bf16x2 %r313, %r314, %r306, %r309;\n"
    "  fma.rn.bf16x2 %r317, %r318, %r307, %r313;\n"
    "  fma.rn.bf16x2 %r321, %r322, %r308, %r317;\n"
    "  @%p14 bra   $L__BB7_20;\n"
    "  add.s64   %rd216, %rd221, %rd28;\n"
    "  ld.global.nc.v4.u32 {%r345, %r346, %r347, %r348}, [%rd216];\n"
    "  fma.rn.bf16x2 %r349, %r310, %r345, %r1259;\n"
    "  fma.rn.bf16x2 %r353, %r314, %r346, %r349;\n"
    "  fma.rn.bf16x2 %r357, %r318, %r347, %r353;\n"
    "  fma.rn.bf16x2 %r1259, %r322, %r348, %r357;\n"
    "$L__BB7_20:\n"
    "  @%p15 bra   $L__BB7_22;\n"
    "  add.s64   %rd219, %rd221, %rd24;\n"
    "  ld.global.nc.v4.u32 {%r365, %r366, %r367, %r368}, [%rd219];\n"
    "  fma.rn.bf16x2 %r369, %r310, %r365, %r1260;\n"
    "  fma.rn.bf16x2 %r373, %r314, %r366, %r369;\n"
    "  fma.rn.bf16x2 %r377, %r318, %r367, %r373;\n"
    "  fma.rn.bf16x2 %r1260, %r322, %r368, %r377;\n"
    "$L__BB7_22:\n"
    "  @%p16 bra   $L__BB7_24;\n"
    "  add.s64   %rd220, %rd221, %rd20;\n"
    "  ld.global.nc.v4.u32 {%r385, %r386, %r387, %r388}, [%rd220];\n"
    "  fma.rn.bf16x2 %r389, %r310, %r385, %r1261;\n"
    "  fma.rn.bf16x2 %r393, %r314, %r386, %r389;\n"
    "  fma.rn.bf16x2 %r397, %r318, %r387, %r393;\n"
    "  fma.rn.bf16x2 %r1261, %r322, %r388, %r397;\n"
    "$L__BB7_24:\n"
    "  add.s64   %rd134, %rd221, %rd31;\n"
    "  and.b32    %r412, %r139, 30583;\n"
    "  mov.u32   %r420, 1061109504;\n"
    "  mov.u32   %r421, 1077952576;\n"
    "  prmt.b32 %r405, %r420, %r421, %r412;\n"
    "  mov.u32   %r424, -1065353216;\n"
    "  mov.u32   %r425, -1065336832;\n"
    "  prmt.b32 %r409, %r424, %r425, %r412;\n"
    "  prmt.b32 %r413, %r409, %r405, 0x5140;\n"
    "  prmt.b32 %r416, %r409, %r405, 0x7362;\n"
    "  shl.b32   %r453, %r139, 12;\n"
    "  and.b32    %r454, %r453, 32768;\n"
    "  shl.b32   %r455, %r139, 24;\n"
    "  and.b32    %r456, %r455, -2147483648;\n"
    "  or.b32    %r457, %r454, %r456;\n"
    "  or.b32    %r438, %r457, %r413;\n"
    "  shl.b32   %r458, %r139, 4;\n"
    "  and.b32    %r459, %r458, 32768;\n"
    "  shl.b32   %r460, %r139, 16;\n"
    "  and.b32    %r461, %r460, -2147483648;\n"
    "  or.b32    %r462, %r459, %r461;\n"
    "  or.b32    %r442, %r462, %r416;\n"
    "  shr.u32   %r463, %r139, 16;\n"
    "  and.b32    %r426, %r463, 30583;\n"
    "  prmt.b32 %r419, %r420, %r421, %r426;\n"
    "  prmt.b32 %r423, %r424, %r425, %r426;\n"
    "  prmt.b32 %r427, %r423, %r419, 0x5140;\n"
    "  prmt.b32 %r430, %r423, %r419, 0x7362;\n"
    "  shr.u32   %r464, %r139, 4;\n"
    "  and.b32    %r465, %r464, 32768;\n"
    "  shl.b32   %r466, %r139, 8;\n"
    "  and.b32    %r467, %r466, -2147483648;\n"
    "  or.b32    %r468, %r465, %r467;\n"
    "  or.b32    %r446, %r468, %r427;\n"
    "  shr.u32   %r469, %r139, 12;\n"
    "  and.b32    %r470, %r469, 32768;\n"
    "  and.b32    %r471, %r139, -2147483648;\n"
    "  or.b32    %r472, %r470, %r471;\n"
    "  or.b32    %r450, %r472, %r430;\n"
    "  ld.global.nc.v4.u32 {%r433, %r434, %r435, %r436}, [%rd134];\n"
    "  fma.rn.bf16x2 %r437, %r438, %r433, %r321;\n"
    "  fma.rn.bf16x2 %r441, %r442, %r434, %r437;\n"
    "  fma.rn.bf16x2 %r445, %r446, %r435, %r441;\n"
    "  fma.rn.bf16x2 %r449, %r450, %r436, %r445;\n"
    "  @%p14 bra   $L__BB7_26;\n"
    "  add.s64   %rd192, %rd221, %rd27;\n"
    "  ld.global.nc.v4.u32 {%r473, %r474, %r475, %r476}, [%rd192];\n"
    "  fma.rn.bf16x2 %r477, %r438, %r473, %r1259;\n"
    "  fma.rn.bf16x2 %r481, %r442, %r474, %r477;\n"
    "  fma.rn.bf16x2 %r485, %r446, %r475, %r481;\n"
    "  fma.rn.bf16x2 %r1259, %r450, %r476, %r485;\n"
    "$L__BB7_26:\n"
    "  @%p15 bra   $L__BB7_28;\n"
    "  add.s64   %rd195, %rd221, %rd23;\n"
    "  ld.global.nc.v4.u32 {%r493, %r494, %r495, %r496}, [%rd195];\n"
    "  fma.rn.bf16x2 %r497, %r438, %r493, %r1260;\n"
    "  fma.rn.bf16x2 %r501, %r442, %r494, %r497;\n"
    "  fma.rn.bf16x2 %r505, %r446, %r495, %r501;\n"
    "  fma.rn.bf16x2 %r1260, %r450, %r496, %r505;\n"
    "$L__BB7_28:\n"
    "  @%p16 bra   $L__BB7_30;\n"
    "  add.s64   %rd194, %rd221, %rd19;\n"
    "  ld.global.nc.v4.u32 {%r513, %r514, %r515, %r516}, [%rd194];\n"
    "  fma.rn.bf16x2 %r517, %r438, %r513, %r1261;\n"
    "  fma.rn.bf16x2 %r521, %r442, %r514, %r517;\n"
    "  fma.rn.bf16x2 %r525, %r446, %r515, %r521;\n"
    "  fma.rn.bf16x2 %r1261, %r450, %r516, %r525;\n"
    "$L__BB7_30:\n"
    "  add.s64   %rd138, %rd221, %rd30;\n"
    "  and.b32    %r540, %r140, 30583;\n"
    "  mov.u32   %r548, 1061109504;\n"
    "  mov.u32   %r549, 1077952576;\n"
    "  prmt.b32 %r533, %r548, %r549, %r540;\n"
    "  mov.u32   %r552, -1065353216;\n"
    "  mov.u32   %r553, -1065336832;\n"
    "  prmt.b32 %r537, %r552, %r553, %r540;\n"
    "  prmt.b32 %r541, %r537, %r533, 0x5140;\n"
    "  prmt.b32 %r544, %r537, %r533, 0x7362;\n"
    "  shl.b32   %r581, %r140, 12;\n"
    "  and.b32    %r582, %r581, 32768;\n"
    "  shl.b32   %r583, %r140, 24;\n"
    "  and.b32    %r584, %r583, -2147483648;\n"
    "  or.b32    %r585, %r582, %r584;\n"
    "  or.b32    %r566, %r585, %r541;\n"
    "  shl.b32   %r586, %r140, 4;\n"
    "  and.b32    %r587, %r586, 32768;\n"
    "  shl.b32   %r588, %r140, 16;\n"
    "  and.b32    %r589, %r588, -2147483648;\n"
    "  or.b32    %r590, %r587, %r589;\n"
    "  or.b32    %r570, %r590, %r544;\n"
    "  shr.u32   %r591, %r140, 16;\n"
    "  and.b32    %r554, %r591, 30583;\n"
    "  prmt.b32 %r547, %r548, %r549, %r554;\n"
    "  prmt.b32 %r551, %r552, %r553, %r554;\n"
    "  prmt.b32 %r555, %r551, %r547, 0x5140;\n"
    "  prmt.b32 %r558, %r551, %r547, 0x7362;\n"
    "  shr.u32   %r592, %r140, 4;\n"
    "  and.b32    %r593, %r592, 32768;\n"
    "  shl.b32   %r594, %r140, 8;\n"
    "  and.b32    %r595, %r594, -2147483648;\n"
    "  or.b32    %r596, %r593, %r595;\n"
    "  or.b32    %r574, %r596, %r555;\n"
    "  shr.u32   %r597, %r140, 12;\n"
    "  and.b32    %r598, %r597, 32768;\n"
    "  and.b32    %r599, %r140, -2147483648;\n"
    "  or.b32    %r600, %r598, %r599;\n"
    "  or.b32    %r578, %r600, %r558;\n"
    "  ld.global.nc.v4.u32 {%r561, %r562, %r563, %r564}, [%rd138];\n"
    "  fma.rn.bf16x2 %r565, %r566, %r561, %r449;\n"
    "  fma.rn.bf16x2 %r569, %r570, %r562, %r565;\n"
    "  fma.rn.bf16x2 %r573, %r574, %r563, %r569;\n"
    "  fma.rn.bf16x2 %r577, %r578, %r564, %r573;\n"
    "  @%p14 bra   $L__BB7_32;\n"
    "  add.s64   %rd198, %rd221, %rd26;\n"
    "  ld.global.nc.v4.u32 {%r601, %r602, %r603, %r604}, [%rd198];\n"
    "  fma.rn.bf16x2 %r605, %r566, %r601, %r1259;\n"
    "  fma.rn.bf16x2 %r609, %r570, %r602, %r605;\n"
    "  fma.rn.bf16x2 %r613, %r574, %r603, %r609;\n"
    "  fma.rn.bf16x2 %r1259, %r578, %r604, %r613;\n"
    "$L__BB7_32:\n"
    "  @%p15 bra   $L__BB7_34;\n"
    "  add.s64   %rd213, %rd221, %rd22;\n"
    "  ld.global.nc.v4.u32 {%r621, %r622, %r623, %r624}, [%rd213];\n"
    "  fma.rn.bf16x2 %r625, %r566, %r621, %r1260;\n"
    "  fma.rn.bf16x2 %r629, %r570, %r622, %r625;\n"
    "  fma.rn.bf16x2 %r633, %r574, %r623, %r629;\n"
    "  fma.rn.bf16x2 %r1260, %r578, %r624, %r633;\n"
    "$L__BB7_34:\n"
    "  @%p16 bra   $L__BB7_36;\n"
    "  add.s64   %rd215, %rd221, %rd18;\n"
    "  ld.global.nc.v4.u32 {%r641, %r642, %r643, %r644}, [%rd215];\n"
    "  fma.rn.bf16x2 %r645, %r566, %r641, %r1261;\n"
    "  fma.rn.bf16x2 %r649, %r570, %r642, %r645;\n"
    "  fma.rn.bf16x2 %r653, %r574, %r643, %r649;\n"
    "  fma.rn.bf16x2 %r1261, %r578, %r644, %r653;\n"
    "$L__BB7_36:\n"
    "  shl.b32   %r661, %r577, 16;\n"
    "  mov.b32 %f71, %r661;\n"
    "  and.b32    %r662, %r577, -65536;\n"
    "  mov.b32 %f72, %r662;\n"
    "  add.f32   %f74, %f71, %f72;\n"
    "  fma.rn.f32 %f241, %f74, %f70, %f241;\n"
    "  @%p14 bra   $L__BB7_38;\n"
    "  shl.b32   %r663, %r1259, 16;\n"
    "  mov.b32 %f77, %r663;\n"
    "  and.b32    %r664, %r1259, -65536;\n"
    "  mov.b32 %f78, %r664;\n"
    "  add.f32   %f80, %f77, %f78;\n"
    "  fma.rn.f32 %f242, %f80, %f70, %f242;\n"
    "$L__BB7_38:\n"
    "  @%p15 bra   $L__BB7_40;\n"
    "  shl.b32   %r665, %r1260, 16;\n"
    "  mov.b32 %f83, %r665;\n"
    "  and.b32    %r666, %r1260, -65536;\n"
    "  mov.b32 %f84, %r666;\n"
    "  add.f32   %f86, %f83, %f84;\n"
    "  fma.rn.f32 %f243, %f86, %f70, %f243;\n"
    "$L__BB7_40:\n"
    "  @%p16 bra   $L__BB7_42;\n"
    "  shl.b32   %r667, %r1261, 16;\n"
    "  mov.b32 %f89, %r667;\n"
    "  and.b32    %r668, %r1261, -65536;\n"
    "  mov.b32 %f90, %r668;\n"
    "  add.f32   %f92, %f89, %f90;\n"
    "  fma.rn.f32 %f244, %f92, %f70, %f244;\n"
    "$L__BB7_42:\n"
    "  setp.ge.u32   %p42, %r5, %r115;\n"
    "  @%p42 bra   $L__BB7_73;\n"
    "  add.s64   %rd189, %rd221, %rd29;\n"
    "  ld.global.cs.v4.u32 {%r669, %r670, %r671, %r672}, [%rd223];\n"
    "  ld.global.nc.u8   %rs3, [%rd225];\n"
    "  cvt.u32.u16   %r723, %rs3;\n"
    "  setp.eq.s16   %p43, %rs3, 0;\n"
    "  setp.eq.s16   %p44, %rs3, 255;\n"
    "  shl.b32   %r724, %r723, 23;\n"
    "  and.b32    %r725, %r724, 2139095040;\n"
    "  selp.b32   %r726, 2143289344, %r725, %p44;\n"
    "  selp.b32   %r673, 4194304, %r726, %p43;\n"
    "  mov.b32 %f95, %r673;\n"
    "  and.b32    %r681, %r669, 30583;\n"
    "  mov.u32   %r689, 1061109504;\n"
    "  mov.u32   %r690, 1077952576;\n"
    "  prmt.b32 %r674, %r689, %r690, %r681;\n"
    "  mov.u32   %r693, -1065353216;\n"
    "  mov.u32   %r694, -1065336832;\n"
    "  prmt.b32 %r678, %r693, %r694, %r681;\n"
    "  prmt.b32 %r682, %r678, %r674, 0x5140;\n"
    "  prmt.b32 %r685, %r678, %r674, 0x7362;\n"
    "  shl.b32   %r727, %r669, 12;\n"
    "  and.b32    %r728, %r727, 32768;\n"
    "  shl.b32   %r729, %r669, 24;\n"
    "  and.b32    %r730, %r729, -2147483648;\n"
    "  or.b32    %r731, %r728, %r730;\n"
    "  or.b32    %r707, %r731, %r682;\n"
    "  shl.b32   %r732, %r669, 4;\n"
    "  and.b32    %r733, %r732, 32768;\n"
    "  shl.b32   %r734, %r669, 16;\n"
    "  and.b32    %r735, %r734, -2147483648;\n"
    "  or.b32    %r736, %r733, %r735;\n"
    "  or.b32    %r711, %r736, %r685;\n"
    "  shr.u32   %r737, %r669, 16;\n"
    "  and.b32    %r695, %r737, 30583;\n"
    "  prmt.b32 %r688, %r689, %r690, %r695;\n"
    "  prmt.b32 %r692, %r693, %r694, %r695;\n"
    "  prmt.b32 %r696, %r692, %r688, 0x5140;\n"
    "  prmt.b32 %r699, %r692, %r688, 0x7362;\n"
    "  shr.u32   %r738, %r669, 4;\n"
    "  and.b32    %r739, %r738, 32768;\n"
    "  shl.b32   %r740, %r669, 8;\n"
    "  and.b32    %r741, %r740, -2147483648;\n"
    "  or.b32    %r742, %r739, %r741;\n"
    "  or.b32    %r715, %r742, %r696;\n"
    "  shr.u32   %r743, %r669, 12;\n"
    "  and.b32    %r744, %r743, 32768;\n"
    "  and.b32    %r745, %r669, -2147483648;\n"
    "  or.b32    %r746, %r744, %r745;\n"
    "  or.b32    %r719, %r746, %r699;\n"
    "  ld.global.nc.v4.u32 {%r702, %r703, %r704, %r705}, [%rd189];\n"
    "  mov.u32   %r1272, 0;\n"
    "  fma.rn.bf16x2 %r706, %r707, %r702, %r1272;\n"
    "  fma.rn.bf16x2 %r710, %r711, %r703, %r706;\n"
    "  fma.rn.bf16x2 %r714, %r715, %r704, %r710;\n"
    "  fma.rn.bf16x2 %r718, %r719, %r705, %r714;\n"
    "  mov.u32   %r1271, %r1272;\n"
    "  @%p14 bra   $L__BB7_45;\n"
    "  add.s64   %rd197, %rd221, %rd25;\n"
    "  ld.global.nc.v4.u32 {%r747, %r748, %r749, %r750}, [%rd197];\n"
    "  mov.u32   %r754, 0;\n"
    "  fma.rn.bf16x2 %r751, %r707, %r747, %r754;\n"
    "  fma.rn.bf16x2 %r755, %r711, %r748, %r751;\n"
    "  fma.rn.bf16x2 %r759, %r715, %r749, %r755;\n"
    "  fma.rn.bf16x2 %r1271, %r719, %r750, %r759;\n"
    "$L__BB7_45:\n"
    "  @%p15 bra   $L__BB7_47;\n"
    "  add.s64   %rd191, %rd221, %rd21;\n"
    "  ld.global.nc.v4.u32 {%r768, %r769, %r770, %r771}, [%rd191];\n"
    "  mov.u32   %r775, 0;\n"
    "  fma.rn.bf16x2 %r772, %r707, %r768, %r775;\n"
    "  fma.rn.bf16x2 %r776, %r711, %r769, %r772;\n"
    "  fma.rn.bf16x2 %r780, %r715, %r770, %r776;\n"
    "  fma.rn.bf16x2 %r1272, %r719, %r771, %r780;\n"
    "$L__BB7_47:\n"
    "  mov.u32   %r1273, 0;\n"
    "  @%p16 bra   $L__BB7_49;\n"
    "  add.s64   %rd190, %rd221, %rd17;\n"
    "  ld.global.nc.v4.u32 {%r789, %r790, %r791, %r792}, [%rd190];\n"
    "  mov.u32   %r796, 0;\n"
    "  fma.rn.bf16x2 %r793, %r707, %r789, %r796;\n"
    "  fma.rn.bf16x2 %r797, %r711, %r790, %r793;\n"
    "  fma.rn.bf16x2 %r801, %r715, %r791, %r797;\n"
    "  fma.rn.bf16x2 %r1273, %r719, %r792, %r801;\n"
    "$L__BB7_49:\n"
    "  add.s64   %rd178, %rd221, %rd32;\n"
    "  and.b32    %r816, %r670, 30583;\n"
    "  mov.u32   %r824, 1061109504;\n"
    "  mov.u32   %r825, 1077952576;\n"
    "  prmt.b32 %r809, %r824, %r825, %r816;\n"
    "  mov.u32   %r828, -1065353216;\n"
    "  mov.u32   %r829, -1065336832;\n"
    "  prmt.b32 %r813, %r828, %r829, %r816;\n"
    "  prmt.b32 %r817, %r813, %r809, 0x5140;\n"
    "  prmt.b32 %r820, %r813, %r809, 0x7362;\n"
    "  shl.b32   %r857, %r670, 12;\n"
    "  and.b32    %r858, %r857, 32768;\n"
    "  shl.b32   %r859, %r670, 24;\n"
    "  and.b32    %r860, %r859, -2147483648;\n"
    "  or.b32    %r861, %r858, %r860;\n"
    "  or.b32    %r842, %r861, %r817;\n"
    "  shl.b32   %r862, %r670, 4;\n"
    "  and.b32    %r863, %r862, 32768;\n"
    "  shl.b32   %r864, %r670, 16;\n"
    "  and.b32    %r865, %r864, -2147483648;\n"
    "  or.b32    %r866, %r863, %r865;\n"
    "  or.b32    %r846, %r866, %r820;\n"
    "  shr.u32   %r867, %r670, 16;\n"
    "  and.b32    %r830, %r867, 30583;\n"
    "  prmt.b32 %r823, %r824, %r825, %r830;\n"
    "  prmt.b32 %r827, %r828, %r829, %r830;\n"
    "  prmt.b32 %r831, %r827, %r823, 0x5140;\n"
    "  prmt.b32 %r834, %r827, %r823, 0x7362;\n"
    "  shr.u32   %r868, %r670, 4;\n"
    "  and.b32    %r869, %r868, 32768;\n"
    "  shl.b32   %r870, %r670, 8;\n"
    "  and.b32    %r871, %r870, -2147483648;\n"
    "  or.b32    %r872, %r869, %r871;\n"
    "  or.b32    %r850, %r872, %r831;\n"
    "  shr.u32   %r873, %r670, 12;\n"
    "  and.b32    %r874, %r873, 32768;\n"
    "  and.b32    %r875, %r670, -2147483648;\n"
    "  or.b32    %r876, %r874, %r875;\n"
    "  or.b32    %r854, %r876, %r834;\n"
    "  ld.global.nc.v4.u32 {%r837, %r838, %r839, %r840}, [%rd178];\n"
    "  fma.rn.bf16x2 %r841, %r842, %r837, %r718;\n"
    "  fma.rn.bf16x2 %r845, %r846, %r838, %r841;\n"
    "  fma.rn.bf16x2 %r849, %r850, %r839, %r845;\n"
    "  fma.rn.bf16x2 %r853, %r854, %r840, %r849;\n"
    "  @%p14 bra   $L__BB7_51;\n"
    "  add.s64   %rd188, %rd221, %rd28;\n"
    "  ld.global.nc.v4.u32 {%r877, %r878, %r879, %r880}, [%rd188];\n"
    "  fma.rn.bf16x2 %r881, %r842, %r877, %r1271;\n"
    "  fma.rn.bf16x2 %r885, %r846, %r878, %r881;\n"
    "  fma.rn.bf16x2 %r889, %r850, %r879, %r885;\n"
    "  fma.rn.bf16x2 %r1271, %r854, %r880, %r889;\n"
    "$L__BB7_51:\n"
    "  @%p15 bra   $L__BB7_53;\n"
    "  add.s64   %rd187, %rd221, %rd24;\n"
    "  ld.global.nc.v4.u32 {%r897, %r898, %r899, %r900}, [%rd187];\n"
    "  fma.rn.bf16x2 %r901, %r842, %r897, %r1272;\n"
    "  fma.rn.bf16x2 %r905, %r846, %r898, %r901;\n"
    "  fma.rn.bf16x2 %r909, %r850, %r899, %r905;\n"
    "  fma.rn.bf16x2 %r1272, %r854, %r900, %r909;\n"
    "$L__BB7_53:\n"
    "  @%p16 bra   $L__BB7_55;\n"
    "  add.s64   %rd186, %rd221, %rd20;\n"
    "  ld.global.nc.v4.u32 {%r917, %r918, %r919, %r920}, [%rd186];\n"
    "  fma.rn.bf16x2 %r921, %r842, %r917, %r1273;\n"
    "  fma.rn.bf16x2 %r925, %r846, %r918, %r921;\n"
    "  fma.rn.bf16x2 %r929, %r850, %r919, %r925;\n"
    "  fma.rn.bf16x2 %r1273, %r854, %r920, %r929;\n"
    "$L__BB7_55:\n"
    "  add.s64   %rd179, %rd221, %rd31;\n"
    "  and.b32    %r944, %r671, 30583;\n"
    "  mov.u32   %r952, 1061109504;\n"
    "  mov.u32   %r953, 1077952576;\n"
    "  prmt.b32 %r937, %r952, %r953, %r944;\n"
    "  mov.u32   %r956, -1065353216;\n"
    "  mov.u32   %r957, -1065336832;\n"
    "  prmt.b32 %r941, %r956, %r957, %r944;\n"
    "  prmt.b32 %r945, %r941, %r937, 0x5140;\n"
    "  prmt.b32 %r948, %r941, %r937, 0x7362;\n"
    "  shl.b32   %r985, %r671, 12;\n"
    "  and.b32    %r986, %r985, 32768;\n"
    "  shl.b32   %r987, %r671, 24;\n"
    "  and.b32    %r988, %r987, -2147483648;\n"
    "  or.b32    %r989, %r986, %r988;\n"
    "  or.b32    %r970, %r989, %r945;\n"
    "  shl.b32   %r990, %r671, 4;\n"
    "  and.b32    %r991, %r990, 32768;\n"
    "  shl.b32   %r992, %r671, 16;\n"
    "  and.b32    %r993, %r992, -2147483648;\n"
    "  or.b32    %r994, %r991, %r993;\n"
    "  or.b32    %r974, %r994, %r948;\n"
    "  shr.u32   %r995, %r671, 16;\n"
    "  and.b32    %r958, %r995, 30583;\n"
    "  prmt.b32 %r951, %r952, %r953, %r958;\n"
    "  prmt.b32 %r955, %r956, %r957, %r958;\n"
    "  prmt.b32 %r959, %r955, %r951, 0x5140;\n"
    "  prmt.b32 %r962, %r955, %r951, 0x7362;\n"
    "  shr.u32   %r996, %r671, 4;\n"
    "  and.b32    %r997, %r996, 32768;\n"
    "  shl.b32   %r998, %r671, 8;\n"
    "  and.b32    %r999, %r998, -2147483648;\n"
    "  or.b32    %r1000, %r997, %r999;\n"
    "  or.b32    %r978, %r1000, %r959;\n"
    "  shr.u32   %r1001, %r671, 12;\n"
    "  and.b32    %r1002, %r1001, 32768;\n"
    "  and.b32    %r1003, %r671, -2147483648;\n"
    "  or.b32    %r1004, %r1002, %r1003;\n"
    "  or.b32    %r982, %r1004, %r962;\n"
    "  ld.global.nc.v4.u32 {%r965, %r966, %r967, %r968}, [%rd179];\n"
    "  fma.rn.bf16x2 %r969, %r970, %r965, %r853;\n"
    "  fma.rn.bf16x2 %r973, %r974, %r966, %r969;\n"
    "  fma.rn.bf16x2 %r977, %r978, %r967, %r973;\n"
    "  fma.rn.bf16x2 %r981, %r982, %r968, %r977;\n"
    "  @%p14 bra   $L__BB7_57;\n"
    "  add.s64   %rd185, %rd221, %rd27;\n"
    "  ld.global.nc.v4.u32 {%r1005, %r1006, %r1007, %r1008}, [%rd185];\n"
    "  fma.rn.bf16x2 %r1009, %r970, %r1005, %r1271;\n"
    "  fma.rn.bf16x2 %r1013, %r974, %r1006, %r1009;\n"
    "  fma.rn.bf16x2 %r1017, %r978, %r1007, %r1013;\n"
    "  fma.rn.bf16x2 %r1271, %r982, %r1008, %r1017;\n"
    "$L__BB7_57:\n"
    "  @%p15 bra   $L__BB7_59;\n"
    "  add.s64   %rd184, %rd221, %rd23;\n"
    "  ld.global.nc.v4.u32 {%r1025, %r1026, %r1027, %r1028}, [%rd184];\n"
    "  fma.rn.bf16x2 %r1029, %r970, %r1025, %r1272;\n"
    "  fma.rn.bf16x2 %r1033, %r974, %r1026, %r1029;\n"
    "  fma.rn.bf16x2 %r1037, %r978, %r1027, %r1033;\n"
    "  fma.rn.bf16x2 %r1272, %r982, %r1028, %r1037;\n"
    "$L__BB7_59:\n"
    "  @%p16 bra   $L__BB7_61;\n"
    "  add.s64   %rd183, %rd221, %rd19;\n"
    "  ld.global.nc.v4.u32 {%r1045, %r1046, %r1047, %r1048}, [%rd183];\n"
    "  fma.rn.bf16x2 %r1049, %r970, %r1045, %r1273;\n"
    "  fma.rn.bf16x2 %r1053, %r974, %r1046, %r1049;\n"
    "  fma.rn.bf16x2 %r1057, %r978, %r1047, %r1053;\n"
    "  fma.rn.bf16x2 %r1273, %r982, %r1048, %r1057;\n"
    "$L__BB7_61:\n"
    "  add.s64   %rd180, %rd221, %rd30;\n"
    "  and.b32    %r1072, %r672, 30583;\n"
    "  mov.u32   %r1080, 1061109504;\n"
    "  mov.u32   %r1081, 1077952576;\n"
    "  prmt.b32 %r1065, %r1080, %r1081, %r1072;\n"
    "  mov.u32   %r1084, -1065353216;\n"
    "  mov.u32   %r1085, -1065336832;\n"
    "  prmt.b32 %r1069, %r1084, %r1085, %r1072;\n"
    "  prmt.b32 %r1073, %r1069, %r1065, 0x5140;\n"
    "  prmt.b32 %r1076, %r1069, %r1065, 0x7362;\n"
    "  shl.b32   %r1113, %r672, 12;\n"
    "  and.b32    %r1114, %r1113, 32768;\n"
    "  shl.b32   %r1115, %r672, 24;\n"
    "  and.b32    %r1116, %r1115, -2147483648;\n"
    "  or.b32    %r1117, %r1114, %r1116;\n"
    "  or.b32    %r1098, %r1117, %r1073;\n"
    "  shl.b32   %r1118, %r672, 4;\n"
    "  and.b32    %r1119, %r1118, 32768;\n"
    "  shl.b32   %r1120, %r672, 16;\n"
    "  and.b32    %r1121, %r1120, -2147483648;\n"
    "  or.b32    %r1122, %r1119, %r1121;\n"
    "  or.b32    %r1102, %r1122, %r1076;\n"
    "  shr.u32   %r1123, %r672, 16;\n"
    "  and.b32    %r1086, %r1123, 30583;\n"
    "  prmt.b32 %r1079, %r1080, %r1081, %r1086;\n"
    "  prmt.b32 %r1083, %r1084, %r1085, %r1086;\n"
    "  prmt.b32 %r1087, %r1083, %r1079, 0x5140;\n"
    "  prmt.b32 %r1090, %r1083, %r1079, 0x7362;\n"
    "  shr.u32   %r1124, %r672, 4;\n"
    "  and.b32    %r1125, %r1124, 32768;\n"
    "  shl.b32   %r1126, %r672, 8;\n"
    "  and.b32    %r1127, %r1126, -2147483648;\n"
    "  or.b32    %r1128, %r1125, %r1127;\n"
    "  or.b32    %r1106, %r1128, %r1087;\n"
    "  shr.u32   %r1129, %r672, 12;\n"
    "  and.b32    %r1130, %r1129, 32768;\n"
    "  and.b32    %r1131, %r672, -2147483648;\n"
    "  or.b32    %r1132, %r1130, %r1131;\n"
    "  or.b32    %r1110, %r1132, %r1090;\n"
    "  ld.global.nc.v4.u32 {%r1093, %r1094, %r1095, %r1096}, [%rd180];\n"
    "  fma.rn.bf16x2 %r1097, %r1098, %r1093, %r981;\n"
    "  fma.rn.bf16x2 %r1101, %r1102, %r1094, %r1097;\n"
    "  fma.rn.bf16x2 %r1105, %r1106, %r1095, %r1101;\n"
    "  fma.rn.bf16x2 %r1109, %r1110, %r1096, %r1105;\n"
    "  @%p14 bra   $L__BB7_63;\n"
    "  add.s64   %rd182, %rd221, %rd26;\n"
    "  ld.global.nc.v4.u32 {%r1133, %r1134, %r1135, %r1136}, [%rd182];\n"
    "  fma.rn.bf16x2 %r1137, %r1098, %r1133, %r1271;\n"
    "  fma.rn.bf16x2 %r1141, %r1102, %r1134, %r1137;\n"
    "  fma.rn.bf16x2 %r1145, %r1106, %r1135, %r1141;\n"
    "  fma.rn.bf16x2 %r1271, %r1110, %r1136, %r1145;\n"
    "$L__BB7_63:\n"
    "  @%p15 bra   $L__BB7_65;\n"
    "  add.s64   %rd181, %rd221, %rd22;\n"
    "  ld.global.nc.v4.u32 {%r1153, %r1154, %r1155, %r1156}, [%rd181];\n"
    "  fma.rn.bf16x2 %r1157, %r1098, %r1153, %r1272;\n"
    "  fma.rn.bf16x2 %r1161, %r1102, %r1154, %r1157;\n"
    "  fma.rn.bf16x2 %r1165, %r1106, %r1155, %r1161;\n"
    "  fma.rn.bf16x2 %r1272, %r1110, %r1156, %r1165;\n"
    "$L__BB7_65:\n"
    "  @%p16 bra   $L__BB7_67;\n"
    "  add.s64   %rd214, %rd221, %rd18;\n"
    "  ld.global.nc.v4.u32 {%r1173, %r1174, %r1175, %r1176}, [%rd214];\n"
    "  fma.rn.bf16x2 %r1177, %r1098, %r1173, %r1273;\n"
    "  fma.rn.bf16x2 %r1181, %r1102, %r1174, %r1177;\n"
    "  fma.rn.bf16x2 %r1185, %r1106, %r1175, %r1181;\n"
    "  fma.rn.bf16x2 %r1273, %r1110, %r1176, %r1185;\n"
    "$L__BB7_67:\n"
    "  shl.b32   %r1193, %r1109, 16;\n"
    "  mov.b32 %f96, %r1193;\n"
    "  and.b32    %r1194, %r1109, -65536;\n"
    "  mov.b32 %f97, %r1194;\n"
    "  add.f32   %f99, %f96, %f97;\n"
    "  fma.rn.f32 %f237, %f99, %f95, %f237;\n"
    "  @%p14 bra   $L__BB7_69;\n"
    "  shl.b32   %r1195, %r1271, 16;\n"
    "  mov.b32 %f102, %r1195;\n"
    "  and.b32    %r1196, %r1271, -65536;\n"
    "  mov.b32 %f103, %r1196;\n"
    "  add.f32   %f105, %f102, %f103;\n"
    "  fma.rn.f32 %f238, %f105, %f95, %f238;\n"
    "$L__BB7_69:\n"
    "  @%p15 bra   $L__BB7_71;\n"
    "  shl.b32   %r1197, %r1272, 16;\n"
    "  mov.b32 %f108, %r1197;\n"
    "  and.b32    %r1198, %r1272, -65536;\n"
    "  mov.b32 %f109, %r1198;\n"
    "  add.f32   %f111, %f108, %f109;\n"
    "  fma.rn.f32 %f239, %f111, %f95, %f239;\n"
    "$L__BB7_71:\n"
    "  @%p16 bra   $L__BB7_73;\n"
    "  shl.b32   %r1199, %r1273, 16;\n"
    "  mov.b32 %f114, %r1199;\n"
    "  and.b32    %r1200, %r1273, -65536;\n"
    "  mov.b32 %f115, %r1200;\n"
    "  add.f32   %f117, %f114, %f115;\n"
    "  fma.rn.f32 %f240, %f117, %f95, %f240;\n"
    "$L__BB7_73:\n"
    "  add.s64   %rd225, %rd225, 32;\n"
    "  add.s64   %rd224, %rd224, 32;\n"
    "  add.s64   %rd223, %rd223, 512;\n"
    "  add.s64   %rd222, %rd222, 512;\n"
    "  add.s64   %rd221, %rd221, 2048;\n"
    "  add.s32   %r1255, %r1255, 32;\n"
    "  setp.lt.u32   %p60, %r1255, %r134;\n"
    "  @%p60 bra   $L__BB7_12;\n"
    "$L__BB7_74:\n"
    "  mov.u32   %r1202, 16;\n"
    "  shfl.sync.bfly.b32 %f120, %f241, %r1202, 31, 0xffffffff;\n"
    "  add.f32   %f123, %f241, %f120;\n"
    "  mov.u32   %r1203, 8;\n"
    "  shfl.sync.bfly.b32 %f122, %f123, %r1203, 31, 0xffffffff;\n"
    "  add.f32   %f125, %f123, %f122;\n"
    "  mov.u32   %r1204, 4;\n"
    "  shfl.sync.bfly.b32 %f124, %f125, %r1204, 31, 0xffffffff;\n"
    "  add.f32   %f127, %f125, %f124;\n"
    "  mov.u32   %r1205, 2;\n"
    "  shfl.sync.bfly.b32 %f126, %f127, %r1205, 31, 0xffffffff;\n"
    "  add.f32   %f129, %f127, %f126;\n"
    "  mov.u32   %r1206, 1;\n"
    "  shfl.sync.bfly.b32 %f128, %f129, %r1206, 31, 0xffffffff;\n"
    "  add.f32   %f36, %f129, %f128;\n"
    "  setp.ge.u32   %p61, %r5, %r115;\n"
    "  @%p61 bra   $L__BB7_76;\n"
    "  shfl.sync.bfly.b32 %f130, %f237, %r1202, 31, 0xffffffff;\n"
    "  add.f32   %f133, %f237, %f130;\n"
    "  shfl.sync.bfly.b32 %f132, %f133, %r1203, 31, 0xffffffff;\n"
    "  add.f32   %f135, %f133, %f132;\n"
    "  shfl.sync.bfly.b32 %f134, %f135, %r1204, 31, 0xffffffff;\n"
    "  add.f32   %f137, %f135, %f134;\n"
    "  shfl.sync.bfly.b32 %f136, %f137, %r1205, 31, 0xffffffff;\n"
    "  add.f32   %f139, %f137, %f136;\n"
    "  shfl.sync.bfly.b32 %f138, %f139, %r1206, 31, 0xffffffff;\n"
    "  add.f32   %f237, %f139, %f138;\n"
    "$L__BB7_76:\n"
    "  @%p14 bra   $L__BB7_79;\n"
    "  mov.u32   %r1212, 16;\n"
    "  shfl.sync.bfly.b32 %f140, %f242, %r1212, 31, 0xffffffff;\n"
    "  add.f32   %f143, %f242, %f140;\n"
    "  mov.u32   %r1213, 8;\n"
    "  shfl.sync.bfly.b32 %f142, %f143, %r1213, 31, 0xffffffff;\n"
    "  add.f32   %f145, %f143, %f142;\n"
    "  mov.u32   %r1214, 4;\n"
    "  shfl.sync.bfly.b32 %f144, %f145, %r1214, 31, 0xffffffff;\n"
    "  add.f32   %f147, %f145, %f144;\n"
    "  mov.u32   %r1215, 2;\n"
    "  shfl.sync.bfly.b32 %f146, %f147, %r1215, 31, 0xffffffff;\n"
    "  add.f32   %f149, %f147, %f146;\n"
    "  mov.u32   %r1216, 1;\n"
    "  shfl.sync.bfly.b32 %f148, %f149, %r1216, 31, 0xffffffff;\n"
    "  add.f32   %f242, %f149, %f148;\n"
    "  @%p61 bra   $L__BB7_79;\n"
    "  shfl.sync.bfly.b32 %f150, %f238, %r1212, 31, 0xffffffff;\n"
    "  add.f32   %f153, %f238, %f150;\n"
    "  shfl.sync.bfly.b32 %f152, %f153, %r1213, 31, 0xffffffff;\n"
    "  add.f32   %f155, %f153, %f152;\n"
    "  shfl.sync.bfly.b32 %f154, %f155, %r1214, 31, 0xffffffff;\n"
    "  add.f32   %f157, %f155, %f154;\n"
    "  shfl.sync.bfly.b32 %f156, %f157, %r1215, 31, 0xffffffff;\n"
    "  add.f32   %f159, %f157, %f156;\n"
    "  shfl.sync.bfly.b32 %f158, %f159, %r1216, 31, 0xffffffff;\n"
    "  add.f32   %f238, %f159, %f158;\n"
    "$L__BB7_79:\n"
    "  @%p15 bra   $L__BB7_82;\n"
    "  mov.u32   %r1222, 16;\n"
    "  shfl.sync.bfly.b32 %f160, %f243, %r1222, 31, 0xffffffff;\n"
    "  add.f32   %f163, %f243, %f160;\n"
    "  mov.u32   %r1223, 8;\n"
    "  shfl.sync.bfly.b32 %f162, %f163, %r1223, 31, 0xffffffff;\n"
    "  add.f32   %f165, %f163, %f162;\n"
    "  mov.u32   %r1224, 4;\n"
    "  shfl.sync.bfly.b32 %f164, %f165, %r1224, 31, 0xffffffff;\n"
    "  add.f32   %f167, %f165, %f164;\n"
    "  mov.u32   %r1225, 2;\n"
    "  shfl.sync.bfly.b32 %f166, %f167, %r1225, 31, 0xffffffff;\n"
    "  add.f32   %f169, %f167, %f166;\n"
    "  mov.u32   %r1226, 1;\n"
    "  shfl.sync.bfly.b32 %f168, %f169, %r1226, 31, 0xffffffff;\n"
    "  add.f32   %f243, %f169, %f168;\n"
    "  @%p61 bra   $L__BB7_82;\n"
    "  shfl.sync.bfly.b32 %f170, %f239, %r1222, 31, 0xffffffff;\n"
    "  add.f32   %f173, %f239, %f170;\n"
    "  shfl.sync.bfly.b32 %f172, %f173, %r1223, 31, 0xffffffff;\n"
    "  add.f32   %f175, %f173, %f172;\n"
    "  shfl.sync.bfly.b32 %f174, %f175, %r1224, 31, 0xffffffff;\n"
    "  add.f32   %f177, %f175, %f174;\n"
    "  shfl.sync.bfly.b32 %f176, %f177, %r1225, 31, 0xffffffff;\n"
    "  add.f32   %f179, %f177, %f176;\n"
    "  shfl.sync.bfly.b32 %f178, %f179, %r1226, 31, 0xffffffff;\n"
    "  add.f32   %f239, %f179, %f178;\n"
    "$L__BB7_82:\n"
    "  @%p16 bra   $L__BB7_85;\n"
    "  mov.u32   %r1232, 16;\n"
    "  shfl.sync.bfly.b32 %f180, %f244, %r1232, 31, 0xffffffff;\n"
    "  add.f32   %f183, %f244, %f180;\n"
    "  mov.u32   %r1233, 8;\n"
    "  shfl.sync.bfly.b32 %f182, %f183, %r1233, 31, 0xffffffff;\n"
    "  add.f32   %f185, %f183, %f182;\n"
    "  mov.u32   %r1234, 4;\n"
    "  shfl.sync.bfly.b32 %f184, %f185, %r1234, 31, 0xffffffff;\n"
    "  add.f32   %f187, %f185, %f184;\n"
    "  mov.u32   %r1235, 2;\n"
    "  shfl.sync.bfly.b32 %f186, %f187, %r1235, 31, 0xffffffff;\n"
    "  add.f32   %f189, %f187, %f186;\n"
    "  mov.u32   %r1236, 1;\n"
    "  shfl.sync.bfly.b32 %f188, %f189, %r1236, 31, 0xffffffff;\n"
    "  add.f32   %f244, %f189, %f188;\n"
    "  @%p61 bra   $L__BB7_85;\n"
    "  shfl.sync.bfly.b32 %f190, %f240, %r1232, 31, 0xffffffff;\n"
    "  add.f32   %f193, %f240, %f190;\n"
    "  shfl.sync.bfly.b32 %f192, %f193, %r1233, 31, 0xffffffff;\n"
    "  add.f32   %f195, %f193, %f192;\n"
    "  shfl.sync.bfly.b32 %f194, %f195, %r1234, 31, 0xffffffff;\n"
    "  add.f32   %f197, %f195, %f194;\n"
    "  shfl.sync.bfly.b32 %f196, %f197, %r1235, 31, 0xffffffff;\n"
    "  add.f32   %f199, %f197, %f196;\n"
    "  shfl.sync.bfly.b32 %f198, %f199, %r1236, 31, 0xffffffff;\n"
    "  add.f32   %f240, %f199, %f198;\n"
    "$L__BB7_85:\n"
    "  setp.ne.s32   %p68, %r3, 0;\n"
    "  @%p68 bra   $L__BB7_99;\n"
    "  ld.param.u64   %rd208, [mxfp4_moe_down_param_10];\n"
    "  cvta.to.global.u64   %rd207, %rd208;\n"
    "  cvt.u64.u32   %rd202, %r125;\n"
    "  shl.b64   %rd201, %rd202, 2;\n"
    "  ld.param.u64   %rd200, [mxfp4_moe_down_param_5];\n"
    "  cvta.to.global.u64   %rd199, %rd200;\n"
    "  ld.param.u64   %rd193, [mxfp4_moe_down_param_3];\n"
    "  cvta.to.global.u64   %rd159, %rd193;\n"
    "  shl.b64   %rd160, %rd8, 1;\n"
    "  add.s64   %rd63, %rd159, %rd160;\n"
    "  ld.global.nc.u16   %rs5, [%rd63];\n"
    "  cvt.u32.u16   %r1243, %rs5;\n"
    "  shl.b32   %r1242, %r1243, 16;\n"
    "  mov.b32 %f200, %r1242;\n"
    "  add.f32   %f201, %f36, %f200;\n"
    "  add.s64   %rd162, %rd199, %rd201;\n"
    "  ld.global.nc.f32   %f52, [%rd162];\n"
    "  mul.f32   %f202, %f201, %f52;\n"
    "  mul.lo.s64   %rd163, %rd9, %rd5;\n"
    "  add.s64   %rd164, %rd163, %rd7;\n"
    "  shl.b64   %rd165, %rd164, 2;\n"
    "  add.s64   %rd64, %rd207, %rd165;\n"
    "  st.global.f32   [%rd64], %f202;\n"
    "  cvt.u32.u64   %r1244, %rd202;\n"
    "  add.s32   %r1245, %r1244, 1;\n"
    "  mul.wide.u32   %rd166, %r1245, 4;\n"
    "  add.s64   %rd65, %rd199, %rd166;\n"
    "  mul.lo.s64   %rd167, %rd10, %rd5;\n"
    "  add.s64   %rd168, %rd167, %rd7;\n"
    "  shl.b64   %rd169, %rd168, 2;\n"
    "  add.s64   %rd66, %rd207, %rd169;\n"
    "  @%p14 bra   $L__BB7_88;\n"
    "  add.f32   %f203, %f242, %f200;\n"
    "  ld.global.nc.f32   %f204, [%rd65];\n"
    "  mul.f32   %f205, %f203, %f204;\n"
    "  st.global.f32   [%rd66], %f205;\n"
    "$L__BB7_88:\n"
    "  ld.param.u64   %rd210, [mxfp4_moe_down_param_10];\n"
    "  cvta.to.global.u64   %rd209, %rd210;\n"
    "  ld.param.u64   %rd204, [mxfp4_moe_down_param_5];\n"
    "  cvta.to.global.u64   %rd203, %rd204;\n"
    "  add.s32   %r1247, %r1244, 2;\n"
    "  mul.wide.u32   %rd170, %r1247, 4;\n"
    "  add.s64   %rd67, %rd203, %rd170;\n"
    "  mul.lo.s64   %rd171, %rd11, %rd5;\n"
    "  add.s64   %rd172, %rd171, %rd7;\n"
    "  shl.b64   %rd173, %rd172, 2;\n"
    "  add.s64   %rd68, %rd209, %rd173;\n"
    "  @%p15 bra   $L__BB7_90;\n"
    "  add.f32   %f206, %f243, %f200;\n"
    "  ld.global.nc.f32   %f207, [%rd67];\n"
    "  mul.f32   %f208, %f206, %f207;\n"
    "  st.global.f32   [%rd68], %f208;\n"
    "$L__BB7_90:\n"
    "  ld.param.u64   %rd212, [mxfp4_moe_down_param_10];\n"
    "  cvta.to.global.u64   %rd211, %rd212;\n"
    "  ld.param.u64   %rd206, [mxfp4_moe_down_param_5];\n"
    "  cvta.to.global.u64   %rd205, %rd206;\n"
    "  add.s32   %r1249, %r1244, 3;\n"
    "  mul.wide.u32   %rd174, %r1249, 4;\n"
    "  add.s64   %rd69, %rd205, %rd174;\n"
    "  mul.lo.s64   %rd175, %rd12, %rd5;\n"
    "  add.s64   %rd176, %rd175, %rd7;\n"
    "  shl.b64   %rd177, %rd176, 2;\n"
    "  add.s64   %rd70, %rd211, %rd177;\n"
    "  @%p16 bra   $L__BB7_92;\n"
    "  add.f32   %f209, %f244, %f200;\n"
    "  ld.global.nc.f32   %f210, [%rd69];\n"
    "  mul.f32   %f211, %f209, %f210;\n"
    "  st.global.f32   [%rd70], %f211;\n"
    "$L__BB7_92:\n"
    "  @%p61 bra   $L__BB7_99;\n"
    "  ld.global.nc.u16   %rs6, [%rd63+2];\n"
    "  cvt.u32.u16   %r1251, %rs6;\n"
    "  shl.b32   %r1250, %r1251, 16;\n"
    "  mov.b32 %f212, %r1250;\n"
    "  add.f32   %f213, %f237, %f212;\n"
    "  mul.f32   %f214, %f52, %f213;\n"
    "  st.global.f32   [%rd64+4], %f214;\n"
    "  @%p14 bra   $L__BB7_95;\n"
    "  add.f32   %f215, %f238, %f212;\n"
    "  ld.global.nc.f32   %f216, [%rd65];\n"
    "  mul.f32   %f217, %f215, %f216;\n"
    "  st.global.f32   [%rd66+4], %f217;\n"
    "$L__BB7_95:\n"
    "  @%p15 bra   $L__BB7_97;\n"
    "  add.f32   %f218, %f239, %f212;\n"
    "  ld.global.nc.f32   %f219, [%rd67];\n"
    "  mul.f32   %f220, %f218, %f219;\n"
    "  st.global.f32   [%rd68+4], %f220;\n"
    "$L__BB7_97:\n"
    "  @%p16 bra   $L__BB7_99;\n"
    "  add.f32   %f221, %f240, %f212;\n"
    "  ld.global.nc.f32   %f222, [%rd69];\n"
    "  mul.f32   %f223, %f221, %f222;\n"
    "  st.global.f32   [%rd70+4], %f223;\n"
    "$L__BB7_99:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_moe_combine_add(\n"
    "  .param .u64 mxfp4_moe_combine_add_param_0,\n"
    "  .param .u64 mxfp4_moe_combine_add_param_1,\n"
    "  .param .u32 mxfp4_moe_combine_add_param_2,\n"
    "  .param .u32 mxfp4_moe_combine_add_param_3,\n"
    "  .param .u32 mxfp4_moe_combine_add_param_4\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<27>;\n"
    "  .reg .b32   %r<33>;\n"
    "  .reg .b64   %rd<50>;\n"
    "  ld.param.u64   %rd8, [mxfp4_moe_combine_add_param_0];\n"
    "  ld.param.u64   %rd9, [mxfp4_moe_combine_add_param_1];\n"
    "  ld.param.u32   %r15, [mxfp4_moe_combine_add_param_2];\n"
    "  ld.param.u32   %r12, [mxfp4_moe_combine_add_param_3];\n"
    "  ld.param.u32   %r16, [mxfp4_moe_combine_add_param_4];\n"
    "  cvta.to.global.u64   %rd1, %rd9;\n"
    "  mov.u32 %r13, %ctaid.x;\n"
    "  mul.wide.u32   %rd10, %r13, 256;\n"
    "  mov.u32 %r14, %tid.x;\n"
    "  cvt.u64.u32   %rd11, %r14;\n"
    "  add.s64   %rd2, %rd10, %rd11;\n"
    "  cvt.u64.u32   %rd3, %r16;\n"
    "  mul.wide.u32   %rd12, %r16, %r15;\n"
    "  setp.ge.u64   %p1, %rd2, %rd12;\n"
    "  @%p1 bra   $L__BB8_11;\n"
    "  and.b64    %rd13, %rd2, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd13, 0;\n"
    "  @%p2 bra   $L__BB8_3;\n"
    "  div.u64   %rd49, %rd2, %rd3;\n"
    "  bra.uni   $L__BB8_4;\n"
    "$L__BB8_3:\n"
    "  cvt.u32.u64   %r17, %rd3;\n"
    "  cvt.u32.u64   %r18, %rd2;\n"
    "  div.u32   %r19, %r18, %r17;\n"
    "  cvt.u64.u32   %rd49, %r19;\n"
    "$L__BB8_4:\n"
    "  setp.eq.s32   %p3, %r12, 0;\n"
    "  mov.f32   %f26, 0f00000000;\n"
    "  @%p3 bra   $L__BB8_10;\n"
    "  cvt.u64.u32   %rd14, %r12;\n"
    "  add.s64   %rd15, %rd14, -1;\n"
    "  mul.lo.s64   %rd7, %rd49, %rd15;\n"
    "  and.b32    %r32, %r12, 3;\n"
    "  add.s32   %r21, %r12, -1;\n"
    "  setp.lt.u32   %p4, %r21, 3;\n"
    "  mov.f32   %f26, 0f00000000;\n"
    "  mov.u32   %r30, 0;\n"
    "  @%p4 bra   $L__BB8_8;\n"
    "  sub.s32   %r29, %r12, %r32;\n"
    "  mov.f32   %f26, 0f00000000;\n"
    "  mov.u32   %r30, 0;\n"
    "$L__BB8_7:\n"
    "  cvt.u64.u32   %rd16, %r30;\n"
    "  add.s64   %rd17, %rd7, %rd16;\n"
    "  mul.lo.s64   %rd18, %rd17, %rd3;\n"
    "  add.s64   %rd19, %rd18, %rd2;\n"
    "  shl.b64   %rd20, %rd19, 2;\n"
    "  add.s64   %rd21, %rd1, %rd20;\n"
    "  ld.global.nc.f32   %f12, [%rd21];\n"
    "  add.f32   %f13, %f26, %f12;\n"
    "  add.s32   %r23, %r30, 1;\n"
    "  cvt.u64.u32   %rd22, %r23;\n"
    "  add.s64   %rd23, %rd7, %rd22;\n"
    "  mul.lo.s64   %rd24, %rd23, %rd3;\n"
    "  add.s64   %rd25, %rd24, %rd2;\n"
    "  shl.b64   %rd26, %rd25, 2;\n"
    "  add.s64   %rd27, %rd1, %rd26;\n"
    "  ld.global.nc.f32   %f14, [%rd27];\n"
    "  add.f32   %f15, %f13, %f14;\n"
    "  add.s32   %r24, %r30, 2;\n"
    "  cvt.u64.u32   %rd28, %r24;\n"
    "  add.s64   %rd29, %rd7, %rd28;\n"
    "  mul.lo.s64   %rd30, %rd29, %rd3;\n"
    "  add.s64   %rd31, %rd30, %rd2;\n"
    "  shl.b64   %rd32, %rd31, 2;\n"
    "  add.s64   %rd33, %rd1, %rd32;\n"
    "  ld.global.nc.f32   %f16, [%rd33];\n"
    "  add.f32   %f17, %f15, %f16;\n"
    "  add.s32   %r25, %r30, 3;\n"
    "  cvt.u64.u32   %rd34, %r25;\n"
    "  add.s64   %rd35, %rd7, %rd34;\n"
    "  mul.lo.s64   %rd36, %rd35, %rd3;\n"
    "  add.s64   %rd37, %rd36, %rd2;\n"
    "  shl.b64   %rd38, %rd37, 2;\n"
    "  add.s64   %rd39, %rd1, %rd38;\n"
    "  ld.global.nc.f32   %f18, [%rd39];\n"
    "  add.f32   %f26, %f17, %f18;\n"
    "  add.s32   %r30, %r30, 4;\n"
    "  add.s32   %r29, %r29, -4;\n"
    "  setp.ne.s32   %p5, %r29, 0;\n"
    "  @%p5 bra   $L__BB8_7;\n"
    "$L__BB8_8:\n"
    "  setp.eq.s32   %p6, %r32, 0;\n"
    "  @%p6 bra   $L__BB8_10;\n"
    "$L__BB8_9:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.u64.u32   %rd40, %r30;\n"
    "  add.s64   %rd41, %rd7, %rd40;\n"
    "  mul.lo.s64   %rd42, %rd41, %rd3;\n"
    "  add.s64   %rd43, %rd42, %rd2;\n"
    "  shl.b64   %rd44, %rd43, 2;\n"
    "  add.s64   %rd45, %rd1, %rd44;\n"
    "  ld.global.nc.f32   %f19, [%rd45];\n"
    "  add.f32   %f26, %f26, %f19;\n"
    "  add.s32   %r30, %r30, 1;\n"
    "  add.s32   %r32, %r32, -1;\n"
    "  setp.ne.s32   %p7, %r32, 0;\n"
    "  @%p7 bra   $L__BB8_9;\n"
    "$L__BB8_10:\n"
    "  cvta.to.global.u64   %rd46, %rd8;\n"
    "  shl.b64   %rd47, %rd2, 1;\n"
    "  add.s64   %rd48, %rd46, %rd47;\n"
    "  ld.global.u16   %r27, [%rd48];\n"
    "  shl.b32   %r26, %r27, 16;\n"
    "  mov.b32 %f20, %r26;\n"
    "  add.f32   %f21, %f26, %f20;\n"
    "  cvt.rn.bf16.f32 %rs1, %f21;\n"
    "  st.global.u16   [%rd48], %rs1;\n"
    "$L__BB8_11:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_add_rmsnorm(\n"
    "  .param .u64 mxfp4_add_rmsnorm_param_0,\n"
    "  .param .u64 mxfp4_add_rmsnorm_param_1,\n"
    "  .param .u64 mxfp4_add_rmsnorm_param_2,\n"
    "  .param .u64 mxfp4_add_rmsnorm_param_3,\n"
    "  .param .u32 mxfp4_add_rmsnorm_param_4,\n"
    "  .param .u32 mxfp4_add_rmsnorm_param_5,\n"
    "  .param .f32 mxfp4_add_rmsnorm_param_6\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<10>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<62>;\n"
    "  .reg .b32   %r<46>;\n"
    "  .reg .b64   %rd<26>;\n"
    "  .shared .align 4 .b8 _ZZ17mxfp4_add_rmsnormE3s_w[32];\n"
    "  ld.param.u64   %rd9, [mxfp4_add_rmsnorm_param_0];\n"
    "  ld.param.u64   %rd6, [mxfp4_add_rmsnorm_param_1];\n"
    "  ld.param.u64   %rd7, [mxfp4_add_rmsnorm_param_2];\n"
    "  ld.param.u64   %rd8, [mxfp4_add_rmsnorm_param_3];\n"
    "  ld.param.u32   %r13, [mxfp4_add_rmsnorm_param_4];\n"
    "  ld.param.u32   %r10, [mxfp4_add_rmsnorm_param_5];\n"
    "  ld.param.f32   %f11, [mxfp4_add_rmsnorm_param_6];\n"
    "  cvta.to.global.u64   %rd1, %rd9;\n"
    "  mov.u32 %r11, %ctaid.x;\n"
    "  mov.u32 %r45, %tid.x;\n"
    "  and.b32    %r3, %r45, 31;\n"
    "  setp.ge.u32   %p1, %r11, %r13;\n"
    "  @%p1 bra   $L__BB9_14;\n"
    "  mul.wide.u32   %rd2, %r11, %r10;\n"
    "  setp.ge.u32   %p2, %r45, %r10;\n"
    "  mov.f32   %f60, 0f00000000;\n"
    "  @%p2 bra   $L__BB9_7;\n"
    "  setp.eq.s64   %p3, %rd6, 0;\n"
    "  @%p3 bra   $L__BB9_5;\n"
    "  cvta.to.global.u64   %rd3, %rd6;\n"
    "  mov.f32   %f60, 0f00000000;\n"
    "  mov.u32   %r43, %r45;\n"
    "$L__BB9_4:\n"
    "  cvt.u64.u32   %rd10, %r43;\n"
    "  add.s64   %rd11, %rd2, %rd10;\n"
    "  shl.b64   %rd12, %rd11, 1;\n"
    "  add.s64   %rd13, %rd1, %rd12;\n"
    "  ld.global.u16   %r17, [%rd13];\n"
    "  shl.b32   %r14, %r17, 16;\n"
    "  mov.b32 %f14, %r14;\n"
    "  add.s64   %rd14, %rd3, %rd12;\n"
    "  ld.global.nc.u16   %rs2, [%rd14];\n"
    "  cvt.u32.u16   %r18, %rs2;\n"
    "  shl.b32   %r15, %r18, 16;\n"
    "  mov.b32 %f15, %r15;\n"
    "  add.f32   %f16, %f14, %f15;\n"
    "  cvt.rn.bf16.f32 %rs1, %f16;\n"
    "  st.global.u16   [%rd13], %rs1;\n"
    "  cvt.u32.u16   %r19, %rs1;\n"
    "  shl.b32   %r16, %r19, 16;\n"
    "  mov.b32 %f17, %r16;\n"
    "  fma.rn.f32 %f60, %f17, %f17, %f60;\n"
    "  add.s32   %r43, %r43, 256;\n"
    "  setp.lt.u32   %p4, %r43, %r10;\n"
    "  @%p4 bra   $L__BB9_4;\n"
    "  bra.uni   $L__BB9_7;\n"
    "$L__BB9_5:\n"
    "  mov.f32   %f60, 0f00000000;\n"
    "  mov.u32   %r44, %r45;\n"
    "$L__BB9_6:\n"
    "  cvt.u64.u32   %rd15, %r44;\n"
    "  add.s64   %rd16, %rd2, %rd15;\n"
    "  shl.b64   %rd17, %rd16, 1;\n"
    "  add.s64   %rd18, %rd1, %rd17;\n"
    "  ld.global.u16   %r21, [%rd18];\n"
    "  shl.b32   %r20, %r21, 16;\n"
    "  mov.b32 %f23, %r20;\n"
    "  fma.rn.f32 %f60, %f23, %f23, %f60;\n"
    "  add.s32   %r44, %r44, 256;\n"
    "  setp.lt.u32   %p5, %r44, %r10;\n"
    "  @%p5 bra   $L__BB9_6;\n"
    "$L__BB9_7:\n"
    "  mov.u32   %r22, 16;\n"
    "  shfl.sync.bfly.b32 %f28, %f60, %r22, 31, 0xffffffff;\n"
    "  add.f32   %f31, %f60, %f28;\n"
    "  mov.u32   %r23, 8;\n"
    "  shfl.sync.bfly.b32 %f30, %f31, %r23, 31, 0xffffffff;\n"
    "  add.f32   %f33, %f31, %f30;\n"
    "  mov.u32   %r24, 4;\n"
    "  shfl.sync.bfly.b32 %f32, %f33, %r24, 31, 0xffffffff;\n"
    "  add.f32   %f35, %f33, %f32;\n"
    "  mov.u32   %r25, 2;\n"
    "  shfl.sync.bfly.b32 %f34, %f35, %r25, 31, 0xffffffff;\n"
    "  add.f32   %f37, %f35, %f34;\n"
    "  mov.u32   %r26, 1;\n"
    "  shfl.sync.bfly.b32 %f36, %f37, %r26, 31, 0xffffffff;\n"
    "  add.f32   %f6, %f37, %f36;\n"
    "  setp.ne.s32   %p6, %r3, 0;\n"
    "  @%p6 bra   $L__BB9_9;\n"
    "  shr.u32   %r27, %r45, 3;\n"
    "  and.b32    %r28, %r27, 536870908;\n"
    "  mov.u32   %r29, _ZZ17mxfp4_add_rmsnormE3s_w;\n"
    "  add.s32   %r30, %r29, %r28;\n"
    "  st.shared.f32   [%r30], %f6;\n"
    "$L__BB9_9:\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p7, %r3, 7;\n"
    "  mov.f32   %f61, 0f00000000;\n"
    "  @%p7 bra   $L__BB9_11;\n"
    "  shl.b32   %r31, %r3, 2;\n"
    "  mov.u32   %r32, _ZZ17mxfp4_add_rmsnormE3s_w;\n"
    "  add.s32   %r33, %r32, %r31;\n"
    "  ld.shared.f32   %f61, [%r33];\n"
    "$L__BB9_11:\n"
    "  mov.u32   %r34, 16;\n"
    "  shfl.sync.bfly.b32 %f39, %f61, %r34, 31, 0xffffffff;\n"
    "  add.f32   %f42, %f61, %f39;\n"
    "  mov.u32   %r35, 8;\n"
    "  shfl.sync.bfly.b32 %f41, %f42, %r35, 31, 0xffffffff;\n"
    "  add.f32   %f44, %f42, %f41;\n"
    "  mov.u32   %r36, 4;\n"
    "  shfl.sync.bfly.b32 %f43, %f44, %r36, 31, 0xffffffff;\n"
    "  add.f32   %f46, %f44, %f43;\n"
    "  mov.u32   %r37, 2;\n"
    "  shfl.sync.bfly.b32 %f45, %f46, %r37, 31, 0xffffffff;\n"
    "  add.f32   %f48, %f46, %f45;\n"
    "  mov.u32   %r38, 1;\n"
    "  shfl.sync.bfly.b32 %f47, %f48, %r38, 31, 0xffffffff;\n"
    "  add.f32   %f51, %f48, %f47;\n"
    "  cvt.rn.f32.u32   %f52, %r10;\n"
    "  div.rn.f32   %f53, %f51, %f52;\n"
    "  add.f32   %f50, %f53, %f11;\n"
    "  sqrt.rn.f32 %f49, %f50;\n"
    "  @%p2 bra   $L__BB9_14;\n"
    "  cvta.to.global.u64   %rd4, %rd7;\n"
    "  cvta.to.global.u64   %rd5, %rd8;\n"
    "  rcp.rn.f32   %f10, %f49;\n"
    "$L__BB9_13:\n"
    "  cvt.u64.u32   %rd19, %r45;\n"
    "  add.s64   %rd20, %rd2, %rd19;\n"
    "  shl.b64   %rd21, %rd20, 1;\n"
    "  add.s64   %rd22, %rd1, %rd21;\n"
    "  ld.global.u16   %r41, [%rd22];\n"
    "  shl.b32   %r39, %r41, 16;\n"
    "  mov.b32 %f54, %r39;\n"
    "  mul.f32   %f57, %f10, %f54;\n"
    "  mul.wide.u32   %rd23, %r45, 2;\n"
    "  add.s64   %rd24, %rd4, %rd23;\n"
    "  ld.global.nc.u16   %rs4, [%rd24];\n"
    "  cvt.u32.u16   %r42, %rs4;\n"
    "  shl.b32   %r40, %r42, 16;\n"
    "  mov.b32 %f55, %r40;\n"
    "  mul.f32   %f56, %f57, %f55;\n"
    "  cvt.rn.bf16.f32 %rs3, %f56;\n"
    "  add.s64   %rd25, %rd5, %rd21;\n"
    "  st.global.u16   [%rd25], %rs3;\n"
    "  add.s32   %r45, %r45, 256;\n"
    "  setp.lt.u32   %p9, %r45, %r10;\n"
    "  @%p9 bra   $L__BB9_13;\n"
    "$L__BB9_14:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_step_prep(\n"
    "  .param .u64 mxfp4_step_prep_param_0,\n"
    "  .param .u64 mxfp4_step_prep_param_1,\n"
    "  .param .u32 mxfp4_step_prep_param_2\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .b32   %r<9>;\n"
    "  .reg .b64   %rd<8>;\n"
    "  ld.param.u64   %rd1, [mxfp4_step_prep_param_0];\n"
    "  ld.param.u64   %rd2, [mxfp4_step_prep_param_1];\n"
    "  ld.param.u32   %r4, [mxfp4_step_prep_param_2];\n"
    "  mov.u32 %r2, %ctaid.x;\n"
    "  shl.b32   %r5, %r2, 6;\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  add.s32   %r1, %r5, %r3;\n"
    "  setp.ge.u32   %p1, %r1, %r4;\n"
    "  @%p1 bra   $L__BB10_2;\n"
    "  cvta.to.global.u64   %rd3, %rd1;\n"
    "  mul.wide.u32   %rd4, %r1, 4;\n"
    "  add.s64   %rd5, %rd3, %rd4;\n"
    "  ld.global.u32   %r6, [%rd5];\n"
    "  add.s32   %r7, %r6, 1;\n"
    "  st.global.u32   [%rd5], %r7;\n"
    "  add.s32   %r8, %r6, 2;\n"
    "  cvta.to.global.u64   %rd6, %rd2;\n"
    "  add.s64   %rd7, %rd6, %rd4;\n"
    "  st.global.u32   [%rd7], %r8;\n"
    "$L__BB10_2:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry mxfp4_bf16_gemv_bias(\n"
    "  .param .u64 mxfp4_bf16_gemv_bias_param_0,\n"
    "  .param .u64 mxfp4_bf16_gemv_bias_param_1,\n"
    "  .param .u64 mxfp4_bf16_gemv_bias_param_2,\n"
    "  .param .u64 mxfp4_bf16_gemv_bias_param_3,\n"
    "  .param .u32 mxfp4_bf16_gemv_bias_param_4,\n"
    "  .param .u32 mxfp4_bf16_gemv_bias_param_5,\n"
    "  .param .u32 mxfp4_bf16_gemv_bias_param_6\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<26>;\n"
    "  .reg .b16   %rs<8>;\n"
    "  .reg .f32   %f<321>;\n"
    "  .reg .b32   %r<252>;\n"
    "  .reg .b64   %rd<98>;\n"
    "  ld.param.u64   %rd45, [mxfp4_bf16_gemv_bias_param_0];\n"
    "  ld.param.u64   %rd46, [mxfp4_bf16_gemv_bias_param_1];\n"
    "  ld.param.u64   %rd47, [mxfp4_bf16_gemv_bias_param_2];\n"
    "  ld.param.u64   %rd48, [mxfp4_bf16_gemv_bias_param_3];\n"
    "  ld.param.u32   %r16, [mxfp4_bf16_gemv_bias_param_4];\n"
    "  ld.param.u32   %r17, [mxfp4_bf16_gemv_bias_param_5];\n"
    "  ld.param.u32   %r18, [mxfp4_bf16_gemv_bias_param_6];\n"
    "  mov.u32 %r19, %tid.x;\n"
    "  shr.u32   %r21, %r19, 5;\n"
    "  and.b32    %r2, %r19, 31;\n"
    "  mov.u32 %r20, %ctaid.x;\n"
    "  shl.b32   %r22, %r20, 2;\n"
    "  add.s32   %r3, %r22, %r21;\n"
    "  setp.ge.u32   %p1, %r3, %r17;\n"
    "  @%p1 bra   $L__BB11_43;\n"
    "  shr.u32   %r4, %r18, 3;\n"
    "  cvt.u64.u32   %rd1, %r18;\n"
    "  mul.wide.u32   %rd2, %r3, %r18;\n"
    "  cvta.to.global.u64   %rd49, %rd47;\n"
    "  mul.wide.u32   %rd50, %r3, 2;\n"
    "  add.s64   %rd4, %rd49, %rd50;\n"
    "  cvta.to.global.u64   %rd51, %rd48;\n"
    "  add.s64   %rd5, %rd51, %rd50;\n"
    "  setp.eq.s32   %p2, %r16, 0;\n"
    "  mov.u64   %rd90, %rd45;\n"
    "  @%p2 bra   $L__BB11_15;\n"
    "  setp.ne.s32   %p3, %r16, 1;\n"
    "  @%p3 bra   $L__BB11_14;\n"
    "  setp.ge.u32   %p4, %r2, %r4;\n"
    "  mov.f32   %f304, 0f00000000;\n"
    "  @%p4 bra   $L__BB11_10;\n"
    "  not.b32   %r23, %r2;\n"
    "  add.s32   %r5, %r4, %r23;\n"
    "  shr.u32   %r24, %r5, 5;\n"
    "  add.s32   %r25, %r24, 1;\n"
    "  and.b32    %r248, %r25, 3;\n"
    "  setp.eq.s32   %p5, %r248, 0;\n"
    "  mov.f32   %f304, 0f00000000;\n"
    "  mov.u32   %r249, %r2;\n"
    "  @%p5 bra   $L__BB11_7;\n"
    "  and.b32    %r26, %r19, 31;\n"
    "  mul.wide.u32   %rd52, %r26, 8;\n"
    "  shl.b64   %rd53, %rd52, 1;\n"
    "  add.s64   %rd88, %rd45, %rd53;\n"
    "  add.s64   %rd54, %rd52, %rd2;\n"
    "  shl.b64   %rd55, %rd54, 1;\n"
    "  add.s64   %rd87, %rd46, %rd55;\n"
    "  mov.f32   %f304, 0f00000000;\n"
    "  mov.u32   %r249, %r2;\n"
    "$L__BB11_6:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.cs.v4.u32 {%r27, %r28, %r29, %r30}, [%rd87];\n"
    "  ld.global.nc.v4.u32 {%r31, %r32, %r33, %r34}, [%rd88];\n"
    "  mov.u32   %r38, 0;\n"
    "  fma.rn.bf16x2 %r35, %r27, %r31, %r38;\n"
    "  fma.rn.bf16x2 %r39, %r28, %r32, %r35;\n"
    "  fma.rn.bf16x2 %r43, %r29, %r33, %r39;\n"
    "  fma.rn.bf16x2 %r47, %r30, %r34, %r43;\n"
    "  shl.b32   %r51, %r47, 16;\n"
    "  mov.b32 %f47, %r51;\n"
    "  and.b32    %r52, %r47, -65536;\n"
    "  mov.b32 %f48, %r52;\n"
    "  add.f32   %f49, %f47, %f48;\n"
    "  add.f32   %f304, %f304, %f49;\n"
    "  add.s32   %r249, %r249, 32;\n"
    "  add.s64   %rd88, %rd88, 512;\n"
    "  add.s64   %rd87, %rd87, 512;\n"
    "  add.s32   %r248, %r248, -1;\n"
    "  setp.ne.s32   %p6, %r248, 0;\n"
    "  @%p6 bra   $L__BB11_6;\n"
    "$L__BB11_7:\n"
    "  setp.lt.u32   %p7, %r5, 96;\n"
    "  @%p7 bra   $L__BB11_10;\n"
    "  add.s64   %rd12, %rd45, 1536;\n"
    "  mul.wide.u32   %rd89, %r249, 16;\n"
    "  shl.b64   %rd58, %rd2, 1;\n"
    "  add.s64   %rd19, %rd46, %rd58;\n"
    "  add.s64   %rd14, %rd19, 1536;\n"
    "  add.s64   %rd15, %rd45, 1024;\n"
    "  add.s64   %rd16, %rd19, 1024;\n"
    "  add.s64   %rd17, %rd45, 512;\n"
    "  add.s64   %rd18, %rd19, 512;\n"
    "$L__BB11_9:\n"
    "  add.s64   %rd59, %rd19, %rd89;\n"
    "  ld.global.cs.v4.u32 {%r53, %r54, %r55, %r56}, [%rd59];\n"
    "  add.s64   %rd60, %rd45, %rd89;\n"
    "  ld.global.nc.v4.u32 {%r57, %r58, %r59, %r60}, [%rd60];\n"
    "  mov.u32   %r142, 0;\n"
    "  fma.rn.bf16x2 %r61, %r53, %r57, %r142;\n"
    "  fma.rn.bf16x2 %r65, %r54, %r58, %r61;\n"
    "  fma.rn.bf16x2 %r69, %r55, %r59, %r65;\n"
    "  fma.rn.bf16x2 %r73, %r56, %r60, %r69;\n"
    "  shl.b32   %r77, %r73, 16;\n"
    "  mov.b32 %f50, %r77;\n"
    "  and.b32    %r78, %r73, -65536;\n"
    "  mov.b32 %f51, %r78;\n"
    "  add.f32   %f58, %f50, %f51;\n"
    "  add.f32   %f59, %f304, %f58;\n"
    "  add.s64   %rd61, %rd18, %rd89;\n"
    "  ld.global.cs.v4.u32 {%r79, %r80, %r81, %r82}, [%rd61];\n"
    "  add.s64   %rd62, %rd17, %rd89;\n"
    "  ld.global.nc.v4.u32 {%r83, %r84, %r85, %r86}, [%rd62];\n"
    "  fma.rn.bf16x2 %r87, %r79, %r83, %r142;\n"
    "  fma.rn.bf16x2 %r91, %r80, %r84, %r87;\n"
    "  fma.rn.bf16x2 %r95, %r81, %r85, %r91;\n"
    "  fma.rn.bf16x2 %r99, %r82, %r86, %r95;\n"
    "  shl.b32   %r103, %r99, 16;\n"
    "  mov.b32 %f52, %r103;\n"
    "  and.b32    %r104, %r99, -65536;\n"
    "  mov.b32 %f53, %r104;\n"
    "  add.f32   %f60, %f52, %f53;\n"
    "  add.f32   %f61, %f59, %f60;\n"
    "  add.s64   %rd63, %rd16, %rd89;\n"
    "  ld.global.cs.v4.u32 {%r105, %r106, %r107, %r108}, [%rd63];\n"
    "  add.s64   %rd64, %rd15, %rd89;\n"
    "  ld.global.nc.v4.u32 {%r109, %r110, %r111, %r112}, [%rd64];\n"
    "  fma.rn.bf16x2 %r113, %r105, %r109, %r142;\n"
    "  fma.rn.bf16x2 %r117, %r106, %r110, %r113;\n"
    "  fma.rn.bf16x2 %r121, %r107, %r111, %r117;\n"
    "  fma.rn.bf16x2 %r125, %r108, %r112, %r121;\n"
    "  shl.b32   %r129, %r125, 16;\n"
    "  mov.b32 %f54, %r129;\n"
    "  and.b32    %r130, %r125, -65536;\n"
    "  mov.b32 %f55, %r130;\n"
    "  add.f32   %f62, %f54, %f55;\n"
    "  add.f32   %f63, %f61, %f62;\n"
    "  add.s64   %rd65, %rd14, %rd89;\n"
    "  ld.global.cs.v4.u32 {%r131, %r132, %r133, %r134}, [%rd65];\n"
    "  add.s64   %rd66, %rd12, %rd89;\n"
    "  ld.global.nc.v4.u32 {%r135, %r136, %r137, %r138}, [%rd66];\n"
    "  fma.rn.bf16x2 %r139, %r131, %r135, %r142;\n"
    "  fma.rn.bf16x2 %r143, %r132, %r136, %r139;\n"
    "  fma.rn.bf16x2 %r147, %r133, %r137, %r143;\n"
    "  fma.rn.bf16x2 %r151, %r134, %r138, %r147;\n"
    "  shl.b32   %r155, %r151, 16;\n"
    "  mov.b32 %f56, %r155;\n"
    "  and.b32    %r156, %r151, -65536;\n"
    "  mov.b32 %f57, %r156;\n"
    "  add.f32   %f64, %f56, %f57;\n"
    "  add.f32   %f304, %f63, %f64;\n"
    "  add.s64   %rd89, %rd89, 2048;\n"
    "  add.s32   %r249, %r249, 128;\n"
    "  setp.lt.u32   %p8, %r249, %r4;\n"
    "  @%p8 bra   $L__BB11_9;\n"
    "$L__BB11_10:\n"
    "  mov.u32   %r157, 16;\n"
    "  shfl.sync.bfly.b32 %f65, %f304, %r157, 31, 0xffffffff;\n"
    "  add.f32   %f68, %f304, %f65;\n"
    "  mov.u32   %r158, 8;\n"
    "  shfl.sync.bfly.b32 %f67, %f68, %r158, 31, 0xffffffff;\n"
    "  add.f32   %f70, %f68, %f67;\n"
    "  mov.u32   %r159, 4;\n"
    "  shfl.sync.bfly.b32 %f69, %f70, %r159, 31, 0xffffffff;\n"
    "  add.f32   %f72, %f70, %f69;\n"
    "  mov.u32   %r160, 2;\n"
    "  shfl.sync.bfly.b32 %f71, %f72, %r160, 31, 0xffffffff;\n"
    "  add.f32   %f74, %f72, %f71;\n"
    "  mov.u32   %r161, 1;\n"
    "  shfl.sync.bfly.b32 %f73, %f74, %r161, 31, 0xffffffff;\n"
    "  add.f32   %f8, %f74, %f73;\n"
    "  setp.ne.s32   %p9, %r2, 0;\n"
    "  @%p9 bra   $L__BB11_43;\n"
    "  setp.eq.s64   %p10, %rd47, 0;\n"
    "  mov.f32   %f305, 0f00000000;\n"
    "  @%p10 bra   $L__BB11_13;\n"
    "  ld.global.nc.u16   %rs1, [%rd4];\n"
    "  cvt.u32.u16   %r163, %rs1;\n"
    "  shl.b32   %r162, %r163, 16;\n"
    "  mov.b32 %f305, %r162;\n"
    "$L__BB11_13:\n"
    "  add.f32   %f77, %f8, %f305;\n"
    "  cvt.rn.bf16.f32 %rs2, %f77;\n"
    "  st.global.u16   [%rd5], %rs2;\n"
    "  bra.uni   $L__BB11_43;\n"
    "$L__BB11_14:\n"
    "  shl.b64   %rd67, %rd1, 1;\n"
    "  add.s64   %rd90, %rd45, %rd67;\n"
    "$L__BB11_15:\n"
    "  setp.lt.u32   %p11, %r16, 3;\n"
    "  mov.u64   %rd91, %rd45;\n"
    "  @%p11 bra   $L__BB11_17;\n"
    "  shl.b64   %rd68, %rd1, 2;\n"
    "  add.s64   %rd91, %rd45, %rd68;\n"
    "$L__BB11_17:\n"
    "  setp.lt.u32   %p12, %r16, 4;\n"
    "  mov.u64   %rd92, %rd45;\n"
    "  @%p12 bra   $L__BB11_19;\n"
    "  mul.lo.s64   %rd69, %rd1, 6;\n"
    "  add.s64   %rd92, %rd45, %rd69;\n"
    "$L__BB11_19:\n"
    "  setp.ge.u32   %p13, %r2, %r4;\n"
    "  mov.f32   %f313, 0f00000000;\n"
    "  mov.f32   %f310, %f313;\n"
    "  mov.f32   %f311, %f313;\n"
    "  mov.f32   %f312, %f313;\n"
    "  @%p13 bra   $L__BB11_28;\n"
    "  and.b32    %r164, %r19, 31;\n"
    "  mul.wide.u32   %rd70, %r164, 16;\n"
    "  add.s64   %rd97, %rd92, %rd70;\n"
    "  add.s64   %rd96, %rd91, %rd70;\n"
    "  add.s64   %rd95, %rd90, %rd70;\n"
    "  mul.wide.u32   %rd71, %r164, 8;\n"
    "  shl.b64   %rd72, %rd71, 1;\n"
    "  add.s64   %rd94, %rd45, %rd72;\n"
    "  add.s64   %rd73, %rd71, %rd2;\n"
    "  shl.b64   %rd74, %rd73, 1;\n"
    "  add.s64   %rd93, %rd46, %rd74;\n"
    "  mov.f32   %f312, 0f00000000;\n"
    "  mov.u32   %r251, %r2;\n"
    "  mov.f32   %f311, %f312;\n"
    "  mov.f32   %f310, %f312;\n"
    "  mov.f32   %f313, %f312;\n"
    "$L__BB11_21:\n"
    "  ld.global.cs.v4.u32 {%r165, %r166, %r167, %r168}, [%rd93];\n"
    "  shl.b32   %r169, %r165, 16;\n"
    "  mov.b32 %f86, %r169;\n"
    "  and.b32    %r170, %r165, -65536;\n"
    "  mov.b32 %f87, %r170;\n"
    "  shl.b32   %r171, %r166, 16;\n"
    "  mov.b32 %f88, %r171;\n"
    "  and.b32    %r172, %r166, -65536;\n"
    "  mov.b32 %f89, %r172;\n"
    "  shl.b32   %r173, %r167, 16;\n"
    "  mov.b32 %f90, %r173;\n"
    "  and.b32    %r174, %r167, -65536;\n"
    "  mov.b32 %f91, %r174;\n"
    "  shl.b32   %r175, %r168, 16;\n"
    "  mov.b32 %f92, %r175;\n"
    "  and.b32    %r176, %r168, -65536;\n"
    "  mov.b32 %f93, %r176;\n"
    "  ld.global.nc.v4.u32 {%r177, %r178, %r179, %r180}, [%rd94];\n"
    "  shl.b32   %r181, %r177, 16;\n"
    "  mov.b32 %f94, %r181;\n"
    "  fma.rn.f32 %f95, %f86, %f94, %f313;\n"
    "  and.b32    %r182, %r177, -65536;\n"
    "  mov.b32 %f99, %r182;\n"
    "  fma.rn.f32 %f100, %f87, %f99, %f95;\n"
    "  shl.b32   %r183, %r178, 16;\n"
    "  mov.b32 %f104, %r183;\n"
    "  fma.rn.f32 %f105, %f88, %f104, %f100;\n"
    "  and.b32    %r184, %r178, -65536;\n"
    "  mov.b32 %f109, %r184;\n"
    "  fma.rn.f32 %f110, %f89, %f109, %f105;\n"
    "  shl.b32   %r185, %r179, 16;\n"
    "  mov.b32 %f114, %r185;\n"
    "  fma.rn.f32 %f115, %f90, %f114, %f110;\n"
    "  and.b32    %r186, %r179, -65536;\n"
    "  mov.b32 %f119, %r186;\n"
    "  fma.rn.f32 %f120, %f91, %f119, %f115;\n"
    "  shl.b32   %r187, %r180, 16;\n"
    "  mov.b32 %f124, %r187;\n"
    "  fma.rn.f32 %f125, %f92, %f124, %f120;\n"
    "  and.b32    %r188, %r180, -65536;\n"
    "  mov.b32 %f129, %r188;\n"
    "  fma.rn.f32 %f313, %f93, %f129, %f125;\n"
    "  setp.lt.u32   %p14, %r16, 2;\n"
    "  @%p14 bra   $L__BB11_23;\n"
    "  ld.global.nc.v4.u32 {%r189, %r190, %r191, %r192}, [%rd95];\n"
    "  shl.b32   %r193, %r189, 16;\n"
    "  mov.b32 %f134, %r193;\n"
    "  fma.rn.f32 %f135, %f86, %f134, %f310;\n"
    "  and.b32    %r194, %r189, -65536;\n"
    "  mov.b32 %f139, %r194;\n"
    "  fma.rn.f32 %f140, %f87, %f139, %f135;\n"
    "  shl.b32   %r195, %r190, 16;\n"
    "  mov.b32 %f144, %r195;\n"
    "  fma.rn.f32 %f145, %f88, %f144, %f140;\n"
    "  and.b32    %r196, %r190, -65536;\n"
    "  mov.b32 %f149, %r196;\n"
    "  fma.rn.f32 %f150, %f89, %f149, %f145;\n"
    "  shl.b32   %r197, %r191, 16;\n"
    "  mov.b32 %f154, %r197;\n"
    "  fma.rn.f32 %f155, %f90, %f154, %f150;\n"
    "  and.b32    %r198, %r191, -65536;\n"
    "  mov.b32 %f159, %r198;\n"
    "  fma.rn.f32 %f160, %f91, %f159, %f155;\n"
    "  shl.b32   %r199, %r192, 16;\n"
    "  mov.b32 %f164, %r199;\n"
    "  fma.rn.f32 %f165, %f92, %f164, %f160;\n"
    "  and.b32    %r200, %r192, -65536;\n"
    "  mov.b32 %f169, %r200;\n"
    "  fma.rn.f32 %f310, %f93, %f169, %f165;\n"
    "$L__BB11_23:\n"
    "  @%p11 bra   $L__BB11_25;\n"
    "  ld.global.nc.v4.u32 {%r201, %r202, %r203, %r204}, [%rd96];\n"
    "  shl.b32   %r205, %r201, 16;\n"
    "  mov.b32 %f174, %r205;\n"
    "  fma.rn.f32 %f175, %f86, %f174, %f311;\n"
    "  and.b32    %r206, %r201, -65536;\n"
    "  mov.b32 %f179, %r206;\n"
    "  fma.rn.f32 %f180, %f87, %f179, %f175;\n"
    "  shl.b32   %r207, %r202, 16;\n"
    "  mov.b32 %f184, %r207;\n"
    "  fma.rn.f32 %f185, %f88, %f184, %f180;\n"
    "  and.b32    %r208, %r202, -65536;\n"
    "  mov.b32 %f189, %r208;\n"
    "  fma.rn.f32 %f190, %f89, %f189, %f185;\n"
    "  shl.b32   %r209, %r203, 16;\n"
    "  mov.b32 %f194, %r209;\n"
    "  fma.rn.f32 %f195, %f90, %f194, %f190;\n"
    "  and.b32    %r210, %r203, -65536;\n"
    "  mov.b32 %f199, %r210;\n"
    "  fma.rn.f32 %f200, %f91, %f199, %f195;\n"
    "  shl.b32   %r211, %r204, 16;\n"
    "  mov.b32 %f204, %r211;\n"
    "  fma.rn.f32 %f205, %f92, %f204, %f200;\n"
    "  and.b32    %r212, %r204, -65536;\n"
    "  mov.b32 %f209, %r212;\n"
    "  fma.rn.f32 %f311, %f93, %f209, %f205;\n"
    "$L__BB11_25:\n"
    "  @%p12 bra   $L__BB11_27;\n"
    "  ld.global.nc.v4.u32 {%r213, %r214, %r215, %r216}, [%rd97];\n"
    "  shl.b32   %r217, %r213, 16;\n"
    "  mov.b32 %f214, %r217;\n"
    "  fma.rn.f32 %f215, %f86, %f214, %f312;\n"
    "  and.b32    %r218, %r213, -65536;\n"
    "  mov.b32 %f219, %r218;\n"
    "  fma.rn.f32 %f220, %f87, %f219, %f215;\n"
    "  shl.b32   %r219, %r214, 16;\n"
    "  mov.b32 %f224, %r219;\n"
    "  fma.rn.f32 %f225, %f88, %f224, %f220;\n"
    "  and.b32    %r220, %r214, -65536;\n"
    "  mov.b32 %f229, %r220;\n"
    "  fma.rn.f32 %f230, %f89, %f229, %f225;\n"
    "  shl.b32   %r221, %r215, 16;\n"
    "  mov.b32 %f234, %r221;\n"
    "  fma.rn.f32 %f235, %f90, %f234, %f230;\n"
    "  and.b32    %r222, %r215, -65536;\n"
    "  mov.b32 %f239, %r222;\n"
    "  fma.rn.f32 %f240, %f91, %f239, %f235;\n"
    "  shl.b32   %r223, %r216, 16;\n"
    "  mov.b32 %f244, %r223;\n"
    "  fma.rn.f32 %f245, %f92, %f244, %f240;\n"
    "  and.b32    %r224, %r216, -65536;\n"
    "  mov.b32 %f249, %r224;\n"
    "  fma.rn.f32 %f312, %f93, %f249, %f245;\n"
    "$L__BB11_27:\n"
    "  add.s64   %rd97, %rd97, 512;\n"
    "  add.s64   %rd96, %rd96, 512;\n"
    "  add.s64   %rd95, %rd95, 512;\n"
    "  add.s64   %rd94, %rd94, 512;\n"
    "  add.s64   %rd93, %rd93, 512;\n"
    "  add.s32   %r251, %r251, 32;\n"
    "  setp.lt.u32   %p17, %r251, %r4;\n"
    "  @%p17 bra   $L__BB11_21;\n"
    "$L__BB11_28:\n"
    "  mov.u32   %r225, 16;\n"
    "  shfl.sync.bfly.b32 %f254, %f313, %r225, 31, 0xffffffff;\n"
    "  add.f32   %f257, %f313, %f254;\n"
    "  mov.u32   %r226, 8;\n"
    "  shfl.sync.bfly.b32 %f256, %f257, %r226, 31, 0xffffffff;\n"
    "  add.f32   %f259, %f257, %f256;\n"
    "  mov.u32   %r227, 4;\n"
    "  shfl.sync.bfly.b32 %f258, %f259, %r227, 31, 0xffffffff;\n"
    "  add.f32   %f261, %f259, %f258;\n"
    "  mov.u32   %r228, 2;\n"
    "  shfl.sync.bfly.b32 %f260, %f261, %r228, 31, 0xffffffff;\n"
    "  add.f32   %f263, %f261, %f260;\n"
    "  mov.u32   %r229, 1;\n"
    "  shfl.sync.bfly.b32 %f262, %f263, %r229, 31, 0xffffffff;\n"
    "  add.f32   %f34, %f263, %f262;\n"
    "  setp.lt.u32   %p18, %r16, 2;\n"
    "  @%p18 bra   $L__BB11_30;\n"
    "  shfl.sync.bfly.b32 %f264, %f310, %r225, 31, 0xffffffff;\n"
    "  add.f32   %f267, %f310, %f264;\n"
    "  shfl.sync.bfly.b32 %f266, %f267, %r226, 31, 0xffffffff;\n"
    "  add.f32   %f269, %f267, %f266;\n"
    "  shfl.sync.bfly.b32 %f268, %f269, %r227, 31, 0xffffffff;\n"
    "  add.f32   %f271, %f269, %f268;\n"
    "  shfl.sync.bfly.b32 %f270, %f271, %r228, 31, 0xffffffff;\n"
    "  add.f32   %f273, %f271, %f270;\n"
    "  shfl.sync.bfly.b32 %f272, %f273, %r229, 31, 0xffffffff;\n"
    "  add.f32   %f310, %f273, %f272;\n"
    "$L__BB11_30:\n"
    "  @%p11 bra   $L__BB11_32;\n"
    "  mov.u32   %r235, 16;\n"
    "  shfl.sync.bfly.b32 %f274, %f311, %r235, 31, 0xffffffff;\n"
    "  add.f32   %f277, %f311, %f274;\n"
    "  mov.u32   %r236, 8;\n"
    "  shfl.sync.bfly.b32 %f276, %f277, %r236, 31, 0xffffffff;\n"
    "  add.f32   %f279, %f277, %f276;\n"
    "  mov.u32   %r237, 4;\n"
    "  shfl.sync.bfly.b32 %f278, %f279, %r237, 31, 0xffffffff;\n"
    "  add.f32   %f281, %f279, %f278;\n"
    "  mov.u32   %r238, 2;\n"
    "  shfl.sync.bfly.b32 %f280, %f281, %r238, 31, 0xffffffff;\n"
    "  add.f32   %f283, %f281, %f280;\n"
    "  mov.u32   %r239, 1;\n"
    "  shfl.sync.bfly.b32 %f282, %f283, %r239, 31, 0xffffffff;\n"
    "  add.f32   %f311, %f283, %f282;\n"
    "$L__BB11_32:\n"
    "  @%p12 bra   $L__BB11_34;\n"
    "  mov.u32   %r240, 16;\n"
    "  shfl.sync.bfly.b32 %f284, %f312, %r240, 31, 0xffffffff;\n"
    "  add.f32   %f287, %f312, %f284;\n"
    "  mov.u32   %r241, 8;\n"
    "  shfl.sync.bfly.b32 %f286, %f287, %r241, 31, 0xffffffff;\n"
    "  add.f32   %f289, %f287, %f286;\n"
    "  mov.u32   %r242, 4;\n"
    "  shfl.sync.bfly.b32 %f288, %f289, %r242, 31, 0xffffffff;\n"
    "  add.f32   %f291, %f289, %f288;\n"
    "  mov.u32   %r243, 2;\n"
    "  shfl.sync.bfly.b32 %f290, %f291, %r243, 31, 0xffffffff;\n"
    "  add.f32   %f293, %f291, %f290;\n"
    "  mov.u32   %r244, 1;\n"
    "  shfl.sync.bfly.b32 %f292, %f293, %r244, 31, 0xffffffff;\n"
    "  add.f32   %f312, %f293, %f292;\n"
    "$L__BB11_34:\n"
    "  setp.ne.s32   %p21, %r2, 0;\n"
    "  @%p21 bra   $L__BB11_43;\n"
    "  setp.eq.s64   %p22, %rd47, 0;\n"
    "  mov.f32   %f320, 0f00000000;\n"
    "  @%p22 bra   $L__BB11_37;\n"
    "  ld.global.nc.u16   %rs3, [%rd4];\n"
    "  cvt.u32.u16   %r246, %rs3;\n"
    "  shl.b32   %r245, %r246, 16;\n"
    "  mov.b32 %f320, %r245;\n"
    "$L__BB11_37:\n"
    "  add.f32   %f296, %f34, %f320;\n"
    "  cvt.rn.bf16.f32 %rs4, %f296;\n"
    "  st.global.u16   [%rd5], %rs4;\n"
    "  @%p18 bra   $L__BB11_39;\n"
    "  add.f32   %f297, %f310, %f320;\n"
    "  cvt.rn.bf16.f32 %rs5, %f297;\n"
    "  mul.wide.u32   %rd80, %r17, 2;\n"
    "  add.s64   %rd81, %rd5, %rd80;\n"
    "  st.global.u16   [%rd81], %rs5;\n"
    "$L__BB11_39:\n"
    "  @%p11 bra   $L__BB11_41;\n"
    "  add.f32   %f298, %f311, %f320;\n"
    "  cvt.rn.bf16.f32 %rs6, %f298;\n"
    "  mul.wide.u32   %rd82, %r17, 2;\n"
    "  shl.b64   %rd83, %rd82, 1;\n"
    "  add.s64   %rd84, %rd5, %rd83;\n"
    "  st.global.u16   [%rd84], %rs6;\n"
    "$L__BB11_41:\n"
    "  @%p12 bra   $L__BB11_43;\n"
    "  add.f32   %f299, %f312, %f320;\n"
    "  cvt.rn.bf16.f32 %rs7, %f299;\n"
    "  mul.wide.u32   %rd85, %r17, 6;\n"
    "  add.s64   %rd86, %rd5, %rd85;\n"
    "  st.global.u16   [%rd86], %rs7;\n"
    "$L__BB11_43:\n"
    "  ret;\n"
    "}\n";
/* END GENERATED RT_MXFP4_PTX */

typedef struct {
    CUmodule mod;
    CUfunction fn_dequant;
    CUfunction fn_qkv_rope_kv;
    CUfunction fn_sink_prefill;
    CUfunction fn_sink_decode;
    CUfunction fn_sink_reduce;
    CUfunction fn_moe_route;
    CUfunction fn_moe_gate_up;
    CUfunction fn_moe_down;
    CUfunction fn_moe_combine;
    CUfunction fn_add_rmsnorm;
    CUfunction fn_step_prep;
    CUfunction fn_bf16_gemv;
} RtMxfp4State;

#define RT_MX_ERR(code, ...) do { \
    if (errcode) strcpy(errcode, (code)); \
    if (errbuf && errsz) snprintf(errbuf, errsz, __VA_ARGS__); \
} while (0)

static bool rt_mxfp4_supported(const RtState *st) {
    int arch = 0;
    return st && st->is_cuda && st->cu.loaded && !st->cu.is_mock &&
           strncmp(st->sm_arch, "sm_", 3) == 0 && rt_parse_int(st->sm_arch + 3, &arch) && arch >= 80;
}

static bool rt_mx_parse_f64(const char *s, double *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

static void rt_cuda_mxfp4_shutdown(RtState *st) {
    if (!st || !st->mxfp4_state) return;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    if (ms->mod && st->cu.loaded && st->cu.cuModuleUnload) {
        (void)st->cu.cuModuleUnload(ms->mod);
    }
    free(ms);
    st->mxfp4_state = NULL;
}

static bool rt_mxfp4_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->mxfp4_state && ((RtMxfp4State *)st->mxfp4_state)->mod) return true;
    if (st->cu.is_capturing) {
        RT_MX_ERR("ERR_CAPTURE", "MXFP4 module must be prepared before CUDA Graph capture (call MXFP4_PREPARE)");
        return false;
    }
    RtMxfp4State *ms = (RtMxfp4State *)calloc(1, sizeof(RtMxfp4State));
    if (!ms) {
        RT_MX_ERR("ERR_OOM", "MXFP4 state allocation failed");
        return false;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&ms->mod, RT_MXFP4_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(ms);
        RT_MX_ERR("ERR_CUDA", "MXFP4 cuModuleLoadData failed: %d", (int)r);
        return false;
    }
    struct { const char *name; CUfunction *dst; } fns[] = {
        {"mxfp4_dequant_bf16", &ms->fn_dequant},
        {"mxfp4_qkv_rope_kv", &ms->fn_qkv_rope_kv},
        {"mxfp4_sink_attn_prefill", &ms->fn_sink_prefill},
        {"mxfp4_sink_attn_decode", &ms->fn_sink_decode},
        {"mxfp4_sink_attn_reduce", &ms->fn_sink_reduce},
        {"mxfp4_moe_route_group", &ms->fn_moe_route},
        {"mxfp4_moe_gate_up_swiglu", &ms->fn_moe_gate_up},
        {"mxfp4_moe_down", &ms->fn_moe_down},
        {"mxfp4_moe_combine_add", &ms->fn_moe_combine},
        {"mxfp4_add_rmsnorm", &ms->fn_add_rmsnorm},
        {"mxfp4_step_prep", &ms->fn_step_prep},
        {"mxfp4_bf16_gemv_bias", &ms->fn_bf16_gemv},
    };
    for (size_t i = 0; i < sizeof(fns) / sizeof(fns[0]); ++i) {
        r = st->cu.cuModuleGetFunction(fns[i].dst, ms->mod, fns[i].name);
        if (r != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(ms->mod);
            free(ms);
            RT_MX_ERR("ERR_CUDA", "MXFP4 missing kernel %s: %d", fns[i].name, (int)r);
            return false;
        }
    }
    st->mxfp4_state = ms;
    return true;
}

static void rt_cuda_mxfp4_prepare_capture(RtState *st) {
    if (rt_mxfp4_supported(st) && (!st->mxfp4_state || !((RtMxfp4State *)st->mxfp4_state)->mod)) {
        char ec[32] = {0}, eb[128] = {0};
        (void)rt_mxfp4_ensure_module(st, ec, eb, sizeof(eb));
    }
}

static bool rt_mx_slot(RtState *st, const char *tok, bool allow_zero, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) {
        *out = NULL;
        return allow_zero;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda) return false;
    *out = s;
    return true;
}

static bool rt_mx_fits(const RtSlot *s, RtDtype dt, uint64_t need, uint64_t align_bytes) {
    if (!s || !s->is_cuda || s->dtype != dt || (uint64_t)s->numel < need) return false;
    if (align_bytes > 1u && ((uint64_t)s->dev_ptr % align_bytes) != 0u) return false;
    return true;
}

static bool rt_mx_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uint64_t ab = (uint64_t)a->dev_ptr;
    uint64_t ae = ab + (uint64_t)a->numel * (uint64_t)rt_dtype_size(a->dtype);
    uint64_t bb = (uint64_t)b->dev_ptr;
    uint64_t be = bb + (uint64_t)b->numel * (uint64_t)rt_dtype_size(b->dtype);
    return ab < be && bb < ae;
}

static bool rt_mx_mul2(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_mx_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0;
    return !__builtin_mul_overflow(a, b, &t) && !__builtin_mul_overflow(t, c, out);
}

static bool rt_mx_mul4(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t *out) {
    uint64_t t = 0;
    return rt_mx_mul3(a, b, c, &t) && !__builtin_mul_overflow(t, d, out);
}

static int rt_mx_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz,
                        unsigned bx, void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gy == 0u || gz == 0u || bx == 0u) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4 zero launch grid/block");
        return -1;
    }
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_MX_ERR("ERR_CUDA", "MXFP4 kernel launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* MXFP4_DEQUANT_BF16 blocks scales out N K */
static int rt_mx_dequant(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *blks, *sc, *out;
    int N = 0, K = 0;
    if (!rt_mx_slot(st, a[0], false, &blks) || !rt_mx_slot(st, a[1], false, &sc) ||
        !rt_mx_slot(st, a[2], false, &out) || !rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) ||
        N < 1 || K < 32 || (K & 31) != 0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 expects blocks scales out N(>=1) K(>=32, %%32==0)");
        return -1;
    }
    uint64_t nk = 0, nbytes = 0, nscales = 0;
    if (!rt_mx_mul2((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_mx_mul2((uint64_t)N, (uint64_t)(K >> 1), &nbytes) ||
        !rt_mx_mul2((uint64_t)N, (uint64_t)(K >> 5), &nscales)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 size overflow");
        return -1;
    }
    if (!rt_mx_fits(blks, DT_U8, nbytes, 1u) || !rt_mx_fits(sc, DT_U8, nscales, 1u) ||
        !rt_mx_fits(out, DT_BF16, nk, 4u) || rt_mx_overlap(out, blks) || rt_mx_overlap(out, sc)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 buffer dtype/size/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    uint64_t gx = (nbytes + 255ULL) / 256ULL;
    if (gx > 0x7fffffffULL) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_DEQUANT_BF16 grid overflow");
        return -1;
    }
    CUdeviceptr pb = blks->dev_ptr, ps = sc->dev_ptr, po = out->dev_ptr;
    unsigned long long tb = (unsigned long long)nbytes;
    void *params[] = {&pb, &ps, &po, &tb};
    return rt_mx_launch(st, ms->fn_dequant, (unsigned)gx, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_ROPE_YARN cos_tab sin_tab max_pos head_dim theta factor beta_fast beta_slow orig_max_pos */
static int rt_mx_rope_yarn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ct, *st_s;
    int max_pos = 0, head_dim = 0, orig_max = 0;
    double theta = 0.0, factor = 0.0, beta_fast = 0.0, beta_slow = 0.0;
    if (!rt_mx_slot(st, a[0], false, &ct) || !rt_mx_slot(st, a[1], false, &st_s) ||
        !rt_parse_int(a[2], &max_pos) || !rt_parse_int(a[3], &head_dim) ||
        !rt_mx_parse_f64(a[4], &theta) || !rt_mx_parse_f64(a[5], &factor) ||
        !rt_mx_parse_f64(a[6], &beta_fast) || !rt_mx_parse_f64(a[7], &beta_slow) ||
        !rt_parse_int(a[8], &orig_max)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ROPE_YARN bad arguments");
        return -1;
    }
    if (st->cu.is_capturing) {
        RT_MX_ERR("ERR_CAPTURE", "MXFP4_ROPE_YARN cannot run during CUDA Graph capture");
        return -1;
    }
    if (max_pos < 1 || max_pos > (1 << 20) || head_dim < 2 || (head_dim & 1) != 0 || head_dim > 512 ||
        orig_max < 1 || !isfinite(theta) || theta <= 1.0 || !isfinite(factor) || factor < 1.0 ||
        !isfinite(beta_fast) || beta_fast <= 0.0 || !isfinite(beta_slow) || beta_slow <= 0.0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ROPE_YARN invalid hyper-parameters");
        return -1;
    }
    int half = head_dim / 2;
    uint64_t total = 0;
    if (!rt_mx_mul2((uint64_t)max_pos, (uint64_t)half, &total) ||
        !rt_mx_fits(ct, DT_F32, total, 4u) || !rt_mx_fits(st_s, DT_F32, total, 4u) || rt_mx_overlap(ct, st_s)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ROPE_YARN cos/sin slots invalid or overlapping");
        return -1;
    }
    size_t nbytes = (size_t)total * sizeof(float);
    float *hc = (float *)malloc(nbytes);
    float *hs = (float *)malloc(nbytes);
    double *inv_freq = (double *)malloc((size_t)half * sizeof(double));
    if (!hc || !hs || !inv_freq) {
        free(hc); free(hs); free(inv_freq);
        RT_MX_ERR("ERR_OOM", "MXFP4_ROPE_YARN host allocation failed");
        return -1;
    }
    const double pi = 3.14159265358979323846;
    double concentration = (factor > 1.0) ? (0.1 * log(factor) + 1.0) : 1.0;
    double denom_log = 2.0 * log(theta);
    double low = ((double)head_dim * log((double)orig_max / (beta_fast * 2.0 * pi))) / denom_log;
    double high = ((double)head_dim * log((double)orig_max / (beta_slow * 2.0 * pi))) / denom_log;
    double span = (high - low > 0.001) ? (high - low) : 0.001;
    for (int i = 0; i < half; ++i) {
        double base_inv = 1.0 / pow(theta, (double)(2 * i) / (double)head_dim);
        if (factor > 1.0) {
            double ramp = ((double)i - low) / span;
            if (ramp < 0.0) ramp = 0.0;
            if (ramp > 1.0) ramp = 1.0;
            double extrap = 1.0 - ramp;
            inv_freq[i] = (base_inv / factor) * (1.0 - extrap) + base_inv * extrap;
        } else {
            inv_freq[i] = base_inv;
        }
    }
    for (int p = 0; p < max_pos; ++p) {
        size_t off = (size_t)p * (size_t)half;
        for (int i = 0; i < half; ++i) {
            double ang = (double)p * inv_freq[i];
            hc[off + (size_t)i] = (float)(cos(ang) * concentration);
            hs[off + (size_t)i] = (float)(sin(ang) * concentration);
        }
    }
    CUresult r1 = rt_cu_htod(st, ct->dev_ptr, hc, nbytes);
    CUresult r2 = (r1 == CUDA_SUCCESS) ? rt_cu_htod(st, st_s->dev_ptr, hs, nbytes) : r1;
    free(hc); free(hs); free(inv_freq);
    if (r2 != CUDA_SUCCESS) {
        RT_MX_ERR("ERR_CUDA", "MXFP4_ROPE_YARN HtoD failed: %d", (int)r2);
        return -1;
    }
    return 1;
}

/* MXFP4_QKV_ROPE_KV qkv cos_tab sin_tab positions q_out k_cache v_cache B T pos0 cache_cap Hq Hkv D */
static int rt_mx_qkv_rope_kv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *ct, *st_s, *pos_s, *qo, *kc, *vc;
    int B = 0, T = 0, pos0 = 0, cap = 0, Hq = 0, Hkv = 0, D = 0;
    if (!rt_mx_slot(st, a[0], false, &qkv) || !rt_mx_slot(st, a[1], false, &ct) ||
        !rt_mx_slot(st, a[2], false, &st_s) || !rt_mx_slot(st, a[3], true, &pos_s) ||
        !rt_mx_slot(st, a[4], false, &qo) || !rt_mx_slot(st, a[5], false, &kc) ||
        !rt_mx_slot(st, a[6], false, &vc) ||
        !rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &T) || !rt_parse_int(a[9], &pos0) ||
        !rt_parse_int(a[10], &cap) || !rt_parse_int(a[11], &Hq) || !rt_parse_int(a[12], &Hkv) ||
        !rt_parse_int(a[13], &D)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV bad arguments");
        return -1;
    }
    if (B < 1 || T < 1 || pos0 < 0 || cap < 1 || Hq < 1 || Hkv < 1 ||
        D < 2 || (D & 1) != 0 || D > 128 || (pos_s && T != 1)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV invalid shape");
        return -1;
    }
    uint64_t bt = 0, qkv_need = 0, qo_need = 0, kv_need = 0;
    uint64_t tot_h = (uint64_t)Hq + 2ULL * (uint64_t)Hkv;
    if (!rt_mx_mul2((uint64_t)B, (uint64_t)T, &bt) ||
        !rt_mx_mul3(bt, tot_h, (uint64_t)D, &qkv_need) ||
        !rt_mx_mul3(bt, (uint64_t)Hq, (uint64_t)D, &qo_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)cap, (uint64_t)Hkv, (uint64_t)D, &kv_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV size overflow");
        return -1;
    }
    uint32_t half = (uint32_t)(D / 2);
    uint64_t max_pos_c = (uint64_t)ct->numel / half;
    uint64_t max_pos_s = (uint64_t)st_s->numel / half;
    uint64_t max_pos = max_pos_c < max_pos_s ? max_pos_c : max_pos_s;
    if (max_pos == 0u || (!pos_s && (uint64_t)pos0 + (uint64_t)T > max_pos)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV cos/sin table too small for positions");
        return -1;
    }
    if (!rt_mx_fits(qkv, DT_BF16, qkv_need, 2u) || !rt_mx_fits(ct, DT_F32, max_pos * half, 4u) ||
        !rt_mx_fits(st_s, DT_F32, max_pos * half, 4u) || (pos_s && !rt_mx_fits(pos_s, DT_I32, (uint64_t)B, 4u)) ||
        !rt_mx_fits(qo, DT_BF16, qo_need, 2u) || !rt_mx_fits(kc, DT_BF16, kv_need, 2u) ||
        !rt_mx_fits(vc, DT_BF16, kv_need, 2u) ||
        rt_mx_overlap(qo, qkv) || rt_mx_overlap(qo, kc) || rt_mx_overlap(qo, vc) || rt_mx_overlap(kc, vc) ||
        rt_mx_overlap(kc, qkv) || rt_mx_overlap(vc, qkv) ||
        rt_mx_overlap(qo, ct) || rt_mx_overlap(qo, st_s) || (pos_s && rt_mx_overlap(qo, pos_s)) ||
        rt_mx_overlap(kc, ct) || rt_mx_overlap(kc, st_s) || (pos_s && rt_mx_overlap(kc, pos_s)) ||
        rt_mx_overlap(vc, ct) || rt_mx_overlap(vc, st_s) || (pos_s && rt_mx_overlap(vc, pos_s))) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV buffer dtype/size/alias mismatch");
        return -1;
    }
    if (bt > 0x7fffffffULL || ((uint64_t)Hq + (uint64_t)Hkv) > 65535ULL) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_QKV_ROPE_KV grid overflow");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pqkv = qkv->dev_ptr, pct = ct->dev_ptr, pst = st_s->dev_ptr;
    CUdeviceptr ppos = pos_s ? pos_s->dev_ptr : 0;
    CUdeviceptr pqo = qo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t uB = (uint32_t)B, uT = (uint32_t)T, uP0 = (uint32_t)pos0, uMP = (uint32_t)(max_pos > 0xffffffffULL ? 0xffffffffu : max_pos);
    uint32_t uCap = (uint32_t)cap, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv, uD = (uint32_t)D;
    void *params[] = {&pqkv, &pct, &pst, &ppos, &pqo, &pkc, &pvc, &uB, &uT, &uP0, &uMP, &uCap, &uHq, &uHkv, &uD};
    return rt_mx_launch(st, ms->fn_qkv_rope_kv, (unsigned)bt, (unsigned)(Hq + Hkv), 1u, 64u,
                        params, errcode, errbuf, errsz);
}

/* MXFP4_SINK_ATTN_PREFILL q k_cache v_cache sinks out B T pos0 cache_cap Hq Hkv D window */
static int rt_mx_sink_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *q, *kc, *vc, *sinks, *out;
    int B = 0, T = 0, pos0 = 0, cap = 0, Hq = 0, Hkv = 0, D = 0, win = 0;
    if (!rt_mx_slot(st, a[0], false, &q) || !rt_mx_slot(st, a[1], false, &kc) ||
        !rt_mx_slot(st, a[2], false, &vc) || !rt_mx_slot(st, a[3], false, &sinks) ||
        !rt_mx_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &T) || !rt_parse_int(a[7], &pos0) ||
        !rt_parse_int(a[8], &cap) || !rt_parse_int(a[9], &Hq) || !rt_parse_int(a[10], &Hkv) ||
        !rt_parse_int(a[11], &D) || !rt_parse_int(a[12], &win)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL bad arguments");
        return -1;
    }
    if (B < 1 || T < 1 || pos0 < 0 || cap < 1 || Hq < 1 || Hkv < 1 || (Hq % Hkv) != 0 || (Hq / Hkv) > 8 ||
        (D != 32 && D != 64 && D != 128) || win < 0 || (win > 0 && win > cap) ||
        (win == 0 && (uint64_t)pos0 + (uint64_t)T > (uint64_t)cap)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL invalid shape/window/cap");
        return -1;
    }
    uint64_t qo_need = 0, kv_need = 0;
    if (!rt_mx_mul4((uint64_t)B, (uint64_t)T, (uint64_t)Hq, (uint64_t)D, &qo_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)cap, (uint64_t)Hkv, (uint64_t)D, &kv_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL size overflow");
        return -1;
    }
    if (!rt_mx_fits(q, DT_BF16, qo_need, 2u) || !rt_mx_fits(kc, DT_BF16, kv_need, 2u) ||
        !rt_mx_fits(vc, DT_BF16, kv_need, 2u) || !rt_mx_fits(sinks, DT_BF16, (uint64_t)Hq, 2u) ||
        !rt_mx_fits(out, DT_BF16, qo_need, 2u) ||
        rt_mx_overlap(out, q) || rt_mx_overlap(out, kc) || rt_mx_overlap(out, vc) || rt_mx_overlap(out, sinks)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL buffer dtype/size/alias mismatch");
        return -1;
    }
    if ((uint64_t)T > 0x7fffffffULL || Hkv > 65535 || B > 65535) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_PREFILL grid overflow");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pq = q->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr, psk = sinks->dev_ptr, po = out->dev_ptr;
    uint32_t uB = (uint32_t)B, uT = (uint32_t)T, uP0 = (uint32_t)pos0, uCap = (uint32_t)cap;
    uint32_t uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv, uD = (uint32_t)D, uW = (uint32_t)win;
    void *params[] = {&pq, &pkc, &pvc, &psk, &po, &uB, &uT, &uP0, &uCap, &uHq, &uHkv, &uD, &uW};
    return rt_mx_launch(st, ms->fn_sink_prefill, (unsigned)T, (unsigned)Hkv, (unsigned)B, 256u,
                        params, errcode, errbuf, errsz);
}

/* MXFP4_SINK_ATTN_DECODE q k_cache v_cache sinks seq_lens out split_o split_ml B cache_cap Hq Hkv D window nsplits */
static int rt_mx_sink_decode(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *q, *kc, *vc, *sinks, *sl, *out, *so, *sml;
    int B = 0, cap = 0, Hq = 0, Hkv = 0, D = 0, win = 0, nsp = 0;
    if (!rt_mx_slot(st, a[0], false, &q) || !rt_mx_slot(st, a[1], false, &kc) ||
        !rt_mx_slot(st, a[2], false, &vc) || !rt_mx_slot(st, a[3], false, &sinks) ||
        !rt_mx_slot(st, a[4], false, &sl) || !rt_mx_slot(st, a[5], false, &out) ||
        !rt_mx_slot(st, a[6], true, &so) || !rt_mx_slot(st, a[7], true, &sml) ||
        !rt_parse_int(a[8], &B) || !rt_parse_int(a[9], &cap) || !rt_parse_int(a[10], &Hq) ||
        !rt_parse_int(a[11], &Hkv) || !rt_parse_int(a[12], &D) || !rt_parse_int(a[13], &win) ||
        !rt_parse_int(a[14], &nsp)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE bad arguments");
        return -1;
    }
    if (B < 1 || B > 65535 || cap < 1 || Hq < 1 || Hkv < 1 || Hkv > 65535 || (Hq % Hkv) != 0 || (Hq / Hkv) > 8 ||
        (D != 32 && D != 64 && D != 128) || win < 0 || (win > 0 && win > cap) || nsp < 1 || nsp > 64) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE invalid shape/window/nsplits");
        return -1;
    }
    uint64_t qo_need = 0, kv_need = 0, so_need = 0, sml_need = 0;
    if (!rt_mx_mul3((uint64_t)B, (uint64_t)Hq, (uint64_t)D, &qo_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)cap, (uint64_t)Hkv, (uint64_t)D, &kv_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)Hq, (uint64_t)nsp, (uint64_t)D, &so_need) ||
        !rt_mx_mul4((uint64_t)B, (uint64_t)Hq, (uint64_t)nsp, 2ULL, &sml_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE size overflow");
        return -1;
    }
    if (!rt_mx_fits(q, DT_BF16, qo_need, 2u) || !rt_mx_fits(kc, DT_BF16, kv_need, 2u) ||
        !rt_mx_fits(vc, DT_BF16, kv_need, 2u) || !rt_mx_fits(sinks, DT_BF16, (uint64_t)Hq, 2u) ||
        !rt_mx_fits(sl, DT_I32, (uint64_t)B, 4u) || !rt_mx_fits(out, DT_BF16, qo_need, 2u) ||
        rt_mx_overlap(out, q) || rt_mx_overlap(out, kc) || rt_mx_overlap(out, vc) || rt_mx_overlap(out, sinks) ||
        rt_mx_overlap(out, sl)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE buffer dtype/size/alias mismatch");
        return -1;
    }
    if (nsp > 1) {
        if (!so || !sml || !rt_mx_fits(so, DT_F32, so_need, 4u) || !rt_mx_fits(sml, DT_F32, sml_need, 4u) ||
            rt_mx_overlap(so, sml) || rt_mx_overlap(so, out) || rt_mx_overlap(sml, out) ||
            rt_mx_overlap(so, q) || rt_mx_overlap(so, kc) || rt_mx_overlap(so, vc) || rt_mx_overlap(so, sinks) ||
            rt_mx_overlap(so, sl) || rt_mx_overlap(sml, q) || rt_mx_overlap(sml, kc) || rt_mx_overlap(sml, vc) ||
            rt_mx_overlap(sml, sinks) || rt_mx_overlap(sml, sl)) {
            RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_SINK_ATTN_DECODE split buffers invalid or overlapping");
            return -1;
        }
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pq = q->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr, psk = sinks->dev_ptr;
    CUdeviceptr psl = sl->dev_ptr, po = out->dev_ptr;
    CUdeviceptr pso = so ? so->dev_ptr : 0, psml = sml ? sml->dev_ptr : 0;
    uint32_t uB = (uint32_t)B, uCap = (uint32_t)cap, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv;
    uint32_t uD = (uint32_t)D, uW = (uint32_t)win, uSp = (uint32_t)nsp;
    void *p1[] = {&pq, &pkc, &pvc, &psk, &psl, &po, &pso, &psml, &uB, &uCap, &uHq, &uHkv, &uD, &uW, &uSp};
    if (rt_mx_launch(st, ms->fn_sink_decode, (unsigned)nsp, (unsigned)Hkv, (unsigned)B, 256u,
                     p1, errcode, errbuf, errsz) < 0) return -1;
    if (nsp > 1) {
        void *p2[] = {&pso, &psml, &psk, &po, &uB, &uHq, &uD, &uSp};
        return rt_mx_launch(st, ms->fn_sink_reduce, (unsigned)Hq, (unsigned)B, 1u, 32u,
                            p2, errcode, errbuf, errsz);
    }
    return 1;
}

/* MXFP4_MOE_ROUTE_GROUP logits topk_e topk_w tok_ids slot_ids weights task_exp task_start task_cnt num_tasks M E K_top tile_m */
static int rt_mx_moe_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *lg, *tke, *tkw, *tids, *sids, *wts, *texp, *tst, *tcnt, *nt;
    int M = 0, E = 0, Kt = 0, tm = 0;
    if (!rt_mx_slot(st, a[0], false, &lg) || !rt_mx_slot(st, a[1], false, &tke) ||
        !rt_mx_slot(st, a[2], false, &tkw) || !rt_mx_slot(st, a[3], false, &tids) ||
        !rt_mx_slot(st, a[4], false, &sids) || !rt_mx_slot(st, a[5], false, &wts) ||
        !rt_mx_slot(st, a[6], false, &texp) || !rt_mx_slot(st, a[7], false, &tst) ||
        !rt_mx_slot(st, a[8], false, &tcnt) || !rt_mx_slot(st, a[9], false, &nt) ||
        !rt_parse_int(a[10], &M) || !rt_parse_int(a[11], &E) ||
        !rt_parse_int(a[12], &Kt) || !rt_parse_int(a[13], &tm)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP bad arguments");
        return -1;
    }
    if (M < 1 || E < 1 || E > 256 || Kt < 1 || Kt > 8 || Kt > E || tm < 1 || tm > 4) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP requires M>=1, 1<=E<=256, 1<=K_top<=min(8,E), 1<=tile_m<=4");
        return -1;
    }
    uint64_t me = 0, mk = 0;
    if (!rt_mx_mul2((uint64_t)M, (uint64_t)E, &me) || !rt_mx_mul2((uint64_t)M, (uint64_t)Kt, &mk)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP size overflow");
        return -1;
    }
    bool is_f32 = (lg->dtype == DT_F32);
    if ((!is_f32 && lg->dtype != DT_BF16) || (uint64_t)lg->numel < me ||
        !rt_mx_fits(tke, DT_I32, mk, 4u) || !rt_mx_fits(tkw, DT_F32, mk, 4u) ||
        !rt_mx_fits(tids, DT_I32, mk, 4u) || !rt_mx_fits(sids, DT_I32, mk, 4u) ||
        !rt_mx_fits(wts, DT_F32, mk, 4u) || !rt_mx_fits(texp, DT_I32, mk, 4u) ||
        !rt_mx_fits(tst, DT_I32, mk, 4u) || !rt_mx_fits(tcnt, DT_I32, mk, 4u) ||
        !rt_mx_fits(nt, DT_I32, 1u, 4u)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP buffer dtype/size mismatch");
        return -1;
    }
    const RtSlot *outs[] = {tke, tkw, tids, sids, wts, texp, tst, tcnt, nt};
    for (size_t i = 0; i < 9; ++i) {
        if (rt_mx_overlap(lg, outs[i])) {
            RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP output overlaps logits");
            return -1;
        }
        for (size_t j = i + 1; j < 9; ++j) {
            if (rt_mx_overlap(outs[i], outs[j])) {
                RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_ROUTE_GROUP outputs overlap each other");
                return -1;
            }
        }
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr plg = lg->dev_ptr, ptke = tke->dev_ptr, ptkw = tkw->dev_ptr;
    CUdeviceptr ptids = tids->dev_ptr, psids = sids->dev_ptr, pwts = wts->dev_ptr;
    CUdeviceptr ptexp = texp->dev_ptr, ptst = tst->dev_ptr, ptcnt = tcnt->dev_ptr, pnt = nt->dev_ptr;
    uint32_t uM = (uint32_t)M, uE = (uint32_t)E, uK = (uint32_t)Kt, uTm = (uint32_t)tm, uF = is_f32 ? 1u : 0u;
    void *params[] = {&plg, &ptke, &ptkw, &ptids, &psids, &pwts, &ptexp, &ptst, &ptcnt, &pnt,
                      &uM, &uE, &uK, &uTm, &uF};
    return rt_mx_launch(st, ms->fn_moe_route, 1u, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_MOE_GATE_UP_SWIGLU x blocks scales bias tok_ids slot_ids task_exp task_start task_cnt num_tasks out max_tasks E I K alpha limit */
static int rt_mx_moe_gate_up(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *blks, *sc, *bias, *tids, *sids, *texp, *tst, *tcnt, *nt, *out;
    int max_tasks = 0, E = 0, I = 0, K = 0;
    double alpha = 0.0, limit = 0.0;
    if (!rt_mx_slot(st, a[0], false, &x) || !rt_mx_slot(st, a[1], false, &blks) ||
        !rt_mx_slot(st, a[2], false, &sc) || !rt_mx_slot(st, a[3], false, &bias) ||
        !rt_mx_slot(st, a[4], false, &tids) || !rt_mx_slot(st, a[5], false, &sids) ||
        !rt_mx_slot(st, a[6], false, &texp) || !rt_mx_slot(st, a[7], false, &tst) ||
        !rt_mx_slot(st, a[8], false, &tcnt) || !rt_mx_slot(st, a[9], false, &nt) ||
        !rt_mx_slot(st, a[10], false, &out) ||
        !rt_parse_int(a[11], &max_tasks) || !rt_parse_int(a[12], &E) ||
        !rt_parse_int(a[13], &I) || !rt_parse_int(a[14], &K) ||
        !rt_mx_parse_f64(a[15], &alpha) || !rt_mx_parse_f64(a[16], &limit)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU bad arguments");
        return -1;
    }
    if (max_tasks < 1 || max_tasks > 65535 || E < 1 || E > 256 || I < 1 || K < 32 || (K & 31) != 0 ||
        !isfinite(alpha) || !isfinite(limit) || limit <= 0.0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU invalid dimensions or alpha/limit");
        return -1;
    }
    uint64_t two_i = 0, blk_need = 0, sc_need = 0, b_need = 0, out_need = 0;
    if (!rt_mx_mul2(2ULL, (uint64_t)I, &two_i) ||
        !rt_mx_mul3((uint64_t)E, two_i, (uint64_t)(K >> 1), &blk_need) ||
        !rt_mx_mul3((uint64_t)E, two_i, (uint64_t)(K >> 5), &sc_need) ||
        !rt_mx_mul2((uint64_t)E, two_i, &b_need) ||
        !rt_mx_mul2((uint64_t)max_tasks, (uint64_t)I, &out_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU size overflow");
        return -1;
    }
    if (!rt_mx_fits(x, DT_BF16, (uint64_t)K, 16u) || !rt_mx_fits(blks, DT_U8, blk_need, 16u) ||
        !rt_mx_fits(sc, DT_U8, sc_need, 1u) || !rt_mx_fits(bias, DT_BF16, b_need, 2u) ||
        !rt_mx_fits(tids, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(sids, DT_I32, (uint64_t)max_tasks, 4u) ||
        !rt_mx_fits(texp, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(tst, DT_I32, (uint64_t)max_tasks, 4u) ||
        !rt_mx_fits(tcnt, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(nt, DT_I32, 1u, 4u) ||
        !rt_mx_fits(out, DT_BF16, out_need, 2u)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU buffer dtype/size/alignment mismatch");
        return -1;
    }
    const RtSlot *ins[] = {x, blks, sc, bias, tids, sids, texp, tst, tcnt, nt};
    for (size_t i = 0; i < 10; ++i) {
        if (rt_mx_overlap(out, ins[i])) {
            RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_GATE_UP_SWIGLU out overlaps input");
            return -1;
        }
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr px = x->dev_ptr, pb = blks->dev_ptr, ps = sc->dev_ptr, pbi = bias->dev_ptr;
    CUdeviceptr ptids = tids->dev_ptr, psids = sids->dev_ptr, ptexp = texp->dev_ptr;
    CUdeviceptr ptst = tst->dev_ptr, ptcnt = tcnt->dev_ptr, pnt = nt->dev_ptr, po = out->dev_ptr;
    uint32_t uE = (uint32_t)E, uI = (uint32_t)I, uK = (uint32_t)K, uMT = (uint32_t)max_tasks;
    uint64_t xr = (uint64_t)x->numel / (uint64_t)K;
    uint32_t uXR = (uint32_t)(xr > 0xffffffffULL ? 0xffffffffu : xr);
    float fAlpha = (float)alpha, fLim = (float)limit;
    void *params[] = {&px, &pb, &ps, &pbi, &ptids, &psids, &ptexp, &ptst, &ptcnt, &pnt, &po,
                      &uE, &uI, &uK, &uMT, &uXR, &fAlpha, &fLim};
    unsigned gx = (unsigned)(((uint64_t)I + 3ULL) / 4ULL);
    return rt_mx_launch(st, ms->fn_moe_gate_up, gx, (unsigned)max_tasks, 1u, 128u, params, errcode, errbuf, errsz);
}

/* MXFP4_MOE_DOWN act blocks scales bias slot_ids weights task_exp task_start task_cnt num_tasks out_slots max_tasks E N K */
static int rt_mx_moe_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *act, *blks, *sc, *bias, *sids, *wts, *texp, *tst, *tcnt, *nt, *out;
    int max_tasks = 0, E = 0, N = 0, K = 0;
    if (!rt_mx_slot(st, a[0], false, &act) || !rt_mx_slot(st, a[1], false, &blks) ||
        !rt_mx_slot(st, a[2], false, &sc) || !rt_mx_slot(st, a[3], false, &bias) ||
        !rt_mx_slot(st, a[4], false, &sids) || !rt_mx_slot(st, a[5], false, &wts) ||
        !rt_mx_slot(st, a[6], false, &texp) || !rt_mx_slot(st, a[7], false, &tst) ||
        !rt_mx_slot(st, a[8], false, &tcnt) || !rt_mx_slot(st, a[9], false, &nt) ||
        !rt_mx_slot(st, a[10], false, &out) ||
        !rt_parse_int(a[11], &max_tasks) || !rt_parse_int(a[12], &E) ||
        !rt_parse_int(a[13], &N) || !rt_parse_int(a[14], &K)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN bad arguments");
        return -1;
    }
    if (max_tasks < 1 || max_tasks > 65535 || E < 1 || E > 256 || N < 1 || K < 32 || (K & 31) != 0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN invalid dimensions");
        return -1;
    }
    uint64_t blk_need = 0, sc_need = 0, b_need = 0, act_need = 0, out_need = 0;
    if (!rt_mx_mul3((uint64_t)E, (uint64_t)N, (uint64_t)(K >> 1), &blk_need) ||
        !rt_mx_mul3((uint64_t)E, (uint64_t)N, (uint64_t)(K >> 5), &sc_need) ||
        !rt_mx_mul2((uint64_t)E, (uint64_t)N, &b_need) ||
        !rt_mx_mul2((uint64_t)max_tasks, (uint64_t)K, &act_need) ||
        !rt_mx_mul2((uint64_t)max_tasks, (uint64_t)N, &out_need)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN size overflow");
        return -1;
    }
    if (!rt_mx_fits(act, DT_BF16, act_need, 16u) || !rt_mx_fits(blks, DT_U8, blk_need, 16u) ||
        !rt_mx_fits(sc, DT_U8, sc_need, 1u) || !rt_mx_fits(bias, DT_BF16, b_need, 2u) ||
        !rt_mx_fits(sids, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(wts, DT_F32, (uint64_t)max_tasks, 4u) ||
        !rt_mx_fits(texp, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(tst, DT_I32, (uint64_t)max_tasks, 4u) ||
        !rt_mx_fits(tcnt, DT_I32, (uint64_t)max_tasks, 4u) || !rt_mx_fits(nt, DT_I32, 1u, 4u) ||
        !rt_mx_fits(out, DT_F32, out_need, 4u)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN buffer dtype/size/alignment mismatch");
        return -1;
    }
    const RtSlot *ins[] = {act, blks, sc, bias, sids, wts, texp, tst, tcnt, nt};
    for (size_t i = 0; i < 10; ++i) {
        if (rt_mx_overlap(out, ins[i])) {
            RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_DOWN out overlaps input");
            return -1;
        }
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pa = act->dev_ptr, pb = blks->dev_ptr, ps = sc->dev_ptr, pbi = bias->dev_ptr;
    CUdeviceptr psids = sids->dev_ptr, pwts = wts->dev_ptr, ptexp = texp->dev_ptr;
    CUdeviceptr ptst = tst->dev_ptr, ptcnt = tcnt->dev_ptr, pnt = nt->dev_ptr, po = out->dev_ptr;
    uint32_t uE = (uint32_t)E, uN = (uint32_t)N, uK = (uint32_t)K, uMT = (uint32_t)max_tasks;
    void *params[] = {&pa, &pb, &ps, &pbi, &psids, &pwts, &ptexp, &ptst, &ptcnt, &pnt, &po, &uE, &uN, &uK, &uMT};
    unsigned gx = (unsigned)(((uint64_t)N + 7ULL) / 8ULL);
    return rt_mx_launch(st, ms->fn_moe_down, gx, (unsigned)max_tasks, 1u, 128u, params, errcode, errbuf, errsz);
}

/* MXFP4_MOE_COMBINE_ADD h out_slots M K_top D */
static int rt_mx_moe_combine(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *h, *os;
    int M = 0, Kt = 0, D = 0;
    if (!rt_mx_slot(st, a[0], false, &h) || !rt_mx_slot(st, a[1], false, &os) ||
        !rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &Kt) || !rt_parse_int(a[4], &D) ||
        M < 1 || Kt < 1 || Kt > 8 || D < 1) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_COMBINE_ADD bad arguments");
        return -1;
    }
    uint64_t md = 0, mkd = 0;
    if (!rt_mx_mul2((uint64_t)M, (uint64_t)D, &md) || !rt_mx_mul2(md, (uint64_t)Kt, &mkd) ||
        !rt_mx_fits(h, DT_BF16, md, 2u) || !rt_mx_fits(os, DT_F32, mkd, 4u) || rt_mx_overlap(h, os)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_COMBINE_ADD buffer dtype/size/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr ph = h->dev_ptr, pos = os->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)Kt, uD = (uint32_t)D;
    void *params[] = {&ph, &pos, &uM, &uK, &uD};
    uint64_t gx64 = (md + 255ULL) / 256ULL;
    if (gx64 == 0u || gx64 > 0x7fffffffULL) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_MOE_COMBINE_ADD grid overflow");
        return -1;
    }
    return rt_mx_launch(st, ms->fn_moe_combine, (unsigned)gx64, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_ADD_RMSNORM h delta weight out M D eps */
static int rt_mx_add_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *h, *delta, *w, *out;
    int M = 0, D = 0;
    double eps = 0.0;
    if (!rt_mx_slot(st, a[0], false, &h) || !rt_mx_slot(st, a[1], true, &delta) ||
        !rt_mx_slot(st, a[2], false, &w) || !rt_mx_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &D) || !rt_mx_parse_f64(a[6], &eps) ||
        M < 1 || D < 1 || !isfinite(eps) || eps < 0.0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ADD_RMSNORM bad arguments");
        return -1;
    }
    uint64_t md = 0;
    if (!rt_mx_mul2((uint64_t)M, (uint64_t)D, &md) ||
        !rt_mx_fits(h, DT_BF16, md, 2u) || (delta && !rt_mx_fits(delta, DT_BF16, md, 2u)) ||
        !rt_mx_fits(w, DT_BF16, (uint64_t)D, 2u) || !rt_mx_fits(out, DT_BF16, md, 2u) ||
        rt_mx_overlap(out, h) || rt_mx_overlap(out, w) || (delta && (rt_mx_overlap(h, delta) || rt_mx_overlap(out, delta)))) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_ADD_RMSNORM buffer dtype/size/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr ph = h->dev_ptr, pd = delta ? delta->dev_ptr : 0, pw = w->dev_ptr, po = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uD = (uint32_t)D;
    float fEps = (float)eps;
    void *params[] = {&ph, &pd, &pw, &po, &uM, &uD, &fEps};
    return rt_mx_launch(st, ms->fn_add_rmsnorm, (unsigned)M, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* MXFP4_STEP_PREP positions seq_lens B */
static int rt_mx_step_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pos, *sl;
    int B = 0;
    if (!rt_mx_slot(st, a[0], false, &pos) || !rt_mx_slot(st, a[1], false, &sl) ||
        !rt_parse_int(a[2], &B) || B < 1 ||
        !rt_mx_fits(pos, DT_I32, (uint64_t)B, 4u) || !rt_mx_fits(sl, DT_I32, (uint64_t)B, 4u) || rt_mx_overlap(pos, sl)) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_STEP_PREP expects distinct i32 positions[B] seq_lens[B] B>=1");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr pp = pos->dev_ptr, psl = sl->dev_ptr;
    uint32_t uB = (uint32_t)B;
    void *params[] = {&pp, &psl, &uB};
    unsigned gx = (unsigned)(((uint64_t)B + 63ULL) / 64ULL);
    return rt_mx_launch(st, ms->fn_step_prep, gx, 1u, 1u, 64u, params, errcode, errbuf, errsz);
}

/* MXFP4_BF16_GEMV_BIAS x weight bias out M N K */
static int rt_mx_bf16_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *w, *bias, *out;
    int M = 0, N = 0, K = 0;
    if (!rt_mx_slot(st, a[0], false, &x) || !rt_mx_slot(st, a[1], false, &w) ||
        !rt_mx_slot(st, a[2], true, &bias) || !rt_mx_slot(st, a[3], false, &out) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) ||
        M < 1 || M > 4 || N < 1 || K < 8 || (K & 7) != 0) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_BF16_GEMV_BIAS expects 1<=M<=4, N>=1, K>=8 (%%8==0)");
        return -1;
    }
    uint64_t mk = 0, nk = 0, mn = 0;
    if (!rt_mx_mul2((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_mx_mul2((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_mx_mul2((uint64_t)M, (uint64_t)N, &mn) ||
        !rt_mx_fits(x, DT_BF16, mk, 16u) || !rt_mx_fits(w, DT_BF16, nk, 16u) ||
        (bias && !rt_mx_fits(bias, DT_BF16, (uint64_t)N, 2u)) || !rt_mx_fits(out, DT_BF16, mn, 2u) ||
        rt_mx_overlap(out, x) || rt_mx_overlap(out, w) || (bias && rt_mx_overlap(out, bias))) {
        RT_MX_ERR("ERR_INVALID_ARG", "MXFP4_BF16_GEMV_BIAS buffer dtype/size/alignment/alias mismatch");
        return -1;
    }
    if (!rt_mxfp4_ensure_module(st, errcode, errbuf, errsz)) return -1;
    RtMxfp4State *ms = (RtMxfp4State *)st->mxfp4_state;
    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, pb = bias ? bias->dev_ptr : 0, po = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uN = (uint32_t)N, uK = (uint32_t)K;
    void *params[] = {&px, &pw, &pb, &po, &uM, &uN, &uK};
    unsigned gx = (unsigned)(((uint64_t)N + 3ULL) / 4ULL);
    return rt_mx_launch(st, ms->fn_bf16_gemv, gx, 1u, 1u, 128u, params, errcode, errbuf, errsz);
}

/* Returns 1 handled OK, -1 handled error, 0 not an MXFP4_ verb. */
static int rt_cuda_mxfp4_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "MXFP4_", 6) != 0) return 0;
    (void)psz;
    if (payload) payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"MXFP4_PREPARE", 0},
        {"MXFP4_DEQUANT_BF16", 5},
        {"MXFP4_ROPE_YARN", 9},
        {"MXFP4_QKV_ROPE_KV", 14},
        {"MXFP4_SINK_ATTN_PREFILL", 13},
        {"MXFP4_SINK_ATTN_DECODE", 15},
        {"MXFP4_MOE_ROUTE_GROUP", 14},
        {"MXFP4_MOE_GATE_UP_SWIGLU", 17},
        {"MXFP4_MOE_DOWN", 15},
        {"MXFP4_MOE_COMBINE_ADD", 5},
        {"MXFP4_ADD_RMSNORM", 7},
        {"MXFP4_STEP_PREP", 3},
        {"MXFP4_BF16_GEMV_BIAS", 7},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) { vi = i; break; }
    }
    if (vi < 0) {
        RT_MX_ERR("ERR_PARSE", "unknown MXFP4 verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_MX_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_mxfp4_supported(st)) {
        RT_MX_ERR("ERR_UNSUPPORTED", "MXFP4 kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0:  return rt_mxfp4_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1:  return rt_mx_dequant(st, a, errcode, errbuf, errsz);
        case 2:  return rt_mx_rope_yarn(st, a, errcode, errbuf, errsz);
        case 3:  return rt_mx_qkv_rope_kv(st, a, errcode, errbuf, errsz);
        case 4:  return rt_mx_sink_prefill(st, a, errcode, errbuf, errsz);
        case 5:  return rt_mx_sink_decode(st, a, errcode, errbuf, errsz);
        case 6:  return rt_mx_moe_route(st, a, errcode, errbuf, errsz);
        case 7:  return rt_mx_moe_gate_up(st, a, errcode, errbuf, errsz);
        case 8:  return rt_mx_moe_down(st, a, errcode, errbuf, errsz);
        case 9:  return rt_mx_moe_combine(st, a, errcode, errbuf, errsz);
        case 10: return rt_mx_add_rmsnorm(st, a, errcode, errbuf, errsz);
        case 11: return rt_mx_step_prep(st, a, errcode, errbuf, errsz);
        default: return rt_mx_bf16_gemv(st, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_MXFP4_H */
