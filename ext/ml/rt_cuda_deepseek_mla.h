#ifndef ALIEN_ML_RT_CUDA_DEEPSEEK_MLA_H
#define ALIEN_ML_RT_CUDA_DEEPSEEK_MLA_H

/* -------------------------------------------------------------------------
 * DeepSeek-V3 / R1 serving kernels (Wave 6): Multi-head Latent Attention over a compressed latent KV cache, the
 * "noaux_tc" sigmoid-grouped MoE router, vocab-parallel greedy argmax and the GPU repack of compressed-tensors
 * pack-quantized W4A16 experts into the Q3 MoE W4T layout (lib/ml/deepseek_r1_tp8.aln drives them).
 *
 * MLA (kv_lora_rank 512, qk_rope_head_dim 64, qk_nope_head_dim 128, v_head_dim 128): the cache holds one 576-wide
 * bf16 row per token, [RMSNorm(c_kv) (512) | RoPE(k_pe) (64)], shared by every head (14x smaller than materialized
 * K / V of 128 heads x (192 + 128)). The engine absorbs W_UK into the query (q_lat = q_nope W_UK, a batched GEMM) and
 * W_UV into the output (o = o_lat W_UV^T), so attention runs directly on the latent rows:
 *   score(h, j) = (q_lat[h] . c_kv[j] + q_pe[h] . k_pe[j]) * softmax_scale,  o_lat[h] = sum_j p(h, j) c_kv[j].
 * RoPE is DeepSeek's interleaved form (pairs (2i, 2i + 1) rotated by YaRN frequency i); the cache and the query store
 * the rotated halves [even', odd'], which leaves every dot product unchanged.
 *
 * RPC verbs (rt_cuda_deepseek_try_dispatch). Launch verbs are stream-ordered and CUDA-Graph capturable once DS_PREPARE
 * has run; YARN_TABLE and the loaders are synchronous and rejected during capture. Every slot is bounds-, dtype- and
 * 16-byte-alignment-checked (products with overflow checks) and outputs may not alias inputs.
 *   DS_PREPARE
 *   DS_YARN_TABLE cos sin P half theta factor orig_max beta_fast beta_slow mscale mscale_all_dim qk_head_dim
 *       -> "softmax_scale" (f32 [P, half] tables; see rt_ds_yarn_table)
 *   DS_MLA_PREP qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps
 *       per row: qa_out = RMSNorm(q_a); cache[slots[t]] = [RMSNorm(c_kv), RoPE(k_pe, pos[t])] (slot < 0: no write)
 *   DS_MLA_ATTN qlat q cos sin cache bt rowseq rowlen part_o|0 part_ml|0 out T H mbps nseq P chunk nsplit scale
 *       row t of sequence rowseq[t] attends to its first rowlen[t] positions through block table bt [nseq, mbps]
 *       (16-token blocks); q_lat / out are head-major bf16 [H, T, 512], q is the raw q projection [T, H * 192];
 *       nsplit > 1 splits the positions into chunk-sized pieces (f32 partials, then a combine)
 *   DS_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale
 *   DS_ARGMAX_PART logits out B Vl W rank      DS_ARGMAX_FINAL cand tok B W
 *   DS_W4_UNPACK_F32 packed scales out N K     exact f32 dequantization of a W4T matrix (repack verification)
 *   DS_LOAD_WINDOW fid name[@r0:nr:c0:nc] dst elem_off
 *   DS_LOAD_MOE_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s
 *   DS_ADD_RMSNORM x delta|0 w x_out|0 y M D eps   fused residual add + RMSNorm (1024 threads per row)
 *   DS_MOE_GU_W4 x packed_gu scales_gu ids inter T I D E K   split-K W4A16 expert gate / up + SiLU for few tokens
 *
 * RT_DS_PTX is generated from the CUDA C reference source kept in the `#if 0` block below
 * (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3, ".version" pinned to 7.0; tools/scripts/verify-ptx-repro.aln reproduces
 * it; ptxas -arch=sm_80/sm_90 -v: 0 bytes stack frame, 0 spill stores, 0 spill loads for every entry).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if 0
---- ds_kernels.cu (CUDA C reference source of RT_DS_PTX) ----
// Alien-ML DeepSeek-V3 / R1 MLA, sigmoid-grouped router and W4 kernels (CUDA C reference source for RT_DS_PTX).
// Device-only build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 ds_kernels.cu, ".version" pinned to 7.0.
// Fixed MLA geometry (DeepSeek-V2/V3/R1): kv_lora_rank 512, qk_rope_head_dim 64, qk_nope_head_dim 128.

typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned long long u64;
typedef int i32;

#define DS_R 512u
#define DS_DR 64u
#define DS_HALF 32u
#define DS_LAT 576u
#define DS_NOPE 128u
#define DS_QH 192u
#define DS_HG 16u
#define DS_SUB 16u

struct __align__(8) ds_f2 { float x, y; };
struct __align__(16) ds_f4 { float x, y, z, w; };
struct __align__(16) ds_u4 { u32 x, y, z, w; };

static __device__ __forceinline__ u32 ds_tid() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ds_bx() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ds_by() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ds_bz() { u32 r; asm("mov.u32 %0, %%ctaid.z;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ds_nbx() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ds_nby() { u32 r; asm("mov.u32 %0, %%nctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ void ds_bar() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ float ds_bits_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u32 ds_f_bits(float x) { u32 r; asm("mov.b32 %0, %1;" : "=r"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float ds_ninf() { return ds_bits_f(0xff800000u); }
static __device__ __forceinline__ u16 ds_f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float ds_bf2f(u16 h) { return ds_bits_f(((u32)h) << 16); }
static __device__ __forceinline__ float ds_round_bf(float x) { return ds_bf2f(ds_f2bf(x)); }
static __device__ __forceinline__ float ds_fma(float a, float b, float c) {
    float r; asm("fma.rn.f32 %0, %1, %2, %3;" : "=f"(r) : "f"(a), "f"(b), "f"(c)); return r;
}
static __device__ __forceinline__ float ds_div(float a, float b) {
    float r; asm("div.rn.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r;
}
static __device__ __forceinline__ float ds_sqrt(float a) { float r; asm("sqrt.rn.f32 %0, %1;" : "=f"(r) : "f"(a)); return r; }
static __device__ __forceinline__ float ds_ex2(float a) { float r; asm("ex2.approx.ftz.f32 %0, %1;" : "=f"(r) : "f"(a)); return r; }
static __device__ __forceinline__ float ds_max(float a, float b) { float r; asm("max.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r; }
static __device__ __forceinline__ float ds_shfl(float v, int m) {
    u32 r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(r) : "r"(ds_f_bits(v)), "r"(m));
    return ds_bits_f(r);
}
static __device__ __forceinline__ u32 ds_shfl_u(u32 v, int m) {
    u32 r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(r) : "r"(v), "r"(m));
    return r;
}
static __device__ __forceinline__ float ds_warp_sum(float x) {
    for (int m = 16; m >= 1; m >>= 1) x += ds_shfl(x, m);
    return x;
}
// 1 / sqrt(mean + eps) with IEEE sqrt and division (torch.rsqrt within 1 ulp).
static __device__ __forceinline__ float ds_inv_rms(float sumsq, u32 n, float eps) {
    return ds_div(1.0f, ds_sqrt(ds_div(sumsq, (float)n) + eps));
}
// Sigmoid with ex2.approx (2 ulp): 1 / (1 + 2^(-x log2 e)).
static __device__ __forceinline__ float ds_sigmoid(float x) {
    float e; asm("ex2.approx.f32 %0, %1;" : "=f"(e) : "f"(-x * 1.4426950408889634f));
    return ds_div(1.0f, 1.0f + e);
}

// One token row per block: RMSNorm of q_a (rq wide) -> qa_out, RMSNorm of c_kv (512) and interleaved YaRN RoPE of
// k_pe (64) -> one 576-wide latent cache row at slots[t] (skipped when the slot is negative or >= nslots). Norm outputs
// are rounded once: bf16(weight * x * inv_rms). RoPE rotates the pairs
// (2i, 2i + 1) by frequency i and stores the halves layout [x_even', x_odd'] (dot products are layout invariant).
extern "C" __global__ void __launch_bounds__(256)
ds_mla_prep(const u16 *__restrict__ qkva, const u16 *__restrict__ qnw, const u16 *__restrict__ kvnw,
            const float *__restrict__ cos_t, const float *__restrict__ sin_t, const i32 *__restrict__ pos,
            const i32 *__restrict__ slots, u16 *__restrict__ qa_out, u16 *__restrict__ cache,
            u32 rq, u32 P, u32 nslots, float eps) {
    __shared__ float red[2][8];
    const u32 t = ds_bx(), tid = ds_tid(), lane = tid & 31u, warp = tid >> 5;
    const u16 *row = qkva + (u64)t * (u64)(rq + DS_LAT);
    float sq = 0.0f, sk = 0.0f;
    for (u32 i = tid; i < rq; i += 256u) { float v = ds_bf2f(row[i]); sq = ds_fma(v, v, sq); }
    for (u32 i = tid; i < DS_R; i += 256u) { float v = ds_bf2f(row[rq + i]); sk = ds_fma(v, v, sk); }
    sq = ds_warp_sum(sq);
    sk = ds_warp_sum(sk);
    if (lane == 0u) { red[0][warp] = sq; red[1][warp] = sk; }
    ds_bar();
    sq = 0.0f; sk = 0.0f;
    for (u32 w = 0; w < 8u; ++w) { sq += red[0][w]; sk += red[1][w]; }
    const float iq = ds_inv_rms(sq, rq, eps), ik = ds_inv_rms(sk, DS_R, eps);
    u16 *qo = qa_out + (u64)t * (u64)rq;
    for (u32 i = tid; i < rq; i += 256u)
        qo[i] = ds_f2bf(ds_bf2f(qnw[i]) * (ds_bf2f(row[i]) * iq));
    const i32 slot = slots[t];
    if (slot < 0 || (u32)slot >= nslots) return;
    u16 *dst = cache + (u64)(u32)slot * DS_LAT;
    for (u32 i = tid; i < DS_R; i += 256u)
        dst[i] = ds_f2bf(ds_bf2f(kvnw[i]) * (ds_bf2f(row[rq + i]) * ik));
    if (tid < DS_HALF) {
        const i32 p = pos[t];
        float c = 1.0f, s = 0.0f;
        if (p >= 0 && (u32)p < P) { c = cos_t[(u64)(u32)p * DS_HALF + tid]; s = sin_t[(u64)(u32)p * DS_HALF + tid]; }
        const float x0 = ds_bf2f(row[rq + DS_R + 2u * tid]), x1 = ds_bf2f(row[rq + DS_R + 2u * tid + 1u]);
        dst[DS_R + tid] = ds_f2bf(x0 * c - x1 * s);
        dst[DS_R + DS_HALF + tid] = ds_f2bf(x1 * c + x0 * s);
    }
}

// Sums v[0..15] of every lane over the warp; afterwards v[0] of lanes 2h and 2h + 1 holds head h's total.
static __device__ __forceinline__ void ds_transpose_reduce16(float (&v)[16], u32 lane) {
#pragma unroll
    for (u32 i = 0; i < 8u; ++i) {
        const bool hi = (lane & 16u) != 0u;
        const float send = hi ? v[i] : v[i + 8u], keep = hi ? v[i + 8u] : v[i];
        v[i] = keep + ds_shfl(send, 16);
    }
#pragma unroll
    for (u32 i = 0; i < 4u; ++i) {
        const bool hi = (lane & 8u) != 0u;
        const float send = hi ? v[i] : v[i + 4u], keep = hi ? v[i + 4u] : v[i];
        v[i] = keep + ds_shfl(send, 8);
    }
#pragma unroll
    for (u32 i = 0; i < 2u; ++i) {
        const bool hi = (lane & 4u) != 0u;
        const float send = hi ? v[i] : v[i + 2u], keep = hi ? v[i + 2u] : v[i];
        v[i] = keep + ds_shfl(send, 4);
    }
    {
        const bool hi = (lane & 2u) != 0u;
        const float send = hi ? v[0] : v[1], keep = hi ? v[1] : v[0];
        v[0] = keep + ds_shfl(send, 2);
    }
    v[0] += ds_shfl(v[0], 1);
}

// Loads one latent row's 18 values owned by `lane` (dims 2 (lane + 32 j) + {0, 1}, j = 0..8); zeros for slot < 0.
static __device__ __forceinline__ void ds_load_lat(const u16 *__restrict__ cache, i32 slot, u32 lane, float (&k)[18]) {
    const u32 *row = (const u32 *)(cache + (u64)(u32)(slot < 0 ? 0 : slot) * DS_LAT);
#pragma unroll
    for (u32 j = 0; j < 9u; ++j) {
        const u32 w = slot < 0 ? 0u : row[lane + 32u * j];
        k[2u * j] = ds_bits_f(w << 16);
        k[2u * j + 1u] = ds_bits_f(w & 0xffff0000u);
    }
}

// Absorbed MLA attention over the paged latent cache, one (split, query row, 16-head group) per block.
// Query row t belongs to sequence rowseq[t] and attends to its first rowlen[t] cached positions (causal prefill rows
// and decode rows alike; the query's own position is rowlen[t] - 1). q_lat = q_nope W_UK^T (bf16 [T, H, 512]); q_pe is
// read from the raw q projection (bf16 [T, H * 192], columns h * 192 + 128 ..) and rotated here. q_lat and o_lat are
// head-major ([H, T, 512], the batched absorb GEMMs' layout). Scores (q_lat . c_kv + q_pe . k_pe) * scale use exp2
// with scale_log2 = softmax_scale * log2(e); the value is c_kv.
// nsplit == 1: out = normalized bf16 o_lat [H, T, 512]; else unnormalized f32 partials part_o [T, nsplit, H, 512] and
// (max, sum) part_ml [T, nsplit, H, 2] for ds_mla_combine. Split s covers positions [s * chunk, (s + 1) * chunk).
extern "C" __global__ void __launch_bounds__(256)
ds_mla_attn(const u16 *__restrict__ qlat, const u16 *__restrict__ q, const float *__restrict__ cos_t,
            const float *__restrict__ sin_t, const u16 *__restrict__ cache, const i32 *__restrict__ bt,
            const i32 *__restrict__ rowseq, const i32 *__restrict__ rowlen, float *__restrict__ part_o,
            float *__restrict__ part_ml, u16 *__restrict__ out, u32 H, u32 mbps, u32 nseq, u32 nslots, u32 P,
            u32 chunk, float scale_log2) {
    __shared__ float qs[DS_HG][DS_LAT];
    __shared__ float ps[DS_HG][DS_SUB];
    __shared__ float ms[DS_HG], ls[DS_HG], al[DS_HG];
    __shared__ i32 sl[DS_SUB];
    const u32 split = ds_bx(), t = ds_by(), T = ds_nby(), h0 = ds_bz() * DS_HG, nsplit = ds_nbx();
    const u32 tid = ds_tid(), lane = tid & 31u, warp = tid >> 5;
    const u32 nh = H - h0 < DS_HG ? H - h0 : DS_HG;
    const i32 seq = rowseq[t], lraw = rowlen[t];
    u32 len = (seq >= 0 && (u32)seq < nseq && lraw > 0) ? (u32)lraw : 0u;
    if (len > mbps * 16u) len = mbps * 16u;
    const u32 s0 = split * chunk, s1 = s0 + chunk < len ? s0 + chunk : len;
    const u32 p = len > 0u ? len - 1u : 0u;
    for (u32 idx = tid; idx < DS_HG * DS_LAT; idx += 256u) {
        const u32 h = idx / DS_LAT, d = idx - h * DS_LAT;
        float v = 0.0f;
        if (h < nh) {
            if (d < DS_R) {
                v = ds_bf2f(qlat[((u64)(h0 + h) * T + t) * DS_R + d]);
            } else {
                const u32 i = d - DS_R, j = i & (DS_HALF - 1u);
                const u16 *qp = q + ((u64)t * H + h0 + h) * DS_QH + DS_NOPE;
                const float x0 = ds_bf2f(qp[2u * j]), x1 = ds_bf2f(qp[2u * j + 1u]);
                float c = 1.0f, s = 0.0f;
                if (p < P) { c = cos_t[(u64)p * DS_HALF + j]; s = sin_t[(u64)p * DS_HALF + j]; }
                v = ds_round_bf(i < DS_HALF ? x0 * c - x1 * s : x1 * c + x0 * s);
            }
        }
        qs[h][d] = v * scale_log2;
    }
    if (tid < DS_HG) { ms[tid] = ds_ninf(); ls[tid] = 0.0f; }
    float acc[DS_HG][2];
#pragma unroll
    for (u32 h = 0; h < DS_HG; ++h) { acc[h][0] = 0.0f; acc[h][1] = 0.0f; }
    ds_bar();
    for (u32 c0 = s0; c0 < s1; c0 += DS_SUB) {
        const u32 n = s1 - c0 < DS_SUB ? s1 - c0 : DS_SUB;
        if (tid < DS_SUB) {
            i32 v = -1;
            if (tid < n) {
                const u32 pp = c0 + tid;
                const i32 blk = bt[(u64)(u32)seq * mbps + (pp >> 4)];
                if (blk >= 0) {
                    const u64 s = (u64)(u32)blk * 16u + (pp & 15u);
                    if (s < nslots) v = (i32)s;
                }
            }
            sl[tid] = v;
        }
        ds_bar();
        {
            const u32 k0i = 2u * warp, k1i = k0i + 1u;
            float k0[18], k1[18];
            ds_load_lat(cache, k0i < n ? sl[k0i] : -1, lane, k0);
            ds_load_lat(cache, k1i < n ? sl[k1i] : -1, lane, k1);
            float a0[DS_HG], a1[DS_HG];
#pragma unroll
            for (u32 h = 0; h < DS_HG; ++h) {
                float x = 0.0f, y = 0.0f;
#pragma unroll
                for (u32 j = 0; j < 9u; ++j) {
                    const ds_f2 qq = *(const ds_f2 *)&qs[h][2u * (lane + 32u * j)];
                    x = ds_fma(qq.x, k0[2u * j], x);
                    x = ds_fma(qq.y, k0[2u * j + 1u], x);
                    y = ds_fma(qq.x, k1[2u * j], y);
                    y = ds_fma(qq.y, k1[2u * j + 1u], y);
                }
                a0[h] = x;
                a1[h] = y;
            }
            ds_transpose_reduce16(a0, lane);
            ds_transpose_reduce16(a1, lane);
            if ((lane & 1u) == 0u) {
                const u32 h = lane >> 1;
                ps[h][k0i] = (k0i < n && h < nh) ? a0[0] : ds_ninf();
                ps[h][k1i] = (k1i < n && h < nh) ? a1[0] : ds_ninf();
            }
        }
        ds_bar();
        {
            const u32 h = tid >> 4, j = tid & 15u;
            const float s = ps[h][j];
            float mx = s;
            for (int m = 8; m >= 1; m >>= 1) mx = ds_max(mx, ds_shfl(mx, m));
            const float mo = ms[h], mn = ds_max(mo, mx);
            const bool dead = mn == ds_ninf();
            const float a = dead ? 1.0f : ds_ex2(mo - mn);
            const float pr = (dead || s == ds_ninf()) ? 0.0f : ds_ex2(s - mn);
            float sum = pr;
            for (int m = 8; m >= 1; m >>= 1) sum += ds_shfl(sum, m);
            ps[h][j] = pr;
            if (j == 0u) { ms[h] = mn; ls[h] = ls[h] * a + sum; al[h] = a; }
        }
        ds_bar();
        {
#pragma unroll
            for (u32 h = 0; h < DS_HG; ++h) { const float a = al[h]; acc[h][0] *= a; acc[h][1] *= a; }
            for (u32 jj = 0; jj < n; ++jj) {
                const i32 slot = sl[jj];
                const u32 w = slot < 0 ? 0u : ((const u32 *)(cache + (u64)(u32)slot * DS_LAT))[tid];
                const float v0 = ds_bits_f(w << 16), v1 = ds_bits_f(w & 0xffff0000u);
#pragma unroll
                for (u32 h = 0; h < DS_HG; ++h) {
                    const float pr = ps[h][jj];
                    acc[h][0] = ds_fma(pr, v0, acc[h][0]);
                    acc[h][1] = ds_fma(pr, v1, acc[h][1]);
                }
            }
        }
        ds_bar();
    }
    if (nsplit == 1u) {
#pragma unroll
        for (u32 h = 0; h < DS_HG; ++h) {
            if (h < nh) {
                const float l = ls[h], inv = l > 0.0f ? ds_div(1.0f, l) : 0.0f;
                const u32 w = (u32)ds_f2bf(acc[h][0] * inv) | ((u32)ds_f2bf(acc[h][1] * inv) << 16);
                ((u32 *)(out + ((u64)(h0 + h) * T + t) * DS_R))[tid] = w;
            }
        }
        return;
    }
    const u64 base = (u64)t * nsplit + split;
#pragma unroll
    for (u32 h = 0; h < DS_HG; ++h) {
        if (h < nh) {
            ds_f2 v; v.x = acc[h][0]; v.y = acc[h][1];
            ((ds_f2 *)(part_o + (base * H + h0 + h) * DS_R))[tid] = v;
        }
    }
    if (tid < nh) {
        part_ml[(base * H + h0 + tid) * 2u] = ms[tid];
        part_ml[(base * H + h0 + tid) * 2u + 1u] = ls[tid];
    }
}

// Merges the nsplit partials of one (row, head) into normalized head-major bf16 o_lat [H, T, 512] (128 x 4 dims).
extern "C" __global__ void __launch_bounds__(128)
ds_mla_combine(const float *__restrict__ part_o, const float *__restrict__ part_ml, u16 *__restrict__ out, u32 H,
               u32 nsplit) {
    const u32 t = ds_bx(), T = ds_nbx(), h = ds_by(), tid = ds_tid();
    float m = ds_ninf();
    for (u32 s = 0; s < nsplit; ++s) m = ds_max(m, part_ml[(((u64)t * nsplit + s) * H + h) * 2u]);
    float l = 0.0f, o0 = 0.0f, o1 = 0.0f, o2 = 0.0f, o3 = 0.0f;
    if (m != ds_ninf()) {
        for (u32 s = 0; s < nsplit; ++s) {
            const u64 b = ((u64)t * nsplit + s) * H + h;
            const float ms = part_ml[b * 2u];
            if (ms == ds_ninf()) continue;
            const float w = ds_ex2(ms - m);
            l = ds_fma(part_ml[b * 2u + 1u], w, l);
            const ds_f4 v = ((const ds_f4 *)(part_o + b * DS_R))[tid];
            o0 = ds_fma(v.x, w, o0); o1 = ds_fma(v.y, w, o1); o2 = ds_fma(v.z, w, o2); o3 = ds_fma(v.w, w, o3);
        }
    }
    const float inv = l > 0.0f ? ds_div(1.0f, l) : 0.0f;
    u32 *dst = (u32 *)(out + ((u64)h * T + t) * DS_R) + 2u * tid;
    dst[0] = (u32)ds_f2bf(o0 * inv) | ((u32)ds_f2bf(o1 * inv) << 16);
    dst[1] = (u32)ds_f2bf(o2 * inv) | ((u32)ds_f2bf(o3 * inv) << 16);
}

// DeepSeek-V3 "noaux_tc" router, one token per block (thread e = expert e, E <= 256): s = sigmoid(logit),
// c = s + bias; group score = sum of the group's top-2 c; the topk_group best groups (ties: lower index) stay; the K
// largest c among their experts (ties: lower index) are chosen in descending order; weights are the unbiased s,
// divided by (their sum + 1e-20) when norm != 0, times rscale. NaN scores never win.
extern "C" __global__ void __launch_bounds__(256)
ds_route(const float *__restrict__ logits, const float *__restrict__ bias, i32 *__restrict__ ids,
         float *__restrict__ wts, u32 E, u32 ngroup, u32 topkg, u32 K, u32 norm, float rscale) {
    __shared__ float ss[256], cc[256], gs[64], ws[16];
    __shared__ i32 is[16];
    __shared__ u32 gsel[64];
    const u32 t = ds_bx(), e = ds_tid(), gsz = E / ngroup;
    const bool valid = e < E;
    const float x = valid ? logits[(u64)t * E + e] : 0.0f;
    const float s = ds_sigmoid(x);
    const bool fin = valid && s == s;
    const float c = fin ? s + bias[e] : ds_ninf();
    ss[e] = fin ? s : 0.0f;
    cc[e] = (c == c) ? c : ds_ninf();
    if (e < 16u) { ws[e] = 0.0f; is[e] = 0; }
    ds_bar();
    if (e < ngroup) {
        float t1 = ds_ninf(), t2 = ds_ninf();
        for (u32 j = 0; j < gsz; ++j) {
            const float v = cc[e * gsz + j];
            if (v > t1) { t2 = t1; t1 = v; } else if (v > t2) { t2 = v; }
        }
        gs[e] = t1 + t2;
    }
    ds_bar();
    if (e < ngroup) {
        u32 r = 0;
        const float g = gs[e];
        for (u32 j = 0; j < ngroup; ++j) {
            const float v = gs[j];
            r += (v > g || (v == g && j < e)) ? 1u : 0u;
        }
        gsel[e] = r < topkg ? 1u : 0u;
    }
    ds_bar();
    const float c2 = (valid && gsel[e / gsz]) ? cc[e] : ds_ninf();
    ds_bar();
    cc[e] = c2;
    ds_bar();
    if (c2 != ds_ninf()) {
        u32 r = 0;
        for (u32 j = 0; j < E; ++j) {
            const float v = cc[j];
            r += (v > c2 || (v == c2 && j < e)) ? 1u : 0u;
        }
        if (r < K) { is[r] = (i32)e; ws[r] = ss[e]; }
    }
    ds_bar();
    if (e < K) {
        float den = 0.0f;
        for (u32 j = 0; j < K; ++j) den += ws[j];
        const float w = norm ? ds_div(ws[e], den + 1e-20f) : ws[e];
        ids[(u64)t * K + e] = is[e];
        wts[(u64)t * K + e] = w * rscale;
    }
}

// Vocab-parallel greedy argmax, step 1 (one row per block): the best (value, lowest index) of this rank's logits
// slice [Vl] goes to out[row][rank] = (value, rank * Vl + index); every other rank's entry of the row is zeroed, so a
// sum all-reduce of out assembles all W candidates exactly.
extern "C" __global__ void __launch_bounds__(256)
ds_argmax_part(const float *__restrict__ logits, float *__restrict__ out, u32 Vl, u32 W, u32 rank) {
    __shared__ float bv[8];
    __shared__ u32 bi[8];
    const u32 b = ds_bx(), tid = ds_tid(), lane = tid & 31u, warp = tid >> 5;
    const float *row = logits + (u64)b * Vl;
    float best = ds_ninf();
    u32 idx = 0;
    for (u32 i = tid; i < Vl; i += 256u) {
        const float v = row[i];
        if (v > best) { best = v; idx = i; }
    }
    for (int m = 16; m >= 1; m >>= 1) {
        const float ov = ds_shfl(best, m);
        const u32 oi = ds_shfl_u(idx, m);
        if (ov > best || (ov == best && oi < idx)) { best = ov; idx = oi; }
    }
    if (lane == 0u) { bv[warp] = best; bi[warp] = idx; }
    ds_bar();
    if (tid == 0u) {
        for (u32 w = 1; w < 8u; ++w) {
            if (bv[w] > best || (bv[w] == best && bi[w] < idx)) { best = bv[w]; idx = bi[w]; }
        }
        bv[0] = best;
        bi[0] = idx;
    }
    ds_bar();
    best = bv[0];
    idx = bi[0];
    if (tid < W) {
        float *o = out + ((u64)b * W + tid) * 2u;
        o[0] = tid == rank ? best : 0.0f;
        o[1] = tid == rank ? (float)(rank * Vl + idx) : 0.0f;
    }
}

// Vocab-parallel greedy argmax, step 2: picks the best of the W gathered candidates per row (ties: lower rank, i.e.
// the lower global index) into tok[b].
extern "C" __global__ void __launch_bounds__(64)
ds_argmax_final(const float *__restrict__ cand, i32 *__restrict__ tok, u32 B, u32 W) {
    const u32 b = ds_tid();
    if (b >= B) return;
    const float *c = cand + (u64)b * W * 2u;
    float best = c[0];
    u32 r = 0;
    for (u32 w = 1; w < W; ++w) {
        if (c[2u * w] > best) { best = c[2u * w]; r = w; }
    }
    tok[b] = (i32)c[2u * r + 1u];
}

// Fused residual add + RMSNorm, one row per block of 1024 threads (D % 8 == 0, D <= 16384): x_out = bf16(x + delta)
// (delta / x_out optional; x_out may be x), y = bf16(w * x_out * inv_rms(x_out)) (one rounding). Every thread keeps its 16-byte
// vectors in registers between the sum of squares and the normalize pass.
extern "C" __global__ void __launch_bounds__(1024)
ds_add_rmsnorm(const u16 *x, const u16 *delta, const u16 *__restrict__ w, u16 *x_out, u16 *__restrict__ y, u32 D,
               float eps) {
    __shared__ float red[32];
    const u32 row = ds_bx(), tid = ds_tid(), lane = tid & 31u, warp = tid >> 5, nv = D >> 3;
    const u64 base = (u64)row * D;
    float v[16];
    float ss = 0.0f;
#pragma unroll
    for (u32 k = 0; k < 2u; ++k) {
        const u32 i = tid + k * 1024u;
        if (i < nv) {
            const ds_u4 a = ((const ds_u4 *)(x + base))[i];
            ds_u4 b; b.x = 0u; b.y = 0u; b.z = 0u; b.w = 0u;
            if (delta) b = ((const ds_u4 *)(delta + base))[i];
            const u32 aw[4] = {a.x, a.y, a.z, a.w}, bw[4] = {b.x, b.y, b.z, b.w};
#pragma unroll
            for (u32 q = 0; q < 4u; ++q) {
                const float lo = ds_round_bf(ds_bits_f(aw[q] << 16) + ds_bits_f(bw[q] << 16));
                const float hi = ds_round_bf(ds_bits_f(aw[q] & 0xffff0000u) + ds_bits_f(bw[q] & 0xffff0000u));
                v[k * 8u + 2u * q] = lo;
                v[k * 8u + 2u * q + 1u] = hi;
                ss = ds_fma(lo, lo, ds_fma(hi, hi, ss));
            }
        }
    }
    ss = ds_warp_sum(ss);
    if (lane == 0u) red[warp] = ss;
    ds_bar();
    if (warp == 0u) {
        float t = red[lane];
        t = ds_warp_sum(t);
        if (lane == 0u) red[0] = t;
    }
    ds_bar();
    const float r = ds_inv_rms(red[0], D, eps);
#pragma unroll
    for (u32 k = 0; k < 2u; ++k) {
        const u32 i = tid + k * 1024u;
        if (i < nv) {
            const ds_u4 wv = ((const ds_u4 *)w)[i];
            const u32 ww[4] = {wv.x, wv.y, wv.z, wv.w};
            u32 o[4], yo[4];
#pragma unroll
            for (u32 q = 0; q < 4u; ++q) {
                const float lo = v[k * 8u + 2u * q], hi = v[k * 8u + 2u * q + 1u];
                o[q] = (u32)ds_f2bf(lo) | ((u32)ds_f2bf(hi) << 16);
                yo[q] = (u32)ds_f2bf(ds_bits_f(ww[q] << 16) * (lo * r)) |
                        ((u32)ds_f2bf(ds_bits_f(ww[q] & 0xffff0000u) * (hi * r)) << 16);
            }
            if (x_out) { ds_u4 t; t.x = o[0]; t.y = o[1]; t.z = o[2]; t.w = o[3]; ((ds_u4 *)(x_out + base))[i] = t; }
            ds_u4 t2; t2.x = yo[0]; t2.y = yo[1]; t2.z = yo[2]; t2.w = yo[3];
            ((ds_u4 *)(y + base))[i] = t2;
        }
    }
}

// Dot of one W4T word (8 codes: K offsets 8 j + 2 c + {0, 1}, j = 0..3, of a 32-K span) with the matching bf16 x pairs
// xp[j] (even element low): sum (q - 8) * x in f32.
static __device__ __forceinline__ float ds_w4_dot(u32 word, const u32 (&xp)[4]) {
    float s = 0.0f;
#pragma unroll
    for (u32 j = 0; j < 4u; ++j) {
        const float qe = (float)((word >> (4u * j)) & 15u) - 8.0f, qo = (float)((word >> (16u + 4u * j)) & 15u) - 8.0f;
        s = ds_fma(qe, ds_bits_f(xp[j] << 16), s);
        s = ds_fma(qo, ds_bits_f(xp[j] & 0xffff0000u), s);
    }
    return s;
}

// W4A16 gate / up GEMV of the routed experts for few tokens: block (n8-block nb of the I gate rows, token-expert pair p)
// with 4 warps splitting the D / 128 K-blocks. Lane (r, c) of a warp owns row nb * 8 + r of the gate rows and the same
// row of the up rows (n8-block nb + I / 8) and K offsets 2 c + {0, 1} of every 8; the token's x row is staged in shared
// memory. inter[p, nb * 8 + r] = bf16(silu(g) * u); pairs whose expert slot is outside [0, E) write zeros.
extern "C" __global__ void __launch_bounds__(128)
ds_moe_gu_w4(const u16 *__restrict__ x, const u32 *__restrict__ packed, const float *__restrict__ scales,
             const i32 *__restrict__ ids, u16 *__restrict__ inter, u32 I, u32 D, u32 E, u32 K) {
    __shared__ u32 xs[8192];
    __shared__ float part[4][2][8];
    const u32 nb = ds_bx(), p = ds_by(), tid = ds_tid(), lane = tid & 31u, warp = tid >> 5;
    const u32 r = lane >> 2, c = lane & 3u, kbn = D >> 7, t = p / K;
    const i32 e = ids[p];
    if (e < 0 || (u32)e >= E) {
        if (tid < 8u) inter[(u64)p * I + nb * 8u + tid] = 0;
        return;
    }
    for (u32 i = tid; i < (D >> 1); i += 128u) xs[i] = ((const u32 *)(x + (u64)t * D))[i];
    ds_bar();
    const u64 words_e = (u64)(2u * I) * (D >> 3);
    const ds_u4 *pe = (const ds_u4 *)(packed + (u64)(u32)e * words_e);
    const float *se = scales + (u64)(u32)e * (2u * I) * kbn;
    const u32 nbu = nb + (I >> 3), row = nb * 8u + r;
    float g = 0.0f, u = 0.0f;
    const u32 k0 = (kbn * warp) >> 2, k1 = (kbn * (warp + 1u)) >> 2;
    for (u32 kb = k0; kb < k1; ++kb) {
        const ds_u4 wg = pe[((u64)nb * kbn + kb) * 32u + lane];
        const ds_u4 wu = pe[((u64)nbu * kbn + kb) * 32u + lane];
        const u32 wgw[4] = {wg.x, wg.y, wg.z, wg.w}, wuw[4] = {wu.x, wu.y, wu.z, wu.w};
        float dg = 0.0f, du = 0.0f;
#pragma unroll
        for (u32 q = 0; q < 4u; ++q) {
            const u32 xb = (kb * 128u + 32u * q + 2u * c) >> 1;
            const u32 xp[4] = {xs[xb], xs[xb + 4u], xs[xb + 8u], xs[xb + 12u]};
            dg += ds_w4_dot(wgw[q], xp);
            du += ds_w4_dot(wuw[q], xp);
        }
        g = ds_fma(dg, se[(u64)row * kbn + kb], g);
        u = ds_fma(du, se[(u64)(I + row) * kbn + kb], u);
    }
    g += ds_shfl(g, 1); g += ds_shfl(g, 2);
    u += ds_shfl(u, 1); u += ds_shfl(u, 2);
    if (c == 0u) { part[warp][0][r] = g; part[warp][1][r] = u; }
    ds_bar();
    if (tid < 8u) {
        const float gg = part[0][0][tid] + part[1][0][tid] + part[2][0][tid] + part[3][0][tid];
        const float uu = part[0][1][tid] + part[1][1][tid] + part[2][1][tid] + part[3][1][tid];
        inter[(u64)p * I + nb * 8u + tid] = ds_f2bf(ds_div(gg, 1.0f + ds_ex2(-gg * 1.4426950408889634f)) * uu);
    }
}

// Exact f32 dequantization of one W4T (L3 layout) matrix [N, K] (N % 16 == 0, K % 128 == 0) with f32 group-128
// scales: out[n, k] = (code - 8) * scale[n, k / 128]. Used to verify the compressed-tensors repack bit for bit.
extern "C" __global__ void __launch_bounds__(256)
ds_w4_unpack_f32(const u32 *__restrict__ packed, const float *__restrict__ scales, float *__restrict__ out, u32 N,
                 u32 K) {
    const u64 total = (u64)N * K, stride = (u64)ds_nbx() * 256u;
    const u32 kb_n = K >> 7;
    for (u64 i = (u64)ds_bx() * 256u + ds_tid(); i < total; i += stride) {
        const u32 n = (u32)(i / K), k = (u32)(i - (u64)n * K);
        const u32 kb = k >> 7, kk = k & 127u, w = kk >> 5, j = (kk >> 3) & 3u, c = (kk >> 1) & 3u, odd = kk & 1u;
        const u32 lane = (n & 7u) * 4u + c;
        const u32 word = packed[(((u64)(n >> 3) * kb_n + kb) * 32u + lane) * 4u + w];
        const u32 code = (word >> (odd * 16u + 4u * j)) & 15u;
        out[i] = (float)((i32)code - 8) * scales[(u64)n * kb_n + kb];
    }
}
#endif

/* BEGIN GENERATED RT_DS_PTX (from the ds_kernels.cu source above) */
static const char RT_DS_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry ds_mla_prep(\n"
    "  .param .u64 ds_mla_prep_param_0,\n"
    "  .param .u64 ds_mla_prep_param_1,\n"
    "  .param .u64 ds_mla_prep_param_2,\n"
    "  .param .u64 ds_mla_prep_param_3,\n"
    "  .param .u64 ds_mla_prep_param_4,\n"
    "  .param .u64 ds_mla_prep_param_5,\n"
    "  .param .u64 ds_mla_prep_param_6,\n"
    "  .param .u64 ds_mla_prep_param_7,\n"
    "  .param .u64 ds_mla_prep_param_8,\n"
    "  .param .u32 ds_mla_prep_param_9,\n"
    "  .param .u32 ds_mla_prep_param_10,\n"
    "  .param .u32 ds_mla_prep_param_11,\n"
    "  .param .f32 ds_mla_prep_param_12\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<17>;\n"
    "  .reg .b16   %rs<13>;\n"
    "  .reg .f32   %f<119>;\n"
    "  .reg .b32   %r<107>;\n"
    "  .reg .b64   %rd<83>;\n"
    "  .shared .align 4 .b8 _ZZ11ds_mla_prepE3red[64];\n"
    "  ld.param.u64   %rd22, [ds_mla_prep_param_0];\n"
    "  ld.param.u64   %rd15, [ds_mla_prep_param_1];\n"
    "  ld.param.u64   %rd16, [ds_mla_prep_param_2];\n"
    "  ld.param.u64   %rd17, [ds_mla_prep_param_3];\n"
    "  ld.param.u64   %rd18, [ds_mla_prep_param_4];\n"
    "  ld.param.u64   %rd19, [ds_mla_prep_param_5];\n"
    "  ld.param.u64   %rd20, [ds_mla_prep_param_6];\n"
    "  ld.param.u64   %rd21, [ds_mla_prep_param_7];\n"
    "  ld.param.u64   %rd23, [ds_mla_prep_param_8];\n"
    "  ld.param.u32   %r18, [ds_mla_prep_param_9];\n"
    "  ld.param.u32   %r19, [ds_mla_prep_param_10];\n"
    "  ld.param.u32   %r20, [ds_mla_prep_param_11];\n"
    "  ld.param.f32   %f15, [ds_mla_prep_param_12];\n"
    "  cvta.to.global.u64   %rd1, %rd23;\n"
    "  cvta.to.global.u64   %rd2, %rd22;\n"
    "  mov.u32 %r21, %ctaid.x;\n"
    "  mov.u32 %r22, %tid.x;\n"
    "  cvt.u64.u32   %rd3, %r21;\n"
    "  add.s32   %r23, %r18, 576;\n"
    "  mul.wide.u32   %rd4, %r21, %r23;\n"
    "  setp.ge.u32   %p1, %r22, %r18;\n"
    "  mov.f32   %f116, 0f00000000;\n"
    "  mov.f32   %f114, %f116;\n"
    "  @%p1 bra   $L__BB0_3;\n"
    "  mov.f32   %f114, 0f00000000;\n"
    "  mov.u32   %r101, %r22;\n"
    "$L__BB0_2:\n"
    "  cvt.u64.u32   %rd24, %r101;\n"
    "  add.s64   %rd25, %rd4, %rd24;\n"
    "  shl.b64   %rd26, %rd25, 1;\n"
    "  add.s64   %rd27, %rd2, %rd26;\n"
    "  ld.global.nc.u16   %rs1, [%rd27];\n"
    "  cvt.u32.u16   %r25, %rs1;\n"
    "  shl.b32   %r24, %r25, 16;\n"
    "  mov.b32 %f18, %r24;\n"
    "  fma.rn.f32 %f114, %f18, %f18, %f114;\n"
    "  add.s32   %r101, %r101, 256;\n"
    "  setp.lt.u32   %p2, %r101, %r18;\n"
    "  @%p2 bra   $L__BB0_2;\n"
    "$L__BB0_3:\n"
    "  setp.gt.u32   %p3, %r22, 511;\n"
    "  @%p3 bra   $L__BB0_6;\n"
    "  add.s32   %r102, %r22, %r18;\n"
    "  mov.f32   %f116, 0f00000000;\n"
    "  mov.u32   %r103, %r22;\n"
    "$L__BB0_5:\n"
    "  cvt.u64.u32   %rd28, %r102;\n"
    "  add.s64   %rd29, %rd4, %rd28;\n"
    "  shl.b64   %rd30, %rd29, 1;\n"
    "  add.s64   %rd31, %rd2, %rd30;\n"
    "  ld.global.nc.u16   %rs2, [%rd31];\n"
    "  cvt.u32.u16   %r27, %rs2;\n"
    "  shl.b32   %r26, %r27, 16;\n"
    "  mov.b32 %f25, %r26;\n"
    "  fma.rn.f32 %f116, %f25, %f25, %f116;\n"
    "  add.s32   %r102, %r102, 256;\n"
    "  add.s32   %r103, %r103, 256;\n"
    "  setp.lt.u32   %p4, %r103, 512;\n"
    "  @%p4 bra   $L__BB0_5;\n"
    "$L__BB0_6:\n"
    "  mov.b32 %r28, %f114;\n"
    "  mov.u32   %r56, 16;\n"
    "  shfl.sync.bfly.b32 %r29, %r28, %r56, 31, -1;\n"
    "  mov.b32 %f31, %r29;\n"
    "  add.f32   %f32, %f114, %f31;\n"
    "  mov.b32 %r33, %f32;\n"
    "  mov.u32   %r61, 8;\n"
    "  shfl.sync.bfly.b32 %r34, %r33, %r61, 31, -1;\n"
    "  mov.b32 %f33, %r34;\n"
    "  add.f32   %f34, %f32, %f33;\n"
    "  mov.b32 %r38, %f34;\n"
    "  mov.u32   %r66, 4;\n"
    "  shfl.sync.bfly.b32 %r39, %r38, %r66, 31, -1;\n"
    "  mov.b32 %f35, %r39;\n"
    "  add.f32   %f36, %f34, %f35;\n"
    "  mov.b32 %r43, %f36;\n"
    "  mov.u32   %r71, 2;\n"
    "  shfl.sync.bfly.b32 %r44, %r43, %r71, 31, -1;\n"
    "  mov.b32 %f37, %r44;\n"
    "  add.f32   %f38, %f36, %f37;\n"
    "  mov.b32 %r48, %f38;\n"
    "  mov.u32   %r76, 1;\n"
    "  shfl.sync.bfly.b32 %r49, %r48, %r76, 31, -1;\n"
    "  mov.b32 %f39, %r49;\n"
    "  add.f32   %f7, %f38, %f39;\n"
    "  mov.b32 %r53, %f116;\n"
    "  shfl.sync.bfly.b32 %r54, %r53, %r56, 31, -1;\n"
    "  mov.b32 %f41, %r54;\n"
    "  add.f32   %f42, %f116, %f41;\n"
    "  mov.b32 %r58, %f42;\n"
    "  shfl.sync.bfly.b32 %r59, %r58, %r61, 31, -1;\n"
    "  mov.b32 %f43, %r59;\n"
    "  add.f32   %f44, %f42, %f43;\n"
    "  mov.b32 %r63, %f44;\n"
    "  shfl.sync.bfly.b32 %r64, %r63, %r66, 31, -1;\n"
    "  mov.b32 %f45, %r64;\n"
    "  add.f32   %f46, %f44, %f45;\n"
    "  mov.b32 %r68, %f46;\n"
    "  shfl.sync.bfly.b32 %r69, %r68, %r71, 31, -1;\n"
    "  mov.b32 %f47, %r69;\n"
    "  add.f32   %f48, %f46, %f47;\n"
    "  mov.b32 %r73, %f48;\n"
    "  shfl.sync.bfly.b32 %r74, %r73, %r76, 31, -1;\n"
    "  mov.b32 %f49, %r74;\n"
    "  add.f32   %f8, %f48, %f49;\n"
    "  and.b32    %r78, %r22, 31;\n"
    "  setp.ne.s32   %p5, %r78, 0;\n"
    "  @%p5 bra   $L__BB0_8;\n"
    "  shr.u32   %r79, %r22, 3;\n"
    "  and.b32    %r80, %r79, 536870908;\n"
    "  mov.u32   %r81, _ZZ11ds_mla_prepE3red;\n"
    "  add.s32   %r82, %r81, %r80;\n"
    "  st.shared.f32   [%r82], %f7;\n"
    "  st.shared.f32   [%r82+32], %f8;\n"
    "$L__BB0_8:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f66, [_ZZ11ds_mla_prepE3red];\n"
    "  add.f32   %f67, %f66, 0f00000000;\n"
    "  ld.shared.f32   %f68, [_ZZ11ds_mla_prepE3red+32];\n"
    "  add.f32   %f69, %f68, 0f00000000;\n"
    "  ld.shared.f32   %f70, [_ZZ11ds_mla_prepE3red+4];\n"
    "  add.f32   %f71, %f67, %f70;\n"
    "  ld.shared.f32   %f72, [_ZZ11ds_mla_prepE3red+36];\n"
    "  add.f32   %f73, %f69, %f72;\n"
    "  ld.shared.f32   %f74, [_ZZ11ds_mla_prepE3red+8];\n"
    "  add.f32   %f75, %f71, %f74;\n"
    "  ld.shared.f32   %f76, [_ZZ11ds_mla_prepE3red+40];\n"
    "  add.f32   %f77, %f73, %f76;\n"
    "  ld.shared.f32   %f78, [_ZZ11ds_mla_prepE3red+12];\n"
    "  add.f32   %f79, %f75, %f78;\n"
    "  ld.shared.f32   %f80, [_ZZ11ds_mla_prepE3red+44];\n"
    "  add.f32   %f81, %f77, %f80;\n"
    "  ld.shared.f32   %f82, [_ZZ11ds_mla_prepE3red+16];\n"
    "  add.f32   %f83, %f79, %f82;\n"
    "  ld.shared.f32   %f84, [_ZZ11ds_mla_prepE3red+48];\n"
    "  add.f32   %f85, %f81, %f84;\n"
    "  ld.shared.f32   %f86, [_ZZ11ds_mla_prepE3red+20];\n"
    "  add.f32   %f87, %f83, %f86;\n"
    "  ld.shared.f32   %f88, [_ZZ11ds_mla_prepE3red+52];\n"
    "  add.f32   %f89, %f85, %f88;\n"
    "  ld.shared.f32   %f90, [_ZZ11ds_mla_prepE3red+24];\n"
    "  add.f32   %f91, %f87, %f90;\n"
    "  ld.shared.f32   %f92, [_ZZ11ds_mla_prepE3red+56];\n"
    "  add.f32   %f93, %f89, %f92;\n"
    "  ld.shared.f32   %f94, [_ZZ11ds_mla_prepE3red+28];\n"
    "  add.f32   %f51, %f91, %f94;\n"
    "  ld.shared.f32   %f95, [_ZZ11ds_mla_prepE3red+60];\n"
    "  add.f32   %f59, %f93, %f95;\n"
    "  cvt.rn.f32.u32   %f52, %r18;\n"
    "  div.rn.f32 %f50, %f51, %f52;\n"
    "  add.f32   %f54, %f50, %f15;\n"
    "  sqrt.rn.f32 %f53, %f54;\n"
    "  mov.f32   %f64, 0f3F800000;\n"
    "  div.rn.f32 %f55, %f64, %f53;\n"
    "  mov.f32   %f60, 0f44000000;\n"
    "  div.rn.f32 %f58, %f59, %f60;\n"
    "  add.f32   %f62, %f58, %f15;\n"
    "  sqrt.rn.f32 %f61, %f62;\n"
    "  div.rn.f32 %f63, %f64, %f61;\n"
    "  @%p1 bra   $L__BB0_11;\n"
    "  cvta.to.global.u64   %rd5, %rd21;\n"
    "  cvta.to.global.u64   %rd6, %rd15;\n"
    "  cvt.u64.u32   %rd32, %r18;\n"
    "  mul.lo.s64   %rd7, %rd3, %rd32;\n"
    "  mov.u32   %r104, %r22;\n"
    "$L__BB0_10:\n"
    "  cvt.u64.u32   %rd33, %r104;\n"
    "  mul.wide.u32   %rd34, %r104, 2;\n"
    "  add.s64   %rd35, %rd6, %rd34;\n"
    "  ld.global.nc.u16   %rs4, [%rd35];\n"
    "  cvt.u32.u16   %r85, %rs4;\n"
    "  shl.b32   %r83, %r85, 16;\n"
    "  mov.b32 %f96, %r83;\n"
    "  add.s64   %rd36, %rd4, %rd33;\n"
    "  shl.b64   %rd37, %rd36, 1;\n"
    "  add.s64   %rd38, %rd2, %rd37;\n"
    "  ld.global.nc.u16   %rs5, [%rd38];\n"
    "  cvt.u32.u16   %r86, %rs5;\n"
    "  shl.b32   %r84, %r86, 16;\n"
    "  mov.b32 %f97, %r84;\n"
    "  mul.f32   %f99, %f55, %f97;\n"
    "  mul.f32   %f98, %f96, %f99;\n"
    "  cvt.rn.bf16.f32 %rs3, %f98;\n"
    "  add.s64   %rd39, %rd7, %rd33;\n"
    "  shl.b64   %rd40, %rd39, 1;\n"
    "  add.s64   %rd41, %rd5, %rd40;\n"
    "  st.global.u16   [%rd41], %rs3;\n"
    "  add.s32   %r104, %r104, 256;\n"
    "  setp.lt.u32   %p7, %r104, %r18;\n"
    "  @%p7 bra   $L__BB0_10;\n"
    "$L__BB0_11:\n"
    "  cvta.to.global.u64   %rd42, %rd20;\n"
    "  shl.b64   %rd43, %rd3, 2;\n"
    "  add.s64   %rd44, %rd42, %rd43;\n"
    "  ld.global.nc.u32   %r11, [%rd44];\n"
    "  setp.lt.s32   %p8, %r11, 0;\n"
    "  setp.ge.u32   %p9, %r11, %r20;\n"
    "  or.pred    %p10, %p8, %p9;\n"
    "  @%p10 bra   $L__BB0_19;\n"
    "  mul.wide.u32   %rd8, %r11, 576;\n"
    "  @%p3 bra   $L__BB0_15;\n"
    "  cvt.u64.u32   %rd45, %r22;\n"
    "  add.s64   %rd46, %rd8, %rd45;\n"
    "  shl.b64   %rd47, %rd46, 1;\n"
    "  add.s64   %rd82, %rd1, %rd47;\n"
    "  cvta.to.global.u64   %rd48, %rd16;\n"
    "  mul.wide.u32   %rd49, %r22, 2;\n"
    "  add.s64   %rd81, %rd48, %rd49;\n"
    "  add.s32   %r105, %r22, %r18;\n"
    "  mov.u32   %r106, %r22;\n"
    "$L__BB0_14:\n"
    "  ld.global.nc.u16   %rs7, [%rd81];\n"
    "  cvt.u32.u16   %r89, %rs7;\n"
    "  shl.b32   %r87, %r89, 16;\n"
    "  mov.b32 %f100, %r87;\n"
    "  cvt.u64.u32   %rd50, %r105;\n"
    "  add.s64   %rd51, %rd4, %rd50;\n"
    "  shl.b64   %rd52, %rd51, 1;\n"
    "  add.s64   %rd53, %rd2, %rd52;\n"
    "  ld.global.nc.u16   %rs8, [%rd53];\n"
    "  cvt.u32.u16   %r90, %rs8;\n"
    "  shl.b32   %r88, %r90, 16;\n"
    "  mov.b32 %f101, %r88;\n"
    "  mul.f32   %f103, %f63, %f101;\n"
    "  mul.f32   %f102, %f100, %f103;\n"
    "  cvt.rn.bf16.f32 %rs6, %f102;\n"
    "  st.global.u16   [%rd82], %rs6;\n"
    "  add.s64   %rd82, %rd82, 512;\n"
    "  add.s64   %rd81, %rd81, 512;\n"
    "  add.s32   %r105, %r105, 256;\n"
    "  add.s32   %r106, %r106, 256;\n"
    "  setp.lt.u32   %p12, %r106, 512;\n"
    "  @%p12 bra   $L__BB0_14;\n"
    "$L__BB0_15:\n"
    "  setp.gt.u32   %p13, %r22, 31;\n"
    "  @%p13 bra   $L__BB0_19;\n"
    "  cvta.to.global.u64   %rd54, %rd19;\n"
    "  add.s64   %rd56, %rd54, %rd43;\n"
    "  ld.global.nc.u32   %r17, [%rd56];\n"
    "  setp.lt.s32   %p14, %r17, 0;\n"
    "  setp.ge.u32   %p15, %r17, %r19;\n"
    "  mov.f32   %f118, 0f00000000;\n"
    "  mov.f32   %f117, 0f3F800000;\n"
    "  or.pred    %p16, %p14, %p15;\n"
    "  @%p16 bra   $L__BB0_18;\n"
    "  mul.wide.u32   %rd57, %r17, 32;\n"
    "  cvt.u64.u32   %rd58, %r22;\n"
    "  add.s64   %rd59, %rd57, %rd58;\n"
    "  cvta.to.global.u64   %rd60, %rd17;\n"
    "  shl.b64   %rd61, %rd59, 2;\n"
    "  add.s64   %rd62, %rd60, %rd61;\n"
    "  ld.global.nc.f32   %f117, [%rd62];\n"
    "  cvta.to.global.u64   %rd63, %rd18;\n"
    "  add.s64   %rd64, %rd63, %rd61;\n"
    "  ld.global.nc.f32   %f118, [%rd64];\n"
    "$L__BB0_18:\n"
    "  shl.b32   %r93, %r22, 1;\n"
    "  add.s32   %r94, %r18, %r93;\n"
    "  add.s32   %r95, %r94, 512;\n"
    "  cvt.u64.u32   %rd65, %r95;\n"
    "  add.s64   %rd66, %rd4, %rd65;\n"
    "  shl.b64   %rd67, %rd66, 1;\n"
    "  add.s64   %rd68, %rd2, %rd67;\n"
    "  ld.global.nc.u16   %rs11, [%rd68];\n"
    "  cvt.u32.u16   %r96, %rs11;\n"
    "  shl.b32   %r91, %r96, 16;\n"
    "  mov.b32 %f106, %r91;\n"
    "  add.s32   %r97, %r94, 513;\n"
    "  cvt.u64.u32   %rd69, %r97;\n"
    "  add.s64   %rd70, %rd4, %rd69;\n"
    "  shl.b64   %rd71, %rd70, 1;\n"
    "  add.s64   %rd72, %rd2, %rd71;\n"
    "  ld.global.nc.u16   %rs12, [%rd72];\n"
    "  cvt.u32.u16   %r98, %rs12;\n"
    "  shl.b32   %r92, %r98, 16;\n"
    "  mov.b32 %f107, %r92;\n"
    "  mul.f32   %f110, %f117, %f106;\n"
    "  mul.f32   %f111, %f118, %f107;\n"
    "  sub.f32   %f108, %f110, %f111;\n"
    "  cvt.rn.bf16.f32 %rs9, %f108;\n"
    "  add.s32   %r99, %r22, 512;\n"
    "  cvt.u64.u32   %rd73, %r99;\n"
    "  add.s64   %rd74, %rd8, %rd73;\n"
    "  shl.b64   %rd75, %rd74, 1;\n"
    "  add.s64   %rd76, %rd1, %rd75;\n"
    "  st.global.u16   [%rd76], %rs9;\n"
    "  mul.f32   %f112, %f117, %f107;\n"
    "  fma.rn.f32   %f109, %f118, %f106, %f112;\n"
    "  cvt.rn.bf16.f32 %rs10, %f109;\n"
    "  add.s32   %r100, %r22, 544;\n"
    "  cvt.u64.u32   %rd77, %r100;\n"
    "  add.s64   %rd78, %rd8, %rd77;\n"
    "  shl.b64   %rd79, %rd78, 1;\n"
    "  add.s64   %rd80, %rd1, %rd79;\n"
    "  st.global.u16   [%rd80], %rs10;\n"
    "$L__BB0_19:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ds_mla_attn(\n"
    "  .param .u64 ds_mla_attn_param_0,\n"
    "  .param .u64 ds_mla_attn_param_1,\n"
    "  .param .u64 ds_mla_attn_param_2,\n"
    "  .param .u64 ds_mla_attn_param_3,\n"
    "  .param .u64 ds_mla_attn_param_4,\n"
    "  .param .u64 ds_mla_attn_param_5,\n"
    "  .param .u64 ds_mla_attn_param_6,\n"
    "  .param .u64 ds_mla_attn_param_7,\n"
    "  .param .u64 ds_mla_attn_param_8,\n"
    "  .param .u64 ds_mla_attn_param_9,\n"
    "  .param .u64 ds_mla_attn_param_10,\n"
    "  .param .u32 ds_mla_attn_param_11,\n"
    "  .param .u32 ds_mla_attn_param_12,\n"
    "  .param .u32 ds_mla_attn_param_13,\n"
    "  .param .u32 ds_mla_attn_param_14,\n"
    "  .param .u32 ds_mla_attn_param_15,\n"
    "  .param .u32 ds_mla_attn_param_16,\n"
    "  .param .f32 ds_mla_attn_param_17\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<117>;\n"
    "  .reg .b16   %rs<75>;\n"
    "  .reg .f32   %f<4186>;\n"
    "  .reg .b32   %r<637>;\n"
    "  .reg .b64   %rd<286>;\n"
    "  .shared .align 4 .b8 _ZZ11ds_mla_attnE2qs[36864];\n"
    "  .shared .align 4 .b8 _ZZ11ds_mla_attnE2ps[1024];\n"
    "  .shared .align 4 .b8 _ZZ11ds_mla_attnE2ms[64];\n"
    "  .shared .align 4 .b8 _ZZ11ds_mla_attnE2ls[64];\n"
    "  .shared .align 4 .b8 _ZZ11ds_mla_attnE2al[64];\n"
    "  .shared .align 4 .b8 _ZZ11ds_mla_attnE2sl[64];\n"
    "  ld.param.u64   %rd24, [ds_mla_attn_param_0];\n"
    "  ld.param.u64   %rd25, [ds_mla_attn_param_1];\n"
    "  ld.param.u64   %rd26, [ds_mla_attn_param_2];\n"
    "  ld.param.u64   %rd27, [ds_mla_attn_param_3];\n"
    "  ld.param.u64   %rd28, [ds_mla_attn_param_4];\n"
    "  ld.param.u64   %rd20, [ds_mla_attn_param_5];\n"
    "  ld.param.u64   %rd29, [ds_mla_attn_param_6];\n"
    "  ld.param.u64   %rd30, [ds_mla_attn_param_7];\n"
    "  ld.param.u64   %rd23, [ds_mla_attn_param_10];\n"
    "  ld.param.u32   %r95, [ds_mla_attn_param_11];\n"
    "  ld.param.u32   %r96, [ds_mla_attn_param_12];\n"
    "  ld.param.u32   %r105, [ds_mla_attn_param_13];\n"
    "  ld.param.u32   %r97, [ds_mla_attn_param_14];\n"
    "  ld.param.u32   %r98, [ds_mla_attn_param_15];\n"
    "  ld.param.u32   %r106, [ds_mla_attn_param_16];\n"
    "  ld.param.f32   %f498, [ds_mla_attn_param_17];\n"
    "  cvta.to.global.u64   %rd1, %rd24;\n"
    "  cvta.to.global.u64   %rd2, %rd27;\n"
    "  cvta.to.global.u64   %rd3, %rd26;\n"
    "  cvta.to.global.u64   %rd4, %rd25;\n"
    "  cvta.to.global.u64   %rd5, %rd28;\n"
    "  mov.u32 %r99, %ctaid.x;\n"
    "  mov.u32 %r100, %ctaid.y;\n"
    "  mov.u32 %r101, %nctaid.y;\n"
    "  mov.u32 %r102, %ctaid.z;\n"
    "  shl.b32   %r3, %r102, 4;\n"
    "  mov.u32 %r103, %nctaid.x;\n"
    "  mov.u32 %r104, %tid.x;\n"
    "  sub.s32   %r107, %r95, %r3;\n"
    "  min.u32   %r6, %r107, 16;\n"
    "  cvt.u64.u32   %rd6, %r100;\n"
    "  cvta.to.global.u64   %rd31, %rd29;\n"
    "  mul.wide.u32   %rd32, %r100, 4;\n"
    "  add.s64   %rd33, %rd31, %rd32;\n"
    "  ld.global.nc.u32   %r7, [%rd33];\n"
    "  cvta.to.global.u64   %rd34, %rd30;\n"
    "  add.s64   %rd35, %rd34, %rd32;\n"
    "  setp.gt.s32   %p1, %r7, -1;\n"
    "  setp.lt.u32   %p2, %r7, %r105;\n"
    "  and.pred    %p3, %p1, %p2;\n"
    "  ld.global.nc.u32   %r108, [%rd35];\n"
    "  setp.gt.s32   %p4, %r108, 0;\n"
    "  and.pred    %p5, %p3, %p4;\n"
    "  selp.b32   %r8, %r108, 0, %p5;\n"
    "  shl.b32   %r9, %r96, 4;\n"
    "  min.u32   %r10, %r8, %r9;\n"
    "  mul.lo.s32   %r627, %r99, %r106;\n"
    "  add.s32   %r12, %r627, %r106;\n"
    "  min.u32   %r13, %r12, %r10;\n"
    "  setp.gt.u32   %p6, %r104, 9215;\n"
    "  @%p6 bra   $L__BB1_45;\n"
    "  add.s32   %r109, %r10, -1;\n"
    "  setp.eq.s32   %p7, %r10, 0;\n"
    "  selp.b32   %r110, 0, %r109, %p7;\n"
    "  cvt.u64.u32   %rd7, %r101;\n"
    "  cvt.u64.u32   %rd36, %r95;\n"
    "  mul.lo.s64   %rd37, %rd6, %rd36;\n"
    "  cvt.u64.u32   %rd38, %r3;\n"
    "  add.s64   %rd8, %rd37, %rd38;\n"
    "  mul.wide.u32   %rd9, %r110, 32;\n"
    "  mov.u32   %r111, 9215;\n"
    "  sub.s32   %r14, %r111, %r104;\n"
    "  and.b32    %r15, %r14, 256;\n"
    "  cvt.u16.u32   %rs11, %r104;\n"
    "  mul.wide.u16   %r112, %rs11, -7281;\n"
    "  shr.u32   %r16, %r112, 25;\n"
    "  cvt.u64.u32   %rd39, %r16;\n"
    "  add.s64   %rd40, %rd8, %rd39;\n"
    "  mul.lo.s64   %rd41, %rd40, 192;\n"
    "  mad.lo.s32   %r17, %r16, -576, %r104;\n"
    "  add.s32   %r113, %r17, -512;\n"
    "  and.b32    %r18, %r113, 31;\n"
    "  shl.b32   %r114, %r113, 1;\n"
    "  and.b32    %r115, %r114, 62;\n"
    "  cvt.u64.u32   %rd42, %r115;\n"
    "  or.b64    %rd43, %rd42, %rd41;\n"
    "  shl.b64   %rd44, %rd43, 1;\n"
    "  add.s64   %rd45, %rd4, %rd44;\n"
    "  add.s64   %rd10, %rd45, 256;\n"
    "  add.s32   %r116, %r3, %r16;\n"
    "  mul.wide.u32   %rd46, %r116, %r101;\n"
    "  add.s64   %rd47, %rd46, %rd6;\n"
    "  cvt.u64.u32   %rd48, %r17;\n"
    "  shl.b64   %rd49, %rd47, 9;\n"
    "  add.s64   %rd50, %rd49, %rd48;\n"
    "  shl.b64   %rd51, %rd50, 1;\n"
    "  add.s64   %rd11, %rd1, %rd51;\n"
    "  mov.u32   %r117, _ZZ11ds_mla_attnE2qs;\n"
    "  mad.lo.s32   %r118, %r16, 2304, %r117;\n"
    "  shl.b32   %r119, %r17, 2;\n"
    "  add.s32   %r19, %r118, %r119;\n"
    "  setp.lt.u32   %p8, %r110, %r98;\n"
    "  @%p8 bra   $L__BB1_19;\n"
    "  bra.uni   $L__BB1_2;\n"
    "$L__BB1_19:\n"
    "  setp.ne.s32   %p21, %r15, 0;\n"
    "  mov.u32   %r625, %r104;\n"
    "  @%p21 bra   $L__BB1_28;\n"
    "  setp.le.u32   %p22, %r6, %r16;\n"
    "  mov.f32   %f3965, 0f00000000;\n"
    "  @%p22 bra   $L__BB1_27;\n"
    "  setp.lt.u32   %p23, %r17, 512;\n"
    "  @%p23 bra   $L__BB1_26;\n"
    "  bra.uni   $L__BB1_22;\n"
    "$L__BB1_26:\n"
    "  ld.global.nc.u16   %rs30, [%rd11];\n"
    "  cvt.u32.u16   %r176, %rs30;\n"
    "  shl.b32   %r175, %r176, 16;\n"
    "  mov.b32 %f3965, %r175;\n"
    "  bra.uni   $L__BB1_27;\n"
    "$L__BB1_2:\n"
    "  setp.ne.s32   %p9, %r15, 0;\n"
    "  mov.u32   %r622, %r104;\n"
    "  @%p9 bra   $L__BB1_8;\n"
    "  setp.le.u32   %p10, %r6, %r16;\n"
    "  mov.f32   %f3961, 0f00000000;\n"
    "  @%p10 bra   $L__BB1_7;\n"
    "  setp.lt.u32   %p11, %r17, 512;\n"
    "  @%p11 bra   $L__BB1_6;\n"
    "  bra.uni   $L__BB1_5;\n"
    "$L__BB1_6:\n"
    "  ld.global.nc.u16   %rs16, [%rd11];\n"
    "  cvt.u32.u16   %r130, %rs16;\n"
    "  shl.b32   %r129, %r130, 16;\n"
    "  mov.b32 %f3961, %r129;\n"
    "  bra.uni   $L__BB1_7;\n"
    "$L__BB1_22:\n"
    "  ld.global.nc.u16   %rs27, [%rd10];\n"
    "  cvt.u32.u16   %r170, %rs27;\n"
    "  shl.b32   %r168, %r170, 16;\n"
    "  mov.b32 %f530, %r168;\n"
    "  ld.global.nc.u16   %rs28, [%rd10+2];\n"
    "  cvt.u32.u16   %r171, %rs28;\n"
    "  shl.b32   %r169, %r171, 16;\n"
    "  mov.b32 %f531, %r169;\n"
    "  cvt.u64.u32   %rd86, %r18;\n"
    "  add.s64   %rd87, %rd9, %rd86;\n"
    "  shl.b64   %rd88, %rd87, 2;\n"
    "  add.s64   %rd89, %rd3, %rd88;\n"
    "  ld.global.nc.f32   %f12, [%rd89];\n"
    "  add.s64   %rd90, %rd2, %rd88;\n"
    "  ld.global.nc.f32   %f13, [%rd90];\n"
    "  setp.lt.u32   %p24, %r113, 32;\n"
    "  @%p24 bra   $L__BB1_24;\n"
    "  bra.uni   $L__BB1_23;\n"
    "$L__BB1_24:\n"
    "  mul.f32   %f533, %f530, %f12;\n"
    "  mul.f32   %f534, %f531, %f13;\n"
    "  sub.f32   %f3964, %f533, %f534;\n"
    "  bra.uni   $L__BB1_25;\n"
    "$L__BB1_5:\n"
    "  ld.global.nc.u16   %rs14, [%rd10];\n"
    "  cvt.u32.u16   %r126, %rs14;\n"
    "  shl.b32   %r122, %r126, 16;\n"
    "  mov.b32 %f500, %r122;\n"
    "  ld.global.nc.u16   %rs15, [%rd10+2];\n"
    "  cvt.u32.u16   %r127, %rs15;\n"
    "  shl.b32   %r123, %r127, 16;\n"
    "  mov.b32 %f501, %r123;\n"
    "  setp.lt.u32   %p12, %r113, 32;\n"
    "  mul.f32   %f504, %f501, 0f00000000;\n"
    "  sub.f32   %f505, %f500, %f504;\n"
    "  fma.rn.f32   %f506, %f500, 0f00000000, %f501;\n"
    "  selp.f32   %f502, %f505, %f506, %p12;\n"
    "  cvt.rn.bf16.f32 %rs13, %f502;\n"
    "  cvt.u32.u16   %r128, %rs13;\n"
    "  shl.b32   %r124, %r128, 16;\n"
    "  mov.b32 %f3961, %r124;\n"
    "$L__BB1_7:\n"
    "  mul.f32   %f508, %f3961, %f498;\n"
    "  st.shared.f32   [%r19], %f508;\n"
    "  add.s32   %r622, %r104, 256;\n"
    "$L__BB1_8:\n"
    "  and.b32    %r131, %r14, -256;\n"
    "  setp.eq.s32   %p13, %r131, 0;\n"
    "  @%p13 bra   $L__BB1_45;\n"
    "  cvt.u16.u32   %rs17, %r622;\n"
    "  add.s16   %rs73, %rs17, 256;\n"
    "  shl.b32   %r132, %r622, 2;\n"
    "  add.s32   %r134, %r117, %r132;\n"
    "  add.s32   %r621, %r134, 1024;\n"
    "$L__BB1_10:\n"
    "  add.s16   %rs18, %rs73, -256;\n"
    "  cvt.u32.u16   %r135, %rs18;\n"
    "  mul.wide.u32   %rd52, %r135, 954437177;\n"
    "  shr.u64   %rd53, %rd52, 39;\n"
    "  cvt.u32.u64   %r136, %rd53;\n"
    "  mul.lo.s32   %r26, %r136, -576;\n"
    "  cvt.u32.u16   %r137, %rs73;\n"
    "  mul.wide.u32   %rd54, %r137, 954437177;\n"
    "  shr.u64   %rd55, %rd54, 39;\n"
    "  cvt.u32.u64   %r138, %rd55;\n"
    "  mul.lo.s32   %r27, %r138, -576;\n"
    "  mul.wide.u16   %r139, %rs18, -7281;\n"
    "  shr.u32   %r28, %r139, 25;\n"
    "  cvt.u16.u32   %rs3, %r28;\n"
    "  add.s32   %r29, %r622, %r26;\n"
    "  setp.le.u32   %p14, %r6, %r28;\n"
    "  mov.f32   %f3963, 0f00000000;\n"
    "  mov.f32   %f3962, %f3963;\n"
    "  @%p14 bra   $L__BB1_14;\n"
    "  setp.lt.u32   %p15, %r29, 512;\n"
    "  @%p15 bra   $L__BB1_13;\n"
    "  bra.uni   $L__BB1_12;\n"
    "$L__BB1_13:\n"
    "  add.s32   %r151, %r3, %r28;\n"
    "  cvt.u64.u32   %rd63, %r151;\n"
    "  mul.lo.s64   %rd64, %rd63, %rd7;\n"
    "  add.s64   %rd65, %rd64, %rd6;\n"
    "  shl.b64   %rd66, %rd65, 9;\n"
    "  cvt.u64.u32   %rd67, %r29;\n"
    "  add.s64   %rd68, %rd66, %rd67;\n"
    "  shl.b64   %rd69, %rd68, 1;\n"
    "  add.s64   %rd70, %rd1, %rd69;\n"
    "  ld.global.nc.u16   %rs22, [%rd70];\n"
    "  cvt.u32.u16   %r152, %rs22;\n"
    "  shl.b32   %r150, %r152, 16;\n"
    "  mov.b32 %f3962, %r150;\n"
    "  bra.uni   $L__BB1_14;\n"
    "$L__BB1_12:\n"
    "  add.s32   %r144, %r29, -512;\n"
    "  cvt.u64.u16   %rd56, %rs3;\n"
    "  add.s64   %rd57, %rd8, %rd56;\n"
    "  mul.lo.s64   %rd58, %rd57, 192;\n"
    "  shl.b32   %r145, %r144, 1;\n"
    "  and.b32    %r146, %r145, 62;\n"
    "  cvt.u64.u32   %rd59, %r146;\n"
    "  or.b64    %rd60, %rd59, %rd58;\n"
    "  shl.b64   %rd61, %rd60, 1;\n"
    "  add.s64   %rd62, %rd4, %rd61;\n"
    "  ld.global.nc.u16   %rs20, [%rd62+256];\n"
    "  cvt.u32.u16   %r147, %rs20;\n"
    "  shl.b32   %r140, %r147, 16;\n"
    "  mov.b32 %f510, %r140;\n"
    "  ld.global.nc.u16   %rs21, [%rd62+258];\n"
    "  cvt.u32.u16   %r148, %rs21;\n"
    "  shl.b32   %r141, %r148, 16;\n"
    "  mov.b32 %f511, %r141;\n"
    "  setp.lt.u32   %p16, %r144, 32;\n"
    "  mul.f32   %f514, %f511, 0f00000000;\n"
    "  sub.f32   %f515, %f510, %f514;\n"
    "  fma.rn.f32   %f516, %f510, 0f00000000, %f511;\n"
    "  selp.f32   %f512, %f515, %f516, %p16;\n"
    "  cvt.rn.bf16.f32 %rs19, %f512;\n"
    "  cvt.u32.u16   %r149, %rs19;\n"
    "  shl.b32   %r142, %r149, 16;\n"
    "  mov.b32 %f3962, %r142;\n"
    "$L__BB1_14:\n"
    "  mul.f32   %f519, %f3962, %f498;\n"
    "  st.shared.f32   [%r621+-1024], %f519;\n"
    "  mul.wide.u16   %r153, %rs73, -7281;\n"
    "  shr.u32   %r31, %r153, 25;\n"
    "  cvt.u16.u32   %rs4, %r31;\n"
    "  add.s32   %r154, %r622, %r27;\n"
    "  add.s32   %r32, %r154, 256;\n"
    "  setp.le.u32   %p17, %r6, %r31;\n"
    "  @%p17 bra   $L__BB1_18;\n"
    "  setp.lt.u32   %p18, %r32, 512;\n"
    "  @%p18 bra   $L__BB1_17;\n"
    "  bra.uni   $L__BB1_16;\n"
    "$L__BB1_17:\n"
    "  add.s32   %r166, %r3, %r31;\n"
    "  cvt.u64.u32   %rd78, %r166;\n"
    "  mul.lo.s64   %rd79, %rd78, %rd7;\n"
    "  add.s64   %rd80, %rd79, %rd6;\n"
    "  shl.b64   %rd81, %rd80, 9;\n"
    "  cvt.u64.u32   %rd82, %r32;\n"
    "  add.s64   %rd83, %rd81, %rd82;\n"
    "  shl.b64   %rd84, %rd83, 1;\n"
    "  add.s64   %rd85, %rd1, %rd84;\n"
    "  ld.global.nc.u16   %rs26, [%rd85];\n"
    "  cvt.u32.u16   %r167, %rs26;\n"
    "  shl.b32   %r165, %r167, 16;\n"
    "  mov.b32 %f3963, %r165;\n"
    "  bra.uni   $L__BB1_18;\n"
    "$L__BB1_16:\n"
    "  add.s32   %r159, %r154, -256;\n"
    "  cvt.u64.u16   %rd71, %rs4;\n"
    "  add.s64   %rd72, %rd8, %rd71;\n"
    "  mul.lo.s64   %rd73, %rd72, 192;\n"
    "  shl.b32   %r160, %r159, 1;\n"
    "  and.b32    %r161, %r160, 62;\n"
    "  cvt.u64.u32   %rd74, %r161;\n"
    "  or.b64    %rd75, %rd74, %rd73;\n"
    "  shl.b64   %rd76, %rd75, 1;\n"
    "  add.s64   %rd77, %rd4, %rd76;\n"
    "  ld.global.nc.u16   %rs24, [%rd77+256];\n"
    "  cvt.u32.u16   %r162, %rs24;\n"
    "  shl.b32   %r155, %r162, 16;\n"
    "  mov.b32 %f520, %r155;\n"
    "  ld.global.nc.u16   %rs25, [%rd77+258];\n"
    "  cvt.u32.u16   %r163, %rs25;\n"
    "  shl.b32   %r156, %r163, 16;\n"
    "  mov.b32 %f521, %r156;\n"
    "  setp.lt.u32   %p19, %r159, 32;\n"
    "  mul.f32   %f524, %f521, 0f00000000;\n"
    "  sub.f32   %f525, %f520, %f524;\n"
    "  fma.rn.f32   %f526, %f520, 0f00000000, %f521;\n"
    "  selp.f32   %f522, %f525, %f526, %p19;\n"
    "  cvt.rn.bf16.f32 %rs23, %f522;\n"
    "  cvt.u32.u16   %r164, %rs23;\n"
    "  shl.b32   %r157, %r164, 16;\n"
    "  mov.b32 %f3963, %r157;\n"
    "$L__BB1_18:\n"
    "  mul.f32   %f528, %f3963, %f498;\n"
    "  add.s32   %r609, %r621, -1024;\n"
    "  st.shared.f32   [%r609+1024], %f528;\n"
    "  add.s16   %rs73, %rs73, 512;\n"
    "  add.s32   %r621, %r621, 2048;\n"
    "  add.s32   %r622, %r622, 512;\n"
    "  setp.lt.u32   %p20, %r622, 9216;\n"
    "  @%p20 bra   $L__BB1_10;\n"
    "  bra.uni   $L__BB1_45;\n"
    "$L__BB1_23:\n"
    "  mul.f32   %f532, %f530, %f13;\n"
    "  fma.rn.f32   %f3964, %f531, %f12, %f532;\n"
    "$L__BB1_25:\n"
    "  cvt.rn.bf16.f32 %rs29, %f3964;\n"
    "  cvt.u32.u16   %r174, %rs29;\n"
    "  shl.b32   %r173, %r174, 16;\n"
    "  mov.b32 %f3965, %r173;\n"
    "$L__BB1_27:\n"
    "  mul.f32   %f538, %f3965, %f498;\n"
    "  st.shared.f32   [%r19], %f538;\n"
    "  add.s32   %r625, %r104, 256;\n"
    "$L__BB1_28:\n"
    "  and.b32    %r177, %r14, -256;\n"
    "  setp.eq.s32   %p25, %r177, 0;\n"
    "  @%p25 bra   $L__BB1_45;\n"
    "  cvt.u16.u32   %rs31, %r625;\n"
    "  add.s16   %rs74, %rs31, 256;\n"
    "  shl.b32   %r178, %r625, 2;\n"
    "  add.s32   %r180, %r117, %r178;\n"
    "  add.s32   %r624, %r180, 1024;\n"
    "$L__BB1_30:\n"
    "  cvt.u32.u16   %r181, %rs74;\n"
    "  mul.wide.u32   %rd91, %r181, 954437177;\n"
    "  shr.u64   %rd92, %rd91, 39;\n"
    "  cvt.u32.u64   %r182, %rd92;\n"
    "  mul.lo.s32   %r40, %r182, -576;\n"
    "  add.s16   %rs32, %rs74, -256;\n"
    "  cvt.u32.u16   %r183, %rs32;\n"
    "  mul.wide.u32   %rd93, %r183, 954437177;\n"
    "  shr.u64   %rd94, %rd93, 39;\n"
    "  cvt.u32.u64   %r184, %rd94;\n"
    "  mul.lo.s32   %r41, %r184, -576;\n"
    "  mul.wide.u16   %r185, %rs32, -7281;\n"
    "  shr.u32   %r42, %r185, 25;\n"
    "  cvt.u16.u32   %rs8, %r42;\n"
    "  add.s32   %r43, %r625, %r41;\n"
    "  setp.le.u32   %p26, %r6, %r42;\n"
    "  add.s32   %r186, %r625, %r40;\n"
    "  add.s32   %r44, %r186, -256;\n"
    "  and.b32    %r45, %r44, 31;\n"
    "  cvt.u64.u32   %rd95, %r45;\n"
    "  add.s64   %rd96, %rd9, %rd95;\n"
    "  shl.b64   %rd97, %rd96, 2;\n"
    "  add.s64   %rd12, %rd3, %rd97;\n"
    "  add.s64   %rd13, %rd2, %rd97;\n"
    "  mov.f32   %f3969, 0f00000000;\n"
    "  mov.f32   %f3967, %f3969;\n"
    "  @%p26 bra   $L__BB1_37;\n"
    "  setp.lt.u32   %p27, %r43, 512;\n"
    "  @%p27 bra   $L__BB1_36;\n"
    "  bra.uni   $L__BB1_32;\n"
    "$L__BB1_36:\n"
    "  add.s32   %r198, %r3, %r42;\n"
    "  cvt.u64.u32   %rd105, %r198;\n"
    "  mul.lo.s64   %rd106, %rd105, %rd7;\n"
    "  add.s64   %rd107, %rd106, %rd6;\n"
    "  shl.b64   %rd108, %rd107, 9;\n"
    "  cvt.u64.u32   %rd109, %r43;\n"
    "  add.s64   %rd110, %rd108, %rd109;\n"
    "  shl.b64   %rd111, %rd110, 1;\n"
    "  add.s64   %rd112, %rd1, %rd111;\n"
    "  ld.global.nc.u16   %rs36, [%rd112];\n"
    "  cvt.u32.u16   %r199, %rs36;\n"
    "  shl.b32   %r197, %r199, 16;\n"
    "  mov.b32 %f3967, %r197;\n"
    "  bra.uni   $L__BB1_37;\n"
    "$L__BB1_32:\n"
    "  add.s32   %r190, %r43, -512;\n"
    "  cvt.u64.u16   %rd98, %rs8;\n"
    "  add.s64   %rd99, %rd8, %rd98;\n"
    "  mul.lo.s64   %rd100, %rd99, 192;\n"
    "  shl.b32   %r191, %r190, 1;\n"
    "  and.b32    %r192, %r191, 62;\n"
    "  cvt.u64.u32   %rd101, %r192;\n"
    "  or.b64    %rd102, %rd101, %rd100;\n"
    "  shl.b64   %rd103, %rd102, 1;\n"
    "  add.s64   %rd104, %rd4, %rd103;\n"
    "  ld.global.nc.u16   %rs33, [%rd104+256];\n"
    "  cvt.u32.u16   %r193, %rs33;\n"
    "  shl.b32   %r187, %r193, 16;\n"
    "  mov.b32 %f540, %r187;\n"
    "  ld.global.nc.u16   %rs34, [%rd104+258];\n"
    "  cvt.u32.u16   %r194, %rs34;\n"
    "  shl.b32   %r188, %r194, 16;\n"
    "  mov.b32 %f541, %r188;\n"
    "  ld.global.nc.f32   %f22, [%rd12];\n"
    "  ld.global.nc.f32   %f23, [%rd13];\n"
    "  setp.lt.u32   %p28, %r190, 32;\n"
    "  @%p28 bra   $L__BB1_34;\n"
    "  bra.uni   $L__BB1_33;\n"
    "$L__BB1_34:\n"
    "  mul.f32   %f543, %f540, %f22;\n"
    "  mul.f32   %f544, %f541, %f23;\n"
    "  sub.f32   %f3966, %f543, %f544;\n"
    "  bra.uni   $L__BB1_35;\n"
    "$L__BB1_33:\n"
    "  mul.f32   %f542, %f540, %f23;\n"
    "  fma.rn.f32   %f3966, %f541, %f22, %f542;\n"
    "$L__BB1_35:\n"
    "  cvt.rn.bf16.f32 %rs35, %f3966;\n"
    "  cvt.u32.u16   %r196, %rs35;\n"
    "  shl.b32   %r195, %r196, 16;\n"
    "  mov.b32 %f3967, %r195;\n"
    "$L__BB1_37:\n"
    "  mul.f32   %f549, %f3967, %f498;\n"
    "  st.shared.f32   [%r624+-1024], %f549;\n"
    "  mul.wide.u16   %r200, %rs74, -7281;\n"
    "  shr.u32   %r47, %r200, 25;\n"
    "  cvt.u16.u32   %rs9, %r47;\n"
    "  add.s32   %r48, %r186, 256;\n"
    "  setp.le.u32   %p29, %r6, %r47;\n"
    "  @%p29 bra   $L__BB1_44;\n"
    "  setp.lt.u32   %p30, %r48, 512;\n"
    "  @%p30 bra   $L__BB1_43;\n"
    "  bra.uni   $L__BB1_39;\n"
    "$L__BB1_43:\n"
    "  add.s32   %r210, %r3, %r47;\n"
    "  cvt.u64.u32   %rd120, %r210;\n"
    "  mul.lo.s64   %rd121, %rd120, %rd7;\n"
    "  add.s64   %rd122, %rd121, %rd6;\n"
    "  shl.b64   %rd123, %rd122, 9;\n"
    "  cvt.u64.u32   %rd124, %r48;\n"
    "  add.s64   %rd125, %rd123, %rd124;\n"
    "  shl.b64   %rd126, %rd125, 1;\n"
    "  add.s64   %rd127, %rd1, %rd126;\n"
    "  ld.global.nc.u16   %rs40, [%rd127];\n"
    "  cvt.u32.u16   %r211, %rs40;\n"
    "  shl.b32   %r209, %r211, 16;\n"
    "  mov.b32 %f3969, %r209;\n"
    "  bra.uni   $L__BB1_44;\n"
    "$L__BB1_39:\n"
    "  cvt.u64.u16   %rd113, %rs9;\n"
    "  add.s64   %rd114, %rd8, %rd113;\n"
    "  mul.lo.s64   %rd115, %rd114, 192;\n"
    "  shl.b32   %r204, %r45, 1;\n"
    "  cvt.u64.u32   %rd116, %r204;\n"
    "  or.b64    %rd117, %rd116, %rd115;\n"
    "  shl.b64   %rd118, %rd117, 1;\n"
    "  add.s64   %rd119, %rd4, %rd118;\n"
    "  ld.global.nc.u16   %rs37, [%rd119+256];\n"
    "  cvt.u32.u16   %r205, %rs37;\n"
    "  shl.b32   %r202, %r205, 16;\n"
    "  mov.b32 %f550, %r202;\n"
    "  ld.global.nc.u16   %rs38, [%rd119+258];\n"
    "  cvt.u32.u16   %r206, %rs38;\n"
    "  shl.b32   %r203, %r206, 16;\n"
    "  mov.b32 %f551, %r203;\n"
    "  ld.global.nc.f32   %f32, [%rd12];\n"
    "  ld.global.nc.f32   %f33, [%rd13];\n"
    "  setp.lt.u32   %p31, %r44, 32;\n"
    "  @%p31 bra   $L__BB1_41;\n"
    "  bra.uni   $L__BB1_40;\n"
    "$L__BB1_41:\n"
    "  mul.f32   %f553, %f550, %f32;\n"
    "  mul.f32   %f554, %f551, %f33;\n"
    "  sub.f32   %f3968, %f553, %f554;\n"
    "  bra.uni   $L__BB1_42;\n"
    "$L__BB1_40:\n"
    "  mul.f32   %f552, %f550, %f33;\n"
    "  fma.rn.f32   %f3968, %f551, %f32, %f552;\n"
    "$L__BB1_42:\n"
    "  cvt.rn.bf16.f32 %rs39, %f3968;\n"
    "  cvt.u32.u16   %r208, %rs39;\n"
    "  shl.b32   %r207, %r208, 16;\n"
    "  mov.b32 %f3969, %r207;\n"
    "$L__BB1_44:\n"
    "  mul.f32   %f558, %f3969, %f498;\n"
    "  add.s32   %r610, %r624, -1024;\n"
    "  st.shared.f32   [%r610+1024], %f558;\n"
    "  add.s16   %rs74, %rs74, 512;\n"
    "  add.s32   %r624, %r624, 2048;\n"
    "  add.s32   %r625, %r625, 512;\n"
    "  setp.lt.u32   %p32, %r625, 9216;\n"
    "  @%p32 bra   $L__BB1_30;\n"
    "$L__BB1_45:\n"
    "  setp.gt.u32   %p33, %r104, 15;\n"
    "  shl.b32   %r212, %r104, 2;\n"
    "  mov.u32   %r213, _ZZ11ds_mla_attnE2ms;\n"
    "  add.s32   %r51, %r213, %r212;\n"
    "  mov.u32   %r214, _ZZ11ds_mla_attnE2ls;\n"
    "  add.s32   %r52, %r214, %r212;\n"
    "  @%p33 bra   $L__BB1_47;\n"
    "  mov.u32   %r215, -8388608;\n"
    "  mov.b32 %f559, %r215;\n"
    "  st.shared.f32   [%r51], %f559;\n"
    "  mov.u32   %r216, 0;\n"
    "  st.shared.u32   [%r52], %r216;\n"
    "$L__BB1_47:\n"
    "  bar.sync 0;\n"
    "  setp.le.u32   %p34, %r13, %r627;\n"
    "  mov.f32   %f4106, 0f00000000;\n"
    "  mov.f32   %f4107, %f4106;\n"
    "  mov.f32   %f4108, %f4106;\n"
    "  mov.f32   %f4109, %f4106;\n"
    "  mov.f32   %f4110, %f4106;\n"
    "  mov.f32   %f4111, %f4106;\n"
    "  mov.f32   %f4112, %f4106;\n"
    "  mov.f32   %f4113, %f4106;\n"
    "  mov.f32   %f4114, %f4106;\n"
    "  mov.f32   %f4115, %f4106;\n"
    "  mov.f32   %f4116, %f4106;\n"
    "  mov.f32   %f4117, %f4106;\n"
    "  mov.f32   %f4118, %f4106;\n"
    "  mov.f32   %f4119, %f4106;\n"
    "  mov.f32   %f4120, %f4106;\n"
    "  mov.f32   %f4121, %f4106;\n"
    "  mov.f32   %f4122, %f4106;\n"
    "  mov.f32   %f4123, %f4106;\n"
    "  mov.f32   %f4124, %f4106;\n"
    "  mov.f32   %f4125, %f4106;\n"
    "  mov.f32   %f4126, %f4106;\n"
    "  mov.f32   %f4127, %f4106;\n"
    "  mov.f32   %f4128, %f4106;\n"
    "  mov.f32   %f4129, %f4106;\n"
    "  mov.f32   %f4130, %f4106;\n"
    "  mov.f32   %f4131, %f4106;\n"
    "  mov.f32   %f4132, %f4106;\n"
    "  mov.f32   %f4133, %f4106;\n"
    "  mov.f32   %f4134, %f4106;\n"
    "  mov.f32   %f4135, %f4106;\n"
    "  mov.f32   %f4136, %f4106;\n"
    "  mov.f32   %f4137, %f4106;\n"
    "  @%p34 bra   $L__BB1_88;\n"
    "  and.b32    %r218, %r104, 31;\n"
    "  shr.u32   %r219, %r104, 5;\n"
    "  shl.b32   %r53, %r219, 1;\n"
    "  or.b32    %r54, %r53, 1;\n"
    "  mul.wide.u32   %rd14, %r7, %r96;\n"
    "  shl.b32   %r220, %r219, 3;\n"
    "  mov.u32   %r221, _ZZ11ds_mla_attnE2sl;\n"
    "  add.s32   %r55, %r221, %r220;\n"
    "  and.b32    %r56, %r104, 4;\n"
    "  shr.u32   %r222, %r104, 4;\n"
    "  shl.b32   %r223, %r222, 6;\n"
    "  mov.u32   %r224, _ZZ11ds_mla_attnE2ps;\n"
    "  add.s32   %r225, %r224, %r223;\n"
    "  and.b32    %r227, %r212, 60;\n"
    "  add.s32   %r57, %r225, %r227;\n"
    "  shr.u32   %r58, %r218, 1;\n"
    "  shl.b32   %r228, %r58, 6;\n"
    "  add.s32   %r229, %r224, %r228;\n"
    "  add.s32   %r59, %r229, %r220;\n"
    "  shl.b32   %r230, %r222, 2;\n"
    "  add.s32   %r60, %r213, %r230;\n"
    "  cvt.u64.u32   %rd15, %r104;\n"
    "  min.u32   %r232, %r12, %r8;\n"
    "  min.u32   %r233, %r232, %r9;\n"
    "  not.b32   %r234, %r233;\n"
    "  add.s32   %r61, %r627, %r234;\n"
    "  cvt.u64.u32   %rd16, %r218;\n"
    "  shl.b32   %r235, %r104, 3;\n"
    "  and.b32    %r236, %r235, 248;\n"
    "  mov.u32   %r237, _ZZ11ds_mla_attnE2qs;\n"
    "  add.s32   %r62, %r237, %r236;\n"
    "  mov.u32   %r626, 0;\n"
    "  mov.f32   %f4106, 0f00000000;\n"
    "  cvta.to.global.u64   %rd130, %rd20;\n"
    "  cvt.u64.u32   %rd136, %r97;\n"
    "$L__BB1_49:\n"
    "  add.s32   %r238, %r61, %r626;\n"
    "  max.u32   %r65, %r238, -17;\n"
    "  not.b32   %r66, %r65;\n"
    "  @%p33 bra   $L__BB1_54;\n"
    "  setp.ge.u32   %p36, %r104, %r66;\n"
    "  mov.u32   %r628, -1;\n"
    "  @%p36 bra   $L__BB1_53;\n"
    "  add.s32   %r67, %r627, %r104;\n"
    "  shr.u32   %r241, %r67, 4;\n"
    "  cvt.u64.u32   %rd128, %r241;\n"
    "  add.s64   %rd129, %rd14, %rd128;\n"
    "  shl.b64   %rd131, %rd129, 2;\n"
    "  add.s64   %rd132, %rd130, %rd131;\n"
    "  ld.global.nc.u32   %r68, [%rd132];\n"
    "  setp.lt.s32   %p37, %r68, 0;\n"
    "  @%p37 bra   $L__BB1_53;\n"
    "  mul.wide.u32   %rd133, %r68, 16;\n"
    "  and.b32    %r242, %r67, 15;\n"
    "  cvt.u64.u32   %rd134, %r242;\n"
    "  or.b64    %rd135, %rd133, %rd134;\n"
    "  setp.lt.u64   %p38, %rd135, %rd136;\n"
    "  cvt.u32.u64   %r243, %rd135;\n"
    "  selp.b32   %r628, %r243, -1, %p38;\n"
    "$L__BB1_53:\n"
    "  add.s32   %r246, %r221, %r212;\n"
    "  st.shared.u32   [%r246], %r628;\n"
    "$L__BB1_54:\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p39, %r53, %r66;\n"
    "  mov.u32   %r629, -1;\n"
    "  @%p39 bra   $L__BB1_56;\n"
    "  ld.shared.u32   %r629, [%r55];\n"
    "$L__BB1_56:\n"
    "  setp.lt.s32   %p40, %r629, 0;\n"
    "  @%p40 bra   $L__BB1_58;\n"
    "  max.s32   %r266, %r629, 0;\n"
    "  mul.wide.u32   %rd137, %r266, 1152;\n"
    "  add.s64   %rd138, %rd5, %rd137;\n"
    "  shl.b64   %rd139, %rd16, 2;\n"
    "  add.s64   %rd140, %rd138, %rd139;\n"
    "  ld.global.nc.u32   %r267, [%rd140];\n"
    "  shl.b32   %r248, %r267, 16;\n"
    "  mov.b32 %f4019, %r248;\n"
    "  and.b32    %r249, %r267, -65536;\n"
    "  mov.b32 %f4018, %r249;\n"
    "  ld.global.nc.u32   %r268, [%rd140+128];\n"
    "  shl.b32   %r250, %r268, 16;\n"
    "  mov.b32 %f4017, %r250;\n"
    "  and.b32    %r251, %r268, -65536;\n"
    "  mov.b32 %f4016, %r251;\n"
    "  ld.global.nc.u32   %r269, [%rd140+256];\n"
    "  shl.b32   %r252, %r269, 16;\n"
    "  mov.b32 %f4015, %r252;\n"
    "  and.b32    %r253, %r269, -65536;\n"
    "  mov.b32 %f4014, %r253;\n"
    "  ld.global.nc.u32   %r270, [%rd140+384];\n"
    "  shl.b32   %r254, %r270, 16;\n"
    "  mov.b32 %f4013, %r254;\n"
    "  and.b32    %r255, %r270, -65536;\n"
    "  mov.b32 %f4012, %r255;\n"
    "  ld.global.nc.u32   %r271, [%rd140+512];\n"
    "  shl.b32   %r256, %r271, 16;\n"
    "  mov.b32 %f4011, %r256;\n"
    "  and.b32    %r257, %r271, -65536;\n"
    "  mov.b32 %f4010, %r257;\n"
    "  ld.global.nc.u32   %r272, [%rd140+640];\n"
    "  shl.b32   %r258, %r272, 16;\n"
    "  mov.b32 %f4009, %r258;\n"
    "  and.b32    %r259, %r272, -65536;\n"
    "  mov.b32 %f4008, %r259;\n"
    "  ld.global.nc.u32   %r273, [%rd140+768];\n"
    "  shl.b32   %r260, %r273, 16;\n"
    "  mov.b32 %f4007, %r260;\n"
    "  and.b32    %r261, %r273, -65536;\n"
    "  mov.b32 %f4006, %r261;\n"
    "  ld.global.nc.u32   %r274, [%rd140+896];\n"
    "  shl.b32   %r262, %r274, 16;\n"
    "  mov.b32 %f4005, %r262;\n"
    "  and.b32    %r263, %r274, -65536;\n"
    "  mov.b32 %f4004, %r263;\n"
    "  ld.global.nc.u32   %r275, [%rd140+1024];\n"
    "  shl.b32   %r264, %r275, 16;\n"
    "  mov.b32 %f4003, %r264;\n"
    "  and.b32    %r265, %r275, -65536;\n"
    "  mov.b32 %f4002, %r265;\n"
    "  bra.uni   $L__BB1_59;\n"
    "$L__BB1_58:\n"
    "  mov.u32   %r293, 0;\n"
    "  mov.b32 %f4019, %r293;\n"
    "  mov.b32 %f4018, %r293;\n"
    "  mov.b32 %f4017, %r293;\n"
    "  mov.b32 %f4016, %r293;\n"
    "  mov.b32 %f4015, %r293;\n"
    "  mov.b32 %f4014, %r293;\n"
    "  mov.b32 %f4013, %r293;\n"
    "  mov.b32 %f4012, %r293;\n"
    "  mov.b32 %f4011, %r293;\n"
    "  mov.b32 %f4010, %r293;\n"
    "  mov.b32 %f4009, %r293;\n"
    "  mov.b32 %f4008, %r293;\n"
    "  mov.b32 %f4007, %r293;\n"
    "  mov.b32 %f4006, %r293;\n"
    "  mov.b32 %f4005, %r293;\n"
    "  mov.b32 %f4004, %r293;\n"
    "  mov.b32 %f4003, %r293;\n"
    "  mov.b32 %f4002, %r293;\n"
    "$L__BB1_59:\n"
    "  setp.ge.u32   %p41, %r54, %r66;\n"
    "  mov.u32   %r630, -1;\n"
    "  @%p41 bra   $L__BB1_61;\n"
    "  ld.shared.u32   %r630, [%r55+4];\n"
    "$L__BB1_61:\n"
    "  setp.lt.s32   %p42, %r630, 0;\n"
    "  @%p42 bra   $L__BB1_63;\n"
    "  max.s32   %r313, %r630, 0;\n"
    "  mul.wide.u32   %rd141, %r313, 1152;\n"
    "  add.s64   %rd142, %rd5, %rd141;\n"
    "  shl.b64   %rd143, %rd16, 2;\n"
    "  add.s64   %rd144, %rd142, %rd143;\n"
    "  ld.global.nc.u32   %r314, [%rd144];\n"
    "  shl.b32   %r295, %r314, 16;\n"
    "  mov.b32 %f4037, %r295;\n"
    "  and.b32    %r296, %r314, -65536;\n"
    "  mov.b32 %f4036, %r296;\n"
    "  ld.global.nc.u32   %r315, [%rd144+128];\n"
    "  shl.b32   %r297, %r315, 16;\n"
    "  mov.b32 %f4035, %r297;\n"
    "  and.b32    %r298, %r315, -65536;\n"
    "  mov.b32 %f4034, %r298;\n"
    "  ld.global.nc.u32   %r316, [%rd144+256];\n"
    "  shl.b32   %r299, %r316, 16;\n"
    "  mov.b32 %f4033, %r299;\n"
    "  and.b32    %r300, %r316, -65536;\n"
    "  mov.b32 %f4032, %r300;\n"
    "  ld.global.nc.u32   %r317, [%rd144+384];\n"
    "  shl.b32   %r301, %r317, 16;\n"
    "  mov.b32 %f4031, %r301;\n"
    "  and.b32    %r302, %r317, -65536;\n"
    "  mov.b32 %f4030, %r302;\n"
    "  ld.global.nc.u32   %r318, [%rd144+512];\n"
    "  shl.b32   %r303, %r318, 16;\n"
    "  mov.b32 %f4029, %r303;\n"
    "  and.b32    %r304, %r318, -65536;\n"
    "  mov.b32 %f4028, %r304;\n"
    "  ld.global.nc.u32   %r319, [%rd144+640];\n"
    "  shl.b32   %r305, %r319, 16;\n"
    "  mov.b32 %f4027, %r305;\n"
    "  and.b32    %r306, %r319, -65536;\n"
    "  mov.b32 %f4026, %r306;\n"
    "  ld.global.nc.u32   %r320, [%rd144+768];\n"
    "  shl.b32   %r307, %r320, 16;\n"
    "  mov.b32 %f4025, %r307;\n"
    "  and.b32    %r308, %r320, -65536;\n"
    "  mov.b32 %f4024, %r308;\n"
    "  ld.global.nc.u32   %r321, [%rd144+896];\n"
    "  shl.b32   %r309, %r321, 16;\n"
    "  mov.b32 %f4023, %r309;\n"
    "  and.b32    %r310, %r321, -65536;\n"
    "  mov.b32 %f4022, %r310;\n"
    "  ld.global.nc.u32   %r322, [%rd144+1024];\n"
    "  shl.b32   %r311, %r322, 16;\n"
    "  mov.b32 %f4021, %r311;\n"
    "  and.b32    %r312, %r322, -65536;\n"
    "  mov.b32 %f4020, %r312;\n"
    "  bra.uni   $L__BB1_64;\n"
    "$L__BB1_63:\n"
    "  mov.u32   %r340, 0;\n"
    "  mov.b32 %f4037, %r340;\n"
    "  mov.b32 %f4036, %r340;\n"
    "  mov.b32 %f4035, %r340;\n"
    "  mov.b32 %f4034, %r340;\n"
    "  mov.b32 %f4033, %r340;\n"
    "  mov.b32 %f4032, %r340;\n"
    "  mov.b32 %f4031, %r340;\n"
    "  mov.b32 %f4030, %r340;\n"
    "  mov.b32 %f4029, %r340;\n"
    "  mov.b32 %f4028, %r340;\n"
    "  mov.b32 %f4027, %r340;\n"
    "  mov.b32 %f4026, %r340;\n"
    "  mov.b32 %f4025, %r340;\n"
    "  mov.b32 %f4024, %r340;\n"
    "  mov.b32 %f4023, %r340;\n"
    "  mov.b32 %f4022, %r340;\n"
    "  mov.b32 %f4021, %r340;\n"
    "  mov.b32 %f4020, %r340;\n"
    "$L__BB1_64:\n"
    "  mov.u32   %r499, 1;\n"
    "  and.b32    %r501, %r104, 1;\n"
    "  setp.eq.b32   %p43, %r501, 1;\n"
    "  mov.pred   %p44, 0;\n"
    "  xor.pred    %p45, %p43, %p44;\n"
    "  mov.u32   %r494, 2;\n"
    "  shr.u32   %r502, %r104, 1;\n"
    "  and.b32    %r503, %r502, 1;\n"
    "  setp.eq.b32   %p46, %r503, 1;\n"
    "  and.b32    %r504, %r104, 8;\n"
    "  mov.u32   %r479, 8;\n"
    "  setp.eq.s32   %p47, %r504, 0;\n"
    "  and.b32    %r505, %r104, 16;\n"
    "  mov.u32   %r459, 16;\n"
    "  setp.eq.s32   %p48, %r505, 0;\n"
    "  ld.shared.v2.f32   {%f3064, %f3065}, [%r62];\n"
    "  mov.f32   %f2867, 0f00000000;\n"
    "  fma.rn.f32 %f696, %f3064, %f4019, %f2867;\n"
    "  fma.rn.f32 %f700, %f3065, %f4018, %f696;\n"
    "  fma.rn.f32 %f704, %f3064, %f4037, %f2867;\n"
    "  fma.rn.f32 %f708, %f3065, %f4036, %f704;\n"
    "  ld.shared.v2.f32   {%f3066, %f3067}, [%r62+256];\n"
    "  fma.rn.f32 %f712, %f3066, %f4017, %f700;\n"
    "  fma.rn.f32 %f716, %f3067, %f4016, %f712;\n"
    "  fma.rn.f32 %f720, %f3066, %f4035, %f708;\n"
    "  fma.rn.f32 %f724, %f3067, %f4034, %f720;\n"
    "  ld.shared.v2.f32   {%f3068, %f3069}, [%r62+512];\n"
    "  fma.rn.f32 %f728, %f3068, %f4015, %f716;\n"
    "  fma.rn.f32 %f732, %f3069, %f4014, %f728;\n"
    "  fma.rn.f32 %f736, %f3068, %f4033, %f724;\n"
    "  fma.rn.f32 %f740, %f3069, %f4032, %f736;\n"
    "  ld.shared.v2.f32   {%f3070, %f3071}, [%r62+768];\n"
    "  fma.rn.f32 %f744, %f3070, %f4013, %f732;\n"
    "  fma.rn.f32 %f748, %f3071, %f4012, %f744;\n"
    "  fma.rn.f32 %f752, %f3070, %f4031, %f740;\n"
    "  fma.rn.f32 %f756, %f3071, %f4030, %f752;\n"
    "  ld.shared.v2.f32   {%f3072, %f3073}, [%r62+1024];\n"
    "  fma.rn.f32 %f760, %f3072, %f4011, %f748;\n"
    "  fma.rn.f32 %f764, %f3073, %f4010, %f760;\n"
    "  fma.rn.f32 %f768, %f3072, %f4029, %f756;\n"
    "  fma.rn.f32 %f772, %f3073, %f4028, %f768;\n"
    "  ld.shared.v2.f32   {%f3074, %f3075}, [%r62+1280];\n"
    "  fma.rn.f32 %f776, %f3074, %f4009, %f764;\n"
    "  fma.rn.f32 %f780, %f3075, %f4008, %f776;\n"
    "  fma.rn.f32 %f784, %f3074, %f4027, %f772;\n"
    "  fma.rn.f32 %f788, %f3075, %f4026, %f784;\n"
    "  ld.shared.v2.f32   {%f3076, %f3077}, [%r62+1536];\n"
    "  fma.rn.f32 %f792, %f3076, %f4007, %f780;\n"
    "  fma.rn.f32 %f796, %f3077, %f4006, %f792;\n"
    "  fma.rn.f32 %f800, %f3076, %f4025, %f788;\n"
    "  fma.rn.f32 %f804, %f3077, %f4024, %f800;\n"
    "  ld.shared.v2.f32   {%f3078, %f3079}, [%r62+1792];\n"
    "  fma.rn.f32 %f808, %f3078, %f4005, %f796;\n"
    "  fma.rn.f32 %f812, %f3079, %f4004, %f808;\n"
    "  fma.rn.f32 %f816, %f3078, %f4023, %f804;\n"
    "  fma.rn.f32 %f820, %f3079, %f4022, %f816;\n"
    "  ld.shared.v2.f32   {%f3080, %f3081}, [%r62+2048];\n"
    "  fma.rn.f32 %f824, %f3080, %f4003, %f812;\n"
    "  fma.rn.f32 %f828, %f3081, %f4002, %f824;\n"
    "  fma.rn.f32 %f832, %f3080, %f4021, %f820;\n"
    "  fma.rn.f32 %f836, %f3081, %f4020, %f832;\n"
    "  ld.shared.v2.f32   {%f3082, %f3083}, [%r62+2304];\n"
    "  fma.rn.f32 %f840, %f3082, %f4019, %f2867;\n"
    "  fma.rn.f32 %f844, %f3083, %f4018, %f840;\n"
    "  fma.rn.f32 %f848, %f3082, %f4037, %f2867;\n"
    "  fma.rn.f32 %f852, %f3083, %f4036, %f848;\n"
    "  ld.shared.v2.f32   {%f3084, %f3085}, [%r62+2560];\n"
    "  fma.rn.f32 %f856, %f3084, %f4017, %f844;\n"
    "  fma.rn.f32 %f860, %f3085, %f4016, %f856;\n"
    "  fma.rn.f32 %f864, %f3084, %f4035, %f852;\n"
    "  fma.rn.f32 %f868, %f3085, %f4034, %f864;\n"
    "  ld.shared.v2.f32   {%f3086, %f3087}, [%r62+2816];\n"
    "  fma.rn.f32 %f872, %f3086, %f4015, %f860;\n"
    "  fma.rn.f32 %f876, %f3087, %f4014, %f872;\n"
    "  fma.rn.f32 %f880, %f3086, %f4033, %f868;\n"
    "  fma.rn.f32 %f884, %f3087, %f4032, %f880;\n"
    "  ld.shared.v2.f32   {%f3088, %f3089}, [%r62+3072];\n"
    "  fma.rn.f32 %f888, %f3088, %f4013, %f876;\n"
    "  fma.rn.f32 %f892, %f3089, %f4012, %f888;\n"
    "  fma.rn.f32 %f896, %f3088, %f4031, %f884;\n"
    "  fma.rn.f32 %f900, %f3089, %f4030, %f896;\n"
    "  ld.shared.v2.f32   {%f3090, %f3091}, [%r62+3328];\n"
    "  fma.rn.f32 %f904, %f3090, %f4011, %f892;\n"
    "  fma.rn.f32 %f908, %f3091, %f4010, %f904;\n"
    "  fma.rn.f32 %f912, %f3090, %f4029, %f900;\n"
    "  fma.rn.f32 %f916, %f3091, %f4028, %f912;\n"
    "  ld.shared.v2.f32   {%f3092, %f3093}, [%r62+3584];\n"
    "  fma.rn.f32 %f920, %f3092, %f4009, %f908;\n"
    "  fma.rn.f32 %f924, %f3093, %f4008, %f920;\n"
    "  fma.rn.f32 %f928, %f3092, %f4027, %f916;\n"
    "  fma.rn.f32 %f932, %f3093, %f4026, %f928;\n"
    "  ld.shared.v2.f32   {%f3094, %f3095}, [%r62+3840];\n"
    "  fma.rn.f32 %f936, %f3094, %f4007, %f924;\n"
    "  fma.rn.f32 %f940, %f3095, %f4006, %f936;\n"
    "  fma.rn.f32 %f944, %f3094, %f4025, %f932;\n"
    "  fma.rn.f32 %f948, %f3095, %f4024, %f944;\n"
    "  ld.shared.v2.f32   {%f3096, %f3097}, [%r62+4096];\n"
    "  fma.rn.f32 %f952, %f3096, %f4005, %f940;\n"
    "  fma.rn.f32 %f956, %f3097, %f4004, %f952;\n"
    "  fma.rn.f32 %f960, %f3096, %f4023, %f948;\n"
    "  fma.rn.f32 %f964, %f3097, %f4022, %f960;\n"
    "  ld.shared.v2.f32   {%f3098, %f3099}, [%r62+4352];\n"
    "  fma.rn.f32 %f968, %f3098, %f4003, %f956;\n"
    "  fma.rn.f32 %f972, %f3099, %f4002, %f968;\n"
    "  fma.rn.f32 %f976, %f3098, %f4021, %f964;\n"
    "  fma.rn.f32 %f980, %f3099, %f4020, %f976;\n"
    "  ld.shared.v2.f32   {%f3100, %f3101}, [%r62+4608];\n"
    "  fma.rn.f32 %f984, %f3100, %f4019, %f2867;\n"
    "  fma.rn.f32 %f988, %f3101, %f4018, %f984;\n"
    "  fma.rn.f32 %f992, %f3100, %f4037, %f2867;\n"
    "  fma.rn.f32 %f996, %f3101, %f4036, %f992;\n"
    "  ld.shared.v2.f32   {%f3102, %f3103}, [%r62+4864];\n"
    "  fma.rn.f32 %f1000, %f3102, %f4017, %f988;\n"
    "  fma.rn.f32 %f1004, %f3103, %f4016, %f1000;\n"
    "  fma.rn.f32 %f1008, %f3102, %f4035, %f996;\n"
    "  fma.rn.f32 %f1012, %f3103, %f4034, %f1008;\n"
    "  ld.shared.v2.f32   {%f3104, %f3105}, [%r62+5120];\n"
    "  fma.rn.f32 %f1016, %f3104, %f4015, %f1004;\n"
    "  fma.rn.f32 %f1020, %f3105, %f4014, %f1016;\n"
    "  fma.rn.f32 %f1024, %f3104, %f4033, %f1012;\n"
    "  fma.rn.f32 %f1028, %f3105, %f4032, %f1024;\n"
    "  ld.shared.v2.f32   {%f3106, %f3107}, [%r62+5376];\n"
    "  fma.rn.f32 %f1032, %f3106, %f4013, %f1020;\n"
    "  fma.rn.f32 %f1036, %f3107, %f4012, %f1032;\n"
    "  fma.rn.f32 %f1040, %f3106, %f4031, %f1028;\n"
    "  fma.rn.f32 %f1044, %f3107, %f4030, %f1040;\n"
    "  ld.shared.v2.f32   {%f3108, %f3109}, [%r62+5632];\n"
    "  fma.rn.f32 %f1048, %f3108, %f4011, %f1036;\n"
    "  fma.rn.f32 %f1052, %f3109, %f4010, %f1048;\n"
    "  fma.rn.f32 %f1056, %f3108, %f4029, %f1044;\n"
    "  fma.rn.f32 %f1060, %f3109, %f4028, %f1056;\n"
    "  ld.shared.v2.f32   {%f3110, %f3111}, [%r62+5888];\n"
    "  fma.rn.f32 %f1064, %f3110, %f4009, %f1052;\n"
    "  fma.rn.f32 %f1068, %f3111, %f4008, %f1064;\n"
    "  fma.rn.f32 %f1072, %f3110, %f4027, %f1060;\n"
    "  fma.rn.f32 %f1076, %f3111, %f4026, %f1072;\n"
    "  ld.shared.v2.f32   {%f3112, %f3113}, [%r62+6144];\n"
    "  fma.rn.f32 %f1080, %f3112, %f4007, %f1068;\n"
    "  fma.rn.f32 %f1084, %f3113, %f4006, %f1080;\n"
    "  fma.rn.f32 %f1088, %f3112, %f4025, %f1076;\n"
    "  fma.rn.f32 %f1092, %f3113, %f4024, %f1088;\n"
    "  ld.shared.v2.f32   {%f3114, %f3115}, [%r62+6400];\n"
    "  fma.rn.f32 %f1096, %f3114, %f4005, %f1084;\n"
    "  fma.rn.f32 %f1100, %f3115, %f4004, %f1096;\n"
    "  fma.rn.f32 %f1104, %f3114, %f4023, %f1092;\n"
    "  fma.rn.f32 %f1108, %f3115, %f4022, %f1104;\n"
    "  ld.shared.v2.f32   {%f3116, %f3117}, [%r62+6656];\n"
    "  fma.rn.f32 %f1112, %f3116, %f4003, %f1100;\n"
    "  fma.rn.f32 %f1116, %f3117, %f4002, %f1112;\n"
    "  fma.rn.f32 %f1120, %f3116, %f4021, %f1108;\n"
    "  fma.rn.f32 %f1124, %f3117, %f4020, %f1120;\n"
    "  ld.shared.v2.f32   {%f3118, %f3119}, [%r62+6912];\n"
    "  fma.rn.f32 %f1128, %f3118, %f4019, %f2867;\n"
    "  fma.rn.f32 %f1132, %f3119, %f4018, %f1128;\n"
    "  fma.rn.f32 %f1136, %f3118, %f4037, %f2867;\n"
    "  fma.rn.f32 %f1140, %f3119, %f4036, %f1136;\n"
    "  ld.shared.v2.f32   {%f3120, %f3121}, [%r62+7168];\n"
    "  fma.rn.f32 %f1144, %f3120, %f4017, %f1132;\n"
    "  fma.rn.f32 %f1148, %f3121, %f4016, %f1144;\n"
    "  fma.rn.f32 %f1152, %f3120, %f4035, %f1140;\n"
    "  fma.rn.f32 %f1156, %f3121, %f4034, %f1152;\n"
    "  ld.shared.v2.f32   {%f3122, %f3123}, [%r62+7424];\n"
    "  fma.rn.f32 %f1160, %f3122, %f4015, %f1148;\n"
    "  fma.rn.f32 %f1164, %f3123, %f4014, %f1160;\n"
    "  fma.rn.f32 %f1168, %f3122, %f4033, %f1156;\n"
    "  fma.rn.f32 %f1172, %f3123, %f4032, %f1168;\n"
    "  ld.shared.v2.f32   {%f3124, %f3125}, [%r62+7680];\n"
    "  fma.rn.f32 %f1176, %f3124, %f4013, %f1164;\n"
    "  fma.rn.f32 %f1180, %f3125, %f4012, %f1176;\n"
    "  fma.rn.f32 %f1184, %f3124, %f4031, %f1172;\n"
    "  fma.rn.f32 %f1188, %f3125, %f4030, %f1184;\n"
    "  ld.shared.v2.f32   {%f3126, %f3127}, [%r62+7936];\n"
    "  fma.rn.f32 %f1192, %f3126, %f4011, %f1180;\n"
    "  fma.rn.f32 %f1196, %f3127, %f4010, %f1192;\n"
    "  fma.rn.f32 %f1200, %f3126, %f4029, %f1188;\n"
    "  fma.rn.f32 %f1204, %f3127, %f4028, %f1200;\n"
    "  ld.shared.v2.f32   {%f3128, %f3129}, [%r62+8192];\n"
    "  fma.rn.f32 %f1208, %f3128, %f4009, %f1196;\n"
    "  fma.rn.f32 %f1212, %f3129, %f4008, %f1208;\n"
    "  fma.rn.f32 %f1216, %f3128, %f4027, %f1204;\n"
    "  fma.rn.f32 %f1220, %f3129, %f4026, %f1216;\n"
    "  ld.shared.v2.f32   {%f3130, %f3131}, [%r62+8448];\n"
    "  fma.rn.f32 %f1224, %f3130, %f4007, %f1212;\n"
    "  fma.rn.f32 %f1228, %f3131, %f4006, %f1224;\n"
    "  fma.rn.f32 %f1232, %f3130, %f4025, %f1220;\n"
    "  fma.rn.f32 %f1236, %f3131, %f4024, %f1232;\n"
    "  ld.shared.v2.f32   {%f3132, %f3133}, [%r62+8704];\n"
    "  fma.rn.f32 %f1240, %f3132, %f4005, %f1228;\n"
    "  fma.rn.f32 %f1244, %f3133, %f4004, %f1240;\n"
    "  fma.rn.f32 %f1248, %f3132, %f4023, %f1236;\n"
    "  fma.rn.f32 %f1252, %f3133, %f4022, %f1248;\n"
    "  ld.shared.v2.f32   {%f3134, %f3135}, [%r62+8960];\n"
    "  fma.rn.f32 %f1256, %f3134, %f4003, %f1244;\n"
    "  fma.rn.f32 %f1260, %f3135, %f4002, %f1256;\n"
    "  fma.rn.f32 %f1264, %f3134, %f4021, %f1252;\n"
    "  fma.rn.f32 %f1268, %f3135, %f4020, %f1264;\n"
    "  ld.shared.v2.f32   {%f3136, %f3137}, [%r62+9216];\n"
    "  fma.rn.f32 %f1272, %f3136, %f4019, %f2867;\n"
    "  fma.rn.f32 %f1276, %f3137, %f4018, %f1272;\n"
    "  fma.rn.f32 %f1280, %f3136, %f4037, %f2867;\n"
    "  fma.rn.f32 %f1284, %f3137, %f4036, %f1280;\n"
    "  ld.shared.v2.f32   {%f3138, %f3139}, [%r62+9472];\n"
    "  fma.rn.f32 %f1288, %f3138, %f4017, %f1276;\n"
    "  fma.rn.f32 %f1292, %f3139, %f4016, %f1288;\n"
    "  fma.rn.f32 %f1296, %f3138, %f4035, %f1284;\n"
    "  fma.rn.f32 %f1300, %f3139, %f4034, %f1296;\n"
    "  ld.shared.v2.f32   {%f3140, %f3141}, [%r62+9728];\n"
    "  fma.rn.f32 %f1304, %f3140, %f4015, %f1292;\n"
    "  fma.rn.f32 %f1308, %f3141, %f4014, %f1304;\n"
    "  fma.rn.f32 %f1312, %f3140, %f4033, %f1300;\n"
    "  fma.rn.f32 %f1316, %f3141, %f4032, %f1312;\n"
    "  ld.shared.v2.f32   {%f3142, %f3143}, [%r62+9984];\n"
    "  fma.rn.f32 %f1320, %f3142, %f4013, %f1308;\n"
    "  fma.rn.f32 %f1324, %f3143, %f4012, %f1320;\n"
    "  fma.rn.f32 %f1328, %f3142, %f4031, %f1316;\n"
    "  fma.rn.f32 %f1332, %f3143, %f4030, %f1328;\n"
    "  ld.shared.v2.f32   {%f3144, %f3145}, [%r62+10240];\n"
    "  fma.rn.f32 %f1336, %f3144, %f4011, %f1324;\n"
    "  fma.rn.f32 %f1340, %f3145, %f4010, %f1336;\n"
    "  fma.rn.f32 %f1344, %f3144, %f4029, %f1332;\n"
    "  fma.rn.f32 %f1348, %f3145, %f4028, %f1344;\n"
    "  ld.shared.v2.f32   {%f3146, %f3147}, [%r62+10496];\n"
    "  fma.rn.f32 %f1352, %f3146, %f4009, %f1340;\n"
    "  fma.rn.f32 %f1356, %f3147, %f4008, %f1352;\n"
    "  fma.rn.f32 %f1360, %f3146, %f4027, %f1348;\n"
    "  fma.rn.f32 %f1364, %f3147, %f4026, %f1360;\n"
    "  ld.shared.v2.f32   {%f3148, %f3149}, [%r62+10752];\n"
    "  fma.rn.f32 %f1368, %f3148, %f4007, %f1356;\n"
    "  fma.rn.f32 %f1372, %f3149, %f4006, %f1368;\n"
    "  fma.rn.f32 %f1376, %f3148, %f4025, %f1364;\n"
    "  fma.rn.f32 %f1380, %f3149, %f4024, %f1376;\n"
    "  ld.shared.v2.f32   {%f3150, %f3151}, [%r62+11008];\n"
    "  fma.rn.f32 %f1384, %f3150, %f4005, %f1372;\n"
    "  fma.rn.f32 %f1388, %f3151, %f4004, %f1384;\n"
    "  fma.rn.f32 %f1392, %f3150, %f4023, %f1380;\n"
    "  fma.rn.f32 %f1396, %f3151, %f4022, %f1392;\n"
    "  ld.shared.v2.f32   {%f3152, %f3153}, [%r62+11264];\n"
    "  fma.rn.f32 %f1400, %f3152, %f4003, %f1388;\n"
    "  fma.rn.f32 %f1404, %f3153, %f4002, %f1400;\n"
    "  fma.rn.f32 %f1408, %f3152, %f4021, %f1396;\n"
    "  fma.rn.f32 %f1412, %f3153, %f4020, %f1408;\n"
    "  ld.shared.v2.f32   {%f3154, %f3155}, [%r62+11520];\n"
    "  fma.rn.f32 %f1416, %f3154, %f4019, %f2867;\n"
    "  fma.rn.f32 %f1420, %f3155, %f4018, %f1416;\n"
    "  fma.rn.f32 %f1424, %f3154, %f4037, %f2867;\n"
    "  fma.rn.f32 %f1428, %f3155, %f4036, %f1424;\n"
    "  ld.shared.v2.f32   {%f3156, %f3157}, [%r62+11776];\n"
    "  fma.rn.f32 %f1432, %f3156, %f4017, %f1420;\n"
    "  fma.rn.f32 %f1436, %f3157, %f4016, %f1432;\n"
    "  fma.rn.f32 %f1440, %f3156, %f4035, %f1428;\n"
    "  fma.rn.f32 %f1444, %f3157, %f4034, %f1440;\n"
    "  ld.shared.v2.f32   {%f3158, %f3159}, [%r62+12032];\n"
    "  fma.rn.f32 %f1448, %f3158, %f4015, %f1436;\n"
    "  fma.rn.f32 %f1452, %f3159, %f4014, %f1448;\n"
    "  fma.rn.f32 %f1456, %f3158, %f4033, %f1444;\n"
    "  fma.rn.f32 %f1460, %f3159, %f4032, %f1456;\n"
    "  ld.shared.v2.f32   {%f3160, %f3161}, [%r62+12288];\n"
    "  fma.rn.f32 %f1464, %f3160, %f4013, %f1452;\n"
    "  fma.rn.f32 %f1468, %f3161, %f4012, %f1464;\n"
    "  fma.rn.f32 %f1472, %f3160, %f4031, %f1460;\n"
    "  fma.rn.f32 %f1476, %f3161, %f4030, %f1472;\n"
    "  ld.shared.v2.f32   {%f3162, %f3163}, [%r62+12544];\n"
    "  fma.rn.f32 %f1480, %f3162, %f4011, %f1468;\n"
    "  fma.rn.f32 %f1484, %f3163, %f4010, %f1480;\n"
    "  fma.rn.f32 %f1488, %f3162, %f4029, %f1476;\n"
    "  fma.rn.f32 %f1492, %f3163, %f4028, %f1488;\n"
    "  ld.shared.v2.f32   {%f3164, %f3165}, [%r62+12800];\n"
    "  fma.rn.f32 %f1496, %f3164, %f4009, %f1484;\n"
    "  fma.rn.f32 %f1500, %f3165, %f4008, %f1496;\n"
    "  fma.rn.f32 %f1504, %f3164, %f4027, %f1492;\n"
    "  fma.rn.f32 %f1508, %f3165, %f4026, %f1504;\n"
    "  ld.shared.v2.f32   {%f3166, %f3167}, [%r62+13056];\n"
    "  fma.rn.f32 %f1512, %f3166, %f4007, %f1500;\n"
    "  fma.rn.f32 %f1516, %f3167, %f4006, %f1512;\n"
    "  fma.rn.f32 %f1520, %f3166, %f4025, %f1508;\n"
    "  fma.rn.f32 %f1524, %f3167, %f4024, %f1520;\n"
    "  ld.shared.v2.f32   {%f3168, %f3169}, [%r62+13312];\n"
    "  fma.rn.f32 %f1528, %f3168, %f4005, %f1516;\n"
    "  fma.rn.f32 %f1532, %f3169, %f4004, %f1528;\n"
    "  fma.rn.f32 %f1536, %f3168, %f4023, %f1524;\n"
    "  fma.rn.f32 %f1540, %f3169, %f4022, %f1536;\n"
    "  ld.shared.v2.f32   {%f3170, %f3171}, [%r62+13568];\n"
    "  fma.rn.f32 %f1544, %f3170, %f4003, %f1532;\n"
    "  fma.rn.f32 %f1548, %f3171, %f4002, %f1544;\n"
    "  fma.rn.f32 %f1552, %f3170, %f4021, %f1540;\n"
    "  fma.rn.f32 %f1556, %f3171, %f4020, %f1552;\n"
    "  ld.shared.v2.f32   {%f3172, %f3173}, [%r62+13824];\n"
    "  fma.rn.f32 %f1560, %f3172, %f4019, %f2867;\n"
    "  fma.rn.f32 %f1564, %f3173, %f4018, %f1560;\n"
    "  fma.rn.f32 %f1568, %f3172, %f4037, %f2867;\n"
    "  fma.rn.f32 %f1572, %f3173, %f4036, %f1568;\n"
    "  ld.shared.v2.f32   {%f3174, %f3175}, [%r62+14080];\n"
    "  fma.rn.f32 %f1576, %f3174, %f4017, %f1564;\n"
    "  fma.rn.f32 %f1580, %f3175, %f4016, %f1576;\n"
    "  fma.rn.f32 %f1584, %f3174, %f4035, %f1572;\n"
    "  fma.rn.f32 %f1588, %f3175, %f4034, %f1584;\n"
    "  ld.shared.v2.f32   {%f3176, %f3177}, [%r62+14336];\n"
    "  fma.rn.f32 %f1592, %f3176, %f4015, %f1580;\n"
    "  fma.rn.f32 %f1596, %f3177, %f4014, %f1592;\n"
    "  fma.rn.f32 %f1600, %f3176, %f4033, %f1588;\n"
    "  fma.rn.f32 %f1604, %f3177, %f4032, %f1600;\n"
    "  ld.shared.v2.f32   {%f3178, %f3179}, [%r62+14592];\n"
    "  fma.rn.f32 %f1608, %f3178, %f4013, %f1596;\n"
    "  fma.rn.f32 %f1612, %f3179, %f4012, %f1608;\n"
    "  fma.rn.f32 %f1616, %f3178, %f4031, %f1604;\n"
    "  fma.rn.f32 %f1620, %f3179, %f4030, %f1616;\n"
    "  ld.shared.v2.f32   {%f3180, %f3181}, [%r62+14848];\n"
    "  fma.rn.f32 %f1624, %f3180, %f4011, %f1612;\n"
    "  fma.rn.f32 %f1628, %f3181, %f4010, %f1624;\n"
    "  fma.rn.f32 %f1632, %f3180, %f4029, %f1620;\n"
    "  fma.rn.f32 %f1636, %f3181, %f4028, %f1632;\n"
    "  ld.shared.v2.f32   {%f3182, %f3183}, [%r62+15104];\n"
    "  fma.rn.f32 %f1640, %f3182, %f4009, %f1628;\n"
    "  fma.rn.f32 %f1644, %f3183, %f4008, %f1640;\n"
    "  fma.rn.f32 %f1648, %f3182, %f4027, %f1636;\n"
    "  fma.rn.f32 %f1652, %f3183, %f4026, %f1648;\n"
    "  ld.shared.v2.f32   {%f3184, %f3185}, [%r62+15360];\n"
    "  fma.rn.f32 %f1656, %f3184, %f4007, %f1644;\n"
    "  fma.rn.f32 %f1660, %f3185, %f4006, %f1656;\n"
    "  fma.rn.f32 %f1664, %f3184, %f4025, %f1652;\n"
    "  fma.rn.f32 %f1668, %f3185, %f4024, %f1664;\n"
    "  ld.shared.v2.f32   {%f3186, %f3187}, [%r62+15616];\n"
    "  fma.rn.f32 %f1672, %f3186, %f4005, %f1660;\n"
    "  fma.rn.f32 %f1676, %f3187, %f4004, %f1672;\n"
    "  fma.rn.f32 %f1680, %f3186, %f4023, %f1668;\n"
    "  fma.rn.f32 %f1684, %f3187, %f4022, %f1680;\n"
    "  ld.shared.v2.f32   {%f3188, %f3189}, [%r62+15872];\n"
    "  fma.rn.f32 %f1688, %f3188, %f4003, %f1676;\n"
    "  fma.rn.f32 %f1692, %f3189, %f4002, %f1688;\n"
    "  fma.rn.f32 %f1696, %f3188, %f4021, %f1684;\n"
    "  fma.rn.f32 %f1700, %f3189, %f4020, %f1696;\n"
    "  ld.shared.v2.f32   {%f3190, %f3191}, [%r62+16128];\n"
    "  fma.rn.f32 %f1704, %f3190, %f4019, %f2867;\n"
    "  fma.rn.f32 %f1708, %f3191, %f4018, %f1704;\n"
    "  fma.rn.f32 %f1712, %f3190, %f4037, %f2867;\n"
    "  fma.rn.f32 %f1716, %f3191, %f4036, %f1712;\n"
    "  ld.shared.v2.f32   {%f3192, %f3193}, [%r62+16384];\n"
    "  fma.rn.f32 %f1720, %f3192, %f4017, %f1708;\n"
    "  fma.rn.f32 %f1724, %f3193, %f4016, %f1720;\n"
    "  fma.rn.f32 %f1728, %f3192, %f4035, %f1716;\n"
    "  fma.rn.f32 %f1732, %f3193, %f4034, %f1728;\n"
    "  ld.shared.v2.f32   {%f3194, %f3195}, [%r62+16640];\n"
    "  fma.rn.f32 %f1736, %f3194, %f4015, %f1724;\n"
    "  fma.rn.f32 %f1740, %f3195, %f4014, %f1736;\n"
    "  fma.rn.f32 %f1744, %f3194, %f4033, %f1732;\n"
    "  fma.rn.f32 %f1748, %f3195, %f4032, %f1744;\n"
    "  ld.shared.v2.f32   {%f3196, %f3197}, [%r62+16896];\n"
    "  fma.rn.f32 %f1752, %f3196, %f4013, %f1740;\n"
    "  fma.rn.f32 %f1756, %f3197, %f4012, %f1752;\n"
    "  fma.rn.f32 %f1760, %f3196, %f4031, %f1748;\n"
    "  fma.rn.f32 %f1764, %f3197, %f4030, %f1760;\n"
    "  ld.shared.v2.f32   {%f3198, %f3199}, [%r62+17152];\n"
    "  fma.rn.f32 %f1768, %f3198, %f4011, %f1756;\n"
    "  fma.rn.f32 %f1772, %f3199, %f4010, %f1768;\n"
    "  fma.rn.f32 %f1776, %f3198, %f4029, %f1764;\n"
    "  fma.rn.f32 %f1780, %f3199, %f4028, %f1776;\n"
    "  ld.shared.v2.f32   {%f3200, %f3201}, [%r62+17408];\n"
    "  fma.rn.f32 %f1784, %f3200, %f4009, %f1772;\n"
    "  fma.rn.f32 %f1788, %f3201, %f4008, %f1784;\n"
    "  fma.rn.f32 %f1792, %f3200, %f4027, %f1780;\n"
    "  fma.rn.f32 %f1796, %f3201, %f4026, %f1792;\n"
    "  ld.shared.v2.f32   {%f3202, %f3203}, [%r62+17664];\n"
    "  fma.rn.f32 %f1800, %f3202, %f4007, %f1788;\n"
    "  fma.rn.f32 %f1804, %f3203, %f4006, %f1800;\n"
    "  fma.rn.f32 %f1808, %f3202, %f4025, %f1796;\n"
    "  fma.rn.f32 %f1812, %f3203, %f4024, %f1808;\n"
    "  ld.shared.v2.f32   {%f3204, %f3205}, [%r62+17920];\n"
    "  fma.rn.f32 %f1816, %f3204, %f4005, %f1804;\n"
    "  fma.rn.f32 %f1820, %f3205, %f4004, %f1816;\n"
    "  fma.rn.f32 %f1824, %f3204, %f4023, %f1812;\n"
    "  fma.rn.f32 %f1828, %f3205, %f4022, %f1824;\n"
    "  ld.shared.v2.f32   {%f3206, %f3207}, [%r62+18176];\n"
    "  fma.rn.f32 %f1832, %f3206, %f4003, %f1820;\n"
    "  fma.rn.f32 %f1836, %f3207, %f4002, %f1832;\n"
    "  fma.rn.f32 %f1840, %f3206, %f4021, %f1828;\n"
    "  fma.rn.f32 %f1844, %f3207, %f4020, %f1840;\n"
    "  ld.shared.v2.f32   {%f3208, %f3209}, [%r62+18432];\n"
    "  fma.rn.f32 %f1848, %f3208, %f4019, %f2867;\n"
    "  fma.rn.f32 %f1852, %f3209, %f4018, %f1848;\n"
    "  fma.rn.f32 %f1856, %f3208, %f4037, %f2867;\n"
    "  fma.rn.f32 %f1860, %f3209, %f4036, %f1856;\n"
    "  ld.shared.v2.f32   {%f3210, %f3211}, [%r62+18688];\n"
    "  fma.rn.f32 %f1864, %f3210, %f4017, %f1852;\n"
    "  fma.rn.f32 %f1868, %f3211, %f4016, %f1864;\n"
    "  fma.rn.f32 %f1872, %f3210, %f4035, %f1860;\n"
    "  fma.rn.f32 %f1876, %f3211, %f4034, %f1872;\n"
    "  ld.shared.v2.f32   {%f3212, %f3213}, [%r62+18944];\n"
    "  fma.rn.f32 %f1880, %f3212, %f4015, %f1868;\n"
    "  fma.rn.f32 %f1884, %f3213, %f4014, %f1880;\n"
    "  fma.rn.f32 %f1888, %f3212, %f4033, %f1876;\n"
    "  fma.rn.f32 %f1892, %f3213, %f4032, %f1888;\n"
    "  ld.shared.v2.f32   {%f3214, %f3215}, [%r62+19200];\n"
    "  fma.rn.f32 %f1896, %f3214, %f4013, %f1884;\n"
    "  fma.rn.f32 %f1900, %f3215, %f4012, %f1896;\n"
    "  fma.rn.f32 %f1904, %f3214, %f4031, %f1892;\n"
    "  fma.rn.f32 %f1908, %f3215, %f4030, %f1904;\n"
    "  ld.shared.v2.f32   {%f3216, %f3217}, [%r62+19456];\n"
    "  fma.rn.f32 %f1912, %f3216, %f4011, %f1900;\n"
    "  fma.rn.f32 %f1916, %f3217, %f4010, %f1912;\n"
    "  fma.rn.f32 %f1920, %f3216, %f4029, %f1908;\n"
    "  fma.rn.f32 %f1924, %f3217, %f4028, %f1920;\n"
    "  ld.shared.v2.f32   {%f3218, %f3219}, [%r62+19712];\n"
    "  fma.rn.f32 %f1928, %f3218, %f4009, %f1916;\n"
    "  fma.rn.f32 %f1932, %f3219, %f4008, %f1928;\n"
    "  fma.rn.f32 %f1936, %f3218, %f4027, %f1924;\n"
    "  fma.rn.f32 %f1940, %f3219, %f4026, %f1936;\n"
    "  ld.shared.v2.f32   {%f3220, %f3221}, [%r62+19968];\n"
    "  fma.rn.f32 %f1944, %f3220, %f4007, %f1932;\n"
    "  fma.rn.f32 %f1948, %f3221, %f4006, %f1944;\n"
    "  fma.rn.f32 %f1952, %f3220, %f4025, %f1940;\n"
    "  fma.rn.f32 %f1956, %f3221, %f4024, %f1952;\n"
    "  ld.shared.v2.f32   {%f3222, %f3223}, [%r62+20224];\n"
    "  fma.rn.f32 %f1960, %f3222, %f4005, %f1948;\n"
    "  fma.rn.f32 %f1964, %f3223, %f4004, %f1960;\n"
    "  fma.rn.f32 %f1968, %f3222, %f4023, %f1956;\n"
    "  fma.rn.f32 %f1972, %f3223, %f4022, %f1968;\n"
    "  ld.shared.v2.f32   {%f3224, %f3225}, [%r62+20480];\n"
    "  fma.rn.f32 %f1976, %f3224, %f4003, %f1964;\n"
    "  fma.rn.f32 %f1980, %f3225, %f4002, %f1976;\n"
    "  fma.rn.f32 %f1984, %f3224, %f4021, %f1972;\n"
    "  fma.rn.f32 %f1988, %f3225, %f4020, %f1984;\n"
    "  ld.shared.v2.f32   {%f3226, %f3227}, [%r62+20736];\n"
    "  fma.rn.f32 %f1992, %f3226, %f4019, %f2867;\n"
    "  fma.rn.f32 %f1996, %f3227, %f4018, %f1992;\n"
    "  fma.rn.f32 %f2000, %f3226, %f4037, %f2867;\n"
    "  fma.rn.f32 %f2004, %f3227, %f4036, %f2000;\n"
    "  ld.shared.v2.f32   {%f3228, %f3229}, [%r62+20992];\n"
    "  fma.rn.f32 %f2008, %f3228, %f4017, %f1996;\n"
    "  fma.rn.f32 %f2012, %f3229, %f4016, %f2008;\n"
    "  fma.rn.f32 %f2016, %f3228, %f4035, %f2004;\n"
    "  fma.rn.f32 %f2020, %f3229, %f4034, %f2016;\n"
    "  ld.shared.v2.f32   {%f3230, %f3231}, [%r62+21248];\n"
    "  fma.rn.f32 %f2024, %f3230, %f4015, %f2012;\n"
    "  fma.rn.f32 %f2028, %f3231, %f4014, %f2024;\n"
    "  fma.rn.f32 %f2032, %f3230, %f4033, %f2020;\n"
    "  fma.rn.f32 %f2036, %f3231, %f4032, %f2032;\n"
    "  ld.shared.v2.f32   {%f3232, %f3233}, [%r62+21504];\n"
    "  fma.rn.f32 %f2040, %f3232, %f4013, %f2028;\n"
    "  fma.rn.f32 %f2044, %f3233, %f4012, %f2040;\n"
    "  fma.rn.f32 %f2048, %f3232, %f4031, %f2036;\n"
    "  fma.rn.f32 %f2052, %f3233, %f4030, %f2048;\n"
    "  ld.shared.v2.f32   {%f3234, %f3235}, [%r62+21760];\n"
    "  fma.rn.f32 %f2056, %f3234, %f4011, %f2044;\n"
    "  fma.rn.f32 %f2060, %f3235, %f4010, %f2056;\n"
    "  fma.rn.f32 %f2064, %f3234, %f4029, %f2052;\n"
    "  fma.rn.f32 %f2068, %f3235, %f4028, %f2064;\n"
    "  ld.shared.v2.f32   {%f3236, %f3237}, [%r62+22016];\n"
    "  fma.rn.f32 %f2072, %f3236, %f4009, %f2060;\n"
    "  fma.rn.f32 %f2076, %f3237, %f4008, %f2072;\n"
    "  fma.rn.f32 %f2080, %f3236, %f4027, %f2068;\n"
    "  fma.rn.f32 %f2084, %f3237, %f4026, %f2080;\n"
    "  ld.shared.v2.f32   {%f3238, %f3239}, [%r62+22272];\n"
    "  fma.rn.f32 %f2088, %f3238, %f4007, %f2076;\n"
    "  fma.rn.f32 %f2092, %f3239, %f4006, %f2088;\n"
    "  fma.rn.f32 %f2096, %f3238, %f4025, %f2084;\n"
    "  fma.rn.f32 %f2100, %f3239, %f4024, %f2096;\n"
    "  ld.shared.v2.f32   {%f3240, %f3241}, [%r62+22528];\n"
    "  fma.rn.f32 %f2104, %f3240, %f4005, %f2092;\n"
    "  fma.rn.f32 %f2108, %f3241, %f4004, %f2104;\n"
    "  fma.rn.f32 %f2112, %f3240, %f4023, %f2100;\n"
    "  fma.rn.f32 %f2116, %f3241, %f4022, %f2112;\n"
    "  ld.shared.v2.f32   {%f3242, %f3243}, [%r62+22784];\n"
    "  fma.rn.f32 %f2120, %f3242, %f4003, %f2108;\n"
    "  fma.rn.f32 %f2124, %f3243, %f4002, %f2120;\n"
    "  fma.rn.f32 %f2128, %f3242, %f4021, %f2116;\n"
    "  fma.rn.f32 %f2132, %f3243, %f4020, %f2128;\n"
    "  ld.shared.v2.f32   {%f3244, %f3245}, [%r62+23040];\n"
    "  fma.rn.f32 %f2136, %f3244, %f4019, %f2867;\n"
    "  fma.rn.f32 %f2140, %f3245, %f4018, %f2136;\n"
    "  fma.rn.f32 %f2144, %f3244, %f4037, %f2867;\n"
    "  fma.rn.f32 %f2148, %f3245, %f4036, %f2144;\n"
    "  ld.shared.v2.f32   {%f3246, %f3247}, [%r62+23296];\n"
    "  fma.rn.f32 %f2152, %f3246, %f4017, %f2140;\n"
    "  fma.rn.f32 %f2156, %f3247, %f4016, %f2152;\n"
    "  fma.rn.f32 %f2160, %f3246, %f4035, %f2148;\n"
    "  fma.rn.f32 %f2164, %f3247, %f4034, %f2160;\n"
    "  ld.shared.v2.f32   {%f3248, %f3249}, [%r62+23552];\n"
    "  fma.rn.f32 %f2168, %f3248, %f4015, %f2156;\n"
    "  fma.rn.f32 %f2172, %f3249, %f4014, %f2168;\n"
    "  fma.rn.f32 %f2176, %f3248, %f4033, %f2164;\n"
    "  fma.rn.f32 %f2180, %f3249, %f4032, %f2176;\n"
    "  ld.shared.v2.f32   {%f3250, %f3251}, [%r62+23808];\n"
    "  fma.rn.f32 %f2184, %f3250, %f4013, %f2172;\n"
    "  fma.rn.f32 %f2188, %f3251, %f4012, %f2184;\n"
    "  fma.rn.f32 %f2192, %f3250, %f4031, %f2180;\n"
    "  fma.rn.f32 %f2196, %f3251, %f4030, %f2192;\n"
    "  ld.shared.v2.f32   {%f3252, %f3253}, [%r62+24064];\n"
    "  fma.rn.f32 %f2200, %f3252, %f4011, %f2188;\n"
    "  fma.rn.f32 %f2204, %f3253, %f4010, %f2200;\n"
    "  fma.rn.f32 %f2208, %f3252, %f4029, %f2196;\n"
    "  fma.rn.f32 %f2212, %f3253, %f4028, %f2208;\n"
    "  ld.shared.v2.f32   {%f3254, %f3255}, [%r62+24320];\n"
    "  fma.rn.f32 %f2216, %f3254, %f4009, %f2204;\n"
    "  fma.rn.f32 %f2220, %f3255, %f4008, %f2216;\n"
    "  fma.rn.f32 %f2224, %f3254, %f4027, %f2212;\n"
    "  fma.rn.f32 %f2228, %f3255, %f4026, %f2224;\n"
    "  ld.shared.v2.f32   {%f3256, %f3257}, [%r62+24576];\n"
    "  fma.rn.f32 %f2232, %f3256, %f4007, %f2220;\n"
    "  fma.rn.f32 %f2236, %f3257, %f4006, %f2232;\n"
    "  fma.rn.f32 %f2240, %f3256, %f4025, %f2228;\n"
    "  fma.rn.f32 %f2244, %f3257, %f4024, %f2240;\n"
    "  ld.shared.v2.f32   {%f3258, %f3259}, [%r62+24832];\n"
    "  fma.rn.f32 %f2248, %f3258, %f4005, %f2236;\n"
    "  fma.rn.f32 %f2252, %f3259, %f4004, %f2248;\n"
    "  fma.rn.f32 %f2256, %f3258, %f4023, %f2244;\n"
    "  fma.rn.f32 %f2260, %f3259, %f4022, %f2256;\n"
    "  ld.shared.v2.f32   {%f3260, %f3261}, [%r62+25088];\n"
    "  fma.rn.f32 %f2264, %f3260, %f4003, %f2252;\n"
    "  fma.rn.f32 %f2268, %f3261, %f4002, %f2264;\n"
    "  fma.rn.f32 %f2272, %f3260, %f4021, %f2260;\n"
    "  fma.rn.f32 %f2276, %f3261, %f4020, %f2272;\n"
    "  ld.shared.v2.f32   {%f3262, %f3263}, [%r62+25344];\n"
    "  fma.rn.f32 %f2280, %f3262, %f4019, %f2867;\n"
    "  fma.rn.f32 %f2284, %f3263, %f4018, %f2280;\n"
    "  fma.rn.f32 %f2288, %f3262, %f4037, %f2867;\n"
    "  fma.rn.f32 %f2292, %f3263, %f4036, %f2288;\n"
    "  ld.shared.v2.f32   {%f3264, %f3265}, [%r62+25600];\n"
    "  fma.rn.f32 %f2296, %f3264, %f4017, %f2284;\n"
    "  fma.rn.f32 %f2300, %f3265, %f4016, %f2296;\n"
    "  fma.rn.f32 %f2304, %f3264, %f4035, %f2292;\n"
    "  fma.rn.f32 %f2308, %f3265, %f4034, %f2304;\n"
    "  ld.shared.v2.f32   {%f3266, %f3267}, [%r62+25856];\n"
    "  fma.rn.f32 %f2312, %f3266, %f4015, %f2300;\n"
    "  fma.rn.f32 %f2316, %f3267, %f4014, %f2312;\n"
    "  fma.rn.f32 %f2320, %f3266, %f4033, %f2308;\n"
    "  fma.rn.f32 %f2324, %f3267, %f4032, %f2320;\n"
    "  ld.shared.v2.f32   {%f3268, %f3269}, [%r62+26112];\n"
    "  fma.rn.f32 %f2328, %f3268, %f4013, %f2316;\n"
    "  fma.rn.f32 %f2332, %f3269, %f4012, %f2328;\n"
    "  fma.rn.f32 %f2336, %f3268, %f4031, %f2324;\n"
    "  fma.rn.f32 %f2340, %f3269, %f4030, %f2336;\n"
    "  ld.shared.v2.f32   {%f3270, %f3271}, [%r62+26368];\n"
    "  fma.rn.f32 %f2344, %f3270, %f4011, %f2332;\n"
    "  fma.rn.f32 %f2348, %f3271, %f4010, %f2344;\n"
    "  fma.rn.f32 %f2352, %f3270, %f4029, %f2340;\n"
    "  fma.rn.f32 %f2356, %f3271, %f4028, %f2352;\n"
    "  ld.shared.v2.f32   {%f3272, %f3273}, [%r62+26624];\n"
    "  fma.rn.f32 %f2360, %f3272, %f4009, %f2348;\n"
    "  fma.rn.f32 %f2364, %f3273, %f4008, %f2360;\n"
    "  fma.rn.f32 %f2368, %f3272, %f4027, %f2356;\n"
    "  fma.rn.f32 %f2372, %f3273, %f4026, %f2368;\n"
    "  ld.shared.v2.f32   {%f3274, %f3275}, [%r62+26880];\n"
    "  fma.rn.f32 %f2376, %f3274, %f4007, %f2364;\n"
    "  fma.rn.f32 %f2380, %f3275, %f4006, %f2376;\n"
    "  fma.rn.f32 %f2384, %f3274, %f4025, %f2372;\n"
    "  fma.rn.f32 %f2388, %f3275, %f4024, %f2384;\n"
    "  ld.shared.v2.f32   {%f3276, %f3277}, [%r62+27136];\n"
    "  fma.rn.f32 %f2392, %f3276, %f4005, %f2380;\n"
    "  fma.rn.f32 %f2396, %f3277, %f4004, %f2392;\n"
    "  fma.rn.f32 %f2400, %f3276, %f4023, %f2388;\n"
    "  fma.rn.f32 %f2404, %f3277, %f4022, %f2400;\n"
    "  ld.shared.v2.f32   {%f3278, %f3279}, [%r62+27392];\n"
    "  fma.rn.f32 %f2408, %f3278, %f4003, %f2396;\n"
    "  fma.rn.f32 %f2412, %f3279, %f4002, %f2408;\n"
    "  fma.rn.f32 %f2416, %f3278, %f4021, %f2404;\n"
    "  fma.rn.f32 %f2420, %f3279, %f4020, %f2416;\n"
    "  ld.shared.v2.f32   {%f3280, %f3281}, [%r62+27648];\n"
    "  fma.rn.f32 %f2424, %f3280, %f4019, %f2867;\n"
    "  fma.rn.f32 %f2428, %f3281, %f4018, %f2424;\n"
    "  fma.rn.f32 %f2432, %f3280, %f4037, %f2867;\n"
    "  fma.rn.f32 %f2436, %f3281, %f4036, %f2432;\n"
    "  ld.shared.v2.f32   {%f3282, %f3283}, [%r62+27904];\n"
    "  fma.rn.f32 %f2440, %f3282, %f4017, %f2428;\n"
    "  fma.rn.f32 %f2444, %f3283, %f4016, %f2440;\n"
    "  fma.rn.f32 %f2448, %f3282, %f4035, %f2436;\n"
    "  fma.rn.f32 %f2452, %f3283, %f4034, %f2448;\n"
    "  ld.shared.v2.f32   {%f3284, %f3285}, [%r62+28160];\n"
    "  fma.rn.f32 %f2456, %f3284, %f4015, %f2444;\n"
    "  fma.rn.f32 %f2460, %f3285, %f4014, %f2456;\n"
    "  fma.rn.f32 %f2464, %f3284, %f4033, %f2452;\n"
    "  fma.rn.f32 %f2468, %f3285, %f4032, %f2464;\n"
    "  ld.shared.v2.f32   {%f3286, %f3287}, [%r62+28416];\n"
    "  fma.rn.f32 %f2472, %f3286, %f4013, %f2460;\n"
    "  fma.rn.f32 %f2476, %f3287, %f4012, %f2472;\n"
    "  fma.rn.f32 %f2480, %f3286, %f4031, %f2468;\n"
    "  fma.rn.f32 %f2484, %f3287, %f4030, %f2480;\n"
    "  ld.shared.v2.f32   {%f3288, %f3289}, [%r62+28672];\n"
    "  fma.rn.f32 %f2488, %f3288, %f4011, %f2476;\n"
    "  fma.rn.f32 %f2492, %f3289, %f4010, %f2488;\n"
    "  fma.rn.f32 %f2496, %f3288, %f4029, %f2484;\n"
    "  fma.rn.f32 %f2500, %f3289, %f4028, %f2496;\n"
    "  ld.shared.v2.f32   {%f3290, %f3291}, [%r62+28928];\n"
    "  fma.rn.f32 %f2504, %f3290, %f4009, %f2492;\n"
    "  fma.rn.f32 %f2508, %f3291, %f4008, %f2504;\n"
    "  fma.rn.f32 %f2512, %f3290, %f4027, %f2500;\n"
    "  fma.rn.f32 %f2516, %f3291, %f4026, %f2512;\n"
    "  ld.shared.v2.f32   {%f3292, %f3293}, [%r62+29184];\n"
    "  fma.rn.f32 %f2520, %f3292, %f4007, %f2508;\n"
    "  fma.rn.f32 %f2524, %f3293, %f4006, %f2520;\n"
    "  fma.rn.f32 %f2528, %f3292, %f4025, %f2516;\n"
    "  fma.rn.f32 %f2532, %f3293, %f4024, %f2528;\n"
    "  ld.shared.v2.f32   {%f3294, %f3295}, [%r62+29440];\n"
    "  fma.rn.f32 %f2536, %f3294, %f4005, %f2524;\n"
    "  fma.rn.f32 %f2540, %f3295, %f4004, %f2536;\n"
    "  fma.rn.f32 %f2544, %f3294, %f4023, %f2532;\n"
    "  fma.rn.f32 %f2548, %f3295, %f4022, %f2544;\n"
    "  ld.shared.v2.f32   {%f3296, %f3297}, [%r62+29696];\n"
    "  fma.rn.f32 %f2552, %f3296, %f4003, %f2540;\n"
    "  fma.rn.f32 %f2556, %f3297, %f4002, %f2552;\n"
    "  fma.rn.f32 %f2560, %f3296, %f4021, %f2548;\n"
    "  fma.rn.f32 %f2564, %f3297, %f4020, %f2560;\n"
    "  ld.shared.v2.f32   {%f3298, %f3299}, [%r62+29952];\n"
    "  fma.rn.f32 %f2568, %f3298, %f4019, %f2867;\n"
    "  fma.rn.f32 %f2572, %f3299, %f4018, %f2568;\n"
    "  fma.rn.f32 %f2576, %f3298, %f4037, %f2867;\n"
    "  fma.rn.f32 %f2580, %f3299, %f4036, %f2576;\n"
    "  ld.shared.v2.f32   {%f3300, %f3301}, [%r62+30208];\n"
    "  fma.rn.f32 %f2584, %f3300, %f4017, %f2572;\n"
    "  fma.rn.f32 %f2588, %f3301, %f4016, %f2584;\n"
    "  fma.rn.f32 %f2592, %f3300, %f4035, %f2580;\n"
    "  fma.rn.f32 %f2596, %f3301, %f4034, %f2592;\n"
    "  ld.shared.v2.f32   {%f3302, %f3303}, [%r62+30464];\n"
    "  fma.rn.f32 %f2600, %f3302, %f4015, %f2588;\n"
    "  fma.rn.f32 %f2604, %f3303, %f4014, %f2600;\n"
    "  fma.rn.f32 %f2608, %f3302, %f4033, %f2596;\n"
    "  fma.rn.f32 %f2612, %f3303, %f4032, %f2608;\n"
    "  ld.shared.v2.f32   {%f3304, %f3305}, [%r62+30720];\n"
    "  fma.rn.f32 %f2616, %f3304, %f4013, %f2604;\n"
    "  fma.rn.f32 %f2620, %f3305, %f4012, %f2616;\n"
    "  fma.rn.f32 %f2624, %f3304, %f4031, %f2612;\n"
    "  fma.rn.f32 %f2628, %f3305, %f4030, %f2624;\n"
    "  ld.shared.v2.f32   {%f3306, %f3307}, [%r62+30976];\n"
    "  fma.rn.f32 %f2632, %f3306, %f4011, %f2620;\n"
    "  fma.rn.f32 %f2636, %f3307, %f4010, %f2632;\n"
    "  fma.rn.f32 %f2640, %f3306, %f4029, %f2628;\n"
    "  fma.rn.f32 %f2644, %f3307, %f4028, %f2640;\n"
    "  ld.shared.v2.f32   {%f3308, %f3309}, [%r62+31232];\n"
    "  fma.rn.f32 %f2648, %f3308, %f4009, %f2636;\n"
    "  fma.rn.f32 %f2652, %f3309, %f4008, %f2648;\n"
    "  fma.rn.f32 %f2656, %f3308, %f4027, %f2644;\n"
    "  fma.rn.f32 %f2660, %f3309, %f4026, %f2656;\n"
    "  ld.shared.v2.f32   {%f3310, %f3311}, [%r62+31488];\n"
    "  fma.rn.f32 %f2664, %f3310, %f4007, %f2652;\n"
    "  fma.rn.f32 %f2668, %f3311, %f4006, %f2664;\n"
    "  fma.rn.f32 %f2672, %f3310, %f4025, %f2660;\n"
    "  fma.rn.f32 %f2676, %f3311, %f4024, %f2672;\n"
    "  ld.shared.v2.f32   {%f3312, %f3313}, [%r62+31744];\n"
    "  fma.rn.f32 %f2680, %f3312, %f4005, %f2668;\n"
    "  fma.rn.f32 %f2684, %f3313, %f4004, %f2680;\n"
    "  fma.rn.f32 %f2688, %f3312, %f4023, %f2676;\n"
    "  fma.rn.f32 %f2692, %f3313, %f4022, %f2688;\n"
    "  ld.shared.v2.f32   {%f3314, %f3315}, [%r62+32000];\n"
    "  fma.rn.f32 %f2696, %f3314, %f4003, %f2684;\n"
    "  fma.rn.f32 %f2700, %f3315, %f4002, %f2696;\n"
    "  fma.rn.f32 %f2704, %f3314, %f4021, %f2692;\n"
    "  fma.rn.f32 %f2708, %f3315, %f4020, %f2704;\n"
    "  ld.shared.v2.f32   {%f3316, %f3317}, [%r62+32256];\n"
    "  fma.rn.f32 %f2712, %f3316, %f4019, %f2867;\n"
    "  fma.rn.f32 %f2716, %f3317, %f4018, %f2712;\n"
    "  fma.rn.f32 %f2720, %f3316, %f4037, %f2867;\n"
    "  fma.rn.f32 %f2724, %f3317, %f4036, %f2720;\n"
    "  ld.shared.v2.f32   {%f3318, %f3319}, [%r62+32512];\n"
    "  fma.rn.f32 %f2728, %f3318, %f4017, %f2716;\n"
    "  fma.rn.f32 %f2732, %f3319, %f4016, %f2728;\n"
    "  fma.rn.f32 %f2736, %f3318, %f4035, %f2724;\n"
    "  fma.rn.f32 %f2740, %f3319, %f4034, %f2736;\n"
    "  ld.shared.v2.f32   {%f3320, %f3321}, [%r62+32768];\n"
    "  fma.rn.f32 %f2744, %f3320, %f4015, %f2732;\n"
    "  fma.rn.f32 %f2748, %f3321, %f4014, %f2744;\n"
    "  fma.rn.f32 %f2752, %f3320, %f4033, %f2740;\n"
    "  fma.rn.f32 %f2756, %f3321, %f4032, %f2752;\n"
    "  ld.shared.v2.f32   {%f3322, %f3323}, [%r62+33024];\n"
    "  fma.rn.f32 %f2760, %f3322, %f4013, %f2748;\n"
    "  fma.rn.f32 %f2764, %f3323, %f4012, %f2760;\n"
    "  fma.rn.f32 %f2768, %f3322, %f4031, %f2756;\n"
    "  fma.rn.f32 %f2772, %f3323, %f4030, %f2768;\n"
    "  ld.shared.v2.f32   {%f3324, %f3325}, [%r62+33280];\n"
    "  fma.rn.f32 %f2776, %f3324, %f4011, %f2764;\n"
    "  fma.rn.f32 %f2780, %f3325, %f4010, %f2776;\n"
    "  fma.rn.f32 %f2784, %f3324, %f4029, %f2772;\n"
    "  fma.rn.f32 %f2788, %f3325, %f4028, %f2784;\n"
    "  ld.shared.v2.f32   {%f3326, %f3327}, [%r62+33536];\n"
    "  fma.rn.f32 %f2792, %f3326, %f4009, %f2780;\n"
    "  fma.rn.f32 %f2796, %f3327, %f4008, %f2792;\n"
    "  fma.rn.f32 %f2800, %f3326, %f4027, %f2788;\n"
    "  fma.rn.f32 %f2804, %f3327, %f4026, %f2800;\n"
    "  ld.shared.v2.f32   {%f3328, %f3329}, [%r62+33792];\n"
    "  fma.rn.f32 %f2808, %f3328, %f4007, %f2796;\n"
    "  fma.rn.f32 %f2812, %f3329, %f4006, %f2808;\n"
    "  fma.rn.f32 %f2816, %f3328, %f4025, %f2804;\n"
    "  fma.rn.f32 %f2820, %f3329, %f4024, %f2816;\n"
    "  ld.shared.v2.f32   {%f3330, %f3331}, [%r62+34048];\n"
    "  fma.rn.f32 %f2824, %f3330, %f4005, %f2812;\n"
    "  fma.rn.f32 %f2828, %f3331, %f4004, %f2824;\n"
    "  fma.rn.f32 %f2832, %f3330, %f4023, %f2820;\n"
    "  fma.rn.f32 %f2836, %f3331, %f4022, %f2832;\n"
    "  ld.shared.v2.f32   {%f3332, %f3333}, [%r62+34304];\n"
    "  fma.rn.f32 %f2840, %f3332, %f4003, %f2828;\n"
    "  fma.rn.f32 %f2844, %f3333, %f4002, %f2840;\n"
    "  fma.rn.f32 %f2848, %f3332, %f4021, %f2836;\n"
    "  fma.rn.f32 %f2852, %f3333, %f4020, %f2848;\n"
    "  ld.shared.v2.f32   {%f3334, %f3335}, [%r62+34560];\n"
    "  fma.rn.f32 %f2856, %f3334, %f4019, %f2867;\n"
    "  fma.rn.f32 %f2860, %f3335, %f4018, %f2856;\n"
    "  fma.rn.f32 %f2864, %f3334, %f4037, %f2867;\n"
    "  fma.rn.f32 %f2868, %f3335, %f4036, %f2864;\n"
    "  ld.shared.v2.f32   {%f3336, %f3337}, [%r62+34816];\n"
    "  fma.rn.f32 %f2872, %f3336, %f4017, %f2860;\n"
    "  fma.rn.f32 %f2876, %f3337, %f4016, %f2872;\n"
    "  fma.rn.f32 %f2880, %f3336, %f4035, %f2868;\n"
    "  fma.rn.f32 %f2884, %f3337, %f4034, %f2880;\n"
    "  ld.shared.v2.f32   {%f3338, %f3339}, [%r62+35072];\n"
    "  fma.rn.f32 %f2888, %f3338, %f4015, %f2876;\n"
    "  fma.rn.f32 %f2892, %f3339, %f4014, %f2888;\n"
    "  fma.rn.f32 %f2896, %f3338, %f4033, %f2884;\n"
    "  fma.rn.f32 %f2900, %f3339, %f4032, %f2896;\n"
    "  ld.shared.v2.f32   {%f3340, %f3341}, [%r62+35328];\n"
    "  fma.rn.f32 %f2904, %f3340, %f4013, %f2892;\n"
    "  fma.rn.f32 %f2908, %f3341, %f4012, %f2904;\n"
    "  fma.rn.f32 %f2912, %f3340, %f4031, %f2900;\n"
    "  fma.rn.f32 %f2916, %f3341, %f4030, %f2912;\n"
    "  ld.shared.v2.f32   {%f3342, %f3343}, [%r62+35584];\n"
    "  fma.rn.f32 %f2920, %f3342, %f4011, %f2908;\n"
    "  fma.rn.f32 %f2924, %f3343, %f4010, %f2920;\n"
    "  fma.rn.f32 %f2928, %f3342, %f4029, %f2916;\n"
    "  fma.rn.f32 %f2932, %f3343, %f4028, %f2928;\n"
    "  ld.shared.v2.f32   {%f3344, %f3345}, [%r62+35840];\n"
    "  fma.rn.f32 %f2936, %f3344, %f4009, %f2924;\n"
    "  fma.rn.f32 %f2940, %f3345, %f4008, %f2936;\n"
    "  fma.rn.f32 %f2944, %f3344, %f4027, %f2932;\n"
    "  fma.rn.f32 %f2948, %f3345, %f4026, %f2944;\n"
    "  ld.shared.v2.f32   {%f3346, %f3347}, [%r62+36096];\n"
    "  fma.rn.f32 %f2952, %f3346, %f4007, %f2940;\n"
    "  fma.rn.f32 %f2956, %f3347, %f4006, %f2952;\n"
    "  fma.rn.f32 %f2960, %f3346, %f4025, %f2948;\n"
    "  fma.rn.f32 %f2964, %f3347, %f4024, %f2960;\n"
    "  ld.shared.v2.f32   {%f3348, %f3349}, [%r62+36352];\n"
    "  fma.rn.f32 %f2968, %f3348, %f4005, %f2956;\n"
    "  fma.rn.f32 %f2972, %f3349, %f4004, %f2968;\n"
    "  fma.rn.f32 %f2976, %f3348, %f4023, %f2964;\n"
    "  fma.rn.f32 %f2980, %f3349, %f4022, %f2976;\n"
    "  ld.shared.v2.f32   {%f3350, %f3351}, [%r62+36608];\n"
    "  fma.rn.f32 %f2984, %f3350, %f4003, %f2972;\n"
    "  fma.rn.f32 %f2988, %f3351, %f4002, %f2984;\n"
    "  fma.rn.f32 %f2992, %f3350, %f4021, %f2980;\n"
    "  fma.rn.f32 %f2996, %f3351, %f4020, %f2992;\n"
    "  selp.f32   %f3000, %f1980, %f828, %p48;\n"
    "  selp.f32   %f3352, %f828, %f1980, %p48;\n"
    "  mov.b32 %r341, %f3000;\n"
    "  shfl.sync.bfly.b32 %r342, %r341, %r459, 31, -1;\n"
    "  mov.b32 %f3001, %r342;\n"
    "  add.f32   %f3353, %f3352, %f3001;\n"
    "  selp.f32   %f3002, %f2124, %f972, %p48;\n"
    "  selp.f32   %f3354, %f972, %f2124, %p48;\n"
    "  mov.b32 %r346, %f3002;\n"
    "  shfl.sync.bfly.b32 %r347, %r346, %r459, 31, -1;\n"
    "  mov.b32 %f3003, %r347;\n"
    "  add.f32   %f3355, %f3354, %f3003;\n"
    "  selp.f32   %f3004, %f2268, %f1116, %p48;\n"
    "  selp.f32   %f3356, %f1116, %f2268, %p48;\n"
    "  mov.b32 %r351, %f3004;\n"
    "  shfl.sync.bfly.b32 %r352, %r351, %r459, 31, -1;\n"
    "  mov.b32 %f3005, %r352;\n"
    "  add.f32   %f3357, %f3356, %f3005;\n"
    "  selp.f32   %f3006, %f2412, %f1260, %p48;\n"
    "  selp.f32   %f3358, %f1260, %f2412, %p48;\n"
    "  mov.b32 %r356, %f3006;\n"
    "  shfl.sync.bfly.b32 %r357, %r356, %r459, 31, -1;\n"
    "  mov.b32 %f3007, %r357;\n"
    "  add.f32   %f3359, %f3358, %f3007;\n"
    "  selp.f32   %f3008, %f2556, %f1404, %p48;\n"
    "  selp.f32   %f3360, %f1404, %f2556, %p48;\n"
    "  mov.b32 %r361, %f3008;\n"
    "  shfl.sync.bfly.b32 %r362, %r361, %r459, 31, -1;\n"
    "  mov.b32 %f3009, %r362;\n"
    "  add.f32   %f3361, %f3360, %f3009;\n"
    "  selp.f32   %f3010, %f2700, %f1548, %p48;\n"
    "  selp.f32   %f3362, %f1548, %f2700, %p48;\n"
    "  mov.b32 %r366, %f3010;\n"
    "  shfl.sync.bfly.b32 %r367, %r366, %r459, 31, -1;\n"
    "  mov.b32 %f3011, %r367;\n"
    "  add.f32   %f3363, %f3362, %f3011;\n"
    "  selp.f32   %f3012, %f2844, %f1692, %p48;\n"
    "  selp.f32   %f3364, %f1692, %f2844, %p48;\n"
    "  mov.b32 %r371, %f3012;\n"
    "  shfl.sync.bfly.b32 %r372, %r371, %r459, 31, -1;\n"
    "  mov.b32 %f3013, %r372;\n"
    "  add.f32   %f3365, %f3364, %f3013;\n"
    "  selp.f32   %f3014, %f2988, %f1836, %p48;\n"
    "  selp.f32   %f3366, %f1836, %f2988, %p48;\n"
    "  mov.b32 %r376, %f3014;\n"
    "  shfl.sync.bfly.b32 %r377, %r376, %r459, 31, -1;\n"
    "  mov.b32 %f3015, %r377;\n"
    "  add.f32   %f3367, %f3366, %f3015;\n"
    "  selp.f32   %f3016, %f3361, %f3353, %p47;\n"
    "  selp.f32   %f3368, %f3353, %f3361, %p47;\n"
    "  mov.b32 %r381, %f3016;\n"
    "  shfl.sync.bfly.b32 %r382, %r381, %r479, 31, -1;\n"
    "  mov.b32 %f3017, %r382;\n"
    "  add.f32   %f3369, %f3368, %f3017;\n"
    "  selp.f32   %f3018, %f3363, %f3355, %p47;\n"
    "  selp.f32   %f3370, %f3355, %f3363, %p47;\n"
    "  mov.b32 %r386, %f3018;\n"
    "  shfl.sync.bfly.b32 %r387, %r386, %r479, 31, -1;\n"
    "  mov.b32 %f3019, %r387;\n"
    "  add.f32   %f3371, %f3370, %f3019;\n"
    "  selp.f32   %f3020, %f3365, %f3357, %p47;\n"
    "  selp.f32   %f3372, %f3357, %f3365, %p47;\n"
    "  mov.b32 %r391, %f3020;\n"
    "  shfl.sync.bfly.b32 %r392, %r391, %r479, 31, -1;\n"
    "  mov.b32 %f3021, %r392;\n"
    "  add.f32   %f3373, %f3372, %f3021;\n"
    "  selp.f32   %f3022, %f3367, %f3359, %p47;\n"
    "  selp.f32   %f3374, %f3359, %f3367, %p47;\n"
    "  mov.b32 %r396, %f3022;\n"
    "  shfl.sync.bfly.b32 %r397, %r396, %r479, 31, -1;\n"
    "  mov.b32 %f3023, %r397;\n"
    "  add.f32   %f3375, %f3374, %f3023;\n"
    "  setp.eq.s32   %p49, %r56, 0;\n"
    "  selp.f32   %f3024, %f3373, %f3369, %p49;\n"
    "  selp.f32   %f3376, %f3369, %f3373, %p49;\n"
    "  mov.b32 %r401, %f3024;\n"
    "  mov.u32   %r489, 4;\n"
    "  shfl.sync.bfly.b32 %r402, %r401, %r489, 31, -1;\n"
    "  mov.b32 %f3025, %r402;\n"
    "  add.f32   %f3377, %f3376, %f3025;\n"
    "  selp.f32   %f3026, %f3375, %f3371, %p49;\n"
    "  selp.f32   %f3378, %f3371, %f3375, %p49;\n"
    "  mov.b32 %r406, %f3026;\n"
    "  shfl.sync.bfly.b32 %r407, %r406, %r489, 31, -1;\n"
    "  mov.b32 %f3027, %r407;\n"
    "  add.f32   %f3379, %f3378, %f3027;\n"
    "  selp.f32   %f3028, %f3377, %f3379, %p46;\n"
    "  selp.f32   %f3380, %f3379, %f3377, %p46;\n"
    "  mov.b32 %r411, %f3028;\n"
    "  shfl.sync.bfly.b32 %r412, %r411, %r494, 31, -1;\n"
    "  mov.b32 %f3029, %r412;\n"
    "  add.f32   %f3030, %f3380, %f3029;\n"
    "  mov.b32 %r416, %f3030;\n"
    "  shfl.sync.bfly.b32 %r417, %r416, %r499, 31, -1;\n"
    "  mov.b32 %f3031, %r417;\n"
    "  add.f32   %f4038, %f3030, %f3031;\n"
    "  selp.f32   %f3032, %f1988, %f836, %p48;\n"
    "  selp.f32   %f3381, %f836, %f1988, %p48;\n"
    "  mov.b32 %r421, %f3032;\n"
    "  shfl.sync.bfly.b32 %r422, %r421, %r459, 31, -1;\n"
    "  mov.b32 %f3033, %r422;\n"
    "  add.f32   %f3382, %f3381, %f3033;\n"
    "  selp.f32   %f3034, %f2132, %f980, %p48;\n"
    "  selp.f32   %f3383, %f980, %f2132, %p48;\n"
    "  mov.b32 %r426, %f3034;\n"
    "  shfl.sync.bfly.b32 %r427, %r426, %r459, 31, -1;\n"
    "  mov.b32 %f3035, %r427;\n"
    "  add.f32   %f3384, %f3383, %f3035;\n"
    "  selp.f32   %f3036, %f2276, %f1124, %p48;\n"
    "  selp.f32   %f3385, %f1124, %f2276, %p48;\n"
    "  mov.b32 %r431, %f3036;\n"
    "  shfl.sync.bfly.b32 %r432, %r431, %r459, 31, -1;\n"
    "  mov.b32 %f3037, %r432;\n"
    "  add.f32   %f3386, %f3385, %f3037;\n"
    "  selp.f32   %f3038, %f2420, %f1268, %p48;\n"
    "  selp.f32   %f3387, %f1268, %f2420, %p48;\n"
    "  mov.b32 %r436, %f3038;\n"
    "  shfl.sync.bfly.b32 %r437, %r436, %r459, 31, -1;\n"
    "  mov.b32 %f3039, %r437;\n"
    "  add.f32   %f3388, %f3387, %f3039;\n"
    "  selp.f32   %f3040, %f2564, %f1412, %p48;\n"
    "  selp.f32   %f3389, %f1412, %f2564, %p48;\n"
    "  mov.b32 %r441, %f3040;\n"
    "  shfl.sync.bfly.b32 %r442, %r441, %r459, 31, -1;\n"
    "  mov.b32 %f3041, %r442;\n"
    "  add.f32   %f3390, %f3389, %f3041;\n"
    "  selp.f32   %f3042, %f2708, %f1556, %p48;\n"
    "  selp.f32   %f3391, %f1556, %f2708, %p48;\n"
    "  mov.b32 %r446, %f3042;\n"
    "  shfl.sync.bfly.b32 %r447, %r446, %r459, 31, -1;\n"
    "  mov.b32 %f3043, %r447;\n"
    "  add.f32   %f3392, %f3391, %f3043;\n"
    "  selp.f32   %f3044, %f2852, %f1700, %p48;\n"
    "  selp.f32   %f3393, %f1700, %f2852, %p48;\n"
    "  mov.b32 %r451, %f3044;\n"
    "  shfl.sync.bfly.b32 %r452, %r451, %r459, 31, -1;\n"
    "  mov.b32 %f3045, %r452;\n"
    "  add.f32   %f3394, %f3393, %f3045;\n"
    "  selp.f32   %f3046, %f2996, %f1844, %p48;\n"
    "  selp.f32   %f3395, %f1844, %f2996, %p48;\n"
    "  mov.b32 %r456, %f3046;\n"
    "  shfl.sync.bfly.b32 %r457, %r456, %r459, 31, -1;\n"
    "  mov.b32 %f3047, %r457;\n"
    "  add.f32   %f3396, %f3395, %f3047;\n"
    "  selp.f32   %f3048, %f3390, %f3382, %p47;\n"
    "  selp.f32   %f3397, %f3382, %f3390, %p47;\n"
    "  mov.b32 %r461, %f3048;\n"
    "  shfl.sync.bfly.b32 %r462, %r461, %r479, 31, -1;\n"
    "  mov.b32 %f3049, %r462;\n"
    "  add.f32   %f3398, %f3397, %f3049;\n"
    "  selp.f32   %f3050, %f3392, %f3384, %p47;\n"
    "  selp.f32   %f3399, %f3384, %f3392, %p47;\n"
    "  mov.b32 %r466, %f3050;\n"
    "  shfl.sync.bfly.b32 %r467, %r466, %r479, 31, -1;\n"
    "  mov.b32 %f3051, %r467;\n"
    "  add.f32   %f3400, %f3399, %f3051;\n"
    "  selp.f32   %f3052, %f3394, %f3386, %p47;\n"
    "  selp.f32   %f3401, %f3386, %f3394, %p47;\n"
    "  mov.b32 %r471, %f3052;\n"
    "  shfl.sync.bfly.b32 %r472, %r471, %r479, 31, -1;\n"
    "  mov.b32 %f3053, %r472;\n"
    "  add.f32   %f3402, %f3401, %f3053;\n"
    "  selp.f32   %f3054, %f3396, %f3388, %p47;\n"
    "  selp.f32   %f3403, %f3388, %f3396, %p47;\n"
    "  mov.b32 %r476, %f3054;\n"
    "  shfl.sync.bfly.b32 %r477, %r476, %r479, 31, -1;\n"
    "  mov.b32 %f3055, %r477;\n"
    "  add.f32   %f3404, %f3403, %f3055;\n"
    "  selp.f32   %f3056, %f3402, %f3398, %p49;\n"
    "  selp.f32   %f3405, %f3398, %f3402, %p49;\n"
    "  mov.b32 %r481, %f3056;\n"
    "  shfl.sync.bfly.b32 %r482, %r481, %r489, 31, -1;\n"
    "  mov.b32 %f3057, %r482;\n"
    "  add.f32   %f3406, %f3405, %f3057;\n"
    "  selp.f32   %f3058, %f3404, %f3400, %p49;\n"
    "  selp.f32   %f3407, %f3400, %f3404, %p49;\n"
    "  mov.b32 %r486, %f3058;\n"
    "  shfl.sync.bfly.b32 %r487, %r486, %r489, 31, -1;\n"
    "  mov.b32 %f3059, %r487;\n"
    "  add.f32   %f3408, %f3407, %f3059;\n"
    "  selp.f32   %f3060, %f3406, %f3408, %p46;\n"
    "  selp.f32   %f3409, %f3408, %f3406, %p46;\n"
    "  mov.b32 %r491, %f3060;\n"
    "  shfl.sync.bfly.b32 %r492, %r491, %r494, 31, -1;\n"
    "  mov.b32 %f3061, %r492;\n"
    "  add.f32   %f3062, %f3409, %f3061;\n"
    "  mov.b32 %r496, %f3062;\n"
    "  shfl.sync.bfly.b32 %r497, %r496, %r499, 31, -1;\n"
    "  mov.b32 %f3063, %r497;\n"
    "  add.f32   %f4039, %f3062, %f3063;\n"
    "  @%p45 bra   $L__BB1_70;\n"
    "  setp.lt.u32   %p50, %r53, %r66;\n"
    "  setp.lt.u32   %p51, %r58, %r6;\n"
    "  and.pred    %p52, %p51, %p50;\n"
    "  @%p52 bra   $L__BB1_67;\n"
    "  mov.u32   %r506, -8388608;\n"
    "  mov.b32 %f4038, %r506;\n"
    "$L__BB1_67:\n"
    "  st.shared.f32   [%r59], %f4038;\n"
    "  setp.lt.u32   %p54, %r54, %r66;\n"
    "  and.pred    %p55, %p51, %p54;\n"
    "  @%p55 bra   $L__BB1_69;\n"
    "  mov.u32   %r507, -8388608;\n"
    "  mov.b32 %f4039, %r507;\n"
    "$L__BB1_69:\n"
    "  st.shared.f32   [%r59+4], %f4039;\n"
    "$L__BB1_70:\n"
    "  mov.f32   %f4041, 0f00000000;\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f186, [%r57];\n"
    "  mov.b32 %r508, %f186;\n"
    "  shfl.sync.bfly.b32 %r509, %r508, %r479, 31, -1;\n"
    "  mov.b32 %f3413, %r509;\n"
    "  max.f32 %f3414, %f186, %f3413;\n"
    "  mov.b32 %r513, %f3414;\n"
    "  shfl.sync.bfly.b32 %r514, %r513, %r489, 31, -1;\n"
    "  mov.b32 %f3418, %r514;\n"
    "  max.f32 %f3419, %f3414, %f3418;\n"
    "  mov.b32 %r518, %f3419;\n"
    "  shfl.sync.bfly.b32 %r519, %r518, %r494, 31, -1;\n"
    "  mov.b32 %f3423, %r519;\n"
    "  max.f32 %f3424, %f3419, %f3423;\n"
    "  mov.b32 %r523, %f3424;\n"
    "  shfl.sync.bfly.b32 %r524, %r523, %r499, 31, -1;\n"
    "  mov.b32 %f3428, %r524;\n"
    "  max.f32 %f3429, %f3424, %f3428;\n"
    "  ld.shared.f32   %f3433, [%r60];\n"
    "  max.f32 %f3432, %f3433, %f3429;\n"
    "  mov.u32   %r528, -8388608;\n"
    "  mov.b32 %f3435, %r528;\n"
    "  setp.eq.f32   %p56, %f3432, %f3435;\n"
    "  mov.f32   %f4040, 0f3F800000;\n"
    "  @%p56 bra   $L__BB1_73;\n"
    "  mov.f32   %f4041, 0f00000000;\n"
    "  sub.f32   %f3439, %f3433, %f3432;\n"
    "  ex2.approx.ftz.f32 %f4040, %f3439;\n"
    "  mov.b32 %f3440, %r528;\n"
    "  setp.eq.f32   %p57, %f186, %f3440;\n"
    "  @%p57 bra   $L__BB1_73;\n"
    "  sub.f32   %f3443, %f186, %f3432;\n"
    "  ex2.approx.ftz.f32 %f4041, %f3443;\n"
    "$L__BB1_73:\n"
    "  and.b32    %r550, %r104, 15;\n"
    "  setp.ne.s32   %p58, %r550, 0;\n"
    "  mov.b32 %r530, %f4041;\n"
    "  mov.u32   %r533, 8;\n"
    "  shfl.sync.bfly.b32 %r531, %r530, %r533, 31, -1;\n"
    "  mov.b32 %f3445, %r531;\n"
    "  add.f32   %f3446, %f4041, %f3445;\n"
    "  mov.b32 %r535, %f3446;\n"
    "  mov.u32   %r538, 4;\n"
    "  shfl.sync.bfly.b32 %r536, %r535, %r538, 31, -1;\n"
    "  mov.b32 %f3447, %r536;\n"
    "  add.f32   %f3448, %f3446, %f3447;\n"
    "  mov.b32 %r540, %f3448;\n"
    "  mov.u32   %r543, 2;\n"
    "  shfl.sync.bfly.b32 %r541, %r540, %r543, 31, -1;\n"
    "  mov.b32 %f3449, %r541;\n"
    "  add.f32   %f3450, %f3448, %f3449;\n"
    "  mov.b32 %r545, %f3450;\n"
    "  mov.u32   %r548, 1;\n"
    "  shfl.sync.bfly.b32 %r546, %r545, %r548, 31, -1;\n"
    "  mov.b32 %f3451, %r546;\n"
    "  add.f32   %f193, %f3450, %f3451;\n"
    "  st.shared.f32   [%r57], %f4041;\n"
    "  @%p58 bra   $L__BB1_75;\n"
    "  st.shared.f32   [%r60], %f3432;\n"
    "  shr.u32   %r551, %r104, 2;\n"
    "  and.b32    %r552, %r551, 1073741820;\n"
    "  add.s32   %r554, %r214, %r552;\n"
    "  ld.shared.f32   %f3452, [%r554];\n"
    "  fma.rn.f32   %f3453, %f4040, %f3452, %f193;\n"
    "  st.shared.f32   [%r554], %f3453;\n"
    "  mov.u32   %r555, _ZZ11ds_mla_attnE2al;\n"
    "  add.s32   %r556, %r555, %r552;\n"
    "  st.shared.f32   [%r556], %f4040;\n"
    "$L__BB1_75:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f3454, [_ZZ11ds_mla_attnE2al];\n"
    "  mul.f32   %f4121, %f3454, %f4121;\n"
    "  mul.f32   %f4120, %f3454, %f4120;\n"
    "  ld.shared.f32   %f3455, [_ZZ11ds_mla_attnE2al+4];\n"
    "  mul.f32   %f4119, %f3455, %f4119;\n"
    "  mul.f32   %f4118, %f3455, %f4118;\n"
    "  ld.shared.f32   %f3456, [_ZZ11ds_mla_attnE2al+8];\n"
    "  mul.f32   %f4117, %f3456, %f4117;\n"
    "  mul.f32   %f4116, %f3456, %f4116;\n"
    "  ld.shared.f32   %f3457, [_ZZ11ds_mla_attnE2al+12];\n"
    "  mul.f32   %f4115, %f3457, %f4115;\n"
    "  mul.f32   %f4114, %f3457, %f4114;\n"
    "  ld.shared.f32   %f3458, [_ZZ11ds_mla_attnE2al+16];\n"
    "  mul.f32   %f4113, %f3458, %f4113;\n"
    "  mul.f32   %f4112, %f3458, %f4112;\n"
    "  ld.shared.f32   %f3459, [_ZZ11ds_mla_attnE2al+20];\n"
    "  mul.f32   %f4111, %f3459, %f4111;\n"
    "  mul.f32   %f4110, %f3459, %f4110;\n"
    "  ld.shared.f32   %f3460, [_ZZ11ds_mla_attnE2al+24];\n"
    "  mul.f32   %f4109, %f3460, %f4109;\n"
    "  mul.f32   %f4108, %f3460, %f4108;\n"
    "  ld.shared.f32   %f3461, [_ZZ11ds_mla_attnE2al+28];\n"
    "  mul.f32   %f4107, %f3461, %f4107;\n"
    "  mul.f32   %f4106, %f3461, %f4106;\n"
    "  ld.shared.f32   %f3462, [_ZZ11ds_mla_attnE2al+32];\n"
    "  mul.f32   %f4122, %f3462, %f4122;\n"
    "  mul.f32   %f4123, %f3462, %f4123;\n"
    "  ld.shared.f32   %f3463, [_ZZ11ds_mla_attnE2al+36];\n"
    "  mul.f32   %f4124, %f3463, %f4124;\n"
    "  mul.f32   %f4125, %f3463, %f4125;\n"
    "  ld.shared.f32   %f3464, [_ZZ11ds_mla_attnE2al+40];\n"
    "  mul.f32   %f4126, %f3464, %f4126;\n"
    "  mul.f32   %f4127, %f3464, %f4127;\n"
    "  ld.shared.f32   %f3465, [_ZZ11ds_mla_attnE2al+44];\n"
    "  mul.f32   %f4128, %f3465, %f4128;\n"
    "  mul.f32   %f4129, %f3465, %f4129;\n"
    "  ld.shared.f32   %f3466, [_ZZ11ds_mla_attnE2al+48];\n"
    "  mul.f32   %f4130, %f3466, %f4130;\n"
    "  mul.f32   %f4131, %f3466, %f4131;\n"
    "  ld.shared.f32   %f3467, [_ZZ11ds_mla_attnE2al+52];\n"
    "  mul.f32   %f4132, %f3467, %f4132;\n"
    "  mul.f32   %f4133, %f3467, %f4133;\n"
    "  ld.shared.f32   %f3468, [_ZZ11ds_mla_attnE2al+56];\n"
    "  mul.f32   %f4134, %f3468, %f4134;\n"
    "  mul.f32   %f4135, %f3468, %f4135;\n"
    "  ld.shared.f32   %f3469, [_ZZ11ds_mla_attnE2al+60];\n"
    "  mul.f32   %f4136, %f3469, %f4136;\n"
    "  mul.f32   %f4137, %f3469, %f4137;\n"
    "  setp.eq.s32   %p59, %r66, 0;\n"
    "  @%p59 bra   $L__BB1_87;\n"
    "  add.s32   %r612, %r61, %r626;\n"
    "  max.u32   %r611, %r612, -17;\n"
    "  and.b32    %r75, %r66, 1;\n"
    "  setp.eq.s32   %p60, %r611, -2;\n"
    "  mov.u32   %r635, 0;\n"
    "  @%p60 bra   $L__BB1_83;\n"
    "  sub.s32   %r632, %r66, %r75;\n"
    "  mov.u32   %r558, 0;\n"
    "  mov.u32   %r635, %r558;\n"
    "$L__BB1_78:\n"
    "  shl.b32   %r560, %r635, 2;\n"
    "  add.s32   %r79, %r221, %r560;\n"
    "  ld.shared.u32   %r80, [%r79];\n"
    "  setp.lt.s32   %p61, %r80, 0;\n"
    "  mov.u32   %r633, %r558;\n"
    "  @%p61 bra   $L__BB1_80;\n"
    "  mul.wide.u32   %rd145, %r80, 1152;\n"
    "  add.s64   %rd146, %rd5, %rd145;\n"
    "  shl.b64   %rd147, %rd15, 2;\n"
    "  add.s64   %rd148, %rd146, %rd147;\n"
    "  ld.global.nc.u32   %r633, [%rd148];\n"
    "$L__BB1_80:\n"
    "  shl.b32   %r562, %r633, 16;\n"
    "  mov.b32 %f3470, %r562;\n"
    "  and.b32    %r563, %r633, -65536;\n"
    "  mov.b32 %f3471, %r563;\n"
    "  add.s32   %r83, %r224, %r560;\n"
    "  ld.shared.f32   %f3473, [%r83];\n"
    "  mov.u32   %r634, 0;\n"
    "  fma.rn.f32 %f3472, %f3473, %f3470, %f4121;\n"
    "  fma.rn.f32 %f3476, %f3473, %f3471, %f4120;\n"
    "  ld.shared.f32   %f3481, [%r83+64];\n"
    "  fma.rn.f32 %f3480, %f3481, %f3470, %f4119;\n"
    "  fma.rn.f32 %f3484, %f3481, %f3471, %f4118;\n"
    "  ld.shared.f32   %f3489, [%r83+128];\n"
    "  fma.rn.f32 %f3488, %f3489, %f3470, %f4117;\n"
    "  fma.rn.f32 %f3492, %f3489, %f3471, %f4116;\n"
    "  ld.shared.f32   %f3497, [%r83+192];\n"
    "  fma.rn.f32 %f3496, %f3497, %f3470, %f4115;\n"
    "  fma.rn.f32 %f3500, %f3497, %f3471, %f4114;\n"
    "  ld.shared.f32   %f3505, [%r83+256];\n"
    "  fma.rn.f32 %f3504, %f3505, %f3470, %f4113;\n"
    "  fma.rn.f32 %f3508, %f3505, %f3471, %f4112;\n"
    "  ld.shared.f32   %f3513, [%r83+320];\n"
    "  fma.rn.f32 %f3512, %f3513, %f3470, %f4111;\n"
    "  fma.rn.f32 %f3516, %f3513, %f3471, %f4110;\n"
    "  ld.shared.f32   %f3521, [%r83+384];\n"
    "  fma.rn.f32 %f3520, %f3521, %f3470, %f4109;\n"
    "  fma.rn.f32 %f3524, %f3521, %f3471, %f4108;\n"
    "  ld.shared.f32   %f3529, [%r83+448];\n"
    "  fma.rn.f32 %f3528, %f3529, %f3470, %f4107;\n"
    "  fma.rn.f32 %f3532, %f3529, %f3471, %f4106;\n"
    "  ld.shared.f32   %f3537, [%r83+512];\n"
    "  fma.rn.f32 %f3536, %f3537, %f3470, %f4122;\n"
    "  fma.rn.f32 %f3540, %f3537, %f3471, %f4123;\n"
    "  ld.shared.f32   %f3545, [%r83+576];\n"
    "  fma.rn.f32 %f3544, %f3545, %f3470, %f4124;\n"
    "  fma.rn.f32 %f3548, %f3545, %f3471, %f4125;\n"
    "  ld.shared.f32   %f3553, [%r83+640];\n"
    "  fma.rn.f32 %f3552, %f3553, %f3470, %f4126;\n"
    "  fma.rn.f32 %f3556, %f3553, %f3471, %f4127;\n"
    "  ld.shared.f32   %f3561, [%r83+704];\n"
    "  fma.rn.f32 %f3560, %f3561, %f3470, %f4128;\n"
    "  fma.rn.f32 %f3564, %f3561, %f3471, %f4129;\n"
    "  ld.shared.f32   %f3569, [%r83+768];\n"
    "  fma.rn.f32 %f3568, %f3569, %f3470, %f4130;\n"
    "  fma.rn.f32 %f3572, %f3569, %f3471, %f4131;\n"
    "  ld.shared.f32   %f3577, [%r83+832];\n"
    "  fma.rn.f32 %f3576, %f3577, %f3470, %f4132;\n"
    "  fma.rn.f32 %f3580, %f3577, %f3471, %f4133;\n"
    "  ld.shared.f32   %f3585, [%r83+896];\n"
    "  fma.rn.f32 %f3584, %f3585, %f3470, %f4134;\n"
    "  fma.rn.f32 %f3588, %f3585, %f3471, %f4135;\n"
    "  ld.shared.f32   %f3593, [%r83+960];\n"
    "  fma.rn.f32 %f3592, %f3593, %f3470, %f4136;\n"
    "  fma.rn.f32 %f3596, %f3593, %f3471, %f4137;\n"
    "  ld.shared.u32   %r84, [%r79+4];\n"
    "  setp.lt.s32   %p62, %r84, 0;\n"
    "  @%p62 bra   $L__BB1_82;\n"
    "  mul.wide.u32   %rd149, %r84, 1152;\n"
    "  add.s64   %rd150, %rd5, %rd149;\n"
    "  shl.b64   %rd151, %rd15, 2;\n"
    "  add.s64   %rd152, %rd150, %rd151;\n"
    "  ld.global.nc.u32   %r634, [%rd152];\n"
    "$L__BB1_82:\n"
    "  shl.b32   %r567, %r634, 16;\n"
    "  mov.b32 %f3600, %r567;\n"
    "  and.b32    %r568, %r634, -65536;\n"
    "  mov.b32 %f3601, %r568;\n"
    "  ld.shared.f32   %f3603, [%r83+4];\n"
    "  fma.rn.f32 %f4121, %f3603, %f3600, %f3472;\n"
    "  fma.rn.f32 %f4120, %f3603, %f3601, %f3476;\n"
    "  ld.shared.f32   %f3611, [%r83+68];\n"
    "  fma.rn.f32 %f4119, %f3611, %f3600, %f3480;\n"
    "  fma.rn.f32 %f4118, %f3611, %f3601, %f3484;\n"
    "  ld.shared.f32   %f3619, [%r83+132];\n"
    "  fma.rn.f32 %f4117, %f3619, %f3600, %f3488;\n"
    "  fma.rn.f32 %f4116, %f3619, %f3601, %f3492;\n"
    "  ld.shared.f32   %f3627, [%r83+196];\n"
    "  fma.rn.f32 %f4115, %f3627, %f3600, %f3496;\n"
    "  fma.rn.f32 %f4114, %f3627, %f3601, %f3500;\n"
    "  ld.shared.f32   %f3635, [%r83+260];\n"
    "  fma.rn.f32 %f4113, %f3635, %f3600, %f3504;\n"
    "  fma.rn.f32 %f4112, %f3635, %f3601, %f3508;\n"
    "  ld.shared.f32   %f3643, [%r83+324];\n"
    "  fma.rn.f32 %f4111, %f3643, %f3600, %f3512;\n"
    "  fma.rn.f32 %f4110, %f3643, %f3601, %f3516;\n"
    "  ld.shared.f32   %f3651, [%r83+388];\n"
    "  fma.rn.f32 %f4109, %f3651, %f3600, %f3520;\n"
    "  fma.rn.f32 %f4108, %f3651, %f3601, %f3524;\n"
    "  ld.shared.f32   %f3659, [%r83+452];\n"
    "  fma.rn.f32 %f4107, %f3659, %f3600, %f3528;\n"
    "  fma.rn.f32 %f4106, %f3659, %f3601, %f3532;\n"
    "  ld.shared.f32   %f3667, [%r83+516];\n"
    "  fma.rn.f32 %f4122, %f3667, %f3600, %f3536;\n"
    "  fma.rn.f32 %f4123, %f3667, %f3601, %f3540;\n"
    "  ld.shared.f32   %f3675, [%r83+580];\n"
    "  fma.rn.f32 %f4124, %f3675, %f3600, %f3544;\n"
    "  fma.rn.f32 %f4125, %f3675, %f3601, %f3548;\n"
    "  ld.shared.f32   %f3683, [%r83+644];\n"
    "  fma.rn.f32 %f4126, %f3683, %f3600, %f3552;\n"
    "  fma.rn.f32 %f4127, %f3683, %f3601, %f3556;\n"
    "  ld.shared.f32   %f3691, [%r83+708];\n"
    "  fma.rn.f32 %f4128, %f3691, %f3600, %f3560;\n"
    "  fma.rn.f32 %f4129, %f3691, %f3601, %f3564;\n"
    "  ld.shared.f32   %f3699, [%r83+772];\n"
    "  fma.rn.f32 %f4130, %f3699, %f3600, %f3568;\n"
    "  fma.rn.f32 %f4131, %f3699, %f3601, %f3572;\n"
    "  ld.shared.f32   %f3707, [%r83+836];\n"
    "  fma.rn.f32 %f4132, %f3707, %f3600, %f3576;\n"
    "  fma.rn.f32 %f4133, %f3707, %f3601, %f3580;\n"
    "  ld.shared.f32   %f3715, [%r83+900];\n"
    "  fma.rn.f32 %f4134, %f3715, %f3600, %f3584;\n"
    "  fma.rn.f32 %f4135, %f3715, %f3601, %f3588;\n"
    "  ld.shared.f32   %f3723, [%r83+964];\n"
    "  fma.rn.f32 %f4136, %f3723, %f3600, %f3592;\n"
    "  fma.rn.f32 %f4137, %f3723, %f3601, %f3596;\n"
    "  add.s32   %r635, %r635, 2;\n"
    "  add.s32   %r632, %r632, -2;\n"
    "  setp.ne.s32   %p63, %r632, 0;\n"
    "  @%p63 bra   $L__BB1_78;\n"
    "$L__BB1_83:\n"
    "  setp.eq.s32   %p64, %r75, 0;\n"
    "  @%p64 bra   $L__BB1_87;\n"
    "  shl.b32   %r570, %r635, 2;\n"
    "  add.s32   %r572, %r221, %r570;\n"
    "  ld.shared.u32   %r90, [%r572];\n"
    "  mov.u32   %r636, 0;\n"
    "  setp.lt.s32   %p65, %r90, 0;\n"
    "  @%p65 bra   $L__BB1_86;\n"
    "  mul.wide.u32   %rd153, %r90, 1152;\n"
    "  add.s64   %rd154, %rd5, %rd153;\n"
    "  shl.b64   %rd155, %rd15, 2;\n"
    "  add.s64   %rd156, %rd154, %rd155;\n"
    "  ld.global.nc.u32   %r636, [%rd156];\n"
    "$L__BB1_86:\n"
    "  shl.b32   %r573, %r636, 16;\n"
    "  mov.b32 %f3730, %r573;\n"
    "  and.b32    %r574, %r636, -65536;\n"
    "  mov.b32 %f3731, %r574;\n"
    "  add.s32   %r577, %r224, %r570;\n"
    "  ld.shared.f32   %f3733, [%r577];\n"
    "  fma.rn.f32 %f4121, %f3733, %f3730, %f4121;\n"
    "  fma.rn.f32 %f4120, %f3733, %f3731, %f4120;\n"
    "  ld.shared.f32   %f3741, [%r577+64];\n"
    "  fma.rn.f32 %f4119, %f3741, %f3730, %f4119;\n"
    "  fma.rn.f32 %f4118, %f3741, %f3731, %f4118;\n"
    "  ld.shared.f32   %f3749, [%r577+128];\n"
    "  fma.rn.f32 %f4117, %f3749, %f3730, %f4117;\n"
    "  fma.rn.f32 %f4116, %f3749, %f3731, %f4116;\n"
    "  ld.shared.f32   %f3757, [%r577+192];\n"
    "  fma.rn.f32 %f4115, %f3757, %f3730, %f4115;\n"
    "  fma.rn.f32 %f4114, %f3757, %f3731, %f4114;\n"
    "  ld.shared.f32   %f3765, [%r577+256];\n"
    "  fma.rn.f32 %f4113, %f3765, %f3730, %f4113;\n"
    "  fma.rn.f32 %f4112, %f3765, %f3731, %f4112;\n"
    "  ld.shared.f32   %f3773, [%r577+320];\n"
    "  fma.rn.f32 %f4111, %f3773, %f3730, %f4111;\n"
    "  fma.rn.f32 %f4110, %f3773, %f3731, %f4110;\n"
    "  ld.shared.f32   %f3781, [%r577+384];\n"
    "  fma.rn.f32 %f4109, %f3781, %f3730, %f4109;\n"
    "  fma.rn.f32 %f4108, %f3781, %f3731, %f4108;\n"
    "  ld.shared.f32   %f3789, [%r577+448];\n"
    "  fma.rn.f32 %f4107, %f3789, %f3730, %f4107;\n"
    "  fma.rn.f32 %f4106, %f3789, %f3731, %f4106;\n"
    "  ld.shared.f32   %f3797, [%r577+512];\n"
    "  fma.rn.f32 %f4122, %f3797, %f3730, %f4122;\n"
    "  fma.rn.f32 %f4123, %f3797, %f3731, %f4123;\n"
    "  ld.shared.f32   %f3805, [%r577+576];\n"
    "  fma.rn.f32 %f4124, %f3805, %f3730, %f4124;\n"
    "  fma.rn.f32 %f4125, %f3805, %f3731, %f4125;\n"
    "  ld.shared.f32   %f3813, [%r577+640];\n"
    "  fma.rn.f32 %f4126, %f3813, %f3730, %f4126;\n"
    "  fma.rn.f32 %f4127, %f3813, %f3731, %f4127;\n"
    "  ld.shared.f32   %f3821, [%r577+704];\n"
    "  fma.rn.f32 %f4128, %f3821, %f3730, %f4128;\n"
    "  fma.rn.f32 %f4129, %f3821, %f3731, %f4129;\n"
    "  ld.shared.f32   %f3829, [%r577+768];\n"
    "  fma.rn.f32 %f4130, %f3829, %f3730, %f4130;\n"
    "  fma.rn.f32 %f4131, %f3829, %f3731, %f4131;\n"
    "  ld.shared.f32   %f3837, [%r577+832];\n"
    "  fma.rn.f32 %f4132, %f3837, %f3730, %f4132;\n"
    "  fma.rn.f32 %f4133, %f3837, %f3731, %f4133;\n"
    "  ld.shared.f32   %f3845, [%r577+896];\n"
    "  fma.rn.f32 %f4134, %f3845, %f3730, %f4134;\n"
    "  fma.rn.f32 %f4135, %f3845, %f3731, %f4135;\n"
    "  ld.shared.f32   %f3853, [%r577+960];\n"
    "  fma.rn.f32 %f4136, %f3853, %f3730, %f4136;\n"
    "  fma.rn.f32 %f4137, %f3853, %f3731, %f4137;\n"
    "$L__BB1_87:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r627, %r627, 16;\n"
    "  setp.gt.u32   %p66, %r13, %r627;\n"
    "  add.s32   %r626, %r626, 16;\n"
    "  @%p66 bra   $L__BB1_49;\n"
    "$L__BB1_88:\n"
    "  setp.eq.s32   %p67, %r103, 1;\n"
    "  @%p67 bra   $L__BB1_123;\n"
    "  bra.uni   $L__BB1_89;\n"
    "$L__BB1_123:\n"
    "  setp.eq.s32   %p85, %r6, 0;\n"
    "  @%p85 bra   $L__BB1_127;\n"
    "  ld.shared.f32   %f450, [_ZZ11ds_mla_attnE2ls];\n"
    "  setp.leu.f32   %p86, %f450, 0f00000000;\n"
    "  mov.f32   %f4170, 0f00000000;\n"
    "  @%p86 bra   $L__BB1_126;\n"
    "  mov.f32   %f3864, 0f3F800000;\n"
    "  div.rn.f32 %f4170, %f3864, %f450;\n"
    "$L__BB1_126:\n"
    "  mul.f32   %f3866, %f4170, %f4121;\n"
    "  cvt.rn.bf16.f32 %rs41, %f3866;\n"
    "  mul.f32   %f3867, %f4170, %f4120;\n"
    "  cvt.rn.bf16.f32 %rs42, %f3867;\n"
    "  mov.b32   %r578, {%rs41, %rs42};\n"
    "  mul.wide.u32   %rd172, %r3, %r101;\n"
    "  add.s64   %rd173, %rd172, %rd6;\n"
    "  cvta.to.global.u64   %rd174, %rd23;\n"
    "  shl.b64   %rd175, %rd173, 10;\n"
    "  add.s64   %rd176, %rd174, %rd175;\n"
    "  mul.wide.u32   %rd177, %r104, 4;\n"
    "  add.s64   %rd178, %rd176, %rd177;\n"
    "  st.global.u32   [%rd178], %r578;\n"
    "$L__BB1_127:\n"
    "  setp.lt.u32   %p87, %r6, 2;\n"
    "  @%p87 bra   $L__BB1_131;\n"
    "  ld.shared.f32   %f453, [_ZZ11ds_mla_attnE2ls+4];\n"
    "  setp.leu.f32   %p88, %f453, 0f00000000;\n"
    "  mov.f32   %f4171, 0f00000000;\n"
    "  @%p88 bra   $L__BB1_130;\n"
    "  mov.f32   %f3870, 0f3F800000;\n"
    "  div.rn.f32 %f4171, %f3870, %f453;\n"
    "$L__BB1_130:\n"
    "  mul.f32   %f3872, %f4171, %f4119;\n"
    "  cvt.rn.bf16.f32 %rs43, %f3872;\n"
    "  mul.f32   %f3873, %f4171, %f4118;\n"
    "  cvt.rn.bf16.f32 %rs44, %f3873;\n"
    "  mov.b32   %r579, {%rs43, %rs44};\n"
    "  add.s32   %r580, %r3, 1;\n"
    "  mul.wide.u32   %rd179, %r580, %r101;\n"
    "  add.s64   %rd180, %rd179, %rd6;\n"
    "  cvta.to.global.u64   %rd181, %rd23;\n"
    "  shl.b64   %rd182, %rd180, 10;\n"
    "  add.s64   %rd183, %rd181, %rd182;\n"
    "  mul.wide.u32   %rd184, %r104, 4;\n"
    "  add.s64   %rd185, %rd183, %rd184;\n"
    "  st.global.u32   [%rd185], %r579;\n"
    "$L__BB1_131:\n"
    "  setp.lt.u32   %p89, %r6, 3;\n"
    "  @%p89 bra   $L__BB1_135;\n"
    "  ld.shared.f32   %f456, [_ZZ11ds_mla_attnE2ls+8];\n"
    "  setp.leu.f32   %p90, %f456, 0f00000000;\n"
    "  mov.f32   %f4172, 0f00000000;\n"
    "  @%p90 bra   $L__BB1_134;\n"
    "  mov.f32   %f3876, 0f3F800000;\n"
    "  div.rn.f32 %f4172, %f3876, %f456;\n"
    "$L__BB1_134:\n"
    "  mul.f32   %f3878, %f4172, %f4117;\n"
    "  cvt.rn.bf16.f32 %rs45, %f3878;\n"
    "  mul.f32   %f3879, %f4172, %f4116;\n"
    "  cvt.rn.bf16.f32 %rs46, %f3879;\n"
    "  mov.b32   %r581, {%rs45, %rs46};\n"
    "  add.s32   %r582, %r3, 2;\n"
    "  mul.wide.u32   %rd186, %r582, %r101;\n"
    "  add.s64   %rd187, %rd186, %rd6;\n"
    "  cvta.to.global.u64   %rd188, %rd23;\n"
    "  shl.b64   %rd189, %rd187, 10;\n"
    "  add.s64   %rd190, %rd188, %rd189;\n"
    "  mul.wide.u32   %rd191, %r104, 4;\n"
    "  add.s64   %rd192, %rd190, %rd191;\n"
    "  st.global.u32   [%rd192], %r581;\n"
    "$L__BB1_135:\n"
    "  setp.lt.u32   %p91, %r6, 4;\n"
    "  @%p91 bra   $L__BB1_139;\n"
    "  ld.shared.f32   %f459, [_ZZ11ds_mla_attnE2ls+12];\n"
    "  setp.leu.f32   %p92, %f459, 0f00000000;\n"
    "  mov.f32   %f4173, 0f00000000;\n"
    "  @%p92 bra   $L__BB1_138;\n"
    "  mov.f32   %f3882, 0f3F800000;\n"
    "  div.rn.f32 %f4173, %f3882, %f459;\n"
    "$L__BB1_138:\n"
    "  mul.f32   %f3884, %f4173, %f4115;\n"
    "  cvt.rn.bf16.f32 %rs47, %f3884;\n"
    "  mul.f32   %f3885, %f4173, %f4114;\n"
    "  cvt.rn.bf16.f32 %rs48, %f3885;\n"
    "  mov.b32   %r583, {%rs47, %rs48};\n"
    "  add.s32   %r584, %r3, 3;\n"
    "  mul.wide.u32   %rd193, %r584, %r101;\n"
    "  add.s64   %rd194, %rd193, %rd6;\n"
    "  cvta.to.global.u64   %rd195, %rd23;\n"
    "  shl.b64   %rd196, %rd194, 10;\n"
    "  add.s64   %rd197, %rd195, %rd196;\n"
    "  mul.wide.u32   %rd198, %r104, 4;\n"
    "  add.s64   %rd199, %rd197, %rd198;\n"
    "  st.global.u32   [%rd199], %r583;\n"
    "$L__BB1_139:\n"
    "  setp.lt.u32   %p93, %r6, 5;\n"
    "  @%p93 bra   $L__BB1_143;\n"
    "  ld.shared.f32   %f462, [_ZZ11ds_mla_attnE2ls+16];\n"
    "  setp.leu.f32   %p94, %f462, 0f00000000;\n"
    "  mov.f32   %f4174, 0f00000000;\n"
    "  @%p94 bra   $L__BB1_142;\n"
    "  mov.f32   %f3888, 0f3F800000;\n"
    "  div.rn.f32 %f4174, %f3888, %f462;\n"
    "$L__BB1_142:\n"
    "  mul.f32   %f3890, %f4174, %f4113;\n"
    "  cvt.rn.bf16.f32 %rs49, %f3890;\n"
    "  mul.f32   %f3891, %f4174, %f4112;\n"
    "  cvt.rn.bf16.f32 %rs50, %f3891;\n"
    "  mov.b32   %r585, {%rs49, %rs50};\n"
    "  add.s32   %r586, %r3, 4;\n"
    "  mul.wide.u32   %rd200, %r586, %r101;\n"
    "  add.s64   %rd201, %rd200, %rd6;\n"
    "  cvta.to.global.u64   %rd202, %rd23;\n"
    "  shl.b64   %rd203, %rd201, 10;\n"
    "  add.s64   %rd204, %rd202, %rd203;\n"
    "  mul.wide.u32   %rd205, %r104, 4;\n"
    "  add.s64   %rd206, %rd204, %rd205;\n"
    "  st.global.u32   [%rd206], %r585;\n"
    "$L__BB1_143:\n"
    "  setp.lt.u32   %p95, %r6, 6;\n"
    "  @%p95 bra   $L__BB1_147;\n"
    "  ld.shared.f32   %f465, [_ZZ11ds_mla_attnE2ls+20];\n"
    "  setp.leu.f32   %p96, %f465, 0f00000000;\n"
    "  mov.f32   %f4175, 0f00000000;\n"
    "  @%p96 bra   $L__BB1_146;\n"
    "  mov.f32   %f3894, 0f3F800000;\n"
    "  div.rn.f32 %f4175, %f3894, %f465;\n"
    "$L__BB1_146:\n"
    "  mul.f32   %f3896, %f4175, %f4111;\n"
    "  cvt.rn.bf16.f32 %rs51, %f3896;\n"
    "  mul.f32   %f3897, %f4175, %f4110;\n"
    "  cvt.rn.bf16.f32 %rs52, %f3897;\n"
    "  mov.b32   %r587, {%rs51, %rs52};\n"
    "  add.s32   %r588, %r3, 5;\n"
    "  mul.wide.u32   %rd207, %r588, %r101;\n"
    "  add.s64   %rd208, %rd207, %rd6;\n"
    "  cvta.to.global.u64   %rd209, %rd23;\n"
    "  shl.b64   %rd210, %rd208, 10;\n"
    "  add.s64   %rd211, %rd209, %rd210;\n"
    "  mul.wide.u32   %rd212, %r104, 4;\n"
    "  add.s64   %rd213, %rd211, %rd212;\n"
    "  st.global.u32   [%rd213], %r587;\n"
    "$L__BB1_147:\n"
    "  setp.lt.u32   %p97, %r6, 7;\n"
    "  @%p97 bra   $L__BB1_151;\n"
    "  ld.shared.f32   %f468, [_ZZ11ds_mla_attnE2ls+24];\n"
    "  setp.leu.f32   %p98, %f468, 0f00000000;\n"
    "  mov.f32   %f4176, 0f00000000;\n"
    "  @%p98 bra   $L__BB1_150;\n"
    "  mov.f32   %f3900, 0f3F800000;\n"
    "  div.rn.f32 %f4176, %f3900, %f468;\n"
    "$L__BB1_150:\n"
    "  mul.f32   %f3902, %f4176, %f4109;\n"
    "  cvt.rn.bf16.f32 %rs53, %f3902;\n"
    "  mul.f32   %f3903, %f4176, %f4108;\n"
    "  cvt.rn.bf16.f32 %rs54, %f3903;\n"
    "  mov.b32   %r589, {%rs53, %rs54};\n"
    "  add.s32   %r590, %r3, 6;\n"
    "  mul.wide.u32   %rd214, %r590, %r101;\n"
    "  add.s64   %rd215, %rd214, %rd6;\n"
    "  cvta.to.global.u64   %rd216, %rd23;\n"
    "  shl.b64   %rd217, %rd215, 10;\n"
    "  add.s64   %rd218, %rd216, %rd217;\n"
    "  mul.wide.u32   %rd219, %r104, 4;\n"
    "  add.s64   %rd220, %rd218, %rd219;\n"
    "  st.global.u32   [%rd220], %r589;\n"
    "$L__BB1_151:\n"
    "  setp.lt.u32   %p99, %r6, 8;\n"
    "  @%p99 bra   $L__BB1_155;\n"
    "  ld.shared.f32   %f471, [_ZZ11ds_mla_attnE2ls+28];\n"
    "  setp.leu.f32   %p100, %f471, 0f00000000;\n"
    "  mov.f32   %f4177, 0f00000000;\n"
    "  @%p100 bra   $L__BB1_154;\n"
    "  mov.f32   %f3906, 0f3F800000;\n"
    "  div.rn.f32 %f4177, %f3906, %f471;\n"
    "$L__BB1_154:\n"
    "  mul.f32   %f3908, %f4177, %f4107;\n"
    "  cvt.rn.bf16.f32 %rs55, %f3908;\n"
    "  mul.f32   %f3909, %f4177, %f4106;\n"
    "  cvt.rn.bf16.f32 %rs56, %f3909;\n"
    "  mov.b32   %r591, {%rs55, %rs56};\n"
    "  add.s32   %r592, %r3, 7;\n"
    "  mul.wide.u32   %rd221, %r592, %r101;\n"
    "  add.s64   %rd222, %rd221, %rd6;\n"
    "  cvta.to.global.u64   %rd223, %rd23;\n"
    "  shl.b64   %rd224, %rd222, 10;\n"
    "  add.s64   %rd225, %rd223, %rd224;\n"
    "  mul.wide.u32   %rd226, %r104, 4;\n"
    "  add.s64   %rd227, %rd225, %rd226;\n"
    "  st.global.u32   [%rd227], %r591;\n"
    "$L__BB1_155:\n"
    "  setp.lt.u32   %p101, %r6, 9;\n"
    "  @%p101 bra   $L__BB1_159;\n"
    "  ld.shared.f32   %f474, [_ZZ11ds_mla_attnE2ls+32];\n"
    "  setp.leu.f32   %p102, %f474, 0f00000000;\n"
    "  mov.f32   %f4178, 0f00000000;\n"
    "  @%p102 bra   $L__BB1_158;\n"
    "  mov.f32   %f3912, 0f3F800000;\n"
    "  div.rn.f32 %f4178, %f3912, %f474;\n"
    "$L__BB1_158:\n"
    "  mul.f32   %f3914, %f4178, %f4122;\n"
    "  cvt.rn.bf16.f32 %rs57, %f3914;\n"
    "  mul.f32   %f3915, %f4178, %f4123;\n"
    "  cvt.rn.bf16.f32 %rs58, %f3915;\n"
    "  mov.b32   %r593, {%rs57, %rs58};\n"
    "  add.s32   %r594, %r3, 8;\n"
    "  mul.wide.u32   %rd228, %r594, %r101;\n"
    "  add.s64   %rd229, %rd228, %rd6;\n"
    "  cvta.to.global.u64   %rd230, %rd23;\n"
    "  shl.b64   %rd231, %rd229, 10;\n"
    "  add.s64   %rd232, %rd230, %rd231;\n"
    "  mul.wide.u32   %rd233, %r104, 4;\n"
    "  add.s64   %rd234, %rd232, %rd233;\n"
    "  st.global.u32   [%rd234], %r593;\n"
    "$L__BB1_159:\n"
    "  setp.lt.u32   %p103, %r6, 10;\n"
    "  @%p103 bra   $L__BB1_163;\n"
    "  ld.shared.f32   %f477, [_ZZ11ds_mla_attnE2ls+36];\n"
    "  setp.leu.f32   %p104, %f477, 0f00000000;\n"
    "  mov.f32   %f4179, 0f00000000;\n"
    "  @%p104 bra   $L__BB1_162;\n"
    "  mov.f32   %f3918, 0f3F800000;\n"
    "  div.rn.f32 %f4179, %f3918, %f477;\n"
    "$L__BB1_162:\n"
    "  mul.f32   %f3920, %f4179, %f4124;\n"
    "  cvt.rn.bf16.f32 %rs59, %f3920;\n"
    "  mul.f32   %f3921, %f4179, %f4125;\n"
    "  cvt.rn.bf16.f32 %rs60, %f3921;\n"
    "  mov.b32   %r595, {%rs59, %rs60};\n"
    "  add.s32   %r596, %r3, 9;\n"
    "  mul.wide.u32   %rd235, %r596, %r101;\n"
    "  add.s64   %rd236, %rd235, %rd6;\n"
    "  cvta.to.global.u64   %rd237, %rd23;\n"
    "  shl.b64   %rd238, %rd236, 10;\n"
    "  add.s64   %rd239, %rd237, %rd238;\n"
    "  mul.wide.u32   %rd240, %r104, 4;\n"
    "  add.s64   %rd241, %rd239, %rd240;\n"
    "  st.global.u32   [%rd241], %r595;\n"
    "$L__BB1_163:\n"
    "  setp.lt.u32   %p105, %r6, 11;\n"
    "  @%p105 bra   $L__BB1_167;\n"
    "  ld.shared.f32   %f480, [_ZZ11ds_mla_attnE2ls+40];\n"
    "  setp.leu.f32   %p106, %f480, 0f00000000;\n"
    "  mov.f32   %f4180, 0f00000000;\n"
    "  @%p106 bra   $L__BB1_166;\n"
    "  mov.f32   %f3924, 0f3F800000;\n"
    "  div.rn.f32 %f4180, %f3924, %f480;\n"
    "$L__BB1_166:\n"
    "  mul.f32   %f3926, %f4180, %f4126;\n"
    "  cvt.rn.bf16.f32 %rs61, %f3926;\n"
    "  mul.f32   %f3927, %f4180, %f4127;\n"
    "  cvt.rn.bf16.f32 %rs62, %f3927;\n"
    "  mov.b32   %r597, {%rs61, %rs62};\n"
    "  add.s32   %r598, %r3, 10;\n"
    "  mul.wide.u32   %rd242, %r598, %r101;\n"
    "  add.s64   %rd243, %rd242, %rd6;\n"
    "  cvta.to.global.u64   %rd244, %rd23;\n"
    "  shl.b64   %rd245, %rd243, 10;\n"
    "  add.s64   %rd246, %rd244, %rd245;\n"
    "  mul.wide.u32   %rd247, %r104, 4;\n"
    "  add.s64   %rd248, %rd246, %rd247;\n"
    "  st.global.u32   [%rd248], %r597;\n"
    "$L__BB1_167:\n"
    "  setp.lt.u32   %p107, %r6, 12;\n"
    "  @%p107 bra   $L__BB1_171;\n"
    "  ld.shared.f32   %f483, [_ZZ11ds_mla_attnE2ls+44];\n"
    "  setp.leu.f32   %p108, %f483, 0f00000000;\n"
    "  mov.f32   %f4181, 0f00000000;\n"
    "  @%p108 bra   $L__BB1_170;\n"
    "  mov.f32   %f3930, 0f3F800000;\n"
    "  div.rn.f32 %f4181, %f3930, %f483;\n"
    "$L__BB1_170:\n"
    "  mul.f32   %f3932, %f4181, %f4128;\n"
    "  cvt.rn.bf16.f32 %rs63, %f3932;\n"
    "  mul.f32   %f3933, %f4181, %f4129;\n"
    "  cvt.rn.bf16.f32 %rs64, %f3933;\n"
    "  mov.b32   %r599, {%rs63, %rs64};\n"
    "  add.s32   %r600, %r3, 11;\n"
    "  mul.wide.u32   %rd249, %r600, %r101;\n"
    "  add.s64   %rd250, %rd249, %rd6;\n"
    "  cvta.to.global.u64   %rd251, %rd23;\n"
    "  shl.b64   %rd252, %rd250, 10;\n"
    "  add.s64   %rd253, %rd251, %rd252;\n"
    "  mul.wide.u32   %rd254, %r104, 4;\n"
    "  add.s64   %rd255, %rd253, %rd254;\n"
    "  st.global.u32   [%rd255], %r599;\n"
    "$L__BB1_171:\n"
    "  setp.lt.u32   %p109, %r6, 13;\n"
    "  @%p109 bra   $L__BB1_175;\n"
    "  ld.shared.f32   %f486, [_ZZ11ds_mla_attnE2ls+48];\n"
    "  setp.leu.f32   %p110, %f486, 0f00000000;\n"
    "  mov.f32   %f4182, 0f00000000;\n"
    "  @%p110 bra   $L__BB1_174;\n"
    "  mov.f32   %f3936, 0f3F800000;\n"
    "  div.rn.f32 %f4182, %f3936, %f486;\n"
    "$L__BB1_174:\n"
    "  mul.f32   %f3938, %f4182, %f4130;\n"
    "  cvt.rn.bf16.f32 %rs65, %f3938;\n"
    "  mul.f32   %f3939, %f4182, %f4131;\n"
    "  cvt.rn.bf16.f32 %rs66, %f3939;\n"
    "  mov.b32   %r601, {%rs65, %rs66};\n"
    "  add.s32   %r602, %r3, 12;\n"
    "  mul.wide.u32   %rd256, %r602, %r101;\n"
    "  add.s64   %rd257, %rd256, %rd6;\n"
    "  cvta.to.global.u64   %rd258, %rd23;\n"
    "  shl.b64   %rd259, %rd257, 10;\n"
    "  add.s64   %rd260, %rd258, %rd259;\n"
    "  mul.wide.u32   %rd261, %r104, 4;\n"
    "  add.s64   %rd262, %rd260, %rd261;\n"
    "  st.global.u32   [%rd262], %r601;\n"
    "$L__BB1_175:\n"
    "  setp.lt.u32   %p111, %r6, 14;\n"
    "  @%p111 bra   $L__BB1_179;\n"
    "  ld.shared.f32   %f489, [_ZZ11ds_mla_attnE2ls+52];\n"
    "  setp.leu.f32   %p112, %f489, 0f00000000;\n"
    "  mov.f32   %f4183, 0f00000000;\n"
    "  @%p112 bra   $L__BB1_178;\n"
    "  mov.f32   %f3942, 0f3F800000;\n"
    "  div.rn.f32 %f4183, %f3942, %f489;\n"
    "$L__BB1_178:\n"
    "  mul.f32   %f3944, %f4183, %f4132;\n"
    "  cvt.rn.bf16.f32 %rs67, %f3944;\n"
    "  mul.f32   %f3945, %f4183, %f4133;\n"
    "  cvt.rn.bf16.f32 %rs68, %f3945;\n"
    "  mov.b32   %r603, {%rs67, %rs68};\n"
    "  add.s32   %r604, %r3, 13;\n"
    "  mul.wide.u32   %rd263, %r604, %r101;\n"
    "  add.s64   %rd264, %rd263, %rd6;\n"
    "  cvta.to.global.u64   %rd265, %rd23;\n"
    "  shl.b64   %rd266, %rd264, 10;\n"
    "  add.s64   %rd267, %rd265, %rd266;\n"
    "  mul.wide.u32   %rd268, %r104, 4;\n"
    "  add.s64   %rd269, %rd267, %rd268;\n"
    "  st.global.u32   [%rd269], %r603;\n"
    "$L__BB1_179:\n"
    "  setp.lt.u32   %p113, %r6, 15;\n"
    "  @%p113 bra   $L__BB1_183;\n"
    "  ld.shared.f32   %f492, [_ZZ11ds_mla_attnE2ls+56];\n"
    "  setp.leu.f32   %p114, %f492, 0f00000000;\n"
    "  mov.f32   %f4184, 0f00000000;\n"
    "  @%p114 bra   $L__BB1_182;\n"
    "  mov.f32   %f3948, 0f3F800000;\n"
    "  div.rn.f32 %f4184, %f3948, %f492;\n"
    "$L__BB1_182:\n"
    "  mul.f32   %f3950, %f4184, %f4134;\n"
    "  cvt.rn.bf16.f32 %rs69, %f3950;\n"
    "  mul.f32   %f3951, %f4184, %f4135;\n"
    "  cvt.rn.bf16.f32 %rs70, %f3951;\n"
    "  mov.b32   %r605, {%rs69, %rs70};\n"
    "  add.s32   %r606, %r3, 14;\n"
    "  mul.wide.u32   %rd270, %r606, %r101;\n"
    "  add.s64   %rd271, %rd270, %rd6;\n"
    "  cvta.to.global.u64   %rd272, %rd23;\n"
    "  shl.b64   %rd273, %rd271, 10;\n"
    "  add.s64   %rd274, %rd272, %rd273;\n"
    "  mul.wide.u32   %rd275, %r104, 4;\n"
    "  add.s64   %rd276, %rd274, %rd275;\n"
    "  st.global.u32   [%rd276], %r605;\n"
    "$L__BB1_183:\n"
    "  setp.lt.u32   %p115, %r6, 16;\n"
    "  @%p115 bra   $L__BB1_187;\n"
    "  ld.shared.f32   %f495, [_ZZ11ds_mla_attnE2ls+60];\n"
    "  setp.leu.f32   %p116, %f495, 0f00000000;\n"
    "  mov.f32   %f4185, 0f00000000;\n"
    "  @%p116 bra   $L__BB1_186;\n"
    "  mov.f32   %f3954, 0f3F800000;\n"
    "  div.rn.f32 %f4185, %f3954, %f495;\n"
    "$L__BB1_186:\n"
    "  mul.f32   %f3956, %f4185, %f4136;\n"
    "  cvt.rn.bf16.f32 %rs71, %f3956;\n"
    "  mul.f32   %f3957, %f4185, %f4137;\n"
    "  cvt.rn.bf16.f32 %rs72, %f3957;\n"
    "  mov.b32   %r607, {%rs71, %rs72};\n"
    "  add.s32   %r608, %r3, 15;\n"
    "  mul.wide.u32   %rd277, %r608, %r101;\n"
    "  add.s64   %rd278, %rd277, %rd6;\n"
    "  cvta.to.global.u64   %rd279, %rd23;\n"
    "  shl.b64   %rd280, %rd278, 10;\n"
    "  add.s64   %rd281, %rd279, %rd280;\n"
    "  mul.wide.u32   %rd282, %r104, 4;\n"
    "  add.s64   %rd283, %rd281, %rd282;\n"
    "  st.global.u32   [%rd283], %r607;\n"
    "  bra.uni   $L__BB1_187;\n"
    "$L__BB1_89:\n"
    "  ld.param.u64   %rd284, [ds_mla_attn_param_8];\n"
    "  ld.param.u32   %r613, [ds_mla_attn_param_11];\n"
    "  cvt.u64.u32   %rd157, %r103;\n"
    "  mul.lo.s64   %rd158, %rd157, %rd6;\n"
    "  cvt.u64.u32   %rd159, %r99;\n"
    "  add.s64   %rd160, %rd158, %rd159;\n"
    "  cvt.u64.u32   %rd161, %r613;\n"
    "  mul.lo.s64   %rd162, %rd160, %rd161;\n"
    "  cvt.u64.u32   %rd163, %r3;\n"
    "  add.s64   %rd17, %rd162, %rd163;\n"
    "  cvta.to.global.u64   %rd164, %rd284;\n"
    "  shl.b64   %rd165, %rd17, 11;\n"
    "  add.s64   %rd166, %rd164, %rd165;\n"
    "  cvt.u64.u32   %rd18, %r104;\n"
    "  mul.wide.u32   %rd167, %r104, 8;\n"
    "  add.s64   %rd19, %rd166, %rd167;\n"
    "  setp.eq.s32   %p68, %r6, 0;\n"
    "  @%p68 bra   $L__BB1_91;\n"
    "  st.global.v2.f32   [%rd19], {%f4121, %f4120};\n"
    "$L__BB1_91:\n"
    "  setp.lt.u32   %p69, %r6, 2;\n"
    "  @%p69 bra   $L__BB1_93;\n"
    "  st.global.v2.f32   [%rd19+2048], {%f4119, %f4118};\n"
    "$L__BB1_93:\n"
    "  setp.lt.u32   %p70, %r6, 3;\n"
    "  @%p70 bra   $L__BB1_95;\n"
    "  st.global.v2.f32   [%rd19+4096], {%f4117, %f4116};\n"
    "$L__BB1_95:\n"
    "  setp.lt.u32   %p71, %r6, 4;\n"
    "  @%p71 bra   $L__BB1_97;\n"
    "  st.global.v2.f32   [%rd19+6144], {%f4115, %f4114};\n"
    "$L__BB1_97:\n"
    "  setp.lt.u32   %p72, %r6, 5;\n"
    "  @%p72 bra   $L__BB1_99;\n"
    "  st.global.v2.f32   [%rd19+8192], {%f4113, %f4112};\n"
    "$L__BB1_99:\n"
    "  setp.lt.u32   %p73, %r6, 6;\n"
    "  @%p73 bra   $L__BB1_101;\n"
    "  st.global.v2.f32   [%rd19+10240], {%f4111, %f4110};\n"
    "$L__BB1_101:\n"
    "  setp.lt.u32   %p74, %r6, 7;\n"
    "  @%p74 bra   $L__BB1_103;\n"
    "  st.global.v2.f32   [%rd19+12288], {%f4109, %f4108};\n"
    "$L__BB1_103:\n"
    "  setp.lt.u32   %p75, %r6, 8;\n"
    "  @%p75 bra   $L__BB1_105;\n"
    "  st.global.v2.f32   [%rd19+14336], {%f4107, %f4106};\n"
    "$L__BB1_105:\n"
    "  setp.lt.u32   %p76, %r6, 9;\n"
    "  @%p76 bra   $L__BB1_107;\n"
    "  st.global.v2.f32   [%rd19+16384], {%f4122, %f4123};\n"
    "$L__BB1_107:\n"
    "  setp.lt.u32   %p77, %r6, 10;\n"
    "  @%p77 bra   $L__BB1_109;\n"
    "  st.global.v2.f32   [%rd19+18432], {%f4124, %f4125};\n"
    "$L__BB1_109:\n"
    "  setp.lt.u32   %p78, %r6, 11;\n"
    "  @%p78 bra   $L__BB1_111;\n"
    "  st.global.v2.f32   [%rd19+20480], {%f4126, %f4127};\n"
    "$L__BB1_111:\n"
    "  setp.lt.u32   %p79, %r6, 12;\n"
    "  @%p79 bra   $L__BB1_113;\n"
    "  st.global.v2.f32   [%rd19+22528], {%f4128, %f4129};\n"
    "$L__BB1_113:\n"
    "  setp.lt.u32   %p80, %r6, 13;\n"
    "  @%p80 bra   $L__BB1_115;\n"
    "  st.global.v2.f32   [%rd19+24576], {%f4130, %f4131};\n"
    "$L__BB1_115:\n"
    "  setp.lt.u32   %p81, %r6, 14;\n"
    "  @%p81 bra   $L__BB1_117;\n"
    "  st.global.v2.f32   [%rd19+26624], {%f4132, %f4133};\n"
    "$L__BB1_117:\n"
    "  setp.lt.u32   %p82, %r6, 15;\n"
    "  @%p82 bra   $L__BB1_119;\n"
    "  st.global.v2.f32   [%rd19+28672], {%f4134, %f4135};\n"
    "$L__BB1_119:\n"
    "  setp.lt.u32   %p83, %r6, 16;\n"
    "  @%p83 bra   $L__BB1_121;\n"
    "  st.global.v2.f32   [%rd19+30720], {%f4136, %f4137};\n"
    "$L__BB1_121:\n"
    "  setp.ge.u32   %p84, %r104, %r6;\n"
    "  @%p84 bra   $L__BB1_187;\n"
    "  shl.b32   %r619, %r104, 2;\n"
    "  mov.u32   %r618, _ZZ11ds_mla_attnE2ls;\n"
    "  add.s32   %r617, %r618, %r619;\n"
    "  ld.param.u64   %rd285, [ds_mla_attn_param_9];\n"
    "  shl.b32   %r616, %r104, 2;\n"
    "  mov.u32   %r615, _ZZ11ds_mla_attnE2ms;\n"
    "  add.s32   %r614, %r615, %r616;\n"
    "  ld.shared.f32   %f3860, [%r614];\n"
    "  add.s64   %rd168, %rd17, %rd18;\n"
    "  cvta.to.global.u64   %rd169, %rd285;\n"
    "  shl.b64   %rd170, %rd168, 3;\n"
    "  add.s64   %rd171, %rd169, %rd170;\n"
    "  st.global.f32   [%rd171], %f3860;\n"
    "  ld.shared.f32   %f3861, [%r617];\n"
    "  st.global.f32   [%rd171+4], %f3861;\n"
    "$L__BB1_187:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ds_mla_combine(\n"
    "  .param .u64 ds_mla_combine_param_0,\n"
    "  .param .u64 ds_mla_combine_param_1,\n"
    "  .param .u64 ds_mla_combine_param_2,\n"
    "  .param .u32 ds_mla_combine_param_3,\n"
    "  .param .u32 ds_mla_combine_param_4\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<19>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<325>;\n"
    "  .reg .b32   %r<68>;\n"
    "  .reg .b64   %rd<140>;\n"
    "  ld.param.u64   %rd25, [ds_mla_combine_param_0];\n"
    "  ld.param.u64   %rd26, [ds_mla_combine_param_1];\n"
    "  ld.param.u32   %r23, [ds_mla_combine_param_3];\n"
    "  ld.param.u32   %r24, [ds_mla_combine_param_4];\n"
    "  mov.u32 %r25, %ctaid.x;\n"
    "  mov.u32 %r26, %nctaid.x;\n"
    "  mov.u32 %r27, %ctaid.y;\n"
    "  mov.u32 %r28, %tid.x;\n"
    "  mov.u32   %r29, -8388608;\n"
    "  mov.b32 %f273, %r29;\n"
    "  setp.eq.s32   %p1, %r24, 0;\n"
    "  @%p1 bra   $L__BB2_7;\n"
    "  mul.wide.u32   %rd1, %r25, %r24;\n"
    "  cvt.u64.u32   %rd2, %r23;\n"
    "  cvt.u64.u32   %rd3, %r27;\n"
    "  and.b32    %r63, %r24, 3;\n"
    "  add.s32   %r31, %r24, -1;\n"
    "  setp.lt.u32   %p2, %r31, 3;\n"
    "  mov.u32   %r62, 0;\n"
    "  @%p2 bra   $L__BB2_4;\n"
    "  sub.s32   %r61, %r24, %r63;\n"
    "  cvta.to.global.u64   %rd4, %rd26;\n"
    "  mov.u32   %r62, 0;\n"
    "$L__BB2_3:\n"
    "  cvt.u64.u32   %rd28, %r62;\n"
    "  add.s64   %rd29, %rd1, %rd28;\n"
    "  mul.lo.s64   %rd30, %rd29, %rd2;\n"
    "  add.s64   %rd31, %rd30, %rd3;\n"
    "  shl.b64   %rd32, %rd31, 3;\n"
    "  add.s64   %rd33, %rd4, %rd32;\n"
    "  ld.global.nc.f32   %f95, [%rd33];\n"
    "  max.f32 %f93, %f273, %f95;\n"
    "  add.s32   %r33, %r62, 1;\n"
    "  cvt.u64.u32   %rd34, %r33;\n"
    "  add.s64   %rd35, %rd1, %rd34;\n"
    "  mul.lo.s64   %rd36, %rd35, %rd2;\n"
    "  add.s64   %rd37, %rd36, %rd3;\n"
    "  shl.b64   %rd38, %rd37, 3;\n"
    "  add.s64   %rd39, %rd4, %rd38;\n"
    "  ld.global.nc.f32   %f98, [%rd39];\n"
    "  max.f32 %f96, %f93, %f98;\n"
    "  add.s32   %r34, %r62, 2;\n"
    "  cvt.u64.u32   %rd40, %r34;\n"
    "  add.s64   %rd41, %rd1, %rd40;\n"
    "  mul.lo.s64   %rd42, %rd41, %rd2;\n"
    "  add.s64   %rd43, %rd42, %rd3;\n"
    "  shl.b64   %rd44, %rd43, 3;\n"
    "  add.s64   %rd45, %rd4, %rd44;\n"
    "  ld.global.nc.f32   %f101, [%rd45];\n"
    "  max.f32 %f99, %f96, %f101;\n"
    "  add.s32   %r35, %r62, 3;\n"
    "  cvt.u64.u32   %rd46, %r35;\n"
    "  add.s64   %rd47, %rd1, %rd46;\n"
    "  mul.lo.s64   %rd48, %rd47, %rd2;\n"
    "  add.s64   %rd49, %rd48, %rd3;\n"
    "  shl.b64   %rd50, %rd49, 3;\n"
    "  add.s64   %rd51, %rd4, %rd50;\n"
    "  ld.global.nc.f32   %f104, [%rd51];\n"
    "  max.f32 %f273, %f99, %f104;\n"
    "  add.s32   %r62, %r62, 4;\n"
    "  add.s32   %r61, %r61, -4;\n"
    "  setp.ne.s32   %p3, %r61, 0;\n"
    "  @%p3 bra   $L__BB2_3;\n"
    "$L__BB2_4:\n"
    "  setp.eq.s32   %p4, %r63, 0;\n"
    "  @%p4 bra   $L__BB2_7;\n"
    "  ld.param.u64   %rd135, [ds_mla_combine_param_1];\n"
    "  cvt.u64.u32   %rd52, %r62;\n"
    "  add.s64   %rd53, %rd1, %rd52;\n"
    "  mul.lo.s64   %rd54, %rd53, %rd2;\n"
    "  add.s64   %rd55, %rd54, %rd3;\n"
    "  cvta.to.global.u64   %rd56, %rd135;\n"
    "  shl.b64   %rd57, %rd55, 3;\n"
    "  add.s64   %rd137, %rd56, %rd57;\n"
    "  shl.b64   %rd6, %rd2, 3;\n"
    "$L__BB2_6:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.f32   %f107, [%rd137];\n"
    "  max.f32 %f273, %f273, %f107;\n"
    "  add.s64   %rd137, %rd137, %rd6;\n"
    "  add.s32   %r63, %r63, -1;\n"
    "  setp.ne.s32   %p5, %r63, 0;\n"
    "  @%p5 bra   $L__BB2_6;\n"
    "$L__BB2_7:\n"
    "  mov.u32   %r56, -8388608;\n"
    "  mov.b32 %f108, %r56;\n"
    "  setp.eq.f32   %p6, %f273, %f108;\n"
    "  or.pred    %p8, %p6, %p1;\n"
    "  mov.f32   %f279, 0f00000000;\n"
    "  mov.f32   %f280, %f279;\n"
    "  mov.f32   %f281, %f279;\n"
    "  mov.f32   %f282, %f279;\n"
    "  mov.f32   %f283, %f279;\n"
    "  @%p8 bra   $L__BB2_24;\n"
    "  ld.param.u32   %r57, [ds_mla_combine_param_4];\n"
    "  add.s32   %r38, %r57, -1;\n"
    "  setp.lt.u32   %p9, %r38, 3;\n"
    "  mov.f32   %f283, 0f00000000;\n"
    "  mov.u32   %r66, 0;\n"
    "  mov.f32   %f282, %f283;\n"
    "  mov.f32   %f281, %f283;\n"
    "  mov.f32   %f280, %f283;\n"
    "  mov.f32   %f279, %f283;\n"
    "  @%p9 bra   $L__BB2_19;\n"
    "  ld.param.u64   %rd136, [ds_mla_combine_param_1];\n"
    "  ld.param.u32   %r59, [ds_mla_combine_param_3];\n"
    "  ld.param.u32   %r58, [ds_mla_combine_param_4];\n"
    "  and.b32    %r40, %r58, 3;\n"
    "  sub.s32   %r65, %r58, %r40;\n"
    "  mov.f32   %f283, 0f00000000;\n"
    "  mov.u32   %r66, 0;\n"
    "  mul.wide.u32   %rd58, %r25, %r58;\n"
    "  cvt.u64.u32   %rd61, %r59;\n"
    "  cvt.u64.u32   %rd63, %r27;\n"
    "  cvta.to.global.u64   %rd64, %rd136;\n"
    "$L__BB2_10:\n"
    "  cvt.u64.u32   %rd59, %r66;\n"
    "  add.s64   %rd60, %rd58, %rd59;\n"
    "  mul.lo.s64   %rd62, %rd60, %rd61;\n"
    "  add.s64   %rd9, %rd62, %rd63;\n"
    "  shl.b64   %rd65, %rd9, 3;\n"
    "  add.s64   %rd10, %rd64, %rd65;\n"
    "  ld.global.nc.f32   %f14, [%rd10];\n"
    "  mov.u32   %r41, -8388608;\n"
    "  mov.b32 %f125, %r41;\n"
    "  setp.eq.f32   %p10, %f14, %f125;\n"
    "  @%p10 bra   $L__BB2_12;\n"
    "  sub.f32   %f127, %f14, %f273;\n"
    "  ex2.approx.ftz.f32 %f126, %f127;\n"
    "  ld.global.nc.f32   %f129, [%rd10+4];\n"
    "  fma.rn.f32 %f279, %f129, %f126, %f279;\n"
    "  cvta.to.global.u64   %rd66, %rd25;\n"
    "  shl.b64   %rd67, %rd9, 11;\n"
    "  add.s64   %rd68, %rd66, %rd67;\n"
    "  mul.wide.u32   %rd69, %r28, 16;\n"
    "  add.s64   %rd70, %rd68, %rd69;\n"
    "  ld.global.nc.v4.f32   {%f148, %f149, %f150, %f151}, [%rd70];\n"
    "  fma.rn.f32 %f280, %f148, %f126, %f280;\n"
    "  fma.rn.f32 %f281, %f149, %f126, %f281;\n"
    "  fma.rn.f32 %f282, %f150, %f126, %f282;\n"
    "  fma.rn.f32 %f283, %f151, %f126, %f283;\n"
    "$L__BB2_12:\n"
    "  add.s32   %r43, %r66, 1;\n"
    "  cvt.u64.u32   %rd71, %r43;\n"
    "  add.s64   %rd73, %rd58, %rd71;\n"
    "  mul.lo.s64   %rd75, %rd73, %rd61;\n"
    "  add.s64   %rd11, %rd75, %rd63;\n"
    "  shl.b64   %rd78, %rd11, 3;\n"
    "  add.s64   %rd12, %rd64, %rd78;\n"
    "  ld.global.nc.f32   %f25, [%rd12];\n"
    "  mov.b32 %f152, %r41;\n"
    "  setp.eq.f32   %p11, %f25, %f152;\n"
    "  @%p11 bra   $L__BB2_14;\n"
    "  sub.f32   %f154, %f25, %f273;\n"
    "  ex2.approx.ftz.f32 %f153, %f154;\n"
    "  ld.global.nc.f32   %f156, [%rd12+4];\n"
    "  fma.rn.f32 %f279, %f156, %f153, %f279;\n"
    "  cvta.to.global.u64   %rd79, %rd25;\n"
    "  shl.b64   %rd80, %rd11, 11;\n"
    "  add.s64   %rd81, %rd79, %rd80;\n"
    "  mul.wide.u32   %rd82, %r28, 16;\n"
    "  add.s64   %rd83, %rd81, %rd82;\n"
    "  ld.global.nc.v4.f32   {%f175, %f176, %f177, %f178}, [%rd83];\n"
    "  fma.rn.f32 %f280, %f175, %f153, %f280;\n"
    "  fma.rn.f32 %f281, %f176, %f153, %f281;\n"
    "  fma.rn.f32 %f282, %f177, %f153, %f282;\n"
    "  fma.rn.f32 %f283, %f178, %f153, %f283;\n"
    "$L__BB2_14:\n"
    "  add.s32   %r45, %r66, 2;\n"
    "  cvt.u64.u32   %rd84, %r45;\n"
    "  add.s64   %rd86, %rd58, %rd84;\n"
    "  mul.lo.s64   %rd88, %rd86, %rd61;\n"
    "  add.s64   %rd13, %rd88, %rd63;\n"
    "  shl.b64   %rd91, %rd13, 3;\n"
    "  add.s64   %rd14, %rd64, %rd91;\n"
    "  ld.global.nc.f32   %f36, [%rd14];\n"
    "  mov.u32   %r44, -8388608;\n"
    "  mov.b32 %f179, %r44;\n"
    "  setp.eq.f32   %p12, %f36, %f179;\n"
    "  @%p12 bra   $L__BB2_16;\n"
    "  sub.f32   %f181, %f36, %f273;\n"
    "  ex2.approx.ftz.f32 %f180, %f181;\n"
    "  ld.global.nc.f32   %f183, [%rd14+4];\n"
    "  fma.rn.f32 %f279, %f183, %f180, %f279;\n"
    "  cvta.to.global.u64   %rd92, %rd25;\n"
    "  shl.b64   %rd93, %rd13, 11;\n"
    "  add.s64   %rd94, %rd92, %rd93;\n"
    "  mul.wide.u32   %rd95, %r28, 16;\n"
    "  add.s64   %rd96, %rd94, %rd95;\n"
    "  ld.global.nc.v4.f32   {%f202, %f203, %f204, %f205}, [%rd96];\n"
    "  fma.rn.f32 %f280, %f202, %f180, %f280;\n"
    "  fma.rn.f32 %f281, %f203, %f180, %f281;\n"
    "  fma.rn.f32 %f282, %f204, %f180, %f282;\n"
    "  fma.rn.f32 %f283, %f205, %f180, %f283;\n"
    "$L__BB2_16:\n"
    "  add.s32   %r47, %r66, 3;\n"
    "  cvt.u64.u32   %rd97, %r47;\n"
    "  add.s64   %rd99, %rd58, %rd97;\n"
    "  mul.lo.s64   %rd101, %rd99, %rd61;\n"
    "  add.s64   %rd15, %rd101, %rd63;\n"
    "  shl.b64   %rd104, %rd15, 3;\n"
    "  add.s64   %rd16, %rd64, %rd104;\n"
    "  ld.global.nc.f32   %f47, [%rd16];\n"
    "  mov.b32 %f206, %r44;\n"
    "  setp.eq.f32   %p13, %f47, %f206;\n"
    "  @%p13 bra   $L__BB2_18;\n"
    "  sub.f32   %f208, %f47, %f273;\n"
    "  ex2.approx.ftz.f32 %f207, %f208;\n"
    "  ld.global.nc.f32   %f210, [%rd16+4];\n"
    "  fma.rn.f32 %f279, %f210, %f207, %f279;\n"
    "  cvta.to.global.u64   %rd105, %rd25;\n"
    "  shl.b64   %rd106, %rd15, 11;\n"
    "  add.s64   %rd107, %rd105, %rd106;\n"
    "  mul.wide.u32   %rd108, %r28, 16;\n"
    "  add.s64   %rd109, %rd107, %rd108;\n"
    "  ld.global.nc.v4.f32   {%f229, %f230, %f231, %f232}, [%rd109];\n"
    "  fma.rn.f32 %f280, %f229, %f207, %f280;\n"
    "  fma.rn.f32 %f281, %f230, %f207, %f281;\n"
    "  fma.rn.f32 %f282, %f231, %f207, %f282;\n"
    "  fma.rn.f32 %f283, %f232, %f207, %f283;\n"
    "$L__BB2_18:\n"
    "  add.s32   %r66, %r66, 4;\n"
    "  add.s32   %r65, %r65, -4;\n"
    "  setp.ne.s32   %p14, %r65, 0;\n"
    "  @%p14 bra   $L__BB2_10;\n"
    "$L__BB2_19:\n"
    "  ld.param.u32   %r53, [ds_mla_combine_param_4];\n"
    "  and.b32    %r67, %r53, 3;\n"
    "  setp.eq.s32   %p15, %r67, 0;\n"
    "  @%p15 bra   $L__BB2_24;\n"
    "  ld.param.u64   %rd133, [ds_mla_combine_param_1];\n"
    "  ld.param.u32   %r55, [ds_mla_combine_param_3];\n"
    "  ld.param.u32   %r54, [ds_mla_combine_param_4];\n"
    "  mul.wide.u32   %rd110, %r28, 4;\n"
    "  mul.wide.u32   %rd111, %r25, %r54;\n"
    "  cvt.u64.u32   %rd112, %r66;\n"
    "  add.s64   %rd113, %rd111, %rd112;\n"
    "  cvt.u64.u32   %rd114, %r55;\n"
    "  mul.lo.s64   %rd115, %rd113, %rd114;\n"
    "  cvt.u64.u32   %rd116, %r27;\n"
    "  add.s64   %rd117, %rd115, %rd116;\n"
    "  shl.b64   %rd118, %rd117, 9;\n"
    "  add.s64   %rd119, %rd110, %rd118;\n"
    "  cvta.to.global.u64   %rd120, %rd25;\n"
    "  shl.b64   %rd121, %rd119, 2;\n"
    "  add.s64   %rd139, %rd120, %rd121;\n"
    "  mul.wide.u32   %rd18, %r55, 2048;\n"
    "  cvta.to.global.u64   %rd122, %rd133;\n"
    "  shl.b64   %rd123, %rd117, 3;\n"
    "  add.s64   %rd124, %rd122, %rd123;\n"
    "  add.s64   %rd138, %rd124, 4;\n"
    "  mul.wide.u32   %rd20, %r55, 8;\n"
    "$L__BB2_21:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.f32   %f73, [%rd138+-4];\n"
    "  mov.u32   %r49, -8388608;\n"
    "  mov.b32 %f233, %r49;\n"
    "  setp.eq.f32   %p16, %f73, %f233;\n"
    "  @%p16 bra   $L__BB2_23;\n"
    "  sub.f32   %f235, %f73, %f273;\n"
    "  ex2.approx.ftz.f32 %f234, %f235;\n"
    "  ld.global.nc.f32   %f237, [%rd138];\n"
    "  fma.rn.f32 %f279, %f237, %f234, %f279;\n"
    "  ld.global.nc.v4.f32   {%f256, %f257, %f258, %f259}, [%rd139];\n"
    "  fma.rn.f32 %f280, %f256, %f234, %f280;\n"
    "  fma.rn.f32 %f281, %f257, %f234, %f281;\n"
    "  fma.rn.f32 %f282, %f258, %f234, %f282;\n"
    "  fma.rn.f32 %f283, %f259, %f234, %f283;\n"
    "$L__BB2_23:\n"
    "  add.s64   %rd139, %rd139, %rd18;\n"
    "  add.s64   %rd138, %rd138, %rd20;\n"
    "  add.s32   %r67, %r67, -1;\n"
    "  setp.ne.s32   %p17, %r67, 0;\n"
    "  @%p17 bra   $L__BB2_21;\n"
    "$L__BB2_24:\n"
    "  mov.f32   %f324, 0f00000000;\n"
    "  setp.leu.f32   %p18, %f279, 0f00000000;\n"
    "  @%p18 bra   $L__BB2_26;\n"
    "  mov.f32   %f262, 0f3F800000;\n"
    "  div.rn.f32 %f324, %f262, %f279;\n"
    "$L__BB2_26:\n"
    "  ld.param.u64   %rd134, [ds_mla_combine_param_2];\n"
    "  mul.wide.u32   %rd125, %r27, %r26;\n"
    "  cvt.u64.u32   %rd126, %r25;\n"
    "  add.s64   %rd127, %rd125, %rd126;\n"
    "  cvta.to.global.u64   %rd128, %rd134;\n"
    "  shl.b64   %rd129, %rd127, 10;\n"
    "  add.s64   %rd130, %rd128, %rd129;\n"
    "  shl.b32   %r50, %r28, 1;\n"
    "  mul.wide.u32   %rd131, %r50, 4;\n"
    "  add.s64   %rd132, %rd130, %rd131;\n"
    "  mul.f32   %f264, %f280, %f324;\n"
    "  cvt.rn.bf16.f32 %rs1, %f264;\n"
    "  mul.f32   %f265, %f281, %f324;\n"
    "  cvt.rn.bf16.f32 %rs2, %f265;\n"
    "  mov.b32   %r51, {%rs1, %rs2};\n"
    "  st.global.u32   [%rd132], %r51;\n"
    "  mul.f32   %f266, %f282, %f324;\n"
    "  cvt.rn.bf16.f32 %rs3, %f266;\n"
    "  mul.f32   %f267, %f283, %f324;\n"
    "  cvt.rn.bf16.f32 %rs4, %f267;\n"
    "  mov.b32   %r52, {%rs3, %rs4};\n"
    "  st.global.u32   [%rd132+4], %r52;\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ds_route(\n"
    "  .param .u64 ds_route_param_0,\n"
    "  .param .u64 ds_route_param_1,\n"
    "  .param .u64 ds_route_param_2,\n"
    "  .param .u64 ds_route_param_3,\n"
    "  .param .u32 ds_route_param_4,\n"
    "  .param .u32 ds_route_param_5,\n"
    "  .param .u32 ds_route_param_6,\n"
    "  .param .u32 ds_route_param_7,\n"
    "  .param .u32 ds_route_param_8,\n"
    "  .param .f32 ds_route_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<119>;\n"
    "  .reg .f32   %f<119>;\n"
    "  .reg .b32   %r<230>;\n"
    "  .reg .b64   %rd<22>;\n"
    "  .shared .align 4 .b8 _ZZ8ds_routeE2ss[1024];\n"
    "  .shared .align 4 .b8 _ZZ8ds_routeE2cc[1024];\n"
    "  .shared .align 4 .b8 _ZZ8ds_routeE2gs[256];\n"
    "  .shared .align 4 .b8 _ZZ8ds_routeE2ws[64];\n"
    "  .shared .align 4 .b8 _ZZ8ds_routeE2is[64];\n"
    "  .shared .align 4 .b8 _ZZ8ds_routeE4gsel[256];\n"
    "  ld.param.u64   %rd1, [ds_route_param_0];\n"
    "  ld.param.u64   %rd2, [ds_route_param_1];\n"
    "  ld.param.u64   %rd3, [ds_route_param_2];\n"
    "  ld.param.u64   %rd4, [ds_route_param_3];\n"
    "  ld.param.u32   %r81, [ds_route_param_4];\n"
    "  ld.param.u32   %r82, [ds_route_param_5];\n"
    "  ld.param.u32   %r83, [ds_route_param_6];\n"
    "  ld.param.u32   %r84, [ds_route_param_7];\n"
    "  ld.param.u32   %r85, [ds_route_param_8];\n"
    "  ld.param.f32   %f49, [ds_route_param_9];\n"
    "  mov.u32 %r86, %ctaid.x;\n"
    "  mov.u32 %r87, %tid.x;\n"
    "  div.u32   %r3, %r81, %r82;\n"
    "  setp.ge.u32   %p23, %r87, %r81;\n"
    "  mov.f32   %f99, 0f80000000;\n"
    "  @%p23 bra   $L__BB3_2;\n"
    "  cvta.to.global.u64   %rd5, %rd1;\n"
    "  mul.wide.u32   %rd6, %r86, %r81;\n"
    "  cvt.u64.u32   %rd7, %r87;\n"
    "  add.s64   %rd8, %rd6, %rd7;\n"
    "  shl.b64   %rd9, %rd8, 2;\n"
    "  add.s64   %rd10, %rd5, %rd9;\n"
    "  ld.global.nc.f32   %f51, [%rd10];\n"
    "  mul.f32   %f99, %f51, 0fBFB8AA3B;\n"
    "$L__BB3_2:\n"
    "  ex2.approx.f32 %f52, %f99;\n"
    "  add.f32   %f56, %f52, 0f3F800000;\n"
    "  mov.f32   %f55, 0f3F800000;\n"
    "  div.rn.f32 %f54, %f55, %f56;\n"
    "  setp.num.f32   %p24, %f54, %f54;\n"
    "  setp.lt.u32   %p25, %r87, %r81;\n"
    "  and.pred    %p1, %p25, %p24;\n"
    "  @%p1 bra   $L__BB3_4;\n"
    "  bra.uni   $L__BB3_3;\n"
    "$L__BB3_4:\n"
    "  cvta.to.global.u64   %rd11, %rd2;\n"
    "  mul.wide.u32   %rd12, %r87, 4;\n"
    "  add.s64   %rd13, %rd11, %rd12;\n"
    "  ld.global.nc.f32   %f58, [%rd13];\n"
    "  add.f32   %f101, %f54, %f58;\n"
    "  bra.uni   $L__BB3_5;\n"
    "$L__BB3_3:\n"
    "  mov.u32   %r88, -8388608;\n"
    "  mov.b32 %f101, %r88;\n"
    "$L__BB3_5:\n"
    "  shl.b32   %r89, %r87, 2;\n"
    "  mov.u32   %r90, _ZZ8ds_routeE2ss;\n"
    "  add.s32   %r91, %r90, %r89;\n"
    "  selp.f32   %f59, %f54, 0f00000000, %p1;\n"
    "  st.shared.f32   [%r91], %f59;\n"
    "  setp.num.f32   %p26, %f101, %f101;\n"
    "  @%p26 bra   $L__BB3_7;\n"
    "  mov.u32   %r92, -8388608;\n"
    "  mov.b32 %f101, %r92;\n"
    "$L__BB3_7:\n"
    "  mov.u32   %r94, _ZZ8ds_routeE2cc;\n"
    "  add.s32   %r95, %r94, %r89;\n"
    "  st.shared.f32   [%r95], %f101;\n"
    "  mov.u32   %r96, _ZZ8ds_routeE2ws;\n"
    "  add.s32   %r4, %r96, %r89;\n"
    "  mov.u32   %r97, _ZZ8ds_routeE2is;\n"
    "  add.s32   %r5, %r97, %r89;\n"
    "  setp.gt.u32   %p27, %r87, 15;\n"
    "  @%p27 bra   $L__BB3_9;\n"
    "  mov.u32   %r98, 0;\n"
    "  st.shared.u32   [%r4], %r98;\n"
    "  st.shared.u32   [%r5], %r98;\n"
    "$L__BB3_9:\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p29, %r87, %r82;\n"
    "  mov.pred   %p108, 0;\n"
    "  @%p29 bra   $L__BB3_18;\n"
    "  mov.u32   %r100, -8388608;\n"
    "  mov.b32 %f104, %r100;\n"
    "  mov.b32 %f111, %r100;\n"
    "  setp.gt.u32   %p30, %r82, %r81;\n"
    "  @%p30 bra   $L__BB3_17;\n"
    "  mul.lo.s32   %r6, %r3, %r87;\n"
    "  max.u32   %r7, %r3, 1;\n"
    "  add.s32   %r102, %r7, -1;\n"
    "  and.b32    %r202, %r7, 3;\n"
    "  setp.lt.u32   %p31, %r102, 3;\n"
    "  mov.u32   %r200, 0;\n"
    "  @%p31 bra   $L__BB3_14;\n"
    "  sub.s32   %r199, %r7, %r202;\n"
    "  mov.u32   %r200, 0;\n"
    "$L__BB3_13:\n"
    "  add.s32   %r104, %r200, %r6;\n"
    "  shl.b32   %r105, %r104, 2;\n"
    "  add.s32   %r107, %r94, %r105;\n"
    "  ld.shared.f32   %f64, [%r107];\n"
    "  setp.gt.f32   %p32, %f64, %f104;\n"
    "  setp.gt.f32   %p33, %f64, %f111;\n"
    "  selp.f32   %f65, %f64, %f111, %p33;\n"
    "  selp.f32   %f66, %f64, %f104, %p32;\n"
    "  selp.f32   %f67, %f104, %f65, %p32;\n"
    "  ld.shared.f32   %f68, [%r107+4];\n"
    "  setp.gt.f32   %p34, %f68, %f66;\n"
    "  setp.gt.f32   %p35, %f68, %f67;\n"
    "  selp.f32   %f69, %f68, %f67, %p35;\n"
    "  selp.f32   %f70, %f68, %f66, %p34;\n"
    "  selp.f32   %f71, %f66, %f69, %p34;\n"
    "  ld.shared.f32   %f72, [%r107+8];\n"
    "  setp.gt.f32   %p36, %f72, %f70;\n"
    "  setp.gt.f32   %p37, %f72, %f71;\n"
    "  selp.f32   %f73, %f72, %f71, %p37;\n"
    "  selp.f32   %f74, %f72, %f70, %p36;\n"
    "  selp.f32   %f75, %f70, %f73, %p36;\n"
    "  ld.shared.f32   %f76, [%r107+12];\n"
    "  setp.gt.f32   %p38, %f76, %f74;\n"
    "  setp.gt.f32   %p39, %f76, %f75;\n"
    "  selp.f32   %f77, %f76, %f75, %p39;\n"
    "  selp.f32   %f104, %f76, %f74, %p38;\n"
    "  selp.f32   %f111, %f74, %f77, %p38;\n"
    "  add.s32   %r200, %r200, 4;\n"
    "  add.s32   %r199, %r199, -4;\n"
    "  setp.ne.s32   %p40, %r199, 0;\n"
    "  @%p40 bra   $L__BB3_13;\n"
    "$L__BB3_14:\n"
    "  setp.eq.s32   %p41, %r202, 0;\n"
    "  @%p41 bra   $L__BB3_17;\n"
    "  mov.f32   %f109, %f104;\n"
    "$L__BB3_16:\n"
    "  .pragma \"nounroll\";\n"
    "  add.s32   %r108, %r200, %r6;\n"
    "  shl.b32   %r109, %r108, 2;\n"
    "  add.s32   %r111, %r94, %r109;\n"
    "  ld.shared.f32   %f78, [%r111];\n"
    "  setp.gt.f32   %p42, %f78, %f109;\n"
    "  setp.gt.f32   %p43, %f78, %f111;\n"
    "  selp.f32   %f79, %f78, %f111, %p43;\n"
    "  selp.f32   %f104, %f78, %f109, %p42;\n"
    "  selp.f32   %f111, %f109, %f79, %p42;\n"
    "  add.s32   %r200, %r200, 1;\n"
    "  add.s32   %r202, %r202, -1;\n"
    "  setp.ne.s32   %p44, %r202, 0;\n"
    "  mov.f32   %f109, %f104;\n"
    "  @%p44 bra   $L__BB3_16;\n"
    "$L__BB3_17:\n"
    "  mov.u32   %r113, _ZZ8ds_routeE2gs;\n"
    "  add.s32   %r114, %r113, %r89;\n"
    "  add.f32   %f80, %f104, %f111;\n"
    "  st.shared.f32   [%r114], %f80;\n"
    "  mov.pred   %p108, -1;\n"
    "$L__BB3_18:\n"
    "  bar.sync 0;\n"
    "  not.pred   %p46, %p108;\n"
    "  @%p46 bra   $L__BB3_37;\n"
    "  mov.u32   %r117, _ZZ8ds_routeE2gs;\n"
    "  add.s32   %r118, %r117, %r89;\n"
    "  ld.shared.f32   %f25, [%r118];\n"
    "  mov.u32   %r213, 0;\n"
    "  setp.eq.s32   %p47, %r82, 0;\n"
    "  @%p47 bra   $L__BB3_36;\n"
    "  add.s32   %r122, %r82, -1;\n"
    "  setp.lt.u32   %p48, %r122, 3;\n"
    "  mov.u32   %r207, 0;\n"
    "  mov.u32   %r213, %r207;\n"
    "  @%p48 bra   $L__BB3_31;\n"
    "  and.b32    %r125, %r82, 3;\n"
    "  sub.s32   %r205, %r82, %r125;\n"
    "  mov.u32   %r207, 0;\n"
    "$L__BB3_22:\n"
    "  shl.b32   %r126, %r207, 2;\n"
    "  add.s32   %r23, %r117, %r126;\n"
    "  ld.shared.f32   %f26, [%r23];\n"
    "  setp.gt.f32   %p50, %f26, %f25;\n"
    "  mov.pred   %p110, -1;\n"
    "  mov.pred   %p109, %p110;\n"
    "  @%p50 bra   $L__BB3_24;\n"
    "  setp.eq.f32   %p51, %f26, %f25;\n"
    "  setp.lt.u32   %p52, %r207, %r87;\n"
    "  and.pred    %p109, %p52, %p51;\n"
    "$L__BB3_24:\n"
    "  selp.u32   %r128, 1, 0, %p109;\n"
    "  add.s32   %r24, %r213, %r128;\n"
    "  ld.shared.f32   %f27, [%r23+4];\n"
    "  setp.gt.f32   %p54, %f27, %f25;\n"
    "  @%p54 bra   $L__BB3_26;\n"
    "  setp.eq.f32   %p55, %f27, %f25;\n"
    "  add.s32   %r129, %r207, 1;\n"
    "  setp.lt.u32   %p56, %r129, %r87;\n"
    "  and.pred    %p110, %p56, %p55;\n"
    "$L__BB3_26:\n"
    "  selp.u32   %r130, 1, 0, %p110;\n"
    "  add.s32   %r25, %r24, %r130;\n"
    "  ld.shared.f32   %f28, [%r23+8];\n"
    "  setp.gt.f32   %p58, %f28, %f25;\n"
    "  mov.pred   %p112, -1;\n"
    "  mov.pred   %p111, %p112;\n"
    "  @%p58 bra   $L__BB3_28;\n"
    "  setp.eq.f32   %p59, %f28, %f25;\n"
    "  add.s32   %r131, %r207, 2;\n"
    "  setp.lt.u32   %p60, %r131, %r87;\n"
    "  and.pred    %p111, %p60, %p59;\n"
    "$L__BB3_28:\n"
    "  selp.u32   %r132, 1, 0, %p111;\n"
    "  add.s32   %r26, %r25, %r132;\n"
    "  ld.shared.f32   %f29, [%r23+12];\n"
    "  setp.gt.f32   %p62, %f29, %f25;\n"
    "  @%p62 bra   $L__BB3_30;\n"
    "  setp.eq.f32   %p63, %f29, %f25;\n"
    "  add.s32   %r133, %r207, 3;\n"
    "  setp.lt.u32   %p64, %r133, %r87;\n"
    "  and.pred    %p112, %p64, %p63;\n"
    "$L__BB3_30:\n"
    "  selp.u32   %r134, 1, 0, %p112;\n"
    "  add.s32   %r213, %r26, %r134;\n"
    "  add.s32   %r207, %r207, 4;\n"
    "  add.s32   %r205, %r205, -4;\n"
    "  setp.ne.s32   %p65, %r205, 0;\n"
    "  @%p65 bra   $L__BB3_22;\n"
    "$L__BB3_31:\n"
    "  and.b32    %r212, %r82, 3;\n"
    "  setp.eq.s32   %p66, %r212, 0;\n"
    "  @%p66 bra   $L__BB3_36;\n"
    "  shl.b32   %r136, %r207, 2;\n"
    "  add.s32   %r209, %r117, %r136;\n"
    "$L__BB3_33:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.shared.f32   %f30, [%r209];\n"
    "  setp.gt.f32   %p68, %f30, %f25;\n"
    "  mov.pred   %p113, -1;\n"
    "  @%p68 bra   $L__BB3_35;\n"
    "  setp.eq.f32   %p69, %f30, %f25;\n"
    "  setp.lt.u32   %p70, %r207, %r87;\n"
    "  and.pred    %p113, %p70, %p69;\n"
    "$L__BB3_35:\n"
    "  selp.u32   %r138, 1, 0, %p113;\n"
    "  add.s32   %r213, %r213, %r138;\n"
    "  add.s32   %r207, %r207, 1;\n"
    "  add.s32   %r209, %r209, 4;\n"
    "  add.s32   %r212, %r212, -1;\n"
    "  setp.ne.s32   %p71, %r212, 0;\n"
    "  @%p71 bra   $L__BB3_33;\n"
    "$L__BB3_36:\n"
    "  setp.lt.u32   %p72, %r213, %r83;\n"
    "  selp.u32   %r139, 1, 0, %p72;\n"
    "  mov.u32   %r141, _ZZ8ds_routeE4gsel;\n"
    "  add.s32   %r142, %r141, %r89;\n"
    "  st.shared.u32   [%r142], %r139;\n"
    "$L__BB3_37:\n"
    "  bar.sync 0;\n"
    "  @%p23 bra   $L__BB3_40;\n"
    "  div.u32   %r143, %r87, %r3;\n"
    "  shl.b32   %r144, %r143, 2;\n"
    "  mov.u32   %r145, _ZZ8ds_routeE4gsel;\n"
    "  add.s32   %r146, %r145, %r144;\n"
    "  ld.shared.u32   %r147, [%r146];\n"
    "  setp.eq.s32   %p74, %r147, 0;\n"
    "  @%p74 bra   $L__BB3_40;\n"
    "  ld.shared.f32   %f112, [%r95];\n"
    "  bra.uni   $L__BB3_41;\n"
    "$L__BB3_40:\n"
    "  mov.u32   %r151, -8388608;\n"
    "  mov.b32 %f112, %r151;\n"
    "$L__BB3_41:\n"
    "  bar.sync 0;\n"
    "  st.shared.f32   [%r95], %f112;\n"
    "  bar.sync 0;\n"
    "  mov.u32   %r152, -8388608;\n"
    "  mov.b32 %f82, %r152;\n"
    "  setp.eq.f32   %p75, %f112, %f82;\n"
    "  @%p75 bra   $L__BB3_61;\n"
    "  setp.eq.s32   %p76, %r81, 0;\n"
    "  mov.u32   %r224, 0;\n"
    "  @%p76 bra   $L__BB3_59;\n"
    "  add.s32   %r160, %r81, -1;\n"
    "  and.b32    %r223, %r81, 3;\n"
    "  setp.lt.u32   %p77, %r160, 3;\n"
    "  mov.u32   %r218, 0;\n"
    "  mov.u32   %r224, %r218;\n"
    "  @%p77 bra   $L__BB3_54;\n"
    "  sub.s32   %r216, %r81, %r223;\n"
    "  mov.u32   %r218, 0;\n"
    "$L__BB3_45:\n"
    "  shl.b32   %r163, %r218, 2;\n"
    "  add.s32   %r49, %r94, %r163;\n"
    "  ld.shared.f32   %f34, [%r49];\n"
    "  setp.gt.f32   %p79, %f34, %f112;\n"
    "  mov.pred   %p115, -1;\n"
    "  mov.pred   %p114, %p115;\n"
    "  @%p79 bra   $L__BB3_47;\n"
    "  setp.eq.f32   %p80, %f34, %f112;\n"
    "  setp.lt.u32   %p81, %r218, %r87;\n"
    "  and.pred    %p114, %p81, %p80;\n"
    "$L__BB3_47:\n"
    "  selp.u32   %r165, 1, 0, %p114;\n"
    "  add.s32   %r50, %r224, %r165;\n"
    "  ld.shared.f32   %f35, [%r49+4];\n"
    "  setp.gt.f32   %p83, %f35, %f112;\n"
    "  @%p83 bra   $L__BB3_49;\n"
    "  setp.eq.f32   %p84, %f35, %f112;\n"
    "  add.s32   %r166, %r218, 1;\n"
    "  setp.lt.u32   %p85, %r166, %r87;\n"
    "  and.pred    %p115, %p85, %p84;\n"
    "$L__BB3_49:\n"
    "  selp.u32   %r167, 1, 0, %p115;\n"
    "  add.s32   %r51, %r50, %r167;\n"
    "  ld.shared.f32   %f36, [%r49+8];\n"
    "  setp.gt.f32   %p87, %f36, %f112;\n"
    "  mov.pred   %p117, -1;\n"
    "  mov.pred   %p116, %p117;\n"
    "  @%p87 bra   $L__BB3_51;\n"
    "  setp.eq.f32   %p88, %f36, %f112;\n"
    "  add.s32   %r168, %r218, 2;\n"
    "  setp.lt.u32   %p89, %r168, %r87;\n"
    "  and.pred    %p116, %p89, %p88;\n"
    "$L__BB3_51:\n"
    "  selp.u32   %r169, 1, 0, %p116;\n"
    "  add.s32   %r52, %r51, %r169;\n"
    "  ld.shared.f32   %f37, [%r49+12];\n"
    "  setp.gt.f32   %p91, %f37, %f112;\n"
    "  @%p91 bra   $L__BB3_53;\n"
    "  setp.eq.f32   %p92, %f37, %f112;\n"
    "  add.s32   %r170, %r218, 3;\n"
    "  setp.lt.u32   %p93, %r170, %r87;\n"
    "  and.pred    %p117, %p93, %p92;\n"
    "$L__BB3_53:\n"
    "  selp.u32   %r171, 1, 0, %p117;\n"
    "  add.s32   %r224, %r52, %r171;\n"
    "  add.s32   %r218, %r218, 4;\n"
    "  add.s32   %r216, %r216, -4;\n"
    "  setp.ne.s32   %p94, %r216, 0;\n"
    "  @%p94 bra   $L__BB3_45;\n"
    "$L__BB3_54:\n"
    "  setp.eq.s32   %p95, %r223, 0;\n"
    "  @%p95 bra   $L__BB3_59;\n"
    "  shl.b32   %r172, %r218, 2;\n"
    "  add.s32   %r220, %r94, %r172;\n"
    "$L__BB3_56:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.shared.f32   %f38, [%r220];\n"
    "  setp.gt.f32   %p97, %f38, %f112;\n"
    "  mov.pred   %p118, -1;\n"
    "  @%p97 bra   $L__BB3_58;\n"
    "  setp.eq.f32   %p98, %f38, %f112;\n"
    "  setp.lt.u32   %p99, %r218, %r87;\n"
    "  and.pred    %p118, %p99, %p98;\n"
    "$L__BB3_58:\n"
    "  selp.u32   %r174, 1, 0, %p118;\n"
    "  add.s32   %r224, %r224, %r174;\n"
    "  add.s32   %r218, %r218, 1;\n"
    "  add.s32   %r220, %r220, 4;\n"
    "  add.s32   %r223, %r223, -1;\n"
    "  setp.ne.s32   %p100, %r223, 0;\n"
    "  @%p100 bra   $L__BB3_56;\n"
    "$L__BB3_59:\n"
    "  setp.ge.u32   %p101, %r224, %r84;\n"
    "  @%p101 bra   $L__BB3_61;\n"
    "  shl.b32   %r175, %r224, 2;\n"
    "  add.s32   %r177, %r97, %r175;\n"
    "  st.shared.u32   [%r177], %r87;\n"
    "  ld.shared.f32   %f83, [%r91];\n"
    "  add.s32   %r182, %r96, %r175;\n"
    "  st.shared.f32   [%r182], %f83;\n"
    "$L__BB3_61:\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p102, %r87, %r84;\n"
    "  @%p102 bra   $L__BB3_71;\n"
    "  add.s32   %r184, %r84, -1;\n"
    "  and.b32    %r229, %r84, 3;\n"
    "  setp.lt.u32   %p103, %r184, 3;\n"
    "  mov.f32   %f117, 0f00000000;\n"
    "  mov.u32   %r227, 0;\n"
    "  @%p103 bra   $L__BB3_65;\n"
    "  sub.s32   %r226, %r84, %r229;\n"
    "  mov.f32   %f117, 0f00000000;\n"
    "  mov.u32   %r227, 0;\n"
    "$L__BB3_64:\n"
    "  shl.b32   %r186, %r227, 2;\n"
    "  add.s32   %r188, %r96, %r186;\n"
    "  ld.shared.f32   %f87, [%r188];\n"
    "  add.f32   %f88, %f117, %f87;\n"
    "  ld.shared.f32   %f89, [%r188+4];\n"
    "  add.f32   %f90, %f88, %f89;\n"
    "  ld.shared.f32   %f91, [%r188+8];\n"
    "  add.f32   %f92, %f90, %f91;\n"
    "  ld.shared.f32   %f93, [%r188+12];\n"
    "  add.f32   %f117, %f92, %f93;\n"
    "  add.s32   %r227, %r227, 4;\n"
    "  add.s32   %r226, %r226, -4;\n"
    "  setp.ne.s32   %p104, %r226, 0;\n"
    "  @%p104 bra   $L__BB3_64;\n"
    "$L__BB3_65:\n"
    "  setp.eq.s32   %p105, %r229, 0;\n"
    "  @%p105 bra   $L__BB3_68;\n"
    "  shl.b32   %r189, %r227, 2;\n"
    "  add.s32   %r228, %r96, %r189;\n"
    "$L__BB3_67:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.shared.f32   %f94, [%r228];\n"
    "  add.f32   %f117, %f117, %f94;\n"
    "  add.s32   %r228, %r228, 4;\n"
    "  add.s32   %r229, %r229, -1;\n"
    "  setp.ne.s32   %p106, %r229, 0;\n"
    "  @%p106 bra   $L__BB3_67;\n"
    "$L__BB3_68:\n"
    "  ld.shared.f32   %f118, [%r4];\n"
    "  setp.eq.s32   %p107, %r85, 0;\n"
    "  @%p107 bra   $L__BB3_70;\n"
    "  add.f32   %f97, %f117, 0f1E3CE508;\n"
    "  div.rn.f32 %f118, %f118, %f97;\n"
    "$L__BB3_70:\n"
    "  ld.shared.u32   %r197, [%r5];\n"
    "  mul.wide.u32   %rd14, %r86, %r84;\n"
    "  cvt.u64.u32   %rd15, %r87;\n"
    "  add.s64   %rd16, %rd14, %rd15;\n"
    "  cvta.to.global.u64   %rd17, %rd3;\n"
    "  shl.b64   %rd18, %rd16, 2;\n"
    "  add.s64   %rd19, %rd17, %rd18;\n"
    "  st.global.u32   [%rd19], %r197;\n"
    "  cvta.to.global.u64   %rd20, %rd4;\n"
    "  add.s64   %rd21, %rd20, %rd18;\n"
    "  mul.f32   %f98, %f118, %f49;\n"
    "  st.global.f32   [%rd21], %f98;\n"
    "$L__BB3_71:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ds_argmax_part(\n"
    "  .param .u64 ds_argmax_part_param_0,\n"
    "  .param .u64 ds_argmax_part_param_1,\n"
    "  .param .u32 ds_argmax_part_param_2,\n"
    "  .param .u32 ds_argmax_part_param_3,\n"
    "  .param .u32 ds_argmax_part_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<71>;\n"
    "  .reg .f32   %f<54>;\n"
    "  .reg .b32   %r<119>;\n"
    "  .reg .b64   %rd<18>;\n"
    "  .shared .align 4 .b8 _ZZ14ds_argmax_partE2bv[32];\n"
    "  .shared .align 4 .b8 _ZZ14ds_argmax_partE2bi[32];\n"
    "  ld.param.u64   %rd4, [ds_argmax_part_param_0];\n"
    "  ld.param.u64   %rd5, [ds_argmax_part_param_1];\n"
    "  ld.param.u32   %r45, [ds_argmax_part_param_2];\n"
    "  ld.param.u32   %r46, [ds_argmax_part_param_3];\n"
    "  ld.param.u32   %r47, [ds_argmax_part_param_4];\n"
    "  mov.u32 %r48, %ctaid.x;\n"
    "  mov.u32 %r49, %tid.x;\n"
    "  cvt.u64.u32   %rd1, %r48;\n"
    "  mov.u32   %r50, -8388608;\n"
    "  mov.b32 %f46, %r50;\n"
    "  setp.ge.u32   %p11, %r49, %r45;\n"
    "  mov.u32   %r104, 0;\n"
    "  @%p11 bra   $L__BB4_3;\n"
    "  cvt.u64.u32   %rd6, %r45;\n"
    "  mul.lo.s64   %rd2, %rd1, %rd6;\n"
    "  cvta.to.global.u64   %rd3, %rd4;\n"
    "  mov.u32   %r104, 0;\n"
    "  mov.u32   %r102, %r49;\n"
    "$L__BB4_2:\n"
    "  cvt.u64.u32   %rd7, %r102;\n"
    "  add.s64   %rd8, %rd2, %rd7;\n"
    "  shl.b64   %rd9, %rd8, 2;\n"
    "  add.s64   %rd10, %rd3, %rd9;\n"
    "  ld.global.nc.f32   %f30, [%rd10];\n"
    "  setp.gt.f32   %p12, %f30, %f46;\n"
    "  selp.f32   %f46, %f30, %f46, %p12;\n"
    "  selp.b32   %r104, %r102, %r104, %p12;\n"
    "  add.s32   %r102, %r102, 256;\n"
    "  setp.lt.u32   %p13, %r102, %r45;\n"
    "  @%p13 bra   $L__BB4_2;\n"
    "$L__BB4_3:\n"
    "  mov.b32 %r53, %f46;\n"
    "  mov.u32   %r60, 16;\n"
    "  shfl.sync.bfly.b32 %r54, %r53, %r60, 31, -1;\n"
    "  mov.b32 %f32, %r54;\n"
    "  shfl.sync.bfly.b32 %r58, %r104, %r60, 31, -1;\n"
    "  setp.gt.f32   %p15, %f32, %f46;\n"
    "  mov.pred   %p67, -1;\n"
    "  mov.pred   %p66, %p67;\n"
    "  @%p15 bra   $L__BB4_5;\n"
    "  setp.eq.f32   %p16, %f32, %f46;\n"
    "  setp.lt.u32   %p17, %r58, %r104;\n"
    "  and.pred    %p66, %p16, %p17;\n"
    "$L__BB4_5:\n"
    "  selp.f32   %f33, %f32, %f46, %p66;\n"
    "  mov.b32 %r61, %f33;\n"
    "  mov.u32   %r68, 8;\n"
    "  shfl.sync.bfly.b32 %r62, %r61, %r68, 31, -1;\n"
    "  mov.b32 %f34, %r62;\n"
    "  selp.b32   %r67, %r58, %r104, %p66;\n"
    "  shfl.sync.bfly.b32 %r66, %r67, %r68, 31, -1;\n"
    "  setp.gt.f32   %p19, %f34, %f33;\n"
    "  @%p19 bra   $L__BB4_7;\n"
    "  setp.eq.f32   %p20, %f34, %f33;\n"
    "  setp.lt.u32   %p21, %r66, %r67;\n"
    "  and.pred    %p67, %p20, %p21;\n"
    "$L__BB4_7:\n"
    "  selp.f32   %f35, %f34, %f33, %p67;\n"
    "  mov.b32 %r69, %f35;\n"
    "  mov.u32   %r76, 4;\n"
    "  shfl.sync.bfly.b32 %r70, %r69, %r76, 31, -1;\n"
    "  mov.b32 %f36, %r70;\n"
    "  selp.b32   %r75, %r66, %r67, %p67;\n"
    "  shfl.sync.bfly.b32 %r74, %r75, %r76, 31, -1;\n"
    "  setp.gt.f32   %p23, %f36, %f35;\n"
    "  mov.pred   %p69, -1;\n"
    "  mov.pred   %p68, %p69;\n"
    "  @%p23 bra   $L__BB4_9;\n"
    "  setp.eq.f32   %p24, %f36, %f35;\n"
    "  setp.lt.u32   %p25, %r74, %r75;\n"
    "  and.pred    %p68, %p24, %p25;\n"
    "$L__BB4_9:\n"
    "  selp.f32   %f37, %f36, %f35, %p68;\n"
    "  mov.b32 %r77, %f37;\n"
    "  mov.u32   %r84, 2;\n"
    "  shfl.sync.bfly.b32 %r78, %r77, %r84, 31, -1;\n"
    "  mov.b32 %f38, %r78;\n"
    "  selp.b32   %r83, %r74, %r75, %p68;\n"
    "  shfl.sync.bfly.b32 %r82, %r83, %r84, 31, -1;\n"
    "  setp.gt.f32   %p27, %f38, %f37;\n"
    "  @%p27 bra   $L__BB4_11;\n"
    "  setp.eq.f32   %p28, %f38, %f37;\n"
    "  setp.lt.u32   %p29, %r82, %r83;\n"
    "  and.pred    %p69, %p28, %p29;\n"
    "$L__BB4_11:\n"
    "  selp.f32   %f39, %f38, %f37, %p69;\n"
    "  mov.b32 %r85, %f39;\n"
    "  mov.u32   %r92, 1;\n"
    "  shfl.sync.bfly.b32 %r86, %r85, %r92, 31, -1;\n"
    "  mov.b32 %f40, %r86;\n"
    "  selp.b32   %r91, %r82, %r83, %p69;\n"
    "  shfl.sync.bfly.b32 %r90, %r91, %r92, 31, -1;\n"
    "  setp.gt.f32   %p31, %f40, %f39;\n"
    "  mov.pred   %p70, -1;\n"
    "  @%p31 bra   $L__BB4_13;\n"
    "  setp.eq.f32   %p32, %f40, %f39;\n"
    "  setp.lt.u32   %p33, %r90, %r91;\n"
    "  and.pred    %p70, %p32, %p33;\n"
    "$L__BB4_13:\n"
    "  selp.f32   %f48, %f40, %f39, %p70;\n"
    "  selp.b32   %r108, %r90, %r91, %p70;\n"
    "  and.b32    %r93, %r49, 31;\n"
    "  setp.ne.s32   %p34, %r93, 0;\n"
    "  @%p34 bra   $L__BB4_15;\n"
    "  shr.u32   %r94, %r49, 3;\n"
    "  and.b32    %r95, %r94, 536870908;\n"
    "  mov.u32   %r96, _ZZ14ds_argmax_partE2bv;\n"
    "  add.s32   %r97, %r96, %r95;\n"
    "  st.shared.f32   [%r97], %f48;\n"
    "  mov.u32   %r98, _ZZ14ds_argmax_partE2bi;\n"
    "  add.s32   %r99, %r98, %r95;\n"
    "  st.shared.u32   [%r99], %r108;\n"
    "$L__BB4_15:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p35, %r49, 0;\n"
    "  @%p35 bra   $L__BB4_45;\n"
    "  ld.shared.f32   %f15, [_ZZ14ds_argmax_partE2bv+4];\n"
    "  setp.gt.f32   %p36, %f15, %f48;\n"
    "  @%p36 bra   $L__BB4_18;\n"
    "  bra.uni   $L__BB4_17;\n"
    "$L__BB4_18:\n"
    "  ld.shared.u32   %r105, [_ZZ14ds_argmax_partE2bi+4];\n"
    "  bra.uni   $L__BB4_19;\n"
    "$L__BB4_17:\n"
    "  setp.eq.f32   %p37, %f15, %f48;\n"
    "  ld.shared.u32   %r105, [_ZZ14ds_argmax_partE2bi+4];\n"
    "  setp.lt.u32   %p38, %r105, %r108;\n"
    "  and.pred    %p39, %p37, %p38;\n"
    "  @%p39 bra   $L__BB4_19;\n"
    "  bra.uni   $L__BB4_20;\n"
    "$L__BB4_19:\n"
    "  mov.f32   %f48, %f15;\n"
    "  mov.u32   %r108, %r105;\n"
    "$L__BB4_20:\n"
    "  ld.shared.f32   %f17, [_ZZ14ds_argmax_partE2bv+8];\n"
    "  setp.gt.f32   %p40, %f17, %f48;\n"
    "  @%p40 bra   $L__BB4_22;\n"
    "  bra.uni   $L__BB4_21;\n"
    "$L__BB4_22:\n"
    "  ld.shared.u32   %r107, [_ZZ14ds_argmax_partE2bi+8];\n"
    "  bra.uni   $L__BB4_23;\n"
    "$L__BB4_21:\n"
    "  setp.eq.f32   %p41, %f17, %f48;\n"
    "  ld.shared.u32   %r107, [_ZZ14ds_argmax_partE2bi+8];\n"
    "  setp.lt.u32   %p42, %r107, %r108;\n"
    "  and.pred    %p43, %p41, %p42;\n"
    "  @%p43 bra   $L__BB4_23;\n"
    "  bra.uni   $L__BB4_24;\n"
    "$L__BB4_23:\n"
    "  mov.f32   %f48, %f17;\n"
    "  mov.u32   %r108, %r107;\n"
    "$L__BB4_24:\n"
    "  ld.shared.f32   %f19, [_ZZ14ds_argmax_partE2bv+12];\n"
    "  setp.gt.f32   %p44, %f19, %f48;\n"
    "  @%p44 bra   $L__BB4_26;\n"
    "  bra.uni   $L__BB4_25;\n"
    "$L__BB4_26:\n"
    "  ld.shared.u32   %r109, [_ZZ14ds_argmax_partE2bi+12];\n"
    "  bra.uni   $L__BB4_27;\n"
    "$L__BB4_25:\n"
    "  setp.eq.f32   %p45, %f19, %f48;\n"
    "  ld.shared.u32   %r109, [_ZZ14ds_argmax_partE2bi+12];\n"
    "  setp.lt.u32   %p46, %r109, %r108;\n"
    "  and.pred    %p47, %p45, %p46;\n"
    "  @%p47 bra   $L__BB4_27;\n"
    "  bra.uni   $L__BB4_28;\n"
    "$L__BB4_27:\n"
    "  mov.f32   %f48, %f19;\n"
    "  mov.u32   %r108, %r109;\n"
    "$L__BB4_28:\n"
    "  ld.shared.f32   %f21, [_ZZ14ds_argmax_partE2bv+16];\n"
    "  setp.gt.f32   %p48, %f21, %f48;\n"
    "  @%p48 bra   $L__BB4_30;\n"
    "  bra.uni   $L__BB4_29;\n"
    "$L__BB4_30:\n"
    "  ld.shared.u32   %r111, [_ZZ14ds_argmax_partE2bi+16];\n"
    "  bra.uni   $L__BB4_31;\n"
    "$L__BB4_29:\n"
    "  setp.eq.f32   %p49, %f21, %f48;\n"
    "  ld.shared.u32   %r111, [_ZZ14ds_argmax_partE2bi+16];\n"
    "  setp.lt.u32   %p50, %r111, %r108;\n"
    "  and.pred    %p51, %p49, %p50;\n"
    "  @%p51 bra   $L__BB4_31;\n"
    "  bra.uni   $L__BB4_32;\n"
    "$L__BB4_31:\n"
    "  mov.f32   %f48, %f21;\n"
    "  mov.u32   %r108, %r111;\n"
    "$L__BB4_32:\n"
    "  ld.shared.f32   %f23, [_ZZ14ds_argmax_partE2bv+20];\n"
    "  setp.gt.f32   %p52, %f23, %f48;\n"
    "  @%p52 bra   $L__BB4_34;\n"
    "  bra.uni   $L__BB4_33;\n"
    "$L__BB4_34:\n"
    "  ld.shared.u32   %r113, [_ZZ14ds_argmax_partE2bi+20];\n"
    "  bra.uni   $L__BB4_35;\n"
    "$L__BB4_33:\n"
    "  setp.eq.f32   %p53, %f23, %f48;\n"
    "  ld.shared.u32   %r113, [_ZZ14ds_argmax_partE2bi+20];\n"
    "  setp.lt.u32   %p54, %r113, %r108;\n"
    "  and.pred    %p55, %p53, %p54;\n"
    "  @%p55 bra   $L__BB4_35;\n"
    "  bra.uni   $L__BB4_36;\n"
    "$L__BB4_35:\n"
    "  mov.f32   %f48, %f23;\n"
    "  mov.u32   %r108, %r113;\n"
    "$L__BB4_36:\n"
    "  ld.shared.f32   %f25, [_ZZ14ds_argmax_partE2bv+24];\n"
    "  setp.gt.f32   %p56, %f25, %f48;\n"
    "  @%p56 bra   $L__BB4_38;\n"
    "  bra.uni   $L__BB4_37;\n"
    "$L__BB4_38:\n"
    "  ld.shared.u32   %r115, [_ZZ14ds_argmax_partE2bi+24];\n"
    "  bra.uni   $L__BB4_39;\n"
    "$L__BB4_37:\n"
    "  setp.eq.f32   %p57, %f25, %f48;\n"
    "  ld.shared.u32   %r115, [_ZZ14ds_argmax_partE2bi+24];\n"
    "  setp.lt.u32   %p58, %r115, %r108;\n"
    "  and.pred    %p59, %p57, %p58;\n"
    "  @%p59 bra   $L__BB4_39;\n"
    "  bra.uni   $L__BB4_40;\n"
    "$L__BB4_39:\n"
    "  mov.f32   %f48, %f25;\n"
    "  mov.u32   %r108, %r115;\n"
    "$L__BB4_40:\n"
    "  ld.shared.f32   %f27, [_ZZ14ds_argmax_partE2bv+28];\n"
    "  setp.gt.f32   %p60, %f27, %f48;\n"
    "  @%p60 bra   $L__BB4_42;\n"
    "  bra.uni   $L__BB4_41;\n"
    "$L__BB4_42:\n"
    "  ld.shared.u32   %r117, [_ZZ14ds_argmax_partE2bi+28];\n"
    "  bra.uni   $L__BB4_43;\n"
    "$L__BB4_41:\n"
    "  setp.eq.f32   %p61, %f27, %f48;\n"
    "  ld.shared.u32   %r117, [_ZZ14ds_argmax_partE2bi+28];\n"
    "  setp.lt.u32   %p62, %r117, %r108;\n"
    "  and.pred    %p63, %p61, %p62;\n"
    "  @%p63 bra   $L__BB4_43;\n"
    "  bra.uni   $L__BB4_44;\n"
    "$L__BB4_43:\n"
    "  mov.f32   %f48, %f27;\n"
    "  mov.u32   %r108, %r117;\n"
    "$L__BB4_44:\n"
    "  st.shared.f32   [_ZZ14ds_argmax_partE2bv], %f48;\n"
    "  st.shared.u32   [_ZZ14ds_argmax_partE2bi], %r108;\n"
    "$L__BB4_45:\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p64, %r49, %r46;\n"
    "  @%p64 bra   $L__BB4_47;\n"
    "  ld.shared.u32   %r100, [_ZZ14ds_argmax_partE2bi];\n"
    "  cvt.u64.u32   %rd11, %r46;\n"
    "  mul.lo.s64   %rd12, %rd1, %rd11;\n"
    "  cvt.u64.u32   %rd13, %r49;\n"
    "  add.s64   %rd14, %rd12, %rd13;\n"
    "  cvta.to.global.u64   %rd15, %rd5;\n"
    "  shl.b64   %rd16, %rd14, 3;\n"
    "  add.s64   %rd17, %rd15, %rd16;\n"
    "  setp.eq.s32   %p65, %r49, %r47;\n"
    "  ld.shared.f32   %f41, [_ZZ14ds_argmax_partE2bv];\n"
    "  selp.f32   %f42, %f41, 0f00000000, %p65;\n"
    "  st.global.f32   [%rd17], %f42;\n"
    "  mad.lo.s32   %r101, %r47, %r45, %r100;\n"
    "  cvt.rn.f32.u32   %f43, %r101;\n"
    "  selp.f32   %f44, %f43, 0f00000000, %p65;\n"
    "  st.global.f32   [%rd17+4], %f44;\n"
    "$L__BB4_47:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ds_argmax_final(\n"
    "  .param .u64 ds_argmax_final_param_0,\n"
    "  .param .u64 ds_argmax_final_param_1,\n"
    "  .param .u32 ds_argmax_final_param_2,\n"
    "  .param .u32 ds_argmax_final_param_3\n"
    ")\n"
    ".maxntid 64, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<12>;\n"
    "  .reg .f32   %f<19>;\n"
    "  .reg .b32   %r<65>;\n"
    "  .reg .b64   %rd<19>;\n"
    "  ld.param.u64   %rd3, [ds_argmax_final_param_0];\n"
    "  ld.param.u64   %rd4, [ds_argmax_final_param_1];\n"
    "  ld.param.u32   %r28, [ds_argmax_final_param_2];\n"
    "  ld.param.u32   %r26, [ds_argmax_final_param_3];\n"
    "  mov.u32 %r27, %tid.x;\n"
    "  setp.ge.u32   %p1, %r27, %r28;\n"
    "  @%p1 bra   $L__BB5_9;\n"
    "  cvt.u64.u32   %rd1, %r27;\n"
    "  mul.wide.u32   %rd5, %r26, %r27;\n"
    "  cvta.to.global.u64   %rd6, %rd3;\n"
    "  shl.b64   %rd7, %rd5, 3;\n"
    "  add.s64   %rd2, %rd6, %rd7;\n"
    "  setp.lt.u32   %p2, %r26, 2;\n"
    "  mov.u32   %r64, 0;\n"
    "  @%p2 bra   $L__BB5_8;\n"
    "  ld.global.nc.f32   %f17, [%rd2];\n"
    "  add.s32   %r33, %r26, -2;\n"
    "  setp.lt.u32   %p3, %r33, 3;\n"
    "  mov.u32   %r64, 0;\n"
    "  mov.u32   %r58, 1;\n"
    "  @%p3 bra   $L__BB5_5;\n"
    "  add.s32   %r38, %r26, -1;\n"
    "  and.b32    %r39, %r38, 3;\n"
    "  sub.s32   %r2, %r39, %r26;\n"
    "  mov.u32   %r64, 0;\n"
    "  mov.u32   %r58, 1;\n"
    "  mov.u32   %r54, 8;\n"
    "  mov.u32   %r53, 2;\n"
    "$L__BB5_4:\n"
    "  mul.wide.u32   %rd8, %r53, 4;\n"
    "  add.s64   %rd9, %rd2, %rd8;\n"
    "  ld.global.nc.f32   %f7, [%rd9];\n"
    "  setp.gt.f32   %p4, %f7, %f17;\n"
    "  selp.f32   %f8, %f7, %f17, %p4;\n"
    "  selp.b32   %r40, %r58, %r64, %p4;\n"
    "  ld.global.nc.f32   %f9, [%rd9+8];\n"
    "  setp.gt.f32   %p5, %f9, %f8;\n"
    "  selp.f32   %f10, %f9, %f8, %p5;\n"
    "  add.s32   %r41, %r58, 1;\n"
    "  selp.b32   %r42, %r41, %r40, %p5;\n"
    "  ld.global.nc.f32   %f11, [%rd9+16];\n"
    "  setp.gt.f32   %p6, %f11, %f10;\n"
    "  selp.f32   %f12, %f11, %f10, %p6;\n"
    "  add.s32   %r43, %r58, 2;\n"
    "  selp.b32   %r44, %r43, %r42, %p6;\n"
    "  mul.wide.u32   %rd10, %r54, 4;\n"
    "  add.s64   %rd11, %rd2, %rd10;\n"
    "  ld.global.nc.f32   %f13, [%rd11];\n"
    "  setp.gt.f32   %p7, %f13, %f12;\n"
    "  selp.f32   %f17, %f13, %f12, %p7;\n"
    "  add.s32   %r45, %r58, 3;\n"
    "  selp.b32   %r64, %r45, %r44, %p7;\n"
    "  add.s32   %r54, %r54, 8;\n"
    "  add.s32   %r53, %r53, 8;\n"
    "  add.s32   %r58, %r58, 4;\n"
    "  add.s32   %r46, %r2, %r58;\n"
    "  setp.ne.s32   %p8, %r46, 0;\n"
    "  @%p8 bra   $L__BB5_4;\n"
    "$L__BB5_5:\n"
    "  add.s32   %r47, %r26, -1;\n"
    "  and.b32    %r63, %r47, 3;\n"
    "  setp.eq.s32   %p9, %r63, 0;\n"
    "  @%p9 bra   $L__BB5_8;\n"
    "  shl.b32   %r60, %r58, 1;\n"
    "$L__BB5_7:\n"
    "  .pragma \"nounroll\";\n"
    "  mul.wide.u32   %rd12, %r60, 4;\n"
    "  add.s64   %rd13, %rd2, %rd12;\n"
    "  ld.global.nc.f32   %f14, [%rd13];\n"
    "  setp.gt.f32   %p10, %f14, %f17;\n"
    "  selp.f32   %f17, %f14, %f17, %p10;\n"
    "  selp.b32   %r64, %r58, %r64, %p10;\n"
    "  add.s32   %r58, %r58, 1;\n"
    "  add.s32   %r60, %r60, 2;\n"
    "  add.s32   %r63, %r63, -1;\n"
    "  setp.ne.s32   %p11, %r63, 0;\n"
    "  @%p11 bra   $L__BB5_7;\n"
    "$L__BB5_8:\n"
    "  shl.b32   %r50, %r64, 1;\n"
    "  or.b32    %r51, %r50, 1;\n"
    "  mul.wide.u32   %rd14, %r51, 4;\n"
    "  add.s64   %rd15, %rd2, %rd14;\n"
    "  ld.global.nc.f32   %f15, [%rd15];\n"
    "  cvt.rzi.s32.f32   %r52, %f15;\n"
    "  cvta.to.global.u64   %rd16, %rd4;\n"
    "  shl.b64   %rd17, %rd1, 2;\n"
    "  add.s64   %rd18, %rd16, %rd17;\n"
    "  st.global.u32   [%rd18], %r52;\n"
    "$L__BB5_9:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ds_add_rmsnorm(\n"
    "  .param .u64 ds_add_rmsnorm_param_0,\n"
    "  .param .u64 ds_add_rmsnorm_param_1,\n"
    "  .param .u64 ds_add_rmsnorm_param_2,\n"
    "  .param .u64 ds_add_rmsnorm_param_3,\n"
    "  .param .u64 ds_add_rmsnorm_param_4,\n"
    "  .param .u32 ds_add_rmsnorm_param_5,\n"
    "  .param .f32 ds_add_rmsnorm_param_6\n"
    ")\n"
    ".maxntid 1024, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<14>;\n"
    "  .reg .b16   %rs<97>;\n"
    "  .reg .f32   %f<529>;\n"
    "  .reg .b32   %r<340>;\n"
    "  .reg .b64   %rd<38>;\n"
    "  .shared .align 4 .b8 _ZZ14ds_add_rmsnormE3red[128];\n"
    "  ld.param.u64   %rd14, [ds_add_rmsnorm_param_0];\n"
    "  ld.param.u64   %rd10, [ds_add_rmsnorm_param_1];\n"
    "  ld.param.u64   %rd11, [ds_add_rmsnorm_param_2];\n"
    "  ld.param.u64   %rd12, [ds_add_rmsnorm_param_3];\n"
    "  ld.param.u64   %rd13, [ds_add_rmsnorm_param_4];\n"
    "  ld.param.u32   %r6, [ds_add_rmsnorm_param_5];\n"
    "  ld.param.f32   %f75, [ds_add_rmsnorm_param_6];\n"
    "  mov.u32 %r7, %ctaid.x;\n"
    "  mov.u32 %r8, %tid.x;\n"
    "  shr.u32   %r2, %r6, 3;\n"
    "  mul.wide.u32   %rd1, %r7, %r6;\n"
    "  cvta.to.global.u64   %rd15, %rd14;\n"
    "  shl.b64   %rd16, %rd1, 1;\n"
    "  add.s64   %rd17, %rd15, %rd16;\n"
    "  mul.wide.u32   %rd18, %r8, 16;\n"
    "  add.s64   %rd2, %rd17, %rd18;\n"
    "  add.s32   %r9, %r8, 1024;\n"
    "  mul.wide.u32   %rd19, %r9, 16;\n"
    "  add.s64   %rd3, %rd17, %rd19;\n"
    "  setp.eq.s64   %p1, %rd10, 0;\n"
    "  @%p1 bra   $L__BB6_5;\n"
    "  cvta.to.global.u64   %rd20, %rd10;\n"
    "  add.s64   %rd4, %rd20, %rd16;\n"
    "  setp.ge.u32   %p2, %r8, %r2;\n"
    "  mov.f32   %f528, 0f00000000;\n"
    "  @%p2 bra   $L__BB6_3;\n"
    "  ld.global.v4.u32   {%r34, %r35, %r36, %r37}, [%rd2];\n"
    "  add.s64   %rd23, %rd4, %rd18;\n"
    "  ld.global.v4.u32   {%r42, %r43, %r44, %r45}, [%rd23];\n"
    "  shl.b32   %r10, %r34, 16;\n"
    "  mov.b32 %f78, %r10;\n"
    "  shl.b32   %r11, %r42, 16;\n"
    "  mov.b32 %f79, %r11;\n"
    "  add.f32   %f80, %f78, %f79;\n"
    "  cvt.rn.bf16.f32 %rs1, %f80;\n"
    "  cvt.u32.u16   %r50, %rs1;\n"
    "  shl.b32   %r12, %r50, 16;\n"
    "  mov.b32 %f527, %r12;\n"
    "  and.b32    %r13, %r34, -65536;\n"
    "  mov.b32 %f82, %r13;\n"
    "  and.b32    %r14, %r42, -65536;\n"
    "  mov.b32 %f83, %r14;\n"
    "  add.f32   %f84, %f82, %f83;\n"
    "  cvt.rn.bf16.f32 %rs2, %f84;\n"
    "  cvt.u32.u16   %r51, %rs2;\n"
    "  shl.b32   %r15, %r51, 16;\n"
    "  mov.b32 %f526, %r15;\n"
    "  mov.f32   %f89, 0f00000000;\n"
    "  fma.rn.f32 %f86, %f526, %f526, %f89;\n"
    "  fma.rn.f32 %f90, %f527, %f527, %f86;\n"
    "  shl.b32   %r16, %r35, 16;\n"
    "  mov.b32 %f94, %r16;\n"
    "  shl.b32   %r17, %r43, 16;\n"
    "  mov.b32 %f95, %r17;\n"
    "  add.f32   %f96, %f94, %f95;\n"
    "  cvt.rn.bf16.f32 %rs3, %f96;\n"
    "  cvt.u32.u16   %r52, %rs3;\n"
    "  shl.b32   %r18, %r52, 16;\n"
    "  mov.b32 %f525, %r18;\n"
    "  and.b32    %r19, %r35, -65536;\n"
    "  mov.b32 %f98, %r19;\n"
    "  and.b32    %r20, %r43, -65536;\n"
    "  mov.b32 %f99, %r20;\n"
    "  add.f32   %f100, %f98, %f99;\n"
    "  cvt.rn.bf16.f32 %rs4, %f100;\n"
    "  cvt.u32.u16   %r53, %rs4;\n"
    "  shl.b32   %r21, %r53, 16;\n"
    "  mov.b32 %f524, %r21;\n"
    "  fma.rn.f32 %f102, %f524, %f524, %f90;\n"
    "  fma.rn.f32 %f106, %f525, %f525, %f102;\n"
    "  shl.b32   %r22, %r36, 16;\n"
    "  mov.b32 %f110, %r22;\n"
    "  shl.b32   %r23, %r44, 16;\n"
    "  mov.b32 %f111, %r23;\n"
    "  add.f32   %f112, %f110, %f111;\n"
    "  cvt.rn.bf16.f32 %rs5, %f112;\n"
    "  cvt.u32.u16   %r54, %rs5;\n"
    "  shl.b32   %r24, %r54, 16;\n"
    "  mov.b32 %f523, %r24;\n"
    "  and.b32    %r25, %r36, -65536;\n"
    "  mov.b32 %f114, %r25;\n"
    "  and.b32    %r26, %r44, -65536;\n"
    "  mov.b32 %f115, %r26;\n"
    "  add.f32   %f116, %f114, %f115;\n"
    "  cvt.rn.bf16.f32 %rs6, %f116;\n"
    "  cvt.u32.u16   %r55, %rs6;\n"
    "  shl.b32   %r27, %r55, 16;\n"
    "  mov.b32 %f522, %r27;\n"
    "  fma.rn.f32 %f118, %f522, %f522, %f106;\n"
    "  fma.rn.f32 %f122, %f523, %f523, %f118;\n"
    "  shl.b32   %r28, %r37, 16;\n"
    "  mov.b32 %f126, %r28;\n"
    "  shl.b32   %r29, %r45, 16;\n"
    "  mov.b32 %f127, %r29;\n"
    "  add.f32   %f128, %f126, %f127;\n"
    "  cvt.rn.bf16.f32 %rs7, %f128;\n"
    "  cvt.u32.u16   %r56, %rs7;\n"
    "  shl.b32   %r30, %r56, 16;\n"
    "  mov.b32 %f521, %r30;\n"
    "  and.b32    %r31, %r37, -65536;\n"
    "  mov.b32 %f130, %r31;\n"
    "  and.b32    %r32, %r45, -65536;\n"
    "  mov.b32 %f131, %r32;\n"
    "  add.f32   %f132, %f130, %f131;\n"
    "  cvt.rn.bf16.f32 %rs8, %f132;\n"
    "  cvt.u32.u16   %r57, %rs8;\n"
    "  shl.b32   %r33, %r57, 16;\n"
    "  mov.b32 %f520, %r33;\n"
    "  fma.rn.f32 %f134, %f520, %f520, %f122;\n"
    "  fma.rn.f32 %f528, %f521, %f521, %f134;\n"
    "$L__BB6_3:\n"
    "  setp.ge.u32   %p3, %r9, %r2;\n"
    "  @%p3 bra   $L__BB6_9;\n"
    "  ld.global.v4.u32   {%r82, %r83, %r84, %r85}, [%rd3];\n"
    "  add.s64   %rd25, %rd4, %rd19;\n"
    "  ld.global.v4.u32   {%r90, %r91, %r92, %r93}, [%rd25];\n"
    "  shl.b32   %r58, %r82, 16;\n"
    "  mov.b32 %f143, %r58;\n"
    "  shl.b32   %r59, %r90, 16;\n"
    "  mov.b32 %f144, %r59;\n"
    "  add.f32   %f145, %f143, %f144;\n"
    "  cvt.rn.bf16.f32 %rs9, %f145;\n"
    "  cvt.u32.u16   %r98, %rs9;\n"
    "  shl.b32   %r60, %r98, 16;\n"
    "  mov.b32 %f519, %r60;\n"
    "  and.b32    %r61, %r82, -65536;\n"
    "  mov.b32 %f147, %r61;\n"
    "  and.b32    %r62, %r90, -65536;\n"
    "  mov.b32 %f148, %r62;\n"
    "  add.f32   %f149, %f147, %f148;\n"
    "  cvt.rn.bf16.f32 %rs10, %f149;\n"
    "  cvt.u32.u16   %r99, %rs10;\n"
    "  shl.b32   %r63, %r99, 16;\n"
    "  mov.b32 %f518, %r63;\n"
    "  fma.rn.f32 %f151, %f518, %f518, %f528;\n"
    "  fma.rn.f32 %f155, %f519, %f519, %f151;\n"
    "  shl.b32   %r64, %r83, 16;\n"
    "  mov.b32 %f159, %r64;\n"
    "  shl.b32   %r65, %r91, 16;\n"
    "  mov.b32 %f160, %r65;\n"
    "  add.f32   %f161, %f159, %f160;\n"
    "  cvt.rn.bf16.f32 %rs11, %f161;\n"
    "  cvt.u32.u16   %r100, %rs11;\n"
    "  shl.b32   %r66, %r100, 16;\n"
    "  mov.b32 %f517, %r66;\n"
    "  and.b32    %r67, %r83, -65536;\n"
    "  mov.b32 %f163, %r67;\n"
    "  and.b32    %r68, %r91, -65536;\n"
    "  mov.b32 %f164, %r68;\n"
    "  add.f32   %f165, %f163, %f164;\n"
    "  cvt.rn.bf16.f32 %rs12, %f165;\n"
    "  cvt.u32.u16   %r101, %rs12;\n"
    "  shl.b32   %r69, %r101, 16;\n"
    "  mov.b32 %f516, %r69;\n"
    "  fma.rn.f32 %f167, %f516, %f516, %f155;\n"
    "  fma.rn.f32 %f171, %f517, %f517, %f167;\n"
    "  shl.b32   %r70, %r84, 16;\n"
    "  mov.b32 %f175, %r70;\n"
    "  shl.b32   %r71, %r92, 16;\n"
    "  mov.b32 %f176, %r71;\n"
    "  add.f32   %f177, %f175, %f176;\n"
    "  cvt.rn.bf16.f32 %rs13, %f177;\n"
    "  cvt.u32.u16   %r102, %rs13;\n"
    "  shl.b32   %r72, %r102, 16;\n"
    "  mov.b32 %f515, %r72;\n"
    "  and.b32    %r73, %r84, -65536;\n"
    "  mov.b32 %f179, %r73;\n"
    "  and.b32    %r74, %r92, -65536;\n"
    "  mov.b32 %f180, %r74;\n"
    "  add.f32   %f181, %f179, %f180;\n"
    "  cvt.rn.bf16.f32 %rs14, %f181;\n"
    "  cvt.u32.u16   %r103, %rs14;\n"
    "  shl.b32   %r75, %r103, 16;\n"
    "  mov.b32 %f514, %r75;\n"
    "  fma.rn.f32 %f183, %f514, %f514, %f171;\n"
    "  fma.rn.f32 %f187, %f515, %f515, %f183;\n"
    "  shl.b32   %r76, %r85, 16;\n"
    "  mov.b32 %f191, %r76;\n"
    "  shl.b32   %r77, %r93, 16;\n"
    "  mov.b32 %f192, %r77;\n"
    "  add.f32   %f193, %f191, %f192;\n"
    "  cvt.rn.bf16.f32 %rs15, %f193;\n"
    "  cvt.u32.u16   %r104, %rs15;\n"
    "  shl.b32   %r78, %r104, 16;\n"
    "  mov.b32 %f513, %r78;\n"
    "  and.b32    %r79, %r85, -65536;\n"
    "  mov.b32 %f195, %r79;\n"
    "  and.b32    %r80, %r93, -65536;\n"
    "  mov.b32 %f196, %r80;\n"
    "  add.f32   %f197, %f195, %f196;\n"
    "  cvt.rn.bf16.f32 %rs16, %f197;\n"
    "  cvt.u32.u16   %r105, %rs16;\n"
    "  shl.b32   %r81, %r105, 16;\n"
    "  mov.b32 %f512, %r81;\n"
    "  fma.rn.f32 %f199, %f512, %f512, %f187;\n"
    "  fma.rn.f32 %f528, %f513, %f513, %f199;\n"
    "  bra.uni   $L__BB6_9;\n"
    "$L__BB6_5:\n"
    "  setp.ge.u32   %p4, %r8, %r2;\n"
    "  mov.f32   %f528, 0f00000000;\n"
    "  @%p4 bra   $L__BB6_7;\n"
    "  ld.global.v4.u32   {%r130, %r131, %r132, %r133}, [%rd2];\n"
    "  mov.u32   %r128, 0;\n"
    "  shl.b32   %r106, %r130, 16;\n"
    "  mov.b32 %f209, %r106;\n"
    "  mov.b32 %f210, %r128;\n"
    "  add.f32   %f211, %f209, %f210;\n"
    "  cvt.rn.bf16.f32 %rs17, %f211;\n"
    "  cvt.u32.u16   %r138, %rs17;\n"
    "  shl.b32   %r108, %r138, 16;\n"
    "  mov.b32 %f527, %r108;\n"
    "  and.b32    %r109, %r130, -65536;\n"
    "  mov.b32 %f213, %r109;\n"
    "  mov.b32 %f214, %r128;\n"
    "  add.f32   %f215, %f213, %f214;\n"
    "  cvt.rn.bf16.f32 %rs18, %f215;\n"
    "  cvt.u32.u16   %r139, %rs18;\n"
    "  shl.b32   %r111, %r139, 16;\n"
    "  mov.b32 %f526, %r111;\n"
    "  mov.f32   %f220, 0f00000000;\n"
    "  fma.rn.f32 %f217, %f526, %f526, %f220;\n"
    "  fma.rn.f32 %f221, %f527, %f527, %f217;\n"
    "  shl.b32   %r112, %r131, 16;\n"
    "  mov.b32 %f225, %r112;\n"
    "  mov.b32 %f226, %r128;\n"
    "  add.f32   %f227, %f225, %f226;\n"
    "  cvt.rn.bf16.f32 %rs19, %f227;\n"
    "  cvt.u32.u16   %r140, %rs19;\n"
    "  shl.b32   %r114, %r140, 16;\n"
    "  mov.b32 %f525, %r114;\n"
    "  and.b32    %r115, %r131, -65536;\n"
    "  mov.b32 %f229, %r115;\n"
    "  mov.b32 %f230, %r128;\n"
    "  add.f32   %f231, %f229, %f230;\n"
    "  cvt.rn.bf16.f32 %rs20, %f231;\n"
    "  cvt.u32.u16   %r141, %rs20;\n"
    "  shl.b32   %r117, %r141, 16;\n"
    "  mov.b32 %f524, %r117;\n"
    "  fma.rn.f32 %f233, %f524, %f524, %f221;\n"
    "  fma.rn.f32 %f237, %f525, %f525, %f233;\n"
    "  shl.b32   %r118, %r132, 16;\n"
    "  mov.b32 %f241, %r118;\n"
    "  mov.b32 %f242, %r128;\n"
    "  add.f32   %f243, %f241, %f242;\n"
    "  cvt.rn.bf16.f32 %rs21, %f243;\n"
    "  cvt.u32.u16   %r142, %rs21;\n"
    "  shl.b32   %r120, %r142, 16;\n"
    "  mov.b32 %f523, %r120;\n"
    "  and.b32    %r121, %r132, -65536;\n"
    "  mov.b32 %f245, %r121;\n"
    "  mov.b32 %f246, %r128;\n"
    "  add.f32   %f247, %f245, %f246;\n"
    "  cvt.rn.bf16.f32 %rs22, %f247;\n"
    "  cvt.u32.u16   %r143, %rs22;\n"
    "  shl.b32   %r123, %r143, 16;\n"
    "  mov.b32 %f522, %r123;\n"
    "  fma.rn.f32 %f249, %f522, %f522, %f237;\n"
    "  fma.rn.f32 %f253, %f523, %f523, %f249;\n"
    "  shl.b32   %r124, %r133, 16;\n"
    "  mov.b32 %f257, %r124;\n"
    "  mov.b32 %f258, %r128;\n"
    "  add.f32   %f259, %f257, %f258;\n"
    "  cvt.rn.bf16.f32 %rs23, %f259;\n"
    "  cvt.u32.u16   %r144, %rs23;\n"
    "  shl.b32   %r126, %r144, 16;\n"
    "  mov.b32 %f521, %r126;\n"
    "  and.b32    %r127, %r133, -65536;\n"
    "  mov.b32 %f261, %r127;\n"
    "  mov.b32 %f262, %r128;\n"
    "  add.f32   %f263, %f261, %f262;\n"
    "  cvt.rn.bf16.f32 %rs24, %f263;\n"
    "  cvt.u32.u16   %r145, %rs24;\n"
    "  shl.b32   %r129, %r145, 16;\n"
    "  mov.b32 %f520, %r129;\n"
    "  fma.rn.f32 %f265, %f520, %f520, %f253;\n"
    "  fma.rn.f32 %f528, %f521, %f521, %f265;\n"
    "$L__BB6_7:\n"
    "  setp.ge.u32   %p5, %r9, %r2;\n"
    "  @%p5 bra   $L__BB6_9;\n"
    "  ld.global.v4.u32   {%r171, %r172, %r173, %r174}, [%rd3];\n"
    "  mov.u32   %r169, 0;\n"
    "  shl.b32   %r147, %r171, 16;\n"
    "  mov.b32 %f274, %r147;\n"
    "  mov.b32 %f275, %r169;\n"
    "  add.f32   %f276, %f274, %f275;\n"
    "  cvt.rn.bf16.f32 %rs25, %f276;\n"
    "  cvt.u32.u16   %r179, %rs25;\n"
    "  shl.b32   %r149, %r179, 16;\n"
    "  mov.b32 %f519, %r149;\n"
    "  and.b32    %r150, %r171, -65536;\n"
    "  mov.b32 %f278, %r150;\n"
    "  mov.b32 %f279, %r169;\n"
    "  add.f32   %f280, %f278, %f279;\n"
    "  cvt.rn.bf16.f32 %rs26, %f280;\n"
    "  cvt.u32.u16   %r180, %rs26;\n"
    "  shl.b32   %r152, %r180, 16;\n"
    "  mov.b32 %f518, %r152;\n"
    "  fma.rn.f32 %f282, %f518, %f518, %f528;\n"
    "  fma.rn.f32 %f286, %f519, %f519, %f282;\n"
    "  shl.b32   %r153, %r172, 16;\n"
    "  mov.b32 %f290, %r153;\n"
    "  mov.b32 %f291, %r169;\n"
    "  add.f32   %f292, %f290, %f291;\n"
    "  cvt.rn.bf16.f32 %rs27, %f292;\n"
    "  cvt.u32.u16   %r181, %rs27;\n"
    "  shl.b32   %r155, %r181, 16;\n"
    "  mov.b32 %f517, %r155;\n"
    "  and.b32    %r156, %r172, -65536;\n"
    "  mov.b32 %f294, %r156;\n"
    "  mov.b32 %f295, %r169;\n"
    "  add.f32   %f296, %f294, %f295;\n"
    "  cvt.rn.bf16.f32 %rs28, %f296;\n"
    "  cvt.u32.u16   %r182, %rs28;\n"
    "  shl.b32   %r158, %r182, 16;\n"
    "  mov.b32 %f516, %r158;\n"
    "  fma.rn.f32 %f298, %f516, %f516, %f286;\n"
    "  fma.rn.f32 %f302, %f517, %f517, %f298;\n"
    "  shl.b32   %r159, %r173, 16;\n"
    "  mov.b32 %f306, %r159;\n"
    "  mov.b32 %f307, %r169;\n"
    "  add.f32   %f308, %f306, %f307;\n"
    "  cvt.rn.bf16.f32 %rs29, %f308;\n"
    "  cvt.u32.u16   %r183, %rs29;\n"
    "  shl.b32   %r161, %r183, 16;\n"
    "  mov.b32 %f515, %r161;\n"
    "  and.b32    %r162, %r173, -65536;\n"
    "  mov.b32 %f310, %r162;\n"
    "  mov.b32 %f311, %r169;\n"
    "  add.f32   %f312, %f310, %f311;\n"
    "  cvt.rn.bf16.f32 %rs30, %f312;\n"
    "  cvt.u32.u16   %r184, %rs30;\n"
    "  shl.b32   %r164, %r184, 16;\n"
    "  mov.b32 %f514, %r164;\n"
    "  fma.rn.f32 %f314, %f514, %f514, %f302;\n"
    "  fma.rn.f32 %f318, %f515, %f515, %f314;\n"
    "  shl.b32   %r165, %r174, 16;\n"
    "  mov.b32 %f322, %r165;\n"
    "  mov.b32 %f323, %r169;\n"
    "  add.f32   %f324, %f322, %f323;\n"
    "  cvt.rn.bf16.f32 %rs31, %f324;\n"
    "  cvt.u32.u16   %r185, %rs31;\n"
    "  shl.b32   %r167, %r185, 16;\n"
    "  mov.b32 %f513, %r167;\n"
    "  and.b32    %r168, %r174, -65536;\n"
    "  mov.b32 %f326, %r168;\n"
    "  mov.b32 %f327, %r169;\n"
    "  add.f32   %f328, %f326, %f327;\n"
    "  cvt.rn.bf16.f32 %rs32, %f328;\n"
    "  cvt.u32.u16   %r186, %rs32;\n"
    "  shl.b32   %r170, %r186, 16;\n"
    "  mov.b32 %f512, %r170;\n"
    "  fma.rn.f32 %f330, %f512, %f512, %f318;\n"
    "  fma.rn.f32 %f528, %f513, %f513, %f330;\n"
    "$L__BB6_9:\n"
    "  mov.b32 %r187, %f528;\n"
    "  mov.u32   %r190, 16;\n"
    "  shfl.sync.bfly.b32 %r188, %r187, %r190, 31, -1;\n"
    "  mov.b32 %f339, %r188;\n"
    "  add.f32   %f340, %f528, %f339;\n"
    "  mov.b32 %r192, %f340;\n"
    "  mov.u32   %r195, 8;\n"
    "  shfl.sync.bfly.b32 %r193, %r192, %r195, 31, -1;\n"
    "  mov.b32 %f341, %r193;\n"
    "  add.f32   %f342, %f340, %f341;\n"
    "  mov.b32 %r197, %f342;\n"
    "  mov.u32   %r200, 4;\n"
    "  shfl.sync.bfly.b32 %r198, %r197, %r200, 31, -1;\n"
    "  mov.b32 %f343, %r198;\n"
    "  add.f32   %f344, %f342, %f343;\n"
    "  mov.b32 %r202, %f344;\n"
    "  mov.u32   %r205, 2;\n"
    "  shfl.sync.bfly.b32 %r203, %r202, %r205, 31, -1;\n"
    "  mov.b32 %f345, %r203;\n"
    "  add.f32   %f346, %f344, %f345;\n"
    "  mov.b32 %r207, %f346;\n"
    "  mov.u32   %r210, 1;\n"
    "  shfl.sync.bfly.b32 %r208, %r207, %r210, 31, -1;\n"
    "  mov.b32 %f347, %r208;\n"
    "  add.f32   %f72, %f346, %f347;\n"
    "  and.b32    %r212, %r8, 31;\n"
    "  setp.ne.s32   %p6, %r212, 0;\n"
    "  @%p6 bra   $L__BB6_11;\n"
    "  shr.u32   %r213, %r8, 3;\n"
    "  and.b32    %r214, %r213, 536870908;\n"
    "  mov.u32   %r215, _ZZ14ds_add_rmsnormE3red;\n"
    "  add.s32   %r216, %r215, %r214;\n"
    "  st.shared.f32   [%r216], %f72;\n"
    "$L__BB6_11:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r217, %r8, 5;\n"
    "  setp.ne.s32   %p7, %r217, 0;\n"
    "  @%p7 bra   $L__BB6_14;\n"
    "  shl.b32   %r244, %r8, 2;\n"
    "  and.b32    %r245, %r244, 124;\n"
    "  mov.u32   %r246, _ZZ14ds_add_rmsnormE3red;\n"
    "  add.s32   %r247, %r246, %r245;\n"
    "  mov.u32   %r236, 2;\n"
    "  ld.shared.f32   %f348, [%r247];\n"
    "  mov.b32 %r218, %f348;\n"
    "  mov.u32   %r221, 16;\n"
    "  shfl.sync.bfly.b32 %r219, %r218, %r221, 31, -1;\n"
    "  mov.b32 %f349, %r219;\n"
    "  add.f32   %f350, %f348, %f349;\n"
    "  mov.b32 %r223, %f350;\n"
    "  mov.u32   %r226, 8;\n"
    "  shfl.sync.bfly.b32 %r224, %r223, %r226, 31, -1;\n"
    "  mov.b32 %f351, %r224;\n"
    "  add.f32   %f352, %f350, %f351;\n"
    "  mov.b32 %r228, %f352;\n"
    "  mov.u32   %r231, 4;\n"
    "  shfl.sync.bfly.b32 %r229, %r228, %r231, 31, -1;\n"
    "  mov.b32 %f353, %r229;\n"
    "  add.f32   %f354, %f352, %f353;\n"
    "  mov.b32 %r233, %f354;\n"
    "  shfl.sync.bfly.b32 %r234, %r233, %r236, 31, -1;\n"
    "  mov.b32 %f355, %r234;\n"
    "  add.f32   %f356, %f354, %f355;\n"
    "  mov.b32 %r238, %f356;\n"
    "  mov.u32   %r241, 1;\n"
    "  shfl.sync.bfly.b32 %r239, %r238, %r241, 31, -1;\n"
    "  mov.b32 %f357, %r239;\n"
    "  add.f32   %f73, %f356, %f357;\n"
    "  @%p6 bra   $L__BB6_14;\n"
    "  st.shared.f32   [_ZZ14ds_add_rmsnormE3red], %f73;\n"
    "$L__BB6_14:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f359, [_ZZ14ds_add_rmsnormE3red];\n"
    "  cvt.rn.f32.u32   %f360, %r6;\n"
    "  div.rn.f32 %f358, %f359, %f360;\n"
    "  add.f32   %f362, %f358, %f75;\n"
    "  sqrt.rn.f32 %f361, %f362;\n"
    "  mov.f32   %f364, 0f3F800000;\n"
    "  div.rn.f32 %f363, %f364, %f361;\n"
    "  cvta.to.global.u64   %rd26, %rd13;\n"
    "  add.s64   %rd28, %rd26, %rd16;\n"
    "  cvta.to.global.u64   %rd29, %rd11;\n"
    "  add.s64   %rd5, %rd29, %rd18;\n"
    "  add.s64   %rd6, %rd28, %rd18;\n"
    "  add.s64   %rd7, %rd29, %rd19;\n"
    "  add.s64   %rd8, %rd28, %rd19;\n"
    "  setp.eq.s64   %p9, %rd12, 0;\n"
    "  @%p9 bra   $L__BB6_19;\n"
    "  cvta.to.global.u64   %rd32, %rd12;\n"
    "  add.s64   %rd9, %rd32, %rd16;\n"
    "  setp.ge.u32   %p10, %r8, %r2;\n"
    "  @%p10 bra   $L__BB6_17;\n"
    "  ld.global.nc.v4.u32   {%r257, %r258, %r259, %r260}, [%rd5];\n"
    "  cvt.rn.bf16.f32 %rs33, %f527;\n"
    "  cvt.rn.bf16.f32 %rs34, %f526;\n"
    "  shl.b32   %r249, %r257, 16;\n"
    "  mov.b32 %f368, %r249;\n"
    "  mul.f32   %f390, %f363, %f527;\n"
    "  mul.f32   %f369, %f390, %f368;\n"
    "  cvt.rn.bf16.f32 %rs35, %f369;\n"
    "  and.b32    %r250, %r257, -65536;\n"
    "  mov.b32 %f370, %r250;\n"
    "  mul.f32   %f391, %f363, %f526;\n"
    "  mul.f32   %f371, %f391, %f370;\n"
    "  cvt.rn.bf16.f32 %rs36, %f371;\n"
    "  cvt.rn.bf16.f32 %rs37, %f525;\n"
    "  cvt.rn.bf16.f32 %rs38, %f524;\n"
    "  shl.b32   %r251, %r258, 16;\n"
    "  mov.b32 %f374, %r251;\n"
    "  mul.f32   %f392, %f363, %f525;\n"
    "  mul.f32   %f375, %f392, %f374;\n"
    "  cvt.rn.bf16.f32 %rs39, %f375;\n"
    "  and.b32    %r252, %r258, -65536;\n"
    "  mov.b32 %f376, %r252;\n"
    "  mul.f32   %f393, %f363, %f524;\n"
    "  mul.f32   %f377, %f393, %f376;\n"
    "  cvt.rn.bf16.f32 %rs40, %f377;\n"
    "  cvt.rn.bf16.f32 %rs41, %f523;\n"
    "  cvt.rn.bf16.f32 %rs42, %f522;\n"
    "  shl.b32   %r253, %r259, 16;\n"
    "  mov.b32 %f380, %r253;\n"
    "  mul.f32   %f394, %f363, %f523;\n"
    "  mul.f32   %f381, %f394, %f380;\n"
    "  cvt.rn.bf16.f32 %rs43, %f381;\n"
    "  and.b32    %r254, %r259, -65536;\n"
    "  mov.b32 %f382, %r254;\n"
    "  mul.f32   %f395, %f363, %f522;\n"
    "  mul.f32   %f383, %f395, %f382;\n"
    "  cvt.rn.bf16.f32 %rs44, %f383;\n"
    "  cvt.rn.bf16.f32 %rs45, %f521;\n"
    "  cvt.rn.bf16.f32 %rs46, %f520;\n"
    "  shl.b32   %r255, %r260, 16;\n"
    "  mov.b32 %f386, %r255;\n"
    "  mul.f32   %f396, %f363, %f521;\n"
    "  mul.f32   %f387, %f396, %f386;\n"
    "  cvt.rn.bf16.f32 %rs47, %f387;\n"
    "  and.b32    %r256, %r260, -65536;\n"
    "  mov.b32 %f388, %r256;\n"
    "  mul.f32   %f397, %f363, %f520;\n"
    "  mul.f32   %f389, %f397, %f388;\n"
    "  cvt.rn.bf16.f32 %rs48, %f389;\n"
    "  add.s64   %rd35, %rd9, %rd18;\n"
    "  mov.b32   %r265, {%rs45, %rs46};\n"
    "  mov.b32   %r266, {%rs41, %rs42};\n"
    "  mov.b32   %r267, {%rs37, %rs38};\n"
    "  mov.b32   %r268, {%rs33, %rs34};\n"
    "  st.global.v4.u32   [%rd35], {%r268, %r267, %r266, %r265};\n"
    "  mov.b32   %r269, {%rs47, %rs48};\n"
    "  mov.b32   %r270, {%rs43, %rs44};\n"
    "  mov.b32   %r271, {%rs39, %rs40};\n"
    "  mov.b32   %r272, {%rs35, %rs36};\n"
    "  st.global.v4.u32   [%rd6], {%r272, %r271, %r270, %r269};\n"
    "$L__BB6_17:\n"
    "  setp.ge.u32   %p11, %r9, %r2;\n"
    "  @%p11 bra   $L__BB6_23;\n"
    "  ld.global.nc.v4.u32   {%r282, %r283, %r284, %r285}, [%rd7];\n"
    "  cvt.rn.bf16.f32 %rs49, %f519;\n"
    "  cvt.rn.bf16.f32 %rs50, %f518;\n"
    "  shl.b32   %r274, %r282, 16;\n"
    "  mov.b32 %f400, %r274;\n"
    "  mul.f32   %f422, %f363, %f519;\n"
    "  mul.f32   %f401, %f422, %f400;\n"
    "  cvt.rn.bf16.f32 %rs51, %f401;\n"
    "  and.b32    %r275, %r282, -65536;\n"
    "  mov.b32 %f402, %r275;\n"
    "  mul.f32   %f423, %f363, %f518;\n"
    "  mul.f32   %f403, %f423, %f402;\n"
    "  cvt.rn.bf16.f32 %rs52, %f403;\n"
    "  cvt.rn.bf16.f32 %rs53, %f517;\n"
    "  cvt.rn.bf16.f32 %rs54, %f516;\n"
    "  shl.b32   %r276, %r283, 16;\n"
    "  mov.b32 %f406, %r276;\n"
    "  mul.f32   %f424, %f363, %f517;\n"
    "  mul.f32   %f407, %f424, %f406;\n"
    "  cvt.rn.bf16.f32 %rs55, %f407;\n"
    "  and.b32    %r277, %r283, -65536;\n"
    "  mov.b32 %f408, %r277;\n"
    "  mul.f32   %f425, %f363, %f516;\n"
    "  mul.f32   %f409, %f425, %f408;\n"
    "  cvt.rn.bf16.f32 %rs56, %f409;\n"
    "  cvt.rn.bf16.f32 %rs57, %f515;\n"
    "  cvt.rn.bf16.f32 %rs58, %f514;\n"
    "  shl.b32   %r278, %r284, 16;\n"
    "  mov.b32 %f412, %r278;\n"
    "  mul.f32   %f426, %f363, %f515;\n"
    "  mul.f32   %f413, %f426, %f412;\n"
    "  cvt.rn.bf16.f32 %rs59, %f413;\n"
    "  and.b32    %r279, %r284, -65536;\n"
    "  mov.b32 %f414, %r279;\n"
    "  mul.f32   %f427, %f363, %f514;\n"
    "  mul.f32   %f415, %f427, %f414;\n"
    "  cvt.rn.bf16.f32 %rs60, %f415;\n"
    "  cvt.rn.bf16.f32 %rs61, %f513;\n"
    "  cvt.rn.bf16.f32 %rs62, %f512;\n"
    "  shl.b32   %r280, %r285, 16;\n"
    "  mov.b32 %f418, %r280;\n"
    "  mul.f32   %f428, %f363, %f513;\n"
    "  mul.f32   %f419, %f428, %f418;\n"
    "  cvt.rn.bf16.f32 %rs63, %f419;\n"
    "  and.b32    %r281, %r285, -65536;\n"
    "  mov.b32 %f420, %r281;\n"
    "  mul.f32   %f429, %f363, %f512;\n"
    "  mul.f32   %f421, %f429, %f420;\n"
    "  cvt.rn.bf16.f32 %rs64, %f421;\n"
    "  add.s64   %rd37, %rd9, %rd19;\n"
    "  mov.b32   %r290, {%rs61, %rs62};\n"
    "  mov.b32   %r291, {%rs57, %rs58};\n"
    "  mov.b32   %r292, {%rs53, %rs54};\n"
    "  mov.b32   %r293, {%rs49, %rs50};\n"
    "  st.global.v4.u32   [%rd37], {%r293, %r292, %r291, %r290};\n"
    "  mov.b32   %r294, {%rs63, %rs64};\n"
    "  mov.b32   %r295, {%rs59, %rs60};\n"
    "  mov.b32   %r296, {%rs55, %rs56};\n"
    "  mov.b32   %r297, {%rs51, %rs52};\n"
    "  st.global.v4.u32   [%rd8], {%r297, %r296, %r295, %r294};\n"
    "  bra.uni   $L__BB6_23;\n"
    "$L__BB6_19:\n"
    "  setp.ge.u32   %p12, %r8, %r2;\n"
    "  @%p12 bra   $L__BB6_21;\n"
    "  ld.global.nc.v4.u32   {%r307, %r308, %r309, %r310}, [%rd5];\n"
    "  shl.b32   %r299, %r307, 16;\n"
    "  mov.b32 %f432, %r299;\n"
    "  mul.f32   %f454, %f363, %f527;\n"
    "  mul.f32   %f433, %f454, %f432;\n"
    "  cvt.rn.bf16.f32 %rs67, %f433;\n"
    "  and.b32    %r300, %r307, -65536;\n"
    "  mov.b32 %f434, %r300;\n"
    "  mul.f32   %f455, %f363, %f526;\n"
    "  mul.f32   %f435, %f455, %f434;\n"
    "  cvt.rn.bf16.f32 %rs68, %f435;\n"
    "  shl.b32   %r301, %r308, 16;\n"
    "  mov.b32 %f438, %r301;\n"
    "  mul.f32   %f456, %f363, %f525;\n"
    "  mul.f32   %f439, %f456, %f438;\n"
    "  cvt.rn.bf16.f32 %rs71, %f439;\n"
    "  and.b32    %r302, %r308, -65536;\n"
    "  mov.b32 %f440, %r302;\n"
    "  mul.f32   %f457, %f363, %f524;\n"
    "  mul.f32   %f441, %f457, %f440;\n"
    "  cvt.rn.bf16.f32 %rs72, %f441;\n"
    "  shl.b32   %r303, %r309, 16;\n"
    "  mov.b32 %f444, %r303;\n"
    "  mul.f32   %f458, %f363, %f523;\n"
    "  mul.f32   %f445, %f458, %f444;\n"
    "  cvt.rn.bf16.f32 %rs75, %f445;\n"
    "  and.b32    %r304, %r309, -65536;\n"
    "  mov.b32 %f446, %r304;\n"
    "  mul.f32   %f459, %f363, %f522;\n"
    "  mul.f32   %f447, %f459, %f446;\n"
    "  cvt.rn.bf16.f32 %rs76, %f447;\n"
    "  shl.b32   %r305, %r310, 16;\n"
    "  mov.b32 %f450, %r305;\n"
    "  mul.f32   %f460, %f363, %f521;\n"
    "  mul.f32   %f451, %f460, %f450;\n"
    "  cvt.rn.bf16.f32 %rs79, %f451;\n"
    "  and.b32    %r306, %r310, -65536;\n"
    "  mov.b32 %f452, %r306;\n"
    "  mul.f32   %f461, %f363, %f520;\n"
    "  mul.f32   %f453, %f461, %f452;\n"
    "  cvt.rn.bf16.f32 %rs80, %f453;\n"
    "  mov.b32   %r315, {%rs79, %rs80};\n"
    "  mov.b32   %r316, {%rs75, %rs76};\n"
    "  mov.b32   %r317, {%rs71, %rs72};\n"
    "  mov.b32   %r318, {%rs67, %rs68};\n"
    "  st.global.v4.u32   [%rd6], {%r318, %r317, %r316, %r315};\n"
    "$L__BB6_21:\n"
    "  setp.ge.u32   %p13, %r9, %r2;\n"
    "  @%p13 bra   $L__BB6_23;\n"
    "  ld.global.nc.v4.u32   {%r328, %r329, %r330, %r331}, [%rd7];\n"
    "  shl.b32   %r320, %r328, 16;\n"
    "  mov.b32 %f464, %r320;\n"
    "  mul.f32   %f486, %f363, %f519;\n"
    "  mul.f32   %f465, %f486, %f464;\n"
    "  cvt.rn.bf16.f32 %rs83, %f465;\n"
    "  and.b32    %r321, %r328, -65536;\n"
    "  mov.b32 %f466, %r321;\n"
    "  mul.f32   %f487, %f363, %f518;\n"
    "  mul.f32   %f467, %f487, %f466;\n"
    "  cvt.rn.bf16.f32 %rs84, %f467;\n"
    "  shl.b32   %r322, %r329, 16;\n"
    "  mov.b32 %f470, %r322;\n"
    "  mul.f32   %f488, %f363, %f517;\n"
    "  mul.f32   %f471, %f488, %f470;\n"
    "  cvt.rn.bf16.f32 %rs87, %f471;\n"
    "  and.b32    %r323, %r329, -65536;\n"
    "  mov.b32 %f472, %r323;\n"
    "  mul.f32   %f489, %f363, %f516;\n"
    "  mul.f32   %f473, %f489, %f472;\n"
    "  cvt.rn.bf16.f32 %rs88, %f473;\n"
    "  shl.b32   %r324, %r330, 16;\n"
    "  mov.b32 %f476, %r324;\n"
    "  mul.f32   %f490, %f363, %f515;\n"
    "  mul.f32   %f477, %f490, %f476;\n"
    "  cvt.rn.bf16.f32 %rs91, %f477;\n"
    "  and.b32    %r325, %r330, -65536;\n"
    "  mov.b32 %f478, %r325;\n"
    "  mul.f32   %f491, %f363, %f514;\n"
    "  mul.f32   %f479, %f491, %f478;\n"
    "  cvt.rn.bf16.f32 %rs92, %f479;\n"
    "  shl.b32   %r326, %r331, 16;\n"
    "  mov.b32 %f482, %r326;\n"
    "  mul.f32   %f492, %f363, %f513;\n"
    "  mul.f32   %f483, %f492, %f482;\n"
    "  cvt.rn.bf16.f32 %rs95, %f483;\n"
    "  and.b32    %r327, %r331, -65536;\n"
    "  mov.b32 %f484, %r327;\n"
    "  mul.f32   %f493, %f363, %f512;\n"
    "  mul.f32   %f485, %f493, %f484;\n"
    "  cvt.rn.bf16.f32 %rs96, %f485;\n"
    "  mov.b32   %r336, {%rs95, %rs96};\n"
    "  mov.b32   %r337, {%rs91, %rs92};\n"
    "  mov.b32   %r338, {%rs87, %rs88};\n"
    "  mov.b32   %r339, {%rs83, %rs84};\n"
    "  st.global.v4.u32   [%rd8], {%r339, %r338, %r337, %r336};\n"
    "$L__BB6_23:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ds_moe_gu_w4(\n"
    "  .param .u64 ds_moe_gu_w4_param_0,\n"
    "  .param .u64 ds_moe_gu_w4_param_1,\n"
    "  .param .u64 ds_moe_gu_w4_param_2,\n"
    "  .param .u64 ds_moe_gu_w4_param_3,\n"
    "  .param .u64 ds_moe_gu_w4_param_4,\n"
    "  .param .u32 ds_moe_gu_w4_param_5,\n"
    "  .param .u32 ds_moe_gu_w4_param_6,\n"
    "  .param .u32 ds_moe_gu_w4_param_7,\n"
    "  .param .u32 ds_moe_gu_w4_param_8\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<14>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<442>;\n"
    "  .reg .b32   %r<323>;\n"
    "  .reg .b64   %rd<79>;\n"
    "  .shared .align 4 .b8 _ZZ12ds_moe_gu_w4E2xs[32768];\n"
    "  .shared .align 4 .b8 _ZZ12ds_moe_gu_w4E4part[256];\n"
    "  ld.param.u64   %rd15, [ds_moe_gu_w4_param_0];\n"
    "  ld.param.u64   %rd16, [ds_moe_gu_w4_param_1];\n"
    "  ld.param.u64   %rd17, [ds_moe_gu_w4_param_2];\n"
    "  ld.param.u64   %rd18, [ds_moe_gu_w4_param_3];\n"
    "  ld.param.u64   %rd19, [ds_moe_gu_w4_param_4];\n"
    "  ld.param.u32   %r29, [ds_moe_gu_w4_param_5];\n"
    "  ld.param.u32   %r30, [ds_moe_gu_w4_param_6];\n"
    "  ld.param.u32   %r35, [ds_moe_gu_w4_param_7];\n"
    "  ld.param.u32   %r31, [ds_moe_gu_w4_param_8];\n"
    "  cvta.to.global.u64   %rd20, %rd19;\n"
    "  mov.u32 %r32, %ctaid.x;\n"
    "  mov.u32 %r33, %ctaid.y;\n"
    "  mov.u32 %r34, %tid.x;\n"
    "  cvta.to.global.u64   %rd21, %rd18;\n"
    "  mul.wide.u32   %rd22, %r33, 4;\n"
    "  add.s64   %rd23, %rd21, %rd22;\n"
    "  ld.global.nc.u32   %r4, [%rd23];\n"
    "  setp.lt.s32   %p1, %r4, 0;\n"
    "  setp.ge.u32   %p2, %r4, %r35;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  shl.b32   %r36, %r32, 3;\n"
    "  cvt.u64.u32   %rd24, %r36;\n"
    "  mul.wide.u32   %rd25, %r33, %r29;\n"
    "  cvt.u64.u32   %rd26, %r34;\n"
    "  add.s64   %rd27, %rd25, %rd24;\n"
    "  add.s64   %rd28, %rd27, %rd26;\n"
    "  shl.b64   %rd29, %rd28, 1;\n"
    "  add.s64   %rd1, %rd20, %rd29;\n"
    "  @%p3 bra   $L__BB7_15;\n"
    "  bra.uni   $L__BB7_1;\n"
    "$L__BB7_15:\n"
    "  setp.gt.u32   %p13, %r34, 7;\n"
    "  @%p13 bra   $L__BB7_17;\n"
    "  mov.u16   %rs2, 0;\n"
    "  st.global.u16   [%rd1], %rs2;\n"
    "  bra.uni   $L__BB7_17;\n"
    "$L__BB7_1:\n"
    "  shr.u32   %r37, %r30, 1;\n"
    "  setp.ge.u32   %p4, %r34, %r37;\n"
    "  @%p4 bra   $L__BB7_8;\n"
    "  div.u32   %r38, %r33, %r31;\n"
    "  mul.wide.u32   %rd30, %r38, %r30;\n"
    "  cvta.to.global.u64   %rd31, %rd15;\n"
    "  shl.b64   %rd32, %rd30, 1;\n"
    "  add.s64   %rd2, %rd31, %rd32;\n"
    "  not.b32   %r40, %r34;\n"
    "  add.s32   %r5, %r37, %r40;\n"
    "  shr.u32   %r41, %r5, 7;\n"
    "  add.s32   %r42, %r41, 1;\n"
    "  and.b32    %r317, %r42, 3;\n"
    "  setp.eq.s32   %p5, %r317, 0;\n"
    "  mov.u32   %r318, %r34;\n"
    "  @%p5 bra   $L__BB7_5;\n"
    "  shl.b32   %r43, %r34, 2;\n"
    "  mov.u32   %r44, _ZZ12ds_moe_gu_w4E2xs;\n"
    "  add.s32   %r315, %r44, %r43;\n"
    "  mov.u32   %r318, %r34;\n"
    "$L__BB7_4:\n"
    "  .pragma \"nounroll\";\n"
    "  mul.wide.u32   %rd33, %r318, 4;\n"
    "  add.s64   %rd34, %rd2, %rd33;\n"
    "  ld.global.nc.u32   %r45, [%rd34];\n"
    "  st.shared.u32   [%r315], %r45;\n"
    "  add.s32   %r318, %r318, 128;\n"
    "  add.s32   %r315, %r315, 512;\n"
    "  add.s32   %r317, %r317, -1;\n"
    "  setp.ne.s32   %p6, %r317, 0;\n"
    "  @%p6 bra   $L__BB7_4;\n"
    "$L__BB7_5:\n"
    "  setp.lt.u32   %p7, %r5, 384;\n"
    "  @%p7 bra   $L__BB7_8;\n"
    "  shl.b32   %r47, %r318, 2;\n"
    "  mov.u32   %r48, _ZZ12ds_moe_gu_w4E2xs;\n"
    "  add.s32   %r15, %r48, %r47;\n"
    "  mov.u32   %r319, 0;\n"
    "$L__BB7_7:\n"
    "  mul.wide.u32   %rd35, %r318, 4;\n"
    "  add.s64   %rd36, %rd2, %rd35;\n"
    "  ld.global.nc.u32   %r49, [%rd36];\n"
    "  add.s32   %r50, %r15, %r319;\n"
    "  st.shared.u32   [%r50], %r49;\n"
    "  add.s32   %r51, %r318, 128;\n"
    "  mul.wide.u32   %rd37, %r51, 4;\n"
    "  add.s64   %rd38, %rd2, %rd37;\n"
    "  ld.global.nc.u32   %r52, [%rd38];\n"
    "  st.shared.u32   [%r50+512], %r52;\n"
    "  add.s32   %r53, %r318, 256;\n"
    "  mul.wide.u32   %rd39, %r53, 4;\n"
    "  add.s64   %rd40, %rd2, %rd39;\n"
    "  ld.global.nc.u32   %r54, [%rd40];\n"
    "  st.shared.u32   [%r50+1024], %r54;\n"
    "  add.s32   %r55, %r318, 384;\n"
    "  mul.wide.u32   %rd41, %r55, 4;\n"
    "  add.s64   %rd42, %rd2, %rd41;\n"
    "  ld.global.nc.u32   %r56, [%rd42];\n"
    "  st.shared.u32   [%r50+1536], %r56;\n"
    "  add.s32   %r319, %r319, 2048;\n"
    "  add.s32   %r318, %r318, 512;\n"
    "  setp.lt.u32   %p8, %r318, %r37;\n"
    "  @%p8 bra   $L__BB7_7;\n"
    "$L__BB7_8:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r57, %r34, 5;\n"
    "  shr.u32   %r58, %r30, 7;\n"
    "  mul.lo.s32   %r21, %r57, %r58;\n"
    "  shr.u32   %r322, %r21, 2;\n"
    "  add.s32   %r59, %r21, %r58;\n"
    "  shr.u32   %r23, %r59, 2;\n"
    "  setp.ge.u32   %p9, %r322, %r23;\n"
    "  mov.f32   %f440, 0f00000000;\n"
    "  mov.f32   %f441, %f440;\n"
    "  @%p9 bra   $L__BB7_11;\n"
    "  and.b32    %r61, %r34, 31;\n"
    "  shr.u32   %r62, %r61, 2;\n"
    "  or.b32    %r63, %r62, %r36;\n"
    "  cvt.u64.u32   %rd43, %r63;\n"
    "  shl.b32   %r64, %r34, 1;\n"
    "  and.b32    %r65, %r64, 6;\n"
    "  add.s32   %r66, %r63, %r29;\n"
    "  cvt.u64.u32   %rd44, %r66;\n"
    "  shl.b32   %r67, %r322, 7;\n"
    "  or.b32    %r321, %r65, %r67;\n"
    "  shl.b32   %r68, %r34, 2;\n"
    "  cvt.u64.u32   %rd45, %r68;\n"
    "  and.b64    %rd46, %rd45, 124;\n"
    "  cvt.u64.u32   %rd47, %r4;\n"
    "  shr.u32   %r69, %r30, 3;\n"
    "  shl.b32   %r70, %r29, 1;\n"
    "  mul.wide.u32   %rd48, %r69, %r70;\n"
    "  mul.lo.s64   %rd49, %rd48, %rd47;\n"
    "  add.s64   %rd50, %rd49, %rd46;\n"
    "  cvt.u64.u32   %rd51, %r21;\n"
    "  shr.u64   %rd52, %rd51, 2;\n"
    "  cvt.u64.u32   %rd53, %r58;\n"
    "  shr.u32   %r72, %r29, 3;\n"
    "  add.s32   %r73, %r32, %r72;\n"
    "  mul.wide.u32   %rd54, %r58, %r73;\n"
    "  add.s64   %rd55, %rd52, %rd54;\n"
    "  shl.b64   %rd56, %rd55, 7;\n"
    "  add.s64   %rd57, %rd50, %rd56;\n"
    "  cvta.to.global.u64   %rd58, %rd16;\n"
    "  shl.b64   %rd59, %rd57, 2;\n"
    "  add.s64   %rd78, %rd58, %rd59;\n"
    "  mul.wide.u32   %rd60, %r58, %r32;\n"
    "  add.s64   %rd61, %rd52, %rd60;\n"
    "  shl.b64   %rd62, %rd61, 7;\n"
    "  add.s64   %rd63, %rd50, %rd62;\n"
    "  shl.b64   %rd64, %rd63, 2;\n"
    "  add.s64   %rd77, %rd58, %rd64;\n"
    "  mul.wide.u32   %rd65, %r4, %r70;\n"
    "  add.s64   %rd66, %rd65, %rd44;\n"
    "  mul.lo.s64   %rd67, %rd53, %rd66;\n"
    "  add.s64   %rd68, %rd52, %rd67;\n"
    "  cvta.to.global.u64   %rd69, %rd17;\n"
    "  shl.b64   %rd70, %rd68, 2;\n"
    "  add.s64   %rd76, %rd69, %rd70;\n"
    "  add.s64   %rd71, %rd65, %rd43;\n"
    "  mul.lo.s64   %rd72, %rd53, %rd71;\n"
    "  add.s64   %rd73, %rd52, %rd72;\n"
    "  shl.b64   %rd74, %rd73, 2;\n"
    "  add.s64   %rd75, %rd69, %rd74;\n"
    "  mov.f32   %f12, 0f00000000;\n"
    "  mov.f32   %f441, %f12;\n"
    "  mov.f32   %f440, %f12;\n"
    "$L__BB7_10:\n"
    "  ld.global.nc.v4.u32   {%r138, %r139, %r140, %r141}, [%rd77];\n"
    "  ld.global.nc.v4.u32   {%r146, %r147, %r148, %r149}, [%rd78];\n"
    "  shl.b32   %r154, %r321, 1;\n"
    "  mov.u32   %r155, _ZZ12ds_moe_gu_w4E2xs;\n"
    "  add.s32   %r156, %r155, %r154;\n"
    "  ld.shared.u32   %r157, [%r156+16];\n"
    "  ld.shared.u32   %r158, [%r156+32];\n"
    "  ld.shared.u32   %r159, [%r156+48];\n"
    "  and.b32    %r160, %r138, 15;\n"
    "  cvt.rn.f32.u32   %f341, %r160;\n"
    "  add.f32   %f15, %f341, 0fC1000000;\n"
    "  shr.u32   %r161, %r138, 16;\n"
    "  and.b32    %r162, %r161, 15;\n"
    "  cvt.rn.f32.u32   %f342, %r162;\n"
    "  add.f32   %f20, %f342, 0fC1000000;\n"
    "  ld.shared.u32   %r163, [%r156];\n"
    "  shl.b32   %r82, %r163, 16;\n"
    "  mov.b32 %f13, %r82;\n"
    "  fma.rn.f32 %f14, %f15, %f13, %f12;\n"
    "  and.b32    %r83, %r163, -65536;\n"
    "  mov.b32 %f18, %r83;\n"
    "  fma.rn.f32 %f19, %f20, %f18, %f14;\n"
    "  shr.u32   %r164, %r138, 4;\n"
    "  and.b32    %r165, %r164, 15;\n"
    "  cvt.rn.f32.u32   %f343, %r165;\n"
    "  add.f32   %f25, %f343, 0fC1000000;\n"
    "  shr.u32   %r166, %r138, 20;\n"
    "  and.b32    %r167, %r166, 15;\n"
    "  cvt.rn.f32.u32   %f344, %r167;\n"
    "  add.f32   %f30, %f344, 0fC1000000;\n"
    "  shl.b32   %r84, %r157, 16;\n"
    "  mov.b32 %f23, %r84;\n"
    "  fma.rn.f32 %f24, %f25, %f23, %f19;\n"
    "  and.b32    %r85, %r157, -65536;\n"
    "  mov.b32 %f28, %r85;\n"
    "  fma.rn.f32 %f29, %f30, %f28, %f24;\n"
    "  shr.u32   %r168, %r138, 8;\n"
    "  and.b32    %r169, %r168, 15;\n"
    "  cvt.rn.f32.u32   %f345, %r169;\n"
    "  add.f32   %f35, %f345, 0fC1000000;\n"
    "  shr.u32   %r170, %r138, 24;\n"
    "  and.b32    %r171, %r170, 15;\n"
    "  cvt.rn.f32.u32   %f346, %r171;\n"
    "  add.f32   %f40, %f346, 0fC1000000;\n"
    "  shl.b32   %r86, %r158, 16;\n"
    "  mov.b32 %f33, %r86;\n"
    "  fma.rn.f32 %f34, %f35, %f33, %f29;\n"
    "  and.b32    %r87, %r158, -65536;\n"
    "  mov.b32 %f38, %r87;\n"
    "  fma.rn.f32 %f39, %f40, %f38, %f34;\n"
    "  shr.u32   %r172, %r138, 12;\n"
    "  and.b32    %r173, %r172, 15;\n"
    "  cvt.rn.f32.u32   %f347, %r173;\n"
    "  add.f32   %f45, %f347, 0fC1000000;\n"
    "  shr.u32   %r174, %r138, 28;\n"
    "  cvt.rn.f32.u32   %f348, %r174;\n"
    "  add.f32   %f50, %f348, 0fC1000000;\n"
    "  shl.b32   %r88, %r159, 16;\n"
    "  mov.b32 %f43, %r88;\n"
    "  fma.rn.f32 %f44, %f45, %f43, %f39;\n"
    "  and.b32    %r89, %r159, -65536;\n"
    "  mov.b32 %f48, %r89;\n"
    "  fma.rn.f32 %f49, %f50, %f48, %f44;\n"
    "  and.b32    %r175, %r146, 15;\n"
    "  cvt.rn.f32.u32   %f349, %r175;\n"
    "  add.f32   %f55, %f349, 0fC1000000;\n"
    "  shr.u32   %r176, %r146, 16;\n"
    "  and.b32    %r177, %r176, 15;\n"
    "  cvt.rn.f32.u32   %f350, %r177;\n"
    "  add.f32   %f60, %f350, 0fC1000000;\n"
    "  mov.b32 %f53, %r82;\n"
    "  fma.rn.f32 %f54, %f55, %f53, %f12;\n"
    "  mov.b32 %f58, %r83;\n"
    "  fma.rn.f32 %f59, %f60, %f58, %f54;\n"
    "  shr.u32   %r178, %r146, 4;\n"
    "  and.b32    %r179, %r178, 15;\n"
    "  cvt.rn.f32.u32   %f351, %r179;\n"
    "  add.f32   %f65, %f351, 0fC1000000;\n"
    "  shr.u32   %r180, %r146, 20;\n"
    "  and.b32    %r181, %r180, 15;\n"
    "  cvt.rn.f32.u32   %f352, %r181;\n"
    "  add.f32   %f70, %f352, 0fC1000000;\n"
    "  mov.b32 %f63, %r84;\n"
    "  fma.rn.f32 %f64, %f65, %f63, %f59;\n"
    "  mov.b32 %f68, %r85;\n"
    "  fma.rn.f32 %f69, %f70, %f68, %f64;\n"
    "  shr.u32   %r182, %r146, 8;\n"
    "  and.b32    %r183, %r182, 15;\n"
    "  cvt.rn.f32.u32   %f353, %r183;\n"
    "  add.f32   %f75, %f353, 0fC1000000;\n"
    "  shr.u32   %r184, %r146, 24;\n"
    "  and.b32    %r185, %r184, 15;\n"
    "  cvt.rn.f32.u32   %f354, %r185;\n"
    "  add.f32   %f80, %f354, 0fC1000000;\n"
    "  mov.b32 %f73, %r86;\n"
    "  fma.rn.f32 %f74, %f75, %f73, %f69;\n"
    "  mov.b32 %f78, %r87;\n"
    "  fma.rn.f32 %f79, %f80, %f78, %f74;\n"
    "  shr.u32   %r186, %r146, 12;\n"
    "  and.b32    %r187, %r186, 15;\n"
    "  cvt.rn.f32.u32   %f355, %r187;\n"
    "  add.f32   %f85, %f355, 0fC1000000;\n"
    "  shr.u32   %r188, %r146, 28;\n"
    "  cvt.rn.f32.u32   %f356, %r188;\n"
    "  add.f32   %f90, %f356, 0fC1000000;\n"
    "  mov.b32 %f83, %r88;\n"
    "  fma.rn.f32 %f84, %f85, %f83, %f79;\n"
    "  mov.b32 %f88, %r89;\n"
    "  fma.rn.f32 %f89, %f90, %f88, %f84;\n"
    "  add.f32   %f357, %f49, 0f00000000;\n"
    "  add.f32   %f358, %f89, 0f00000000;\n"
    "  ld.shared.u32   %r189, [%r156+80];\n"
    "  ld.shared.u32   %r190, [%r156+96];\n"
    "  ld.shared.u32   %r191, [%r156+112];\n"
    "  and.b32    %r192, %r139, 15;\n"
    "  cvt.rn.f32.u32   %f359, %r192;\n"
    "  add.f32   %f95, %f359, 0fC1000000;\n"
    "  shr.u32   %r193, %r139, 16;\n"
    "  and.b32    %r194, %r193, 15;\n"
    "  cvt.rn.f32.u32   %f360, %r194;\n"
    "  add.f32   %f100, %f360, 0fC1000000;\n"
    "  ld.shared.u32   %r195, [%r156+64];\n"
    "  shl.b32   %r98, %r195, 16;\n"
    "  mov.b32 %f93, %r98;\n"
    "  fma.rn.f32 %f94, %f95, %f93, %f12;\n"
    "  and.b32    %r99, %r195, -65536;\n"
    "  mov.b32 %f98, %r99;\n"
    "  fma.rn.f32 %f99, %f100, %f98, %f94;\n"
    "  shr.u32   %r196, %r139, 4;\n"
    "  and.b32    %r197, %r196, 15;\n"
    "  cvt.rn.f32.u32   %f361, %r197;\n"
    "  add.f32   %f105, %f361, 0fC1000000;\n"
    "  shr.u32   %r198, %r139, 20;\n"
    "  and.b32    %r199, %r198, 15;\n"
    "  cvt.rn.f32.u32   %f362, %r199;\n"
    "  add.f32   %f110, %f362, 0fC1000000;\n"
    "  shl.b32   %r100, %r189, 16;\n"
    "  mov.b32 %f103, %r100;\n"
    "  fma.rn.f32 %f104, %f105, %f103, %f99;\n"
    "  and.b32    %r101, %r189, -65536;\n"
    "  mov.b32 %f108, %r101;\n"
    "  fma.rn.f32 %f109, %f110, %f108, %f104;\n"
    "  shr.u32   %r200, %r139, 8;\n"
    "  and.b32    %r201, %r200, 15;\n"
    "  cvt.rn.f32.u32   %f363, %r201;\n"
    "  add.f32   %f115, %f363, 0fC1000000;\n"
    "  shr.u32   %r202, %r139, 24;\n"
    "  and.b32    %r203, %r202, 15;\n"
    "  cvt.rn.f32.u32   %f364, %r203;\n"
    "  add.f32   %f120, %f364, 0fC1000000;\n"
    "  shl.b32   %r102, %r190, 16;\n"
    "  mov.b32 %f113, %r102;\n"
    "  fma.rn.f32 %f114, %f115, %f113, %f109;\n"
    "  and.b32    %r103, %r190, -65536;\n"
    "  mov.b32 %f118, %r103;\n"
    "  fma.rn.f32 %f119, %f120, %f118, %f114;\n"
    "  shr.u32   %r204, %r139, 12;\n"
    "  and.b32    %r205, %r204, 15;\n"
    "  cvt.rn.f32.u32   %f365, %r205;\n"
    "  add.f32   %f125, %f365, 0fC1000000;\n"
    "  shr.u32   %r206, %r139, 28;\n"
    "  cvt.rn.f32.u32   %f366, %r206;\n"
    "  add.f32   %f130, %f366, 0fC1000000;\n"
    "  shl.b32   %r104, %r191, 16;\n"
    "  mov.b32 %f123, %r104;\n"
    "  fma.rn.f32 %f124, %f125, %f123, %f119;\n"
    "  and.b32    %r105, %r191, -65536;\n"
    "  mov.b32 %f128, %r105;\n"
    "  fma.rn.f32 %f129, %f130, %f128, %f124;\n"
    "  and.b32    %r207, %r147, 15;\n"
    "  cvt.rn.f32.u32   %f367, %r207;\n"
    "  add.f32   %f135, %f367, 0fC1000000;\n"
    "  shr.u32   %r208, %r147, 16;\n"
    "  and.b32    %r209, %r208, 15;\n"
    "  cvt.rn.f32.u32   %f368, %r209;\n"
    "  add.f32   %f140, %f368, 0fC1000000;\n"
    "  mov.b32 %f133, %r98;\n"
    "  fma.rn.f32 %f134, %f135, %f133, %f12;\n"
    "  mov.b32 %f138, %r99;\n"
    "  fma.rn.f32 %f139, %f140, %f138, %f134;\n"
    "  shr.u32   %r210, %r147, 4;\n"
    "  and.b32    %r211, %r210, 15;\n"
    "  cvt.rn.f32.u32   %f369, %r211;\n"
    "  add.f32   %f145, %f369, 0fC1000000;\n"
    "  shr.u32   %r212, %r147, 20;\n"
    "  and.b32    %r213, %r212, 15;\n"
    "  cvt.rn.f32.u32   %f370, %r213;\n"
    "  add.f32   %f150, %f370, 0fC1000000;\n"
    "  mov.b32 %f143, %r100;\n"
    "  fma.rn.f32 %f144, %f145, %f143, %f139;\n"
    "  mov.b32 %f148, %r101;\n"
    "  fma.rn.f32 %f149, %f150, %f148, %f144;\n"
    "  shr.u32   %r214, %r147, 8;\n"
    "  and.b32    %r215, %r214, 15;\n"
    "  cvt.rn.f32.u32   %f371, %r215;\n"
    "  add.f32   %f155, %f371, 0fC1000000;\n"
    "  shr.u32   %r216, %r147, 24;\n"
    "  and.b32    %r217, %r216, 15;\n"
    "  cvt.rn.f32.u32   %f372, %r217;\n"
    "  add.f32   %f160, %f372, 0fC1000000;\n"
    "  mov.b32 %f153, %r102;\n"
    "  fma.rn.f32 %f154, %f155, %f153, %f149;\n"
    "  mov.b32 %f158, %r103;\n"
    "  fma.rn.f32 %f159, %f160, %f158, %f154;\n"
    "  shr.u32   %r218, %r147, 12;\n"
    "  and.b32    %r219, %r218, 15;\n"
    "  cvt.rn.f32.u32   %f373, %r219;\n"
    "  add.f32   %f165, %f373, 0fC1000000;\n"
    "  shr.u32   %r220, %r147, 28;\n"
    "  cvt.rn.f32.u32   %f374, %r220;\n"
    "  add.f32   %f170, %f374, 0fC1000000;\n"
    "  mov.b32 %f163, %r104;\n"
    "  fma.rn.f32 %f164, %f165, %f163, %f159;\n"
    "  mov.b32 %f168, %r105;\n"
    "  fma.rn.f32 %f169, %f170, %f168, %f164;\n"
    "  add.f32   %f375, %f357, %f129;\n"
    "  add.f32   %f376, %f358, %f169;\n"
    "  ld.shared.u32   %r221, [%r156+144];\n"
    "  ld.shared.u32   %r222, [%r156+160];\n"
    "  ld.shared.u32   %r223, [%r156+176];\n"
    "  and.b32    %r224, %r140, 15;\n"
    "  cvt.rn.f32.u32   %f377, %r224;\n"
    "  add.f32   %f175, %f377, 0fC1000000;\n"
    "  shr.u32   %r225, %r140, 16;\n"
    "  and.b32    %r226, %r225, 15;\n"
    "  cvt.rn.f32.u32   %f378, %r226;\n"
    "  add.f32   %f180, %f378, 0fC1000000;\n"
    "  ld.shared.u32   %r227, [%r156+128];\n"
    "  shl.b32   %r114, %r227, 16;\n"
    "  mov.b32 %f173, %r114;\n"
    "  fma.rn.f32 %f174, %f175, %f173, %f12;\n"
    "  and.b32    %r115, %r227, -65536;\n"
    "  mov.b32 %f178, %r115;\n"
    "  fma.rn.f32 %f179, %f180, %f178, %f174;\n"
    "  shr.u32   %r228, %r140, 4;\n"
    "  and.b32    %r229, %r228, 15;\n"
    "  cvt.rn.f32.u32   %f379, %r229;\n"
    "  add.f32   %f185, %f379, 0fC1000000;\n"
    "  shr.u32   %r230, %r140, 20;\n"
    "  and.b32    %r231, %r230, 15;\n"
    "  cvt.rn.f32.u32   %f380, %r231;\n"
    "  add.f32   %f190, %f380, 0fC1000000;\n"
    "  shl.b32   %r116, %r221, 16;\n"
    "  mov.b32 %f183, %r116;\n"
    "  fma.rn.f32 %f184, %f185, %f183, %f179;\n"
    "  and.b32    %r117, %r221, -65536;\n"
    "  mov.b32 %f188, %r117;\n"
    "  fma.rn.f32 %f189, %f190, %f188, %f184;\n"
    "  shr.u32   %r232, %r140, 8;\n"
    "  and.b32    %r233, %r232, 15;\n"
    "  cvt.rn.f32.u32   %f381, %r233;\n"
    "  add.f32   %f195, %f381, 0fC1000000;\n"
    "  shr.u32   %r234, %r140, 24;\n"
    "  and.b32    %r235, %r234, 15;\n"
    "  cvt.rn.f32.u32   %f382, %r235;\n"
    "  add.f32   %f200, %f382, 0fC1000000;\n"
    "  shl.b32   %r118, %r222, 16;\n"
    "  mov.b32 %f193, %r118;\n"
    "  fma.rn.f32 %f194, %f195, %f193, %f189;\n"
    "  and.b32    %r119, %r222, -65536;\n"
    "  mov.b32 %f198, %r119;\n"
    "  fma.rn.f32 %f199, %f200, %f198, %f194;\n"
    "  shr.u32   %r236, %r140, 12;\n"
    "  and.b32    %r237, %r236, 15;\n"
    "  cvt.rn.f32.u32   %f383, %r237;\n"
    "  add.f32   %f205, %f383, 0fC1000000;\n"
    "  shr.u32   %r238, %r140, 28;\n"
    "  cvt.rn.f32.u32   %f384, %r238;\n"
    "  add.f32   %f210, %f384, 0fC1000000;\n"
    "  shl.b32   %r120, %r223, 16;\n"
    "  mov.b32 %f203, %r120;\n"
    "  fma.rn.f32 %f204, %f205, %f203, %f199;\n"
    "  and.b32    %r121, %r223, -65536;\n"
    "  mov.b32 %f208, %r121;\n"
    "  fma.rn.f32 %f209, %f210, %f208, %f204;\n"
    "  and.b32    %r239, %r148, 15;\n"
    "  cvt.rn.f32.u32   %f385, %r239;\n"
    "  add.f32   %f215, %f385, 0fC1000000;\n"
    "  shr.u32   %r240, %r148, 16;\n"
    "  and.b32    %r241, %r240, 15;\n"
    "  cvt.rn.f32.u32   %f386, %r241;\n"
    "  add.f32   %f220, %f386, 0fC1000000;\n"
    "  mov.b32 %f213, %r114;\n"
    "  fma.rn.f32 %f214, %f215, %f213, %f12;\n"
    "  mov.b32 %f218, %r115;\n"
    "  fma.rn.f32 %f219, %f220, %f218, %f214;\n"
    "  shr.u32   %r242, %r148, 4;\n"
    "  and.b32    %r243, %r242, 15;\n"
    "  cvt.rn.f32.u32   %f387, %r243;\n"
    "  add.f32   %f225, %f387, 0fC1000000;\n"
    "  shr.u32   %r244, %r148, 20;\n"
    "  and.b32    %r245, %r244, 15;\n"
    "  cvt.rn.f32.u32   %f388, %r245;\n"
    "  add.f32   %f230, %f388, 0fC1000000;\n"
    "  mov.b32 %f223, %r116;\n"
    "  fma.rn.f32 %f224, %f225, %f223, %f219;\n"
    "  mov.b32 %f228, %r117;\n"
    "  fma.rn.f32 %f229, %f230, %f228, %f224;\n"
    "  shr.u32   %r246, %r148, 8;\n"
    "  and.b32    %r247, %r246, 15;\n"
    "  cvt.rn.f32.u32   %f389, %r247;\n"
    "  add.f32   %f235, %f389, 0fC1000000;\n"
    "  shr.u32   %r248, %r148, 24;\n"
    "  and.b32    %r249, %r248, 15;\n"
    "  cvt.rn.f32.u32   %f390, %r249;\n"
    "  add.f32   %f240, %f390, 0fC1000000;\n"
    "  mov.b32 %f233, %r118;\n"
    "  fma.rn.f32 %f234, %f235, %f233, %f229;\n"
    "  mov.b32 %f238, %r119;\n"
    "  fma.rn.f32 %f239, %f240, %f238, %f234;\n"
    "  shr.u32   %r250, %r148, 12;\n"
    "  and.b32    %r251, %r250, 15;\n"
    "  cvt.rn.f32.u32   %f391, %r251;\n"
    "  add.f32   %f245, %f391, 0fC1000000;\n"
    "  shr.u32   %r252, %r148, 28;\n"
    "  cvt.rn.f32.u32   %f392, %r252;\n"
    "  add.f32   %f250, %f392, 0fC1000000;\n"
    "  mov.b32 %f243, %r120;\n"
    "  fma.rn.f32 %f244, %f245, %f243, %f239;\n"
    "  mov.b32 %f248, %r121;\n"
    "  fma.rn.f32 %f249, %f250, %f248, %f244;\n"
    "  add.f32   %f393, %f375, %f209;\n"
    "  add.f32   %f394, %f376, %f249;\n"
    "  ld.shared.u32   %r253, [%r156+208];\n"
    "  ld.shared.u32   %r254, [%r156+224];\n"
    "  ld.shared.u32   %r255, [%r156+240];\n"
    "  and.b32    %r256, %r141, 15;\n"
    "  cvt.rn.f32.u32   %f395, %r256;\n"
    "  add.f32   %f255, %f395, 0fC1000000;\n"
    "  shr.u32   %r257, %r141, 16;\n"
    "  and.b32    %r258, %r257, 15;\n"
    "  cvt.rn.f32.u32   %f396, %r258;\n"
    "  add.f32   %f260, %f396, 0fC1000000;\n"
    "  ld.shared.u32   %r259, [%r156+192];\n"
    "  shl.b32   %r130, %r259, 16;\n"
    "  mov.b32 %f253, %r130;\n"
    "  fma.rn.f32 %f254, %f255, %f253, %f12;\n"
    "  and.b32    %r131, %r259, -65536;\n"
    "  mov.b32 %f258, %r131;\n"
    "  fma.rn.f32 %f259, %f260, %f258, %f254;\n"
    "  shr.u32   %r260, %r141, 4;\n"
    "  and.b32    %r261, %r260, 15;\n"
    "  cvt.rn.f32.u32   %f397, %r261;\n"
    "  add.f32   %f265, %f397, 0fC1000000;\n"
    "  shr.u32   %r262, %r141, 20;\n"
    "  and.b32    %r263, %r262, 15;\n"
    "  cvt.rn.f32.u32   %f398, %r263;\n"
    "  add.f32   %f270, %f398, 0fC1000000;\n"
    "  shl.b32   %r132, %r253, 16;\n"
    "  mov.b32 %f263, %r132;\n"
    "  fma.rn.f32 %f264, %f265, %f263, %f259;\n"
    "  and.b32    %r133, %r253, -65536;\n"
    "  mov.b32 %f268, %r133;\n"
    "  fma.rn.f32 %f269, %f270, %f268, %f264;\n"
    "  shr.u32   %r264, %r141, 8;\n"
    "  and.b32    %r265, %r264, 15;\n"
    "  cvt.rn.f32.u32   %f399, %r265;\n"
    "  add.f32   %f275, %f399, 0fC1000000;\n"
    "  shr.u32   %r266, %r141, 24;\n"
    "  and.b32    %r267, %r266, 15;\n"
    "  cvt.rn.f32.u32   %f400, %r267;\n"
    "  add.f32   %f280, %f400, 0fC1000000;\n"
    "  shl.b32   %r134, %r254, 16;\n"
    "  mov.b32 %f273, %r134;\n"
    "  fma.rn.f32 %f274, %f275, %f273, %f269;\n"
    "  and.b32    %r135, %r254, -65536;\n"
    "  mov.b32 %f278, %r135;\n"
    "  fma.rn.f32 %f279, %f280, %f278, %f274;\n"
    "  shr.u32   %r268, %r141, 12;\n"
    "  and.b32    %r269, %r268, 15;\n"
    "  cvt.rn.f32.u32   %f401, %r269;\n"
    "  add.f32   %f285, %f401, 0fC1000000;\n"
    "  shr.u32   %r270, %r141, 28;\n"
    "  cvt.rn.f32.u32   %f402, %r270;\n"
    "  add.f32   %f290, %f402, 0fC1000000;\n"
    "  shl.b32   %r136, %r255, 16;\n"
    "  mov.b32 %f283, %r136;\n"
    "  fma.rn.f32 %f284, %f285, %f283, %f279;\n"
    "  and.b32    %r137, %r255, -65536;\n"
    "  mov.b32 %f288, %r137;\n"
    "  fma.rn.f32 %f289, %f290, %f288, %f284;\n"
    "  and.b32    %r271, %r149, 15;\n"
    "  cvt.rn.f32.u32   %f403, %r271;\n"
    "  add.f32   %f295, %f403, 0fC1000000;\n"
    "  shr.u32   %r272, %r149, 16;\n"
    "  and.b32    %r273, %r272, 15;\n"
    "  cvt.rn.f32.u32   %f404, %r273;\n"
    "  add.f32   %f300, %f404, 0fC1000000;\n"
    "  mov.b32 %f293, %r130;\n"
    "  fma.rn.f32 %f294, %f295, %f293, %f12;\n"
    "  mov.b32 %f298, %r131;\n"
    "  fma.rn.f32 %f299, %f300, %f298, %f294;\n"
    "  shr.u32   %r274, %r149, 4;\n"
    "  and.b32    %r275, %r274, 15;\n"
    "  cvt.rn.f32.u32   %f405, %r275;\n"
    "  add.f32   %f305, %f405, 0fC1000000;\n"
    "  shr.u32   %r276, %r149, 20;\n"
    "  and.b32    %r277, %r276, 15;\n"
    "  cvt.rn.f32.u32   %f406, %r277;\n"
    "  add.f32   %f310, %f406, 0fC1000000;\n"
    "  mov.b32 %f303, %r132;\n"
    "  fma.rn.f32 %f304, %f305, %f303, %f299;\n"
    "  mov.b32 %f308, %r133;\n"
    "  fma.rn.f32 %f309, %f310, %f308, %f304;\n"
    "  shr.u32   %r278, %r149, 8;\n"
    "  and.b32    %r279, %r278, 15;\n"
    "  cvt.rn.f32.u32   %f407, %r279;\n"
    "  add.f32   %f315, %f407, 0fC1000000;\n"
    "  shr.u32   %r280, %r149, 24;\n"
    "  and.b32    %r281, %r280, 15;\n"
    "  cvt.rn.f32.u32   %f408, %r281;\n"
    "  add.f32   %f320, %f408, 0fC1000000;\n"
    "  mov.b32 %f313, %r134;\n"
    "  fma.rn.f32 %f314, %f315, %f313, %f309;\n"
    "  mov.b32 %f318, %r135;\n"
    "  fma.rn.f32 %f319, %f320, %f318, %f314;\n"
    "  shr.u32   %r282, %r149, 12;\n"
    "  and.b32    %r283, %r282, 15;\n"
    "  cvt.rn.f32.u32   %f409, %r283;\n"
    "  add.f32   %f325, %f409, 0fC1000000;\n"
    "  shr.u32   %r284, %r149, 28;\n"
    "  cvt.rn.f32.u32   %f410, %r284;\n"
    "  add.f32   %f330, %f410, 0fC1000000;\n"
    "  mov.b32 %f323, %r136;\n"
    "  fma.rn.f32 %f324, %f325, %f323, %f319;\n"
    "  mov.b32 %f328, %r137;\n"
    "  fma.rn.f32 %f329, %f330, %f328, %f324;\n"
    "  add.f32   %f334, %f393, %f289;\n"
    "  add.f32   %f338, %f394, %f329;\n"
    "  ld.global.nc.f32   %f335, [%rd75];\n"
    "  fma.rn.f32 %f440, %f334, %f335, %f440;\n"
    "  ld.global.nc.f32   %f339, [%rd76];\n"
    "  fma.rn.f32 %f441, %f338, %f339, %f441;\n"
    "  add.s32   %r321, %r321, 128;\n"
    "  add.s64   %rd78, %rd78, 512;\n"
    "  add.s64   %rd77, %rd77, 512;\n"
    "  add.s64   %rd76, %rd76, 4;\n"
    "  add.s64   %rd75, %rd75, 4;\n"
    "  add.s32   %r322, %r322, 1;\n"
    "  setp.lt.u32   %p10, %r322, %r23;\n"
    "  @%p10 bra   $L__BB7_10;\n"
    "$L__BB7_11:\n"
    "  mov.b32 %r285, %f440;\n"
    "  mov.u32   %r298, 1;\n"
    "  shfl.sync.bfly.b32 %r286, %r285, %r298, 31, -1;\n"
    "  mov.b32 %f412, %r286;\n"
    "  add.f32   %f413, %f440, %f412;\n"
    "  mov.b32 %r290, %f413;\n"
    "  mov.u32   %r303, 2;\n"
    "  shfl.sync.bfly.b32 %r291, %r290, %r303, 31, -1;\n"
    "  mov.b32 %f414, %r291;\n"
    "  add.f32   %f7, %f413, %f414;\n"
    "  mov.b32 %r295, %f441;\n"
    "  shfl.sync.bfly.b32 %r296, %r295, %r298, 31, -1;\n"
    "  mov.b32 %f416, %r296;\n"
    "  add.f32   %f417, %f441, %f416;\n"
    "  mov.b32 %r300, %f417;\n"
    "  shfl.sync.bfly.b32 %r301, %r300, %r303, 31, -1;\n"
    "  mov.b32 %f418, %r301;\n"
    "  add.f32   %f8, %f417, %f418;\n"
    "  and.b32    %r305, %r34, 3;\n"
    "  setp.ne.s32   %p11, %r305, 0;\n"
    "  @%p11 bra   $L__BB7_13;\n"
    "  shl.b32   %r306, %r34, 1;\n"
    "  and.b32    %r307, %r306, -64;\n"
    "  mov.u32   %r308, _ZZ12ds_moe_gu_w4E4part;\n"
    "  add.s32   %r309, %r308, %r307;\n"
    "  and.b32    %r310, %r34, 28;\n"
    "  add.s32   %r311, %r309, %r310;\n"
    "  st.shared.f32   [%r311], %f7;\n"
    "  st.shared.f32   [%r311+32], %f8;\n"
    "$L__BB7_13:\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p12, %r34, 7;\n"
    "  @%p12 bra   $L__BB7_17;\n"
    "  shl.b32   %r312, %r34, 2;\n"
    "  mov.u32   %r313, _ZZ12ds_moe_gu_w4E4part;\n"
    "  add.s32   %r314, %r313, %r312;\n"
    "  ld.shared.f32   %f425, [%r314+64];\n"
    "  ld.shared.f32   %f426, [%r314];\n"
    "  add.f32   %f427, %f426, %f425;\n"
    "  ld.shared.f32   %f428, [%r314+128];\n"
    "  add.f32   %f429, %f427, %f428;\n"
    "  ld.shared.f32   %f430, [%r314+192];\n"
    "  add.f32   %f422, %f429, %f430;\n"
    "  ld.shared.f32   %f431, [%r314+96];\n"
    "  ld.shared.f32   %f432, [%r314+32];\n"
    "  add.f32   %f433, %f432, %f431;\n"
    "  ld.shared.f32   %f434, [%r314+160];\n"
    "  add.f32   %f435, %f433, %f434;\n"
    "  ld.shared.f32   %f436, [%r314+224];\n"
    "  add.f32   %f437, %f435, %f436;\n"
    "  mul.f32   %f420, %f422, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f419, %f420;\n"
    "  add.f32   %f423, %f419, 0f3F800000;\n"
    "  div.rn.f32 %f421, %f422, %f423;\n"
    "  mul.f32   %f424, %f437, %f421;\n"
    "  cvt.rn.bf16.f32 %rs1, %f424;\n"
    "  st.global.u16   [%rd1], %rs1;\n"
    "$L__BB7_17:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ds_w4_unpack_f32(\n"
    "  .param .u64 ds_w4_unpack_f32_param_0,\n"
    "  .param .u64 ds_w4_unpack_f32_param_1,\n"
    "  .param .u64 ds_w4_unpack_f32_param_2,\n"
    "  .param .u32 ds_w4_unpack_f32_param_3,\n"
    "  .param .u32 ds_w4_unpack_f32_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<4>;\n"
    "  .reg .f32   %f<4>;\n"
    "  .reg .b32   %r<21>;\n"
    "  .reg .b64   %rd<48>;\n"
    "  ld.param.u64   %rd13, [ds_w4_unpack_f32_param_0];\n"
    "  ld.param.u64   %rd14, [ds_w4_unpack_f32_param_1];\n"
    "  ld.param.u64   %rd15, [ds_w4_unpack_f32_param_2];\n"
    "  ld.param.u32   %r6, [ds_w4_unpack_f32_param_3];\n"
    "  ld.param.u32   %r2, [ds_w4_unpack_f32_param_4];\n"
    "  cvt.u64.u32   %rd1, %r2;\n"
    "  mul.wide.u32   %rd2, %r2, %r6;\n"
    "  mov.u32 %r3, %nctaid.x;\n"
    "  mov.u32 %r4, %ctaid.x;\n"
    "  mul.wide.u32   %rd16, %r4, 256;\n"
    "  mov.u32 %r5, %tid.x;\n"
    "  cvt.u64.u32   %rd17, %r5;\n"
    "  add.s64   %rd46, %rd16, %rd17;\n"
    "  setp.ge.u64   %p1, %rd46, %rd2;\n"
    "  @%p1 bra   $L__BB8_6;\n"
    "  shr.u32   %r7, %r2, 7;\n"
    "  cvt.u64.u32   %rd4, %r7;\n"
    "  mul.wide.u32   %rd5, %r3, 256;\n"
    "  cvta.to.global.u64   %rd6, %rd13;\n"
    "  cvta.to.global.u64   %rd7, %rd14;\n"
    "  cvt.u32.u64   %r8, %rd1;\n"
    "  cvta.to.global.u64   %rd43, %rd15;\n"
    "$L__BB8_2:\n"
    "  and.b64    %rd18, %rd46, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd18, 0;\n"
    "  @%p2 bra   $L__BB8_4;\n"
    "  div.u64   %rd47, %rd46, %rd1;\n"
    "  bra.uni   $L__BB8_5;\n"
    "$L__BB8_4:\n"
    "  cvt.u32.u64   %r9, %rd46;\n"
    "  div.u32   %r10, %r9, %r8;\n"
    "  cvt.u64.u32   %rd47, %r10;\n"
    "$L__BB8_5:\n"
    "  and.b64    %rd19, %rd47, 4294967295;\n"
    "  mul.lo.s64   %rd20, %rd19, %rd1;\n"
    "  sub.s64   %rd21, %rd46, %rd20;\n"
    "  cvt.u32.u64   %r11, %rd21;\n"
    "  shr.u64   %rd22, %rd21, 7;\n"
    "  and.b64    %rd23, %rd21, 96;\n"
    "  shr.u64   %rd24, %rd23, 5;\n"
    "  shr.u64   %rd25, %rd21, 1;\n"
    "  and.b64    %rd26, %rd25, 3;\n"
    "  and.b64    %rd27, %rd47, 7;\n"
    "  bfi.b64   %rd28, %rd27, %rd26, 2, 3;\n"
    "  shr.u64   %rd29, %rd47, 3;\n"
    "  and.b64    %rd30, %rd29, 536870911;\n"
    "  mul.lo.s64   %rd31, %rd30, %rd4;\n"
    "  and.b64    %rd32, %rd22, 33554431;\n"
    "  add.s64   %rd33, %rd32, %rd31;\n"
    "  bfi.b64   %rd34, %rd33, %rd28, 5, 59;\n"
    "  shl.b64   %rd35, %rd34, 2;\n"
    "  or.b64    %rd36, %rd35, %rd24;\n"
    "  shl.b64   %rd37, %rd36, 2;\n"
    "  add.s64   %rd38, %rd6, %rd37;\n"
    "  shl.b32   %r12, %r11, 4;\n"
    "  and.b32    %r13, %r12, 16;\n"
    "  shr.u32   %r14, %r11, 1;\n"
    "  and.b32    %r15, %r14, 12;\n"
    "  or.b32    %r16, %r15, %r13;\n"
    "  ld.global.nc.u32   %r17, [%rd38];\n"
    "  shr.u32   %r18, %r17, %r16;\n"
    "  and.b32    %r19, %r18, 15;\n"
    "  add.s32   %r20, %r19, -8;\n"
    "  cvt.rn.f32.s32   %f1, %r20;\n"
    "  mul.lo.s64   %rd39, %rd19, %rd4;\n"
    "  add.s64   %rd40, %rd32, %rd39;\n"
    "  shl.b64   %rd41, %rd40, 2;\n"
    "  add.s64   %rd42, %rd7, %rd41;\n"
    "  ld.global.nc.f32   %f2, [%rd42];\n"
    "  mul.f32   %f3, %f2, %f1;\n"
    "  shl.b64   %rd44, %rd46, 2;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  st.global.f32   [%rd45], %f3;\n"
    "  add.s64   %rd46, %rd46, %rd5;\n"
    "  setp.lt.u64   %p3, %rd46, %rd2;\n"
    "  @%p3 bra   $L__BB8_2;\n"
    "$L__BB8_6:\n"
    "  ret;\n"
    "}\n";
/* END GENERATED RT_DS_PTX */

enum {
    RT_DS_FN_PREP,
    RT_DS_FN_ATTN,
    RT_DS_FN_COMBINE,
    RT_DS_FN_ROUTE,
    RT_DS_FN_ARGMAX_PART,
    RT_DS_FN_ARGMAX_FINAL,
    RT_DS_FN_UNPACK,
    RT_DS_FN_ADD_RMSNORM,
    RT_DS_FN_MOE_GU,
    RT_DS_FN_COUNT
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_DS_FN_COUNT];
} RtDsState;

#define RT_DS_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_DS_LAT 576u
#define RT_DS_HALF 32u

/* Loads the module once per session (never during a capture). */
static bool rt_ds_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtDsState *ds = (RtDsState *)st->ds_state;
    if (ds && ds->mod) return true;
    if (st->cu.is_capturing) {
        RT_DS_ERR("ERR_CAPTURE", "run DS_PREPARE before CUDA Graph capture");
        return false;
    }
    if (!ds) {
        ds = (RtDsState *)calloc(1, sizeof(*ds));
        if (!ds) {
            RT_DS_ERR("ERR_OOM", "DeepSeek MLA state allocation failed");
            return false;
        }
        st->ds_state = ds;
    }
    static const char *const names[RT_DS_FN_COUNT] = {
        "ds_mla_prep", "ds_mla_attn", "ds_mla_combine", "ds_route", "ds_argmax_part", "ds_argmax_final",
        "ds_w4_unpack_f32", "ds_add_rmsnorm", "ds_moe_gu_w4",
    };
    CUmodule mod = NULL;
    bool ok = st->cu.cuModuleLoadDataEx(&mod, RT_DS_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mod;
    for (int i = 0; ok && i < RT_DS_FN_COUNT; ++i)
        ok = st->cu.cuModuleGetFunction(&ds->fn[i], mod, names[i]) == CUDA_SUCCESS;
    if (!ok) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        memset(ds, 0, sizeof(*ds));
        RT_DS_ERR("ERR_CUDA", "DeepSeek MLA module load failed");
        return false;
    }
    ds->mod = mod;
    return true;
}

static int rt_ds_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    RtDsState *ds = (RtDsState *)st->ds_state;
    CUresult r = st->cu.cuLaunchKernel(ds->fn[fn], gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_DS_ERR("ERR_CUDA", "DeepSeek kernel %d launch failed: %d", fn, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* a * b * c without u64 overflow. */
static bool rt_ds_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t ab = 0;
    return !__builtin_mul_overflow(a, b, &ab) && !__builtin_mul_overflow(ab, c, out);
}

/* Slot of dtype dt holding at least n elements at a 16-byte aligned device address. */
static bool rt_ds_fits(const RtSlot *s, RtDtype dt, uint64_t n) {
    return rt_l3_fits(s, dt, n) && (s->dev_ptr & 15u) == 0;
}

/* Strict finite float token. */
static bool rt_ds_parse_f64(const char *tok, double *out) {
    char *end = NULL;
    double v = strtod(tok, &end);
    if (!end || end == tok || *end || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* Parses n integer tokens into v, each in [lo[i], hi[i]]. */
static bool rt_ds_ints(char **a, int n, int *v, const int *lo, const int *hi) {
    for (int i = 0; i < n; ++i) {
        if (!rt_parse_int(a[i], &v[i]) || v[i] < lo[i] || v[i] > hi[i]) return false;
    }
    return true;
}

/* Parses n handle tokens (optional[i]: 0 allowed). */
static bool rt_ds_slots(RtState *st, char **a, int n, RtSlot **out, const bool *optional) {
    for (int i = 0; i < n; ++i) {
        if (!rt_l3_slot(st, a[i], optional ? optional[i] : false, &out[i])) return false;
    }
    return true;
}

/* Records the handles of a captured launch so CGRAPH_RUN rejects replays after any of them was freed. */
static bool rt_ds_capture(RtState *st, char **a, int n, char *errcode, char *errbuf, size_t errsz) {
    uint64_t h[RT_FLASH_NSLOTS];
    if (n > RT_FLASH_NSLOTS) n = RT_FLASH_NSLOTS;
    for (int i = 0; i < n; ++i) {
        if (!rt_parse_u64(a[i], &h[i])) h[i] = 0;
    }
    return rt_cuda_flash_capture_slots(st, h, n, errcode, errbuf, errsz);
}

/* DS_YARN_TABLE cos sin P half theta factor orig_max beta_fast beta_slow mscale mscale_all_dim qk_head_dim
 * -> "softmax_scale". DeepSeek YaRN: inv_freq blends the interpolated (theta^(-2j/d) / factor) and extrapolated
 * frequencies with a linear ramp over the correction range of (beta_fast, beta_slow) rotations; the angle p * inv_freq
 * is formed in f32 (as the reference implementations do) and cos / sin are taken in f64, scaled by
 * mscale(factor, mscale) / mscale(factor, mscale_all_dim) and rounded once to f32. softmax_scale =
 * qk_head_dim^-0.5 * mscale(factor, mscale_all_dim)^2. Synchronous; not capturable. */
static int rt_ds_yarn_table(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *c = NULL, *s = NULL;
    int P = 0, half = 0, orig = 0, qkd = 0;
    double theta = 0, factor = 0, bf = 0, bs = 0, msc = 0, msa = 0;
    if (!rt_l3_slot(st, a[0], false, &c) || !rt_l3_slot(st, a[1], false, &s) || !rt_parse_int(a[2], &P) ||
        !rt_parse_int(a[3], &half) || !rt_ds_parse_f64(a[4], &theta) || !rt_ds_parse_f64(a[5], &factor) ||
        !rt_parse_int(a[6], &orig) || !rt_ds_parse_f64(a[7], &bf) || !rt_ds_parse_f64(a[8], &bs) ||
        !rt_ds_parse_f64(a[9], &msc) || !rt_ds_parse_f64(a[10], &msa) || !rt_parse_int(a[11], &qkd) || P < 1 ||
        P > (1 << 22) || half < 1 || half > 512 || !(theta > 1.0) || !(factor >= 1.0) || orig < 1 || !(bf > 0.0) ||
        !(bs > 0.0) || msc < 0.0 || msa < 0.0 || qkd < 1 || c == s || c->dtype != DT_F32 || s->dtype != DT_F32 ||
        (uint64_t)c->numel < (uint64_t)P * (uint64_t)half || (uint64_t)s->numel < (uint64_t)P * (uint64_t)half) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_YARN_TABLE expects cos sin f32[P*half] P half theta factor>=1 orig beta_fast "
                                     "beta_slow mscale mscale_all_dim qk_head_dim");
        return -1;
    }
    if (st->cu.is_capturing) {
        RT_DS_ERR("ERR_CAPTURE", "DS_YARN_TABLE uploads synchronously; build tables before capture");
        return -1;
    }
    const double two_pi = 6.283185307179586476925286766559005768, dim = 2.0 * half;
    double lo = floor(dim * log((double)orig / (bf * two_pi)) / (2.0 * log(theta)));
    double hi = ceil(dim * log((double)orig / (bs * two_pi)) / (2.0 * log(theta)));
    if (lo < 0.0) lo = 0.0;
    if (hi > dim - 1.0) hi = dim - 1.0;
    if (hi == lo) hi += 0.001;
    double ms_num = factor <= 1.0 ? 1.0 : 0.1 * msc * log(factor) + 1.0;
    double ms_den = factor <= 1.0 ? 1.0 : 0.1 * msa * log(factor) + 1.0;
    double cs_scale = ms_num / ms_den;
    size_t n = (size_t)P * (size_t)half;
    float *hc = (float *)malloc(n * sizeof(float)), *hs = (float *)malloc(n * sizeof(float));
    float *inv = (float *)malloc((size_t)half * sizeof(float));
    if (!hc || !hs || !inv) {
        free(hc); free(hs); free(inv);
        RT_DS_ERR("ERR_OOM", "DS_YARN_TABLE host buffers");
        return -1;
    }
    for (int j = 0; j < half; ++j) {
        double extra = pow(theta, -(double)(2 * j) / dim), inter = extra / factor;
        double ramp = ((double)j - lo) / (hi - lo);
        ramp = ramp < 0.0 ? 0.0 : ramp > 1.0 ? 1.0 : ramp;
        inv[j] = (float)(inter * ramp + extra * (1.0 - ramp));
    }
    for (int p = 0; p < P; ++p) {
        for (int j = 0; j < half; ++j) {
            volatile float ang = (float)p * inv[j];
            hc[(size_t)p * half + j] = (float)(cos((double)ang) * cs_scale);
            hs[(size_t)p * half + j] = (float)(sin((double)ang) * cs_scale);
        }
    }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 &&
               st->cu.cuMemcpyHtoDAsync_v2(c->dev_ptr, hc, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 &&
               st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, hs, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp1 ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc); free(hs); free(inv);
    if (!cp2 || sr != CUDA_SUCCESS) {
        if (sr != RT_CUDA_ERROR_DIST_TIMEOUT || st->poisoned) st->poisoned = true;
        RT_DS_ERR(sr == RT_CUDA_ERROR_DIST_TIMEOUT && !st->poisoned ? "ERR_DIST_TIMEOUT" : "ERR_SESSION_POISONED",
                  "DS_YARN_TABLE upload failed");
        return -1;
    }
    double m_all = (factor <= 1.0 || msa == 0.0) ? 1.0 : 0.1 * msa * log(factor) + 1.0;
    snprintf(payload, psz, "%.9g", (1.0 / sqrt((double)qkd)) * m_all * m_all);
    return 1;
}

/* DS_MLA_PREP qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps
 * qkva bf16 [T, rq + 576] = [q_a | c_kv | k_pe] rows; cos / sin f32 [P, 32]; pos / slots i32 [T]; qa_out bf16 [T, rq];
 * cache bf16 [nslots, 576] (nslots = its element count / 576). */
static int rt_ds_mla_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    int v[3];
    static const int lo[3] = {1, 16, 1}, hi[3] = {1 << 20, 16384, 1 << 22};
    double eps = 0;
    if (!rt_ds_slots(st, a, 9, s, NULL) || !rt_ds_ints(a + 9, 3, v, lo, hi) || !rt_ds_parse_f64(a[12], &eps) ||
        !(eps > 0.0) || !(eps < 1.0)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_PREP expects qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps");
        return -1;
    }
    uint64_t T = (uint64_t)v[0], rq = (uint64_t)v[1], P = (uint64_t)v[2], nrow = 0, nqa = 0;
    uint64_t nslots = s[8]->numel / RT_DS_LAT;
    if (!rt_ds_mul3(T, rq + RT_DS_LAT, 1, &nrow) || !rt_ds_mul3(T, rq, 1, &nqa) || nslots < 1 ||
        nslots > 0x7fffffffu || !rt_ds_fits(s[0], DT_BF16, nrow) || !rt_ds_fits(s[1], DT_BF16, rq) ||
        !rt_ds_fits(s[2], DT_BF16, 512) || !rt_ds_fits(s[3], DT_F32, P * RT_DS_HALF) ||
        !rt_ds_fits(s[4], DT_F32, P * RT_DS_HALF) || !rt_ds_fits(s[5], DT_I32, T) || !rt_ds_fits(s[6], DT_I32, T) ||
        !rt_ds_fits(s[7], DT_BF16, nqa) || !rt_ds_fits(s[8], DT_BF16, RT_DS_LAT)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_PREP: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    for (int i = 0; i < 7; ++i) {
        if (rt_l3_overlap(s[7], s[i]) || rt_l3_overlap(s[8], s[i])) {
            RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_PREP: outputs qa_out / cache must not alias an input");
            return -1;
        }
    }
    if (rt_l3_overlap(s[7], s[8])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_PREP: qa_out and cache must be distinct");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[9];
    for (int i = 0; i < 9; ++i) p[i] = s[i]->dev_ptr;
    uint32_t urq = (uint32_t)rq, up = (uint32_t)P, uns = (uint32_t)nslots;
    float feps = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &urq, &up, &uns, &feps};
    return rt_ds_launch(st, RT_DS_FN_PREP, (unsigned)T, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* Validates DS_MLA_ATTN's slots against its dimensions; dims = {T, H, mbps, nseq, P, chunk, nsplit}. */
static bool rt_ds_attn_check(RtSlot **s, const int *d, char *errcode, char *errbuf, size_t errsz) {
    uint64_t T = (uint64_t)d[0], H = (uint64_t)d[1], mbps = (uint64_t)d[2], nseq = (uint64_t)d[3];
    uint64_t P = (uint64_t)d[4], chunk = (uint64_t)d[5], nsplit = (uint64_t)d[6];
    uint64_t nlat = 0, nq = 0, nbt = 0, npo = 0, npm = 0, cover = 0;
    bool split = nsplit > 1;
    if (!rt_ds_mul3(T, H, 512, &nlat) || !rt_ds_mul3(T, H, 192, &nq) || !rt_ds_mul3(nseq, mbps, 1, &nbt) ||
        !rt_ds_mul3(T * nsplit, H, 512, &npo) || !rt_ds_mul3(T * nsplit, H, 2, &npm) ||
        !rt_ds_mul3(chunk, nsplit, 1, &cover) || cover < mbps * 16u) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN: dimension overflow or chunk * nsplit < mbps * 16");
        return false;
    }
    uint64_t nslots = s[4]->numel / RT_DS_LAT;
    if (!rt_ds_fits(s[0], DT_BF16, nlat) || !rt_ds_fits(s[1], DT_BF16, nq) || !rt_ds_fits(s[2], DT_F32, P * 32u) ||
        !rt_ds_fits(s[3], DT_F32, P * 32u) || nslots < 1 || nslots > 0x7fffffffu || !rt_ds_fits(s[4], DT_BF16, 576) ||
        !rt_ds_fits(s[5], DT_I32, nbt) || !rt_ds_fits(s[6], DT_I32, T) || !rt_ds_fits(s[7], DT_I32, T) ||
        (split && (!rt_ds_fits(s[8], DT_F32, npo) || !rt_ds_fits(s[9], DT_F32, npm))) ||
        !rt_ds_fits(s[10], DT_BF16, nlat)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN: slot dtype / size / 16-byte alignment mismatch");
        return false;
    }
    for (int i = 0; i < 8; ++i) {
        if (rt_l3_overlap(s[10], s[i]) || (split && (rt_l3_overlap(s[8], s[i]) || rt_l3_overlap(s[9], s[i])))) {
            RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN: outputs must not alias an input");
            return false;
        }
    }
    if (split && (rt_l3_overlap(s[8], s[9]) || rt_l3_overlap(s[8], s[10]) || rt_l3_overlap(s[9], s[10]))) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN: part_o, part_ml and out must be distinct");
        return false;
    }
    return true;
}

/* DS_MLA_ATTN qlat q cos sin cache bt rowseq rowlen part_o|0 part_ml|0 out T H mbps nseq P chunk nsplit scale */
static int rt_ds_mla_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[11];
    int d[7];
    static const bool opt[11] = {false, false, false, false, false, false, false, false, true, true, false};
    static const int lo[7] = {1, 1, 1, 1, 1, 1, 1}, hi[7] = {65535, 128, 1 << 20, 65535, 1 << 22, 1 << 24, 4096};
    double scale = 0;
    if (!rt_ds_slots(st, a, 11, s, opt) || !rt_ds_ints(a + 11, 7, d, lo, hi) || !rt_ds_parse_f64(a[18], &scale) ||
        !(scale > 0.0) || (d[6] > 1 && (!s[8] || !s[9]))) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MLA_ATTN expects qlat q cos sin cache bt rowseq rowlen part_o|0 part_ml|0 out "
                                     "T H mbps nseq P chunk nsplit scale (partials required when nsplit > 1)");
        return -1;
    }
    if (!rt_ds_attn_check(s, d, errcode, errbuf, errsz)) return -1;
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 11, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[11];
    for (int i = 0; i < 11; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t uH = (uint32_t)d[1], umb = (uint32_t)d[2], uns = (uint32_t)d[3];
    uint32_t nslots = (uint32_t)(s[4]->numel / RT_DS_LAT), uP = (uint32_t)d[4], uch = (uint32_t)d[5];
    float sl2 = (float)(scale * 1.4426950408889634);
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9], &p[10],
                      &uH, &umb, &uns, &nslots, &uP, &uch, &sl2};
    unsigned gz = (unsigned)((d[1] + 15) / 16);
    if (rt_ds_launch(st, RT_DS_FN_ATTN, (unsigned)d[6], (unsigned)d[0], gz, 256u, params, errcode, errbuf, errsz) < 0)
        return -1;
    if (d[6] == 1) return 1;
    uint32_t usp = (uint32_t)d[6];
    void *cparams[] = {&p[8], &p[9], &p[10], &uH, &usp};
    return rt_ds_launch(st, RT_DS_FN_COMBINE, (unsigned)d[0], uH, 1u, 128u, cparams, errcode, errbuf, errsz);
}

/* DS_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale */
static int rt_ds_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    int d[6];
    static const int lo[6] = {1, 2, 1, 1, 1, 0}, hi[6] = {1 << 24, 256, 64, 64, 16, 1};
    double rs = 0;
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_ints(a + 4, 6, d, lo, hi) || !rt_ds_parse_f64(a[10], &rs) ||
        !(rs > 0.0) || d[1] % d[2] != 0 || d[1] / d[2] < 2 || d[3] > d[2] || d[4] > d[3] * (d[1] / d[2])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ROUTE expects logits bias ids wts T E(<=256) ngroup(|E, E/ngroup>=2) "
                                     "topk_group(<=ngroup) K(<=16, <=topk_group*E/ngroup) norm(0|1) rscale>0");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], E = (uint64_t)d[1], K = (uint64_t)d[4];
    if (!rt_ds_fits(s[0], DT_F32, T * E) || !rt_ds_fits(s[1], DT_F32, E) || !rt_ds_fits(s[2], DT_I32, T * K) ||
        !rt_ds_fits(s[3], DT_F32, T * K) || rt_l3_overlap(s[2], s[3]) || rt_l3_overlap(s[2], s[0]) ||
        rt_l3_overlap(s[2], s[1]) || rt_l3_overlap(s[3], s[0]) || rt_l3_overlap(s[3], s[1])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ROUTE: f32 logits[T*E] bias[E], i32 ids / f32 wts [T*K] (distinct) required");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 4, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    uint32_t uE = (uint32_t)E, ug = (uint32_t)d[2], utg = (uint32_t)d[3], uK = (uint32_t)K, un = (uint32_t)d[5];
    float frs = (float)rs;
    void *params[] = {&p0, &p1, &p2, &p3, &uE, &ug, &utg, &uK, &un, &frs};
    return rt_ds_launch(st, RT_DS_FN_ROUTE, (unsigned)T, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* DS_ARGMAX_PART logits out B Vl W rank */
static int rt_ds_argmax_part(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2];
    int d[4];
    static const int lo[4] = {1, 1, 1, 0}, hi[4] = {65535, 1 << 24, 256, 255};
    if (!rt_ds_slots(st, a, 2, s, NULL) || !rt_ds_ints(a + 2, 4, d, lo, hi) || d[3] >= d[2] ||
        (uint64_t)d[1] * (uint64_t)d[2] > (1u << 24)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_PART expects logits out B Vl W(<=256) rank(<W), W*Vl <= 2^24");
        return -1;
    }
    uint64_t B = (uint64_t)d[0], Vl = (uint64_t)d[1], W = (uint64_t)d[2];
    if (!rt_ds_fits(s[0], DT_F32, B * Vl) || !rt_ds_fits(s[1], DT_F32, B * W * 2u) || rt_l3_overlap(s[0], s[1])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_PART: f32 logits[B*Vl], distinct f32 out[B*W*2] required");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 2, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr;
    uint32_t uv = (uint32_t)Vl, uw = (uint32_t)W, ur = (uint32_t)d[3];
    void *params[] = {&p0, &p1, &uv, &uw, &ur};
    return rt_ds_launch(st, RT_DS_FN_ARGMAX_PART, (unsigned)B, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* DS_ARGMAX_FINAL cand tok B W */
static int rt_ds_argmax_final(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[2];
    int d[2];
    static const int lo[2] = {1, 1}, hi[2] = {64, 256};
    if (!rt_ds_slots(st, a, 2, s, NULL) || !rt_ds_ints(a + 2, 2, d, lo, hi)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_FINAL expects cand tok B(<=64) W(<=256)");
        return -1;
    }
    uint64_t B = (uint64_t)d[0], W = (uint64_t)d[1];
    if (!rt_ds_fits(s[0], DT_F32, B * W * 2u) || !rt_ds_fits(s[1], DT_I32, B) || rt_l3_overlap(s[0], s[1])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ARGMAX_FINAL: f32 cand[B*W*2], distinct i32 tok[B] required");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 2, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr;
    uint32_t ub = (uint32_t)B, uw = (uint32_t)W;
    void *params[] = {&p0, &p1, &ub, &uw};
    return rt_ds_launch(st, RT_DS_FN_ARGMAX_FINAL, 1u, 1u, 1u, 64u, params, errcode, errbuf, errsz);
}

/* DS_W4_UNPACK_F32 packed scales out N K: exact f32 dequantization of a W4T (L3 layout) matrix. */
static int rt_ds_w4_unpack(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    int d[2];
    static const int lo[2] = {16, 128}, hi[2] = {1 << 20, 1 << 20};
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_ints(a + 3, 2, d, lo, hi) || (d[0] & 15) || (d[1] & 127)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_W4_UNPACK_F32 expects packed scales out N(%%16) K(%%128)");
        return -1;
    }
    uint64_t N = (uint64_t)d[0], K = (uint64_t)d[1];
    if (!rt_ds_fits(s[0], DT_U32, rt_w4t_packed_words((uint32_t)N, (uint32_t)K)) ||
        !rt_ds_fits(s[1], DT_F32, N * (K / 128u)) || !rt_ds_fits(s[2], DT_F32, N * K) || rt_l3_overlap(s[2], s[0]) ||
        rt_l3_overlap(s[2], s[1])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_W4_UNPACK_F32: u32 packed, f32 scales[N*K/128], distinct f32 out[N*K]");
        return -1;
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr;
    uint32_t un = (uint32_t)N, uk = (uint32_t)K;
    uint64_t blocks = (N * K + 255u) / 256u;
    void *params[] = {&p0, &p1, &p2, &un, &uk};
    return rt_ds_launch(st, RT_DS_FN_UNPACK, (unsigned)(blocks < 65535u ? blocks : 65535u), 1u, 1u, 256u, params,
                        errcode, errbuf, errsz);
}

/* DS_ADD_RMSNORM x delta|0 w x_out|0 y M D eps: per row x_out = bf16(x + delta), y = RMSNorm(x_out) * w (bf16). x_out
 * may be x itself (in place); y must not overlap any other operand. One 1024-thread block per row. */
static int rt_ds_add_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5];
    int d[2];
    static const bool opt[5] = {false, true, false, true, false};
    static const int lo[2] = {1, 8}, hi[2] = {1 << 24, 16384};
    double eps = 0;
    if (!rt_ds_slots(st, a, 5, s, opt) || !rt_ds_ints(a + 5, 2, d, lo, hi) || (d[1] & 7) ||
        !rt_ds_parse_f64(a[7], &eps) || !(eps >= 0.0) || !(eps < 1.0)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ADD_RMSNORM expects x delta|0 w x_out|0 y M D(%%8, <=16384) eps");
        return -1;
    }
    uint64_t n = (uint64_t)d[0] * (uint64_t)d[1];
    if (!rt_ds_fits(s[0], DT_BF16, n) || (s[1] && !rt_ds_fits(s[1], DT_BF16, n)) ||
        !rt_ds_fits(s[2], DT_BF16, (uint64_t)d[1]) || (s[3] && !rt_ds_fits(s[3], DT_BF16, n)) ||
        !rt_ds_fits(s[4], DT_BF16, n)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_ADD_RMSNORM: bf16 slot size / 16-byte alignment mismatch");
        return -1;
    }
    for (int i = 0; i < 4; ++i) {
        if (rt_l3_overlap(s[4], s[i]) || (s[3] && i != 0 && i != 3 && rt_l3_overlap(s[3], s[i])) ||
            (s[3] && s[3] != s[0] && rt_l3_overlap(s[3], s[0]))) {
            RT_DS_ERR("ERR_INVALID_ARG", "DS_ADD_RMSNORM: y must be distinct; x_out may only alias x exactly");
            return -1;
        }
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = s[i] ? s[i]->dev_ptr : 0;
    uint32_t ud = (uint32_t)d[1];
    float fe = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &ud, &fe};
    return rt_ds_launch(st, RT_DS_FN_ADD_RMSNORM, (unsigned)d[0], 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

/* DS_MOE_GU_W4 x packed_gu scales_gu ids inter T I D E K: Q3_MOE_W4_GATE_UP_SILU's direct-path contract (same W4T
 * expert layout, ids outside [0, E) skipped as zeros) with a split-K launch for DeepSeek's narrow expert slices. */
static int rt_ds_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5];
    int d[5];
    static const int lo[5] = {1, 8, 128, 1, 1}, hi[5] = {65535, 65536, 16384, 256, 16};
    if (!rt_ds_slots(st, a, 5, s, NULL) || !rt_ds_ints(a + 5, 5, d, lo, hi) || (d[1] & 7) || (d[2] & 127) ||
        (uint64_t)d[0] * (uint64_t)d[4] > 65535u) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MOE_GU_W4 expects x packed scales ids inter T I(%%8) D(%%128, <=16384) E K, "
                                     "T*K <= 65535");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], I = (uint64_t)d[1], D = (uint64_t)d[2], E = (uint64_t)d[3], K = (uint64_t)d[4];
    uint64_t words = E * rt_w4t_packed_words((uint32_t)(2u * I), (uint32_t)D), sc = E * 2u * I * (D / 128u);
    if (!rt_ds_fits(s[0], DT_BF16, T * D) || !rt_ds_fits(s[1], DT_U32, words) || !rt_ds_fits(s[2], DT_F32, sc) ||
        !rt_ds_fits(s[3], DT_I32, T * K) || !rt_ds_fits(s[4], DT_BF16, T * K * I)) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_MOE_GU_W4: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    for (int i = 0; i < 4; ++i) {
        if (rt_l3_overlap(s[4], s[i])) {
            RT_DS_ERR("ERR_INVALID_ARG", "DS_MOE_GU_W4: inter must not alias an input");
            return -1;
        }
    }
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5];
    for (int i = 0; i < 5; ++i) p[i] = s[i]->dev_ptr;
    uint32_t ui = (uint32_t)I, ud = (uint32_t)D, ue = (uint32_t)E, uk = (uint32_t)K;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &ui, &ud, &ue, &uk};
    return rt_ds_launch(st, RT_DS_FN_MOE_GU, (unsigned)(I / 8u), (unsigned)(T * K), 1u, 128u, params, errcode, errbuf,
                        errsz);
}

/* Common prologue of the loader verbs: no capture, a real sm_80+ device, the open file and both modules. */
static RtStFile *rt_ds_loader_file(RtState *st, const char *fid, const char *verb, RtStState **out_s, char *errcode,
                                   char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_DS_ERR("ERR_CAPTURE", "%s is not allowed during CUDA Graph capture", verb);
        return NULL;
    }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_DS_ERR("ERR_UNSUPPORTED", "%s requires an sm_80+ CUDA device", verb);
        return NULL;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, fid) : NULL;
    if (!f) {
        RT_DS_ERR("ERR_STALE_HANDLE", "%s: invalid safetensors handle", verb);
        return NULL;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz))
        return NULL;
    *out_s = s;
    return f;
}

/* DS_LOAD_WINDOW fid name[@r0:nr:c0:nc] dst elem_off: rows [r0, r0 + nr) x columns [c0, c0 + nc) of a 2-D tensor
 * into dst at an element offset as dense [nr, nc] rows (same dtype, or f32/bf16/f16 converted on the GPU). */
static int rt_ds_load_window(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "DS_LOAD_WINDOW", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtSlot *dst = NULL;
    uint64_t off = 0, n = 0, end = 0;
    RtStQuantSrc q;
    int ti = rt_st_quant_src(f, a[1], &q);
    if (ti == -2 || ti < 0 || !rt_l3_slot(st, a[2], false, &dst) || !rt_parse_u64(a[3], &off)) {
        RT_DS_ERR(ti == -1 ? "ERR_NOT_FOUND" : "ERR_INVALID_ARG", "DS_LOAD_WINDOW: unknown tensor, bad window or slot");
        return -1;
    }
    const RtStTensor *t = &f->tensors[ti];
    int trt = rt_st_dtypes[t->dtype].rt;
    int sc = trt >= 0 ? rt_st_float_code((RtDtype)trt) : -1, dc = rt_st_float_code(dst->dtype);
    if (t->rank != 2 || sc < 0 || dc < 0 || !rt_ds_mul3(q.nr, q.nc, 1, &n) || __builtin_add_overflow(off, n, &end) ||
        end > (uint64_t)dst->numel) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_LOAD_WINDOW: 2-D float tensor window must fit the float slot");
        return -1;
    }
    size_t es = rt_dtype_size(dst->dtype);
    CUdeviceptr d = dst->dev_ptr + (CUdeviceptr)(off * es);
    if ((RtDtype)trt == dst->dtype) return rt_st_quant_upload(st, s, f, &q, d, errcode, errbuf, errsz) ? 1 : -1;
    CUdeviceptr tmp = 0;
    size_t talloc = 0;
    uint64_t tbytes = n * (uint64_t)rt_st_dtypes[t->dtype].size;
    if (!rt_cuda_alloc_dev(st, (size_t)tbytes, &tmp, &talloc)) {
        RT_DS_ERR("ERR_OOM", "DS_LOAD_WINDOW: temporary device buffer allocation failed");
        return -1;
    }
    bool ok = rt_st_quant_upload(st, s, f, &q, tmp, errcode, errbuf, errsz);
    if (ok) {
        void *params[] = {&tmp, &d, &n, &sc, &dc};
        ok = rt_st_launch(st, s->fn_convert, n < ((uint64_t)1 << 26) ? n : ((uint64_t)1 << 26), params, errcode, errbuf,
                          errsz) > 0;
    }
    if (!st->poisoned) (void)rt_cuda_sync(st);
    rt_cuda_free_dev(st, tmp, talloc);
    return ok ? 1 : -1;
}

/* One compressed-tensors pack-quantized projection of an expert: index of NAME.weight_packed / .weight_scale after
 * checking dtypes (I32|U32 codes, float scales), shapes [rows, cols / 8] / [rows, cols / 128] and that the I64
 * NAME.weight_shape holds [rows, cols]. */
static bool rt_ds_ct_tensor(RtState *st, RtStState *s, const RtStFile *f, const char *base, uint64_t rows,
                            uint64_t cols, int *ip, int *is, char *errcode, char *errbuf, size_t errsz) {
    char np[192], ns[192], nshape[192];
    snprintf(np, sizeof(np), "%s.weight_packed", base);
    snprintf(ns, sizeof(ns), "%s.weight_scale", base);
    snprintf(nshape, sizeof(nshape), "%s.weight_shape", base);
    int a = rt_st_lookup(f, np), b = rt_st_lookup(f, ns), c = rt_st_lookup(f, nshape);
    if (a < 0 || b < 0 || c < 0) {
        RT_DS_ERR("ERR_NOT_FOUND", "compressed-tensors weight %.150s not found", base);
        return false;
    }
    const RtStTensor *tp = &f->tensors[a], *ts = &f->tensors[b], *tsh = &f->tensors[c];
    int prt = rt_st_dtypes[tp->dtype].rt, srt = rt_st_dtypes[ts->dtype].rt;
    int64_t shape[2] = {0, 0};
    bool ok = (prt == (int)DT_I32 || prt == (int)DT_U32) && tp->rank == 2 && tp->shape[0] == rows &&
              tp->shape[1] == cols / 8u && srt >= 0 && rt_st_float_code((RtDtype)srt) >= 0 && ts->rank == 2 &&
              ts->shape[0] == rows && ts->shape[1] == cols / 128u && rt_st_dtypes[tsh->dtype].rt == (int)DT_I64 &&
              tsh->rank == 1 && tsh->shape[0] == 2u;
    if (ok) {
        const RtStShard *sh = &f->shards[tsh->shard];
        ok = rt_st_upload(st, s, sh, sh->data_off + tsh->begin, 16u, 0, shape, errcode, errbuf, errsz) &&
             shape[0] == (int64_t)rows && shape[1] == (int64_t)cols;
    }
    if (!ok) {
        if (!errcode[0]) RT_DS_ERR("ERR_INVALID_ARG", "compressed-tensors weight %.150s: bad dtype or shape", base);
        return false;
    }
    *ip = a;
    *is = b;
    return true;
}

/* Copies `rows` rows of len bytes (source pitch src_pitch) out of a mapping into dense rows under ONE SIGBUS guard.
 * rt_st_upload_strided_rows guards every row (two sigaction calls and a mask-saving sigsetjmp each), which made the
 * 7168-row down-projection slices of a 671B checkpoint cost ~3 syscalls per row and dominated the load. */
static bool rt_ds_guarded_rows(uint8_t *dst, const uint8_t *src, uint64_t rows, uint64_t src_pitch, uint64_t len) {
    if (len > (uint64_t)SIZE_MAX || src_pitch > (uint64_t)SIZE_MAX) return false;
    return rt_st_guarded_copy_rows(dst, (size_t)len, src, (size_t)src_pitch, (size_t)len, rows);
}

/* Streams rows [0, rows) x bytes [col_off, col_off + len) of a pitched shard slice at off into dense device rows at
 * dst through the two pinned staging buffers (one guarded copy per 32 MiB chunk). Same bounds checks as
 * rt_st_upload_strided_rows, whose per-row path remains the fallback without pinned staging. */
static bool rt_ds_upload_strided(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t rows,
                                 uint64_t src_pitch, uint64_t col_off, uint64_t len, CUdeviceptr dst, char *errcode,
                                 char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    if (rows == 0) return true;
    uint64_t span = 0;
    if (len == 0 || col_off > src_pitch || len > src_pitch - col_off ||
        __builtin_mul_overflow(rows - 1u, src_pitch, &span) || __builtin_add_overflow(span, col_off + len, &span) ||
        off > sh->map_len || span > sh->map_len - off) {
        RT_DS_ERR("ERR_INVALID_ARG", "strided tensor slice outside the mapping");
        return false;
    }
    rt_st_pinned_init(st, s);
    uint64_t max_rows = RT_ST_CHUNK / len;
    if (!s->pinned[0] || max_rows == 0)
        return rt_st_upload_strided_rows(st, s, sh, off, rows, src_pitch, col_off, len, len, dst, errcode, errbuf, errsz);
    const uint8_t *src = sh->map + off + col_off;
    double t0 = rt_st_now();
    int b = 0;
    for (uint64_t r = 0; r < rows;) {
        uint64_t take = rows - r < max_rows ? rows - r : max_rows;
        if (!rt_st_wait_buf(st, s, b)) {
            RT_DS_ERR("ERR_SESSION_POISONED", "staging event sync failed");
            return false;
        }
        if (!rt_ds_guarded_rows(s->pinned[b], src + r * src_pitch, take, src_pitch, len)) {
            RT_DS_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
            return false;
        }
        CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(dst + (CUdeviceptr)(r * len), s->pinned[b], (size_t)(take * len),
                                                  st->cu.stream);
        if (cr == CUDA_SUCCESS) cr = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
        if (cr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_DS_ERR("ERR_CUDA", "staged strided upload failed: %d", (int)cr);
            return false;
        }
        s->ev_pending[b] = true;
        b ^= 1;
        r += take;
    }
    s->bytes_loaded += rows * len;
    s->load_seconds += rt_st_now() - t0;
    return true;
}

/* Converts n scales (any float dtype, staged in raw) into f32 at dst. */
static bool rt_ds_scales_f32(RtState *st, RtStState *s, const RtStTensor *t, CUdeviceptr raw, CUdeviceptr dst,
                             uint64_t n, char *errcode, char *errbuf, size_t errsz) {
    int sc = rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt), dc = 0;
    void *params[] = {&raw, &dst, &n, &sc, &dc};
    return rt_st_launch(st, s->fn_convert, n, params, errcode, errbuf, errsz) > 0;
}

/* Geometry of one DS_LOAD_MOE_W4 call: local slice [i0, i0 + I) of experts with intermediate size If, hidden D. */
typedef struct {
    int layer;
    uint32_t I, i0, If, D;
    CUdeviceptr cbuf, raw;
} RtDsMoeGeom;

/* Gate and up rows [i0, i0 + I) of expert ge: raw int32 codes straight into cbuf (gate rows, then up rows), W4T pack
 * into dpgu; scales to f32 in dsgu (same row order). No dequantization: the compressed-tensors nibbles (q + 8, column
 * 8 w + j in nibble j of word w) are exactly the W4T_PACK input codes. */
static bool rt_ds_load_gate_up(RtState *st, RtStState *s, const RtStFile *f, const RtDsMoeGeom *g, int ge,
                               CUdeviceptr dpgu, CUdeviceptr dsgu, char *errcode, char *errbuf, size_t errsz) {
    static const char *const proj[2] = {"gate_proj", "up_proj"};
    uint64_t wrow = (uint64_t)g->D / 8u * 4u, srow_n = g->D / 128u;
    for (int k = 0; k < 2; ++k) {
        char base[160];
        int ip = -1, is = -1;
        snprintf(base, sizeof(base), "model.layers.%d.mlp.experts.%d.%s", g->layer, ge, proj[k]);
        if (!rt_ds_ct_tensor(st, s, f, base, g->If, g->D, &ip, &is, errcode, errbuf, errsz)) return false;
        const RtStTensor *tp = &f->tensors[ip], *ts = &f->tensors[is];
        const RtStShard *shp = &f->shards[tp->shard], *shs = &f->shards[ts->shard];
        uint64_t es = rt_st_dtypes[ts->dtype].size;
        if (!rt_st_upload(st, s, shp, shp->data_off + tp->begin + (uint64_t)g->i0 * wrow, (uint64_t)g->I * wrow,
                          g->cbuf + (uint64_t)k * g->I * wrow, NULL, errcode, errbuf, errsz) ||
            !rt_st_upload(st, s, shs, shs->data_off + ts->begin + (uint64_t)g->i0 * srow_n * es,
                          (uint64_t)g->I * srow_n * es, g->raw, NULL, errcode, errbuf, errsz) ||
            !rt_ds_scales_f32(st, s, ts, g->raw, dsgu + (uint64_t)k * g->I * srow_n * 4u, (uint64_t)g->I * srow_n,
                              errcode, errbuf, errsz))
            return false;
    }
    uint32_t n2 = 2u * g->I, k = g->D;
    CUdeviceptr cb = g->cbuf;
    void *pp[] = {&cb, &dpgu, &n2, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n2, k), pp, errcode, errbuf, errsz) > 0;
}

/* Down columns [i0, i0 + I) of expert ge (strided code words and scale groups of every row) into dpdn / dsdn. */
static bool rt_ds_load_down(RtState *st, RtStState *s, const RtStFile *f, const RtDsMoeGeom *g, int ge,
                            CUdeviceptr dpdn, CUdeviceptr dsdn, char *errcode, char *errbuf, size_t errsz) {
    char base[160];
    int ip = -1, is = -1;
    snprintf(base, sizeof(base), "model.layers.%d.mlp.experts.%d.down_proj", g->layer, ge);
    if (!rt_ds_ct_tensor(st, s, f, base, g->D, g->If, &ip, &is, errcode, errbuf, errsz)) return false;
    const RtStTensor *tp = &f->tensors[ip], *ts = &f->tensors[is];
    const RtStShard *shp = &f->shards[tp->shard], *shs = &f->shards[ts->shard];
    uint64_t es = rt_st_dtypes[ts->dtype].size;
    uint64_t wrow = (uint64_t)g->If / 8u * 4u, wcol = (uint64_t)g->i0 / 8u * 4u, wlen = (uint64_t)g->I / 8u * 4u;
    uint64_t srow = (uint64_t)g->If / 128u * es, scol = (uint64_t)g->i0 / 128u * es, slen = (uint64_t)g->I / 128u * es;
    if (!rt_ds_upload_strided(st, s, shp, shp->data_off + tp->begin, g->D, wrow, wcol, wlen, g->cbuf, errcode, errbuf,
                              errsz) ||
        !rt_ds_upload_strided(st, s, shs, shs->data_off + ts->begin, g->D, srow, scol, slen, g->raw, errcode, errbuf,
                              errsz) ||
        !rt_ds_scales_f32(st, s, ts, g->raw, dsdn, (uint64_t)g->D * (g->I / 128u), errcode, errbuf, errsz))
        return false;
    uint32_t n = g->D, k = g->I;
    CUdeviceptr cb = g->cbuf;
    void *pp[] = {&cb, &dpdn, &n, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n, k), pp, errcode, errbuf, errsz) > 0;
}

/* DS_LOAD_MOE_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s
 * Repacks the pre-quantized (compressed-tensors pack-quantized, symmetric INT4, group 128) experts e0 .. e0 + E - 1 of
 * one layer into the Q3 MoE W4T layout on the GPU: local slots 0 .. E - 1, intermediate slice [i0, i0 + I) of
 * I_full (gate / up rows, down columns), bf16 scales widened to f32 exactly. Same buffer shapes as
 * Q3_LOAD_MOE_LAYER_W4, so Q3_MOE_W4_GATE_UP_SILU / Q3_MOE_W4_DOWN_ACC consume the result. */
static int rt_ds_load_moe_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "DS_LOAD_MOE_W4", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtSlot *sl[4];
    int d[7];
    static const int lo[7] = {0, 1, 0, 128, 0, 128, 128}, hi[7] = {4096, 256, 4096, 65536, 65536, 65536, 65536};
    if (!rt_ds_ints(a + 1, 7, d, lo, hi) || !rt_ds_slots(st, a + 8, 4, sl, NULL) || (d[3] & 127) || (d[4] & 127) ||
        (d[5] & 127) || (d[6] & 127) || d[4] + d[3] > d[5]) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_LOAD_MOE_W4 expects fid layer E(1..256) e0 I(%%128) i0(%%128) I_full(%%128) "
                                     "D(%%128) gu_p gu_s dn_p dn_s with i0 + I <= I_full");
        return -1;
    }
    RtDsMoeGeom g = {d[0], (uint32_t)d[3], (uint32_t)d[4], (uint32_t)d[5], (uint32_t)d[6], 0, 0};
    uint64_t E = (uint64_t)d[1], guw = rt_w4t_packed_words(2u * g.I, g.D), dnw = rt_w4t_packed_words(g.D, g.I);
    uint64_t gus = 2ull * g.I * (g.D / 128u), dns = (uint64_t)g.D * (g.I / 128u);
    if (!rt_ds_fits(sl[0], DT_U32, E * guw) || !rt_ds_fits(sl[1], DT_F32, E * gus) || !rt_ds_fits(sl[2], DT_U32, E * dnw) ||
        !rt_ds_fits(sl[3], DT_F32, E * dns) || rt_l3_overlap(sl[0], sl[2]) || rt_l3_overlap(sl[1], sl[3])) {
        RT_DS_ERR("ERR_INVALID_ARG", "DS_LOAD_MOE_W4: destination buffer shape or aliasing mismatch");
        return -1;
    }
    uint64_t code_bytes = (guw > dnw ? guw : dnw) * 4u, raw_bytes = (gus > dns ? gus : dns) * 4u;
    size_t ca = 0, ra = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)code_bytes, &g.cbuf, &ca) && rt_cuda_alloc_dev(st, (size_t)raw_bytes, &g.raw, &ra);
    if (!ok) RT_DS_ERR("ERR_OOM", "DS_LOAD_MOE_W4: temporary device buffer allocation failed");
    for (uint64_t e = 0; ok && e < E; ++e) {
        int ge = d[2] + (int)e;
        ok = rt_ds_load_gate_up(st, s, f, &g, ge, sl[0]->dev_ptr + e * guw * 4u, sl[1]->dev_ptr + e * gus * 4u, errcode,
                                errbuf, errsz) &&
             rt_ds_load_down(st, s, f, &g, ge, sl[2]->dev_ptr + e * dnw * 4u, sl[3]->dev_ptr + e * dns * 4u, errcode,
                             errbuf, errsz);
    }
    if (ok) {
        CUresult sr = rt_cuda_sync(st);
        if (sr != CUDA_SUCCESS) {
            st->poisoned = st->poisoned || sr != RT_CUDA_ERROR_DIST_TIMEOUT;
            RT_DS_ERR(rt_cuda_sync_errcode(st, sr), "DS_LOAD_MOE_W4: stream sync failed");
            ok = false;
        }
    } else if ((g.cbuf || g.raw) && !st->poisoned) {
        (void)rt_cuda_sync(st);
    }
    if (g.cbuf) rt_cuda_free_dev(st, g.cbuf, ca);
    if (g.raw) rt_cuda_free_dev(st, g.raw, ra);
    if (ok) s->tensors_loaded += E * 9u;
    return ok ? 1 : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a DS_ verb. */
static int rt_cuda_deepseek_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                         size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "DS_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"DS_PREPARE", 0}, {"DS_YARN_TABLE", 12}, {"DS_MLA_PREP", 13}, {"DS_MLA_ATTN", 19}, {"DS_ROUTE", 11},
        {"DS_ARGMAX_PART", 6}, {"DS_ARGMAX_FINAL", 4}, {"DS_W4_UNPACK_F32", 5}, {"DS_LOAD_WINDOW", 4},
        {"DS_LOAD_MOE_W4", 12}, {"DS_ADD_RMSNORM", 8}, {"DS_MOE_GU_W4", 10},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_DS_ERR("ERR_PARSE", "unknown DS verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_DS_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_DS_ERR("ERR_UNSUPPORTED", "DS verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_ds_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_ds_yarn_table(st, a, payload, psz, errcode, errbuf, errsz);
        case 2: return rt_ds_mla_prep(st, a, errcode, errbuf, errsz);
        case 3: return rt_ds_mla_attn(st, a, errcode, errbuf, errsz);
        case 4: return rt_ds_route(st, a, errcode, errbuf, errsz);
        case 5: return rt_ds_argmax_part(st, a, errcode, errbuf, errsz);
        case 6: return rt_ds_argmax_final(st, a, errcode, errbuf, errsz);
        case 7: return rt_ds_w4_unpack(st, a, errcode, errbuf, errsz);
        case 8: return rt_ds_load_window(st, a, errcode, errbuf, errsz);
        case 9: return rt_ds_load_moe_w4(st, a, errcode, errbuf, errsz);
        case 10: return rt_ds_add_rmsnorm(st, a, errcode, errbuf, errsz);
        default: return rt_ds_moe_gu(st, a, errcode, errbuf, errsz);
    }
}

/* Session teardown: unloads the module. */
static void rt_ds_cleanup(RtState *st) {
    RtDsState *ds = st ? (RtDsState *)st->ds_state : NULL;
    if (!ds) return;
    if (ds->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(ds->mod);
    } else if (ds->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)ds->mod);
    }
    free(ds);
    st->ds_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_DEEPSEEK_MLA_H */
