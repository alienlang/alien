#ifndef ALIEN_ML_RT_CUDA_KIMI_FP8_H
#define ALIEN_ML_RT_CUDA_KIMI_FP8_H

/* -------------------------------------------------------------------------
 * Blockwise FP8-E4M3 checkpoints and wide (E <= 512) MoE routing for DeepSeek-V3-architecture models (Wave 6,
 * Kimi-K2: 384 routed experts, top-8, FP8 weights with [128, 128] weight_scale_inv blocks). lib/ml/
 * kimi_k2_1t_tp8.aln drives the loaders; lib/ml/deepseek_r1_tp8.aln switches to the KIMI_ compute verbs when a
 * layer has more than 256 (local) experts.
 *
 * FP8 format: a weight NAME.weight of dtype F8_E4M3 (OCP "fn" encoding: bias 7, subnormals, no infinities,
 * S.1111.111 = NaN) and NAME.weight_scale_inv (F32 [ceil(R / 128), ceil(C / 128)]); element (r, c) is
 * e4m3(NAME.weight[r, c]) * NAME.weight_scale_inv[r / 128, c / 128].
 *   DS_FP8_TO_BF16 forms that product in f32 (exact decode, one mul.rn) and rounds it once to bf16 (or keeps f32), so
 *     it matches a NumPy float32 reference bit for bit.
 *   DS_FP8_TO_W4T quantizes the f32 product directly to the W4T (L3 layout) format with f32 group-128 scales using
 *     exactly st_quant_w4's symmetric INT4 rule (scale = amax / 7 with IEEE division, q = rint(w / scale) clamped to
 *     [-8, 7], zero point 8). A W4 group of 128 columns lies inside one 128 x 128 FP8 block, so each group reads one
 *     weight_scale_inv scalar. The result equals SAFETENSORS_LOAD_QUANT_W4 of the f32-dequantized weight.
 *
 * RPC verbs (rt_cuda_kimi_try_dispatch, consulted before the DS_ dispatcher). Launch verbs are stream-ordered and
 * CUDA-Graph capturable after KIMI_PREPARE; loaders are synchronous and rejected during capture. Every slot is bounds-,
 * dtype- and 16-byte-alignment-checked with overflow-checked products, and outputs may not alias inputs.
 *   KIMI_PREPARE                                       loads this module and the DS / Q3 modules the wide verbs use
 *   DS_FP8_TO_BF16 src scale out N K                   u8 src [N, K] + f32 scale [ceil(N/128), ceil(K/128)] -> bf16|f32
 *   DS_FP8_TO_W4T src scale packed scales N K           -> W4T u32 packed + f32 scales [N, K / 128] (N % 16, K % 128)
 *   KIMI_LOAD_WINDOW fid name[@r0:nr:c0:nc] dst off    DS_LOAD_WINDOW that dequantizes F8_E4M3 weights on the GPU
 *   KIMI_LOAD_MOE_FP8_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s
 *       DS_LOAD_MOE_W4's contract for FP8 experts: experts e0 .. e0 + E - 1 streamed shard -> GPU -> W4T (gate / up rows
 *       and down columns [i0, i0 + I) of I_full), no host-side dequantization
 *   KIMI_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale        DS_ROUTE for E <= 512
 *   KIMI_ROUTER_GEMV x w logits T E D                                         Q3_MOE_ROUTER_GEMV_BF16 for E <= 512
 *   KIMI_MOE_GU_W4 x packed scales ids inter T I D E K                        DS_MOE_GU_W4 for E <= 512
 *   KIMI_MOE_W4_GATE_UP_SILU x pgu sgu ids offs|0 pairs|0 inter T I D E K     Q3 contract for E <= 512
 *   KIMI_MOE_W4_DOWN_ACC inter pdn sdn ids wts offs|0 pairs|0 dtmp|0 out T D I E K
 *   KIMI_EMBED_VP table ids out N D v0 vl          vocab-parallel embedding rows (zeros for other ranks' IDs)
 * The wide MoE verbs reuse the E-agnostic Q3 / DS expert kernels; only the router (one thread per expert) and the
 * token grouping (shared-memory counters) needed E <= 512 versions (kimi_route, kimi_moe_group).
 *
 * RT_KIMI_PTX is generated from the CUDA C reference source kept in the `#if 0` block below
 * (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3, ".version" pinned to 7.0; tools/scripts/verify-ptx-repro.aln reproduces
 * it; ptxas -arch=sm_80/sm_90 -v: 0 bytes stack frame, 0 spill stores, 0 spill loads for every entry).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if 0
---- kimi_kernels.cu (CUDA C reference source of RT_KIMI_PTX) ----
// Alien-ML blockwise FP8-E4M3 dequantization / W4 quantization and wide MoE routing (CUDA C reference source for
// RT_KIMI_PTX). Device-only build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 kimi_kernels.cu, ".version" pinned to 7.0.

typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned char u8;
typedef unsigned long long u64;
typedef int i32;

struct __align__(8) km_h4 { u16 x, y, z, w; };
struct __align__(16) km_f4 { float x, y, z, w; };
struct __align__(16) km_u4 { u32 x, y, z, w; };

#define KM_MAX_E 512u

static __device__ __forceinline__ u32 km_tid() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 km_bx() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 km_nbx() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ void km_bar() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ float km_bits_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u32 km_f_bits(float x) { u32 r; asm("mov.b32 %0, %1;" : "=r"(r) : "f"(x)); return r; }
static __device__ __forceinline__ u16 km_f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float km_mul(float a, float b) {
    float r; asm("mul.rn.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r;
}
static __device__ __forceinline__ float km_div(float a, float b) {
    float r; asm("div.rn.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r;
}
static __device__ __forceinline__ float km_rint(float x) { float r; asm("cvt.rni.f32.f32 %0, %1;" : "=f"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float km_abs(float x) { float r; asm("abs.f32 %0, %1;" : "=f"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float km_max_nan(float a, float b) {
    float r; asm("max.NaN.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r;
}
static __device__ __forceinline__ float km_min(float a, float b) { float r; asm("min.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r; }
static __device__ __forceinline__ float km_max(float a, float b) { float r; asm("max.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r; }
static __device__ __forceinline__ u32 km_shfl_xor(u32 v, int m) {
    u32 r; asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(r) : "r"(v), "r"(m)); return r;
}
static __device__ __forceinline__ u32 km_shfl_up(u32 v, int d) {
    u32 r; asm volatile("shfl.sync.up.b32 %0, %1, %2, 0, -1;" : "=r"(r) : "r"(v), "r"(d)); return r;
}
static __device__ __forceinline__ void km_red_or(u32 *p, u32 v) { asm volatile("red.global.or.b32 [%0], %1;" :: "l"(p), "r"(v) : "memory"); }
static __device__ __forceinline__ u32 km_atom_add_smem(u32 *p, u32 v) {
    u32 o;
    asm volatile("{ .reg .u64 sa; cvta.to.shared.u64 sa, %1; atom.shared.add.u32 %0, [sa], %2; }"
                 : "=r"(o) : "l"(p), "r"(v) : "memory");
    return o;
}
static __device__ __forceinline__ float km_ninf() { return km_bits_f(0xff800000u); }
// Sigmoid with ex2.approx (2 ulp), the formula of ds_route: 1 / (1 + 2^(-x log2 e)).
static __device__ __forceinline__ float km_sigmoid(float x) {
    float e; asm("ex2.approx.f32 %0, %1;" : "=f"(e) : "f"(-x * 1.4426950408889634f));
    return km_div(1.0f, 1.0f + e);
}

// Exact FP8-E4M3 ("fn") decode of the low byte of b: the 7 magnitude bits placed at f32 bits 20..26 form an f32 equal
// to the E4M3 magnitude times 2^-120 for normals and subnormals alike (mul.rn keeps f32 denormals), so one exact
// multiply by 2^120 (bit pattern 0x7b800000) completes it; the sign bit is copied and S.1111.111 decodes to NaN.
static __device__ __forceinline__ float km_e4m3(u32 b) {
    const u32 m = b & 0x7fu;
    const float v = km_mul(km_bits_f(m << 20), km_bits_f(0x7b800000u));
    const u32 bits = m == 0x7fu ? 0x7fc00000u : km_f_bits(v);
    return km_bits_f(bits | ((b & 0x80u) << 24));
}

// Blockwise dequantization of a dense FP8 window [nr, nc] (nc % 4 == 0): out[i, j] = e4m3(src[i, j]) * s with
// s = sc[((r0 + i) >> 7) * sp + ((c0 + j) >> 7)], the product formed in f32 (mul.rn) and rounded once to bf16
// (out_f32 == 0) or stored in f32. sc points at the scale block holding window element (0, 0); r0, c0 < 128 are the
// window's offsets inside that block (c0 % 4 == 0, so the 4 elements a thread decodes from one 32-bit load share one
// scale). Grid-stride over quads; nr * nc < 2^32.
extern "C" __global__ void __launch_bounds__(256)
ds_fp8_to_bf16(const u32 *__restrict__ src, const float *__restrict__ sc, void *__restrict__ out, u32 nr, u32 nc,
               u32 r0, u32 c0, u32 sp, u32 out_f32) {
    const u32 q = nc >> 2, total = nr * q, stride = km_nbx() * 256u;
    for (u32 i = km_bx() * 256u + km_tid(); i < total; i += stride) {
        const u32 r = i / q, j = (i - r * q) << 2;
        const u32 w = src[i];
        const float s = sc[((r0 + r) >> 7) * sp + ((c0 + j) >> 7)];
        const float v0 = km_mul(km_e4m3(w), s), v1 = km_mul(km_e4m3(w >> 8), s);
        const float v2 = km_mul(km_e4m3(w >> 16), s), v3 = km_mul(km_e4m3(w >> 24), s);
        if (out_f32) {
            ((km_f4 *)out)[i] = km_f4{v0, v1, v2, v3};
        } else {
            ((km_h4 *)out)[i] = km_h4{km_f2bf(v0), km_f2bf(v1), km_f2bf(v2), km_f2bf(v3)};
        }
    }
}

// Direct FP8 -> W4 of a dense FP8 window [nr, nc] (nc % 128 == 0, window column 0 at an FP8 block boundary): row r,
// group g reads the scalar s = sc[((r0 + r) >> 7) * sp + g] (sc at the window's first block column) and quantizes
// w = e4m3 * s (f32, mul.rn) with st_quant_w4's rule: scale = div_rn(amax, 7) (0 and *err |= 1 when amax is NaN / Inf),
// q = clamp(rint(div_rn(w, scale)), -8, 7) + 8, 8 codes per word, low nibble first (W4T_PACK input). One warp per
// (row, group), 4 codes per lane from one 32-bit load; outputs rows row_off + r of codes [*, nc / 8] and scales
// [*, nc / 128].
extern "C" __global__ void __launch_bounds__(256)
ds_fp8_to_w4(const u32 *__restrict__ src, const float *__restrict__ sc, u32 *__restrict__ codes,
             float *__restrict__ scales, u32 nr, u32 nc, u32 r0, u32 sp, u32 row_off, u32 *__restrict__ err) {
    const u32 lane = km_tid() & 31u, groups = nc >> 7;
    const u64 warp = ((u64)km_bx() * 256u + km_tid()) >> 5;
    if (warp >= (u64)nr * groups) return;
    const u32 r = (u32)(warp / groups), g = (u32)(warp - (u64)r * groups);
    const u32 word = src[((u64)r * nc + (u64)g * 128u) / 4u + lane];
    const float s = sc[(u64)((r0 + r) >> 7) * sp + g];
    float w[4];
    float amax = 0.0f;
#pragma unroll
    for (u32 i = 0; i < 4u; ++i) {
        w[i] = km_mul(km_e4m3(word >> (8u * i)), s);
        amax = km_max_nan(amax, km_abs(w[i]));
    }
    for (int m = 16; m >= 1; m >>= 1) amax = km_max_nan(amax, km_bits_f(km_shfl_xor(km_f_bits(amax), m)));
    const bool bad = !(amax <= 3.4028234663852886e38f);
    const float scale = bad ? 0.0f : km_div(amax, 7.0f);
    u32 bits = 0;
#pragma unroll
    for (u32 i = 0; i < 4u; ++i) {
        float qv = scale > 0.0f ? km_rint(km_div(w[i], scale)) : 0.0f;
        qv = km_min(km_max(qv, -8.0f), 7.0f);
        bits |= (u32)((i32)qv + 8) << (4u * ((lane * 4u + i) & 7u));
    }
    bits |= km_shfl_xor(bits, 1);
    const u64 row = (u64)(row_off + r);
    if ((lane & 1u) == 0u) codes[row * (nc >> 3) + (u64)g * 16u + (lane >> 1)] = bits;
    if (lane == 0u) {
        scales[row * groups + g] = scale;
        if (bad) km_red_or(err, 1u);
    }
}

// DeepSeek-V3 "noaux_tc" router for E <= 512 experts (ds_route's rule with one thread per expert of a 512-thread
// block): s = sigmoid(logit), c = s + bias; group score = sum of the group's top-2 c; the topk_group best groups (ties:
// lower index) stay; the K largest c among their experts (ties: lower index) are chosen in descending order; weights
// are the unbiased s, divided by (their sum + 1e-20) when norm != 0, times rscale. NaN scores never win.
extern "C" __global__ void __launch_bounds__(512)
kimi_route(const float *__restrict__ logits, const float *__restrict__ bias, i32 *__restrict__ ids,
           float *__restrict__ wts, u32 E, u32 ngroup, u32 topkg, u32 K, u32 norm, float rscale) {
    __shared__ float ss[KM_MAX_E], cc[KM_MAX_E], gs[64], ws[16];
    __shared__ i32 is[16];
    __shared__ u32 gsel[64];
    const u32 t = km_bx(), e = km_tid(), gsz = E / ngroup;
    const bool valid = e < E;
    const float x = valid ? logits[(u64)t * E + e] : 0.0f;
    const float s = km_sigmoid(x);
    const bool fin = valid && s == s;
    const float c = fin ? s + bias[e] : km_ninf();
    ss[e] = fin ? s : 0.0f;
    cc[e] = (c == c) ? c : km_ninf();
    if (e < 16u) { ws[e] = 0.0f; is[e] = 0; }
    km_bar();
    if (e < ngroup) {
        float t1 = km_ninf(), t2 = km_ninf();
        for (u32 j = 0; j < gsz; ++j) {
            const float v = cc[e * gsz + j];
            if (v > t1) { t2 = t1; t1 = v; } else if (v > t2) { t2 = v; }
        }
        gs[e] = t1 + t2;
    }
    km_bar();
    if (e < ngroup) {
        u32 r = 0;
        const float g = gs[e];
        for (u32 j = 0; j < ngroup; ++j) {
            const float v = gs[j];
            r += (v > g || (v == g && j < e)) ? 1u : 0u;
        }
        gsel[e] = r < topkg ? 1u : 0u;
    }
    km_bar();
    const float c2 = (valid && gsel[e / gsz]) ? cc[e] : km_ninf();
    km_bar();
    cc[e] = c2;
    km_bar();
    if (c2 != km_ninf()) {
        u32 r = 0;
        for (u32 j = 0; j < E; ++j) {
            const float v = cc[j];
            r += (v > c2 || (v == c2 && j < e)) ? 1u : 0u;
        }
        if (r < K) { is[r] = (i32)e; ws[r] = ss[e]; }
    }
    km_bar();
    if (e < K) {
        float den = 0.0f;
        for (u32 j = 0; j < K; ++j) den += ws[j];
        const float w = norm ? km_div(ws[e], den + 1e-20f) : ws[e];
        ids[(u64)t * K + e] = is[e];
        wts[(u64)t * K + e] = w * rscale;
    }
}

// Token grouping by expert for E <= 512 (q3_moe_group_tokens' contract, one 256-thread block): exp_offsets[e] = first
// slot of expert e in sorted_pairs, exp_offsets[E] = number of grouped pairs; pairs whose id is outside [0, E) are
// skipped. Thread i owns the counters of experts 2 i, 2 i + 1; the exclusive scan runs over warps then the block.
extern "C" __global__ void __launch_bounds__(256)
kimi_moe_group(const i32 *__restrict__ ids, u32 *__restrict__ offs, u32 *__restrict__ pairs, u32 T, u32 E, u32 K) {
    __shared__ u32 cnt[KM_MAX_E], pos[KM_MAX_E], wsum[8];
    const u32 tid = km_tid(), lane = tid & 31u, warp = tid >> 5, total = T * K;
    cnt[2u * tid] = 0u;
    cnt[2u * tid + 1u] = 0u;
    km_bar();
    for (u32 p = tid; p < total; p += 256u) {
        const u32 e = (u32)ids[p];
        if (e < E) (void)km_atom_add_smem(&cnt[e], 1u);
    }
    km_bar();
    const u32 a = cnt[2u * tid], b = cnt[2u * tid + 1u], own = a + b;
    u32 inc = own;
    for (int d = 1; d < 32; d <<= 1) {
        const u32 o = km_shfl_up(inc, d);
        if (lane >= (u32)d) inc += o;
    }
    if (lane == 31u) wsum[warp] = inc;
    km_bar();
    u32 base = 0;
    for (u32 w = 0; w < warp; ++w) base += wsum[w];
    const u32 ex = base + inc - own;
    pos[2u * tid] = ex;
    pos[2u * tid + 1u] = ex + a;
    if (2u * tid < E) offs[2u * tid] = ex;
    if (2u * tid + 1u < E) offs[2u * tid + 1u] = ex + a;
    if (tid == 255u) offs[E] = ex + own;
    km_bar();
    for (u32 p = tid; p < total; p += 256u) {
        const u32 e = (u32)ids[p];
        if (e < E) pairs[km_atom_add_smem(&pos[e], 1u)] = p;
    }
}

// Vocab-parallel embedding rows (one block per row n): out[n] = table[ids[n] - v0] when v0 <= ids[n] < v0 + vl, else
// zeros, for a rank holding vocabulary rows [v0, v0 + vl) of a bf16 table (D % 8 == 0, 16-byte rows). A sum all-reduce
// of out over the ranks then assembles the exact embedding (one nonzero term per element).
extern "C" __global__ void __launch_bounds__(128)
kimi_embed_vp(const km_u4 *__restrict__ table, const i32 *__restrict__ ids, km_u4 *__restrict__ out, u32 d8, i32 v0,
              i32 vl) {
    const u32 n = km_bx();
    const i32 id = ids[n] - v0;
    const bool own = id >= 0 && id < vl;
    const km_u4 *src = table + (u64)(own ? id : 0) * d8;
    km_u4 *dst = out + (u64)n * d8;
    for (u32 i = km_tid(); i < d8; i += 128u) dst[i] = own ? src[i] : km_u4{0u, 0u, 0u, 0u};
}
#endif

/* BEGIN GENERATED RT_KIMI_PTX (from the kimi_kernels.cu source above) */
static const char RT_KIMI_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry ds_fp8_to_bf16(\n"
    "  .param .u64 ds_fp8_to_bf16_param_0,\n"
    "  .param .u64 ds_fp8_to_bf16_param_1,\n"
    "  .param .u64 ds_fp8_to_bf16_param_2,\n"
    "  .param .u32 ds_fp8_to_bf16_param_3,\n"
    "  .param .u32 ds_fp8_to_bf16_param_4,\n"
    "  .param .u32 ds_fp8_to_bf16_param_5,\n"
    "  .param .u32 ds_fp8_to_bf16_param_6,\n"
    "  .param .u32 ds_fp8_to_bf16_param_7,\n"
    "  .param .u32 ds_fp8_to_bf16_param_8\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<13>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<101>;\n"
    "  .reg .b32   %r<147>;\n"
    "  .reg .b64   %rd<23>;\n"
    "  ld.param.u64   %rd4, [ds_fp8_to_bf16_param_0];\n"
    "  ld.param.u64   %rd5, [ds_fp8_to_bf16_param_1];\n"
    "  ld.param.u64   %rd6, [ds_fp8_to_bf16_param_2];\n"
    "  ld.param.u32   %r40, [ds_fp8_to_bf16_param_3];\n"
    "  ld.param.u32   %r32, [ds_fp8_to_bf16_param_4];\n"
    "  ld.param.u32   %r33, [ds_fp8_to_bf16_param_5];\n"
    "  ld.param.u32   %r34, [ds_fp8_to_bf16_param_6];\n"
    "  ld.param.u32   %r35, [ds_fp8_to_bf16_param_7];\n"
    "  ld.param.u32   %r36, [ds_fp8_to_bf16_param_8];\n"
    "  cvta.to.global.u64   %rd1, %rd6;\n"
    "  shr.u32   %r41, %r32, 2;\n"
    "  mul.lo.s32   %r1, %r41, %r40;\n"
    "  mov.u32 %r37, %nctaid.x;\n"
    "  shl.b32   %r2, %r37, 8;\n"
    "  mov.u32 %r38, %ctaid.x;\n"
    "  shl.b32   %r42, %r38, 8;\n"
    "  mov.u32 %r39, %tid.x;\n"
    "  add.s32   %r137, %r42, %r39;\n"
    "  setp.ge.u32   %p1, %r137, %r1;\n"
    "  @%p1 bra   $L__BB0_22;\n"
    "  setp.eq.s32   %p2, %r36, 0;\n"
    "  @%p2 bra   $L__BB0_12;\n"
    "  cvta.to.global.u64   %rd7, %rd4;\n"
    "  cvta.to.global.u64   %rd10, %rd5;\n"
    "$L__BB0_3:\n"
    "  div.u32   %r47, %r137, %r41;\n"
    "  mul.lo.s32   %r48, %r47, %r41;\n"
    "  sub.s32   %r49, %r137, %r48;\n"
    "  shl.b32   %r50, %r49, 2;\n"
    "  cvt.u64.u32   %rd2, %r137;\n"
    "  mul.wide.u32   %rd8, %r137, 4;\n"
    "  add.s64   %rd9, %rd7, %rd8;\n"
    "  add.s32   %r51, %r47, %r33;\n"
    "  shr.u32   %r52, %r51, 7;\n"
    "  add.s32   %r53, %r50, %r34;\n"
    "  shr.u32   %r54, %r53, 7;\n"
    "  mad.lo.s32   %r55, %r52, %r35, %r54;\n"
    "  mul.wide.u32   %rd11, %r55, 4;\n"
    "  add.s64   %rd12, %rd10, %rd11;\n"
    "  ld.global.nc.f32   %f1, [%rd12];\n"
    "  ld.global.nc.u32   %r5, [%rd9];\n"
    "  and.b32    %r56, %r5, 127;\n"
    "  shl.b32   %r57, %r5, 20;\n"
    "  and.b32    %r43, %r57, 133169152;\n"
    "  mov.b32 %f17, %r43;\n"
    "  mov.u32   %r44, 2071986176;\n"
    "  mov.b32 %f18, %r44;\n"
    "  mul.rn.f32 %f19, %f17, %f18;\n"
    "  setp.eq.s32   %p3, %r56, 127;\n"
    "  mov.u32   %r139, 2143289344;\n"
    "  mov.u32   %r138, %r139;\n"
    "  @%p3 bra   $L__BB0_5;\n"
    "  mov.b32 %r138, %f19;\n"
    "$L__BB0_5:\n"
    "  shl.b32   %r63, %r5, 24;\n"
    "  and.b32    %r64, %r63, -2147483648;\n"
    "  or.b32    %r59, %r138, %r64;\n"
    "  mov.b32 %f23, %r59;\n"
    "  mul.rn.f32 %f24, %f23, %f1;\n"
    "  shr.u32   %r8, %r5, 8;\n"
    "  and.b32    %r65, %r8, 127;\n"
    "  shl.b32   %r66, %r5, 12;\n"
    "  and.b32    %r60, %r66, 133169152;\n"
    "  mov.b32 %f27, %r60;\n"
    "  mov.b32 %f28, %r44;\n"
    "  mul.rn.f32 %f29, %f27, %f28;\n"
    "  setp.eq.s32   %p4, %r65, 127;\n"
    "  @%p4 bra   $L__BB0_7;\n"
    "  mov.b32 %r139, %f29;\n"
    "$L__BB0_7:\n"
    "  shl.b32   %r72, %r8, 24;\n"
    "  and.b32    %r73, %r72, -2147483648;\n"
    "  or.b32    %r68, %r139, %r73;\n"
    "  mov.b32 %f33, %r68;\n"
    "  mul.rn.f32 %f34, %f33, %f1;\n"
    "  shr.u32   %r11, %r5, 16;\n"
    "  and.b32    %r74, %r11, 127;\n"
    "  shl.b32   %r75, %r5, 4;\n"
    "  and.b32    %r69, %r75, 133169152;\n"
    "  mov.b32 %f37, %r69;\n"
    "  mov.u32   %r70, 2071986176;\n"
    "  mov.b32 %f38, %r70;\n"
    "  mul.rn.f32 %f39, %f37, %f38;\n"
    "  setp.eq.s32   %p5, %r74, 127;\n"
    "  mov.u32   %r141, 2143289344;\n"
    "  mov.u32   %r140, %r141;\n"
    "  @%p5 bra   $L__BB0_9;\n"
    "  mov.b32 %r140, %f39;\n"
    "$L__BB0_9:\n"
    "  shl.b32   %r81, %r11, 24;\n"
    "  and.b32    %r82, %r81, -2147483648;\n"
    "  or.b32    %r77, %r140, %r82;\n"
    "  mov.b32 %f43, %r77;\n"
    "  mul.rn.f32 %f44, %f43, %f1;\n"
    "  shr.u32   %r14, %r5, 24;\n"
    "  and.b32    %r83, %r14, 127;\n"
    "  shr.u32   %r84, %r5, 4;\n"
    "  and.b32    %r78, %r84, 133169152;\n"
    "  mov.b32 %f47, %r78;\n"
    "  mov.b32 %f48, %r70;\n"
    "  mul.rn.f32 %f49, %f47, %f48;\n"
    "  setp.eq.s32   %p6, %r83, 127;\n"
    "  @%p6 bra   $L__BB0_11;\n"
    "  mov.b32 %r141, %f49;\n"
    "$L__BB0_11:\n"
    "  shl.b32   %r87, %r14, 24;\n"
    "  and.b32    %r88, %r87, -2147483648;\n"
    "  or.b32    %r86, %r141, %r88;\n"
    "  mov.b32 %f53, %r86;\n"
    "  shl.b64   %rd13, %rd2, 4;\n"
    "  add.s64   %rd14, %rd1, %rd13;\n"
    "  mul.rn.f32 %f54, %f53, %f1;\n"
    "  st.global.v4.f32   [%rd14], {%f24, %f34, %f44, %f54};\n"
    "  cvt.u32.u64   %r89, %rd2;\n"
    "  add.s32   %r137, %r89, %r2;\n"
    "  setp.lt.u32   %p7, %r137, %r1;\n"
    "  @%p7 bra   $L__BB0_3;\n"
    "  bra.uni   $L__BB0_22;\n"
    "$L__BB0_12:\n"
    "  cvta.to.global.u64   %rd15, %rd4;\n"
    "  cvta.to.global.u64   %rd18, %rd5;\n"
    "$L__BB0_13:\n"
    "  div.u32   %r94, %r137, %r41;\n"
    "  mul.lo.s32   %r95, %r94, %r41;\n"
    "  sub.s32   %r96, %r137, %r95;\n"
    "  shl.b32   %r97, %r96, 2;\n"
    "  cvt.u64.u32   %rd3, %r137;\n"
    "  mul.wide.u32   %rd16, %r137, 4;\n"
    "  add.s64   %rd17, %rd15, %rd16;\n"
    "  add.s32   %r98, %r94, %r33;\n"
    "  shr.u32   %r99, %r98, 7;\n"
    "  add.s32   %r100, %r97, %r34;\n"
    "  shr.u32   %r101, %r100, 7;\n"
    "  mad.lo.s32   %r102, %r99, %r35, %r101;\n"
    "  mul.wide.u32   %rd19, %r102, 4;\n"
    "  add.s64   %rd20, %rd18, %rd19;\n"
    "  ld.global.nc.f32   %f9, [%rd20];\n"
    "  ld.global.nc.u32   %r19, [%rd17];\n"
    "  and.b32    %r103, %r19, 127;\n"
    "  shl.b32   %r104, %r19, 20;\n"
    "  and.b32    %r90, %r104, 133169152;\n"
    "  mov.b32 %f57, %r90;\n"
    "  mov.u32   %r91, 2071986176;\n"
    "  mov.b32 %f58, %r91;\n"
    "  mul.rn.f32 %f59, %f57, %f58;\n"
    "  setp.eq.s32   %p8, %r103, 127;\n"
    "  mov.u32   %r144, 2143289344;\n"
    "  mov.u32   %r143, %r144;\n"
    "  @%p8 bra   $L__BB0_15;\n"
    "  mov.b32 %r143, %f59;\n"
    "$L__BB0_15:\n"
    "  shl.b32   %r110, %r19, 24;\n"
    "  and.b32    %r111, %r110, -2147483648;\n"
    "  or.b32    %r106, %r143, %r111;\n"
    "  mov.b32 %f63, %r106;\n"
    "  mul.rn.f32 %f64, %f63, %f9;\n"
    "  shr.u32   %r22, %r19, 8;\n"
    "  and.b32    %r112, %r22, 127;\n"
    "  shl.b32   %r113, %r19, 12;\n"
    "  and.b32    %r107, %r113, 133169152;\n"
    "  mov.b32 %f67, %r107;\n"
    "  mov.b32 %f68, %r91;\n"
    "  mul.rn.f32 %f69, %f67, %f68;\n"
    "  setp.eq.s32   %p9, %r112, 127;\n"
    "  @%p9 bra   $L__BB0_17;\n"
    "  mov.b32 %r144, %f69;\n"
    "$L__BB0_17:\n"
    "  shl.b32   %r119, %r22, 24;\n"
    "  and.b32    %r120, %r119, -2147483648;\n"
    "  or.b32    %r115, %r144, %r120;\n"
    "  mov.b32 %f73, %r115;\n"
    "  mul.rn.f32 %f74, %f73, %f9;\n"
    "  shr.u32   %r25, %r19, 16;\n"
    "  and.b32    %r121, %r25, 127;\n"
    "  shl.b32   %r122, %r19, 4;\n"
    "  and.b32    %r116, %r122, 133169152;\n"
    "  mov.b32 %f77, %r116;\n"
    "  mov.u32   %r117, 2071986176;\n"
    "  mov.b32 %f78, %r117;\n"
    "  mul.rn.f32 %f79, %f77, %f78;\n"
    "  setp.eq.s32   %p10, %r121, 127;\n"
    "  mov.u32   %r146, 2143289344;\n"
    "  mov.u32   %r145, %r146;\n"
    "  @%p10 bra   $L__BB0_19;\n"
    "  mov.b32 %r145, %f79;\n"
    "$L__BB0_19:\n"
    "  shl.b32   %r128, %r25, 24;\n"
    "  and.b32    %r129, %r128, -2147483648;\n"
    "  or.b32    %r124, %r145, %r129;\n"
    "  mov.b32 %f83, %r124;\n"
    "  mul.rn.f32 %f84, %f83, %f9;\n"
    "  shr.u32   %r28, %r19, 24;\n"
    "  and.b32    %r130, %r28, 127;\n"
    "  shr.u32   %r131, %r19, 4;\n"
    "  and.b32    %r125, %r131, 133169152;\n"
    "  mov.b32 %f87, %r125;\n"
    "  mov.b32 %f88, %r117;\n"
    "  mul.rn.f32 %f89, %f87, %f88;\n"
    "  setp.eq.s32   %p11, %r130, 127;\n"
    "  @%p11 bra   $L__BB0_21;\n"
    "  mov.b32 %r146, %f89;\n"
    "$L__BB0_21:\n"
    "  shl.b32   %r134, %r28, 24;\n"
    "  and.b32    %r135, %r134, -2147483648;\n"
    "  or.b32    %r133, %r146, %r135;\n"
    "  mov.b32 %f93, %r133;\n"
    "  mul.rn.f32 %f94, %f93, %f9;\n"
    "  shl.b64   %rd21, %rd3, 3;\n"
    "  add.s64   %rd22, %rd1, %rd21;\n"
    "  cvt.rn.bf16.f32 %rs4, %f94;\n"
    "  cvt.rn.bf16.f32 %rs3, %f84;\n"
    "  cvt.rn.bf16.f32 %rs2, %f74;\n"
    "  cvt.rn.bf16.f32 %rs1, %f64;\n"
    "  st.global.v4.u16   [%rd22], {%rs1, %rs2, %rs3, %rs4};\n"
    "  cvt.u32.u64   %r136, %rd3;\n"
    "  add.s32   %r137, %r136, %r2;\n"
    "  setp.lt.u32   %p12, %r137, %r1;\n"
    "  @%p12 bra   $L__BB0_13;\n"
    "$L__BB0_22:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry ds_fp8_to_w4(\n"
    "  .param .u64 ds_fp8_to_w4_param_0,\n"
    "  .param .u64 ds_fp8_to_w4_param_1,\n"
    "  .param .u64 ds_fp8_to_w4_param_2,\n"
    "  .param .u64 ds_fp8_to_w4_param_3,\n"
    "  .param .u32 ds_fp8_to_w4_param_4,\n"
    "  .param .u32 ds_fp8_to_w4_param_5,\n"
    "  .param .u32 ds_fp8_to_w4_param_6,\n"
    "  .param .u32 ds_fp8_to_w4_param_7,\n"
    "  .param .u32 ds_fp8_to_w4_param_8,\n"
    "  .param .u64 ds_fp8_to_w4_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<17>;\n"
    "  .reg .f32   %f<167>;\n"
    "  .reg .b32   %r<130>;\n"
    "  .reg .b64   %rd<54>;\n"
    "  ld.param.u64   %rd8, [ds_fp8_to_w4_param_0];\n"
    "  ld.param.u64   %rd9, [ds_fp8_to_w4_param_1];\n"
    "  ld.param.u64   %rd10, [ds_fp8_to_w4_param_2];\n"
    "  ld.param.u64   %rd11, [ds_fp8_to_w4_param_3];\n"
    "  ld.param.u32   %r26, [ds_fp8_to_w4_param_4];\n"
    "  ld.param.u32   %r19, [ds_fp8_to_w4_param_5];\n"
    "  ld.param.u32   %r20, [ds_fp8_to_w4_param_6];\n"
    "  ld.param.u32   %r21, [ds_fp8_to_w4_param_7];\n"
    "  ld.param.u32   %r22, [ds_fp8_to_w4_param_8];\n"
    "  ld.param.u64   %rd12, [ds_fp8_to_w4_param_9];\n"
    "  mov.u32 %r23, %tid.x;\n"
    "  and.b32    %r2, %r23, 31;\n"
    "  mov.u32 %r24, %ctaid.x;\n"
    "  mul.wide.u32   %rd13, %r24, 256;\n"
    "  mov.u32 %r25, %tid.x;\n"
    "  cvt.u64.u32   %rd14, %r25;\n"
    "  add.s64   %rd15, %rd13, %rd14;\n"
    "  shr.u64   %rd1, %rd15, 5;\n"
    "  shr.u32   %r27, %r19, 7;\n"
    "  cvt.u64.u32   %rd2, %r27;\n"
    "  mul.wide.u32   %rd16, %r27, %r26;\n"
    "  setp.ge.u64   %p1, %rd1, %rd16;\n"
    "  @%p1 bra   $L__BB1_27;\n"
    "  and.b64    %rd17, %rd1, 576460748008456192;\n"
    "  setp.eq.s64   %p2, %rd17, 0;\n"
    "  @%p2 bra   $L__BB1_3;\n"
    "  div.u64   %rd53, %rd1, %rd2;\n"
    "  bra.uni   $L__BB1_4;\n"
    "$L__BB1_3:\n"
    "  cvt.u32.u64   %r28, %rd2;\n"
    "  cvt.u32.u64   %r29, %rd1;\n"
    "  div.u32   %r30, %r29, %r28;\n"
    "  cvt.u64.u32   %rd53, %r30;\n"
    "$L__BB1_4:\n"
    "  and.b64    %rd18, %rd53, 4294967295;\n"
    "  mul.lo.s64   %rd19, %rd18, %rd2;\n"
    "  sub.s64   %rd20, %rd1, %rd19;\n"
    "  cvt.u64.u32   %rd21, %r19;\n"
    "  mul.lo.s64   %rd22, %rd18, %rd21;\n"
    "  and.b64    %rd6, %rd20, 4294967295;\n"
    "  shl.b64   %rd23, %rd20, 7;\n"
    "  and.b64    %rd24, %rd23, 549755813760;\n"
    "  add.s64   %rd25, %rd24, %rd22;\n"
    "  shr.u64   %rd26, %rd25, 2;\n"
    "  cvt.u64.u32   %rd27, %r2;\n"
    "  add.s64   %rd28, %rd26, %rd27;\n"
    "  cvta.to.global.u64   %rd29, %rd8;\n"
    "  shl.b64   %rd30, %rd28, 2;\n"
    "  add.s64   %rd31, %rd29, %rd30;\n"
    "  cvt.u32.u64   %r3, %rd53;\n"
    "  add.s32   %r34, %r3, %r20;\n"
    "  shr.u32   %r35, %r34, 7;\n"
    "  mul.wide.u32   %rd32, %r35, %r21;\n"
    "  add.s64   %rd33, %rd32, %rd6;\n"
    "  cvta.to.global.u64   %rd34, %rd9;\n"
    "  shl.b64   %rd35, %rd33, 2;\n"
    "  add.s64   %rd36, %rd34, %rd35;\n"
    "  ld.global.nc.f32   %f1, [%rd36];\n"
    "  ld.global.nc.u32   %r4, [%rd31];\n"
    "  and.b32    %r36, %r4, 127;\n"
    "  shl.b32   %r37, %r4, 20;\n"
    "  and.b32    %r31, %r37, 133169152;\n"
    "  mov.b32 %f25, %r31;\n"
    "  mov.u32   %r32, 2071986176;\n"
    "  mov.b32 %f26, %r32;\n"
    "  mul.rn.f32 %f27, %f25, %f26;\n"
    "  setp.eq.s32   %p3, %r36, 127;\n"
    "  mov.u32   %r127, 2143289344;\n"
    "  mov.u32   %r126, %r127;\n"
    "  @%p3 bra   $L__BB1_6;\n"
    "  mov.b32 %r126, %f27;\n"
    "$L__BB1_6:\n"
    "  shl.b32   %r43, %r4, 24;\n"
    "  and.b32    %r44, %r43, -2147483648;\n"
    "  or.b32    %r39, %r126, %r44;\n"
    "  mov.b32 %f31, %r39;\n"
    "  mul.rn.f32 %f32, %f31, %f1;\n"
    "  abs.f32 %f35, %f32;\n"
    "  mov.f32   %f38, 0f00000000;\n"
    "  max.NaN.f32 %f37, %f38, %f35;\n"
    "  shr.u32   %r45, %r4, 8;\n"
    "  and.b32    %r46, %r45, 127;\n"
    "  shl.b32   %r47, %r4, 12;\n"
    "  and.b32    %r40, %r47, 133169152;\n"
    "  mov.b32 %f40, %r40;\n"
    "  mov.b32 %f41, %r32;\n"
    "  mul.rn.f32 %f42, %f40, %f41;\n"
    "  setp.eq.s32   %p4, %r46, 127;\n"
    "  @%p4 bra   $L__BB1_8;\n"
    "  mov.b32 %r127, %f42;\n"
    "$L__BB1_8:\n"
    "  shl.b32   %r53, %r4, 16;\n"
    "  and.b32    %r54, %r53, -2147483648;\n"
    "  or.b32    %r49, %r127, %r54;\n"
    "  mov.b32 %f46, %r49;\n"
    "  mul.rn.f32 %f47, %f46, %f1;\n"
    "  abs.f32 %f50, %f47;\n"
    "  max.NaN.f32 %f52, %f37, %f50;\n"
    "  shr.u32   %r9, %r4, 16;\n"
    "  and.b32    %r55, %r9, 127;\n"
    "  shl.b32   %r56, %r4, 4;\n"
    "  and.b32    %r50, %r56, 133169152;\n"
    "  mov.b32 %f55, %r50;\n"
    "  mov.u32   %r51, 2071986176;\n"
    "  mov.b32 %f56, %r51;\n"
    "  mul.rn.f32 %f57, %f55, %f56;\n"
    "  setp.eq.s32   %p5, %r55, 127;\n"
    "  mov.u32   %r129, 2143289344;\n"
    "  mov.u32   %r128, %r129;\n"
    "  @%p5 bra   $L__BB1_10;\n"
    "  mov.b32 %r128, %f57;\n"
    "$L__BB1_10:\n"
    "  shl.b32   %r62, %r9, 24;\n"
    "  and.b32    %r63, %r62, -2147483648;\n"
    "  or.b32    %r58, %r128, %r63;\n"
    "  mov.b32 %f61, %r58;\n"
    "  mul.rn.f32 %f62, %f61, %f1;\n"
    "  abs.f32 %f65, %f62;\n"
    "  max.NaN.f32 %f67, %f52, %f65;\n"
    "  shr.u32   %r12, %r4, 24;\n"
    "  and.b32    %r64, %r12, 127;\n"
    "  shr.u32   %r65, %r4, 4;\n"
    "  and.b32    %r59, %r65, 133169152;\n"
    "  mov.b32 %f70, %r59;\n"
    "  mov.b32 %f71, %r51;\n"
    "  mul.rn.f32 %f72, %f70, %f71;\n"
    "  setp.eq.s32   %p6, %r64, 127;\n"
    "  @%p6 bra   $L__BB1_12;\n"
    "  mov.b32 %r129, %f72;\n"
    "$L__BB1_12:\n"
    "  shl.b32   %r93, %r12, 24;\n"
    "  and.b32    %r94, %r93, -2147483648;\n"
    "  or.b32    %r67, %r129, %r94;\n"
    "  mov.b32 %f76, %r67;\n"
    "  mul.rn.f32 %f77, %f76, %f1;\n"
    "  abs.f32 %f80, %f77;\n"
    "  max.NaN.f32 %f82, %f67, %f80;\n"
    "  mov.b32 %r68, %f82;\n"
    "  mov.u32   %r71, 16;\n"
    "  shfl.sync.bfly.b32 %r69, %r68, %r71, 31, -1;\n"
    "  mov.b32 %f86, %r69;\n"
    "  max.NaN.f32 %f87, %f82, %f86;\n"
    "  mov.b32 %r73, %f87;\n"
    "  mov.u32   %r76, 8;\n"
    "  shfl.sync.bfly.b32 %r74, %r73, %r76, 31, -1;\n"
    "  mov.b32 %f91, %r74;\n"
    "  max.NaN.f32 %f92, %f87, %f91;\n"
    "  mov.b32 %r78, %f92;\n"
    "  mov.u32   %r81, 4;\n"
    "  shfl.sync.bfly.b32 %r79, %r78, %r81, 31, -1;\n"
    "  mov.b32 %f96, %r79;\n"
    "  max.NaN.f32 %f97, %f92, %f96;\n"
    "  mov.b32 %r83, %f97;\n"
    "  mov.u32   %r86, 2;\n"
    "  shfl.sync.bfly.b32 %r84, %r83, %r86, 31, -1;\n"
    "  mov.b32 %f101, %r84;\n"
    "  max.NaN.f32 %f102, %f97, %f101;\n"
    "  mov.b32 %r88, %f102;\n"
    "  mov.u32   %r91, 1;\n"
    "  shfl.sync.bfly.b32 %r89, %r88, %r91, 31, -1;\n"
    "  mov.b32 %f106, %r89;\n"
    "  max.NaN.f32 %f107, %f102, %f106;\n"
    "  setp.gtu.f32   %p7, %f107, 0f7F7FFFFF;\n"
    "  mov.f32   %f163, 0f00000000;\n"
    "  mov.f32   %f162, %f163;\n"
    "  @%p7 bra   $L__BB1_14;\n"
    "  mov.f32   %f113, 0f40E00000;\n"
    "  div.rn.f32 %f162, %f107, %f113;\n"
    "$L__BB1_14:\n"
    "  shl.b32   %r15, %r2, 2;\n"
    "  setp.leu.f32   %p8, %f162, 0f00000000;\n"
    "  @%p8 bra   $L__BB1_16;\n"
    "  div.rn.f32 %f115, %f32, %f162;\n"
    "  cvt.rni.f32.f32 %f163, %f115;\n"
    "$L__BB1_16:\n"
    "  mov.f32   %f122, 0fC1000000;\n"
    "  max.f32 %f120, %f163, %f122;\n"
    "  mov.f32   %f125, 0f40E00000;\n"
    "  min.f32 %f123, %f120, %f125;\n"
    "  mov.f32   %f165, 0f00000000;\n"
    "  mov.f32   %f164, %f165;\n"
    "  @%p8 bra   $L__BB1_18;\n"
    "  div.rn.f32 %f127, %f47, %f162;\n"
    "  cvt.rni.f32.f32 %f164, %f127;\n"
    "$L__BB1_18:\n"
    "  max.f32 %f132, %f164, %f122;\n"
    "  min.f32 %f135, %f132, %f125;\n"
    "  cvt.rzi.s32.f32   %r95, %f135;\n"
    "  add.s32   %r96, %r95, 8;\n"
    "  shl.b32   %r97, %r15, 2;\n"
    "  add.s32   %r98, %r97, 4;\n"
    "  and.b32    %r99, %r98, 20;\n"
    "  shl.b32   %r100, %r96, %r99;\n"
    "  and.b32    %r101, %r97, 16;\n"
    "  cvt.rzi.s32.f32   %r102, %f123;\n"
    "  add.s32   %r103, %r102, 8;\n"
    "  shl.b32   %r104, %r103, %r101;\n"
    "  or.b32    %r16, %r100, %r104;\n"
    "  @%p8 bra   $L__BB1_20;\n"
    "  div.rn.f32 %f139, %f62, %f162;\n"
    "  cvt.rni.f32.f32 %f165, %f139;\n"
    "$L__BB1_20:\n"
    "  mov.f32   %f146, 0fC1000000;\n"
    "  max.f32 %f144, %f165, %f146;\n"
    "  mov.f32   %f149, 0f40E00000;\n"
    "  min.f32 %f147, %f144, %f149;\n"
    "  cvt.rzi.s32.f32   %r105, %f147;\n"
    "  add.s32   %r106, %r105, 8;\n"
    "  add.s32   %r108, %r97, 8;\n"
    "  and.b32    %r109, %r108, 24;\n"
    "  shl.b32   %r110, %r106, %r109;\n"
    "  or.b32    %r17, %r110, %r16;\n"
    "  mov.f32   %f166, 0f00000000;\n"
    "  @%p8 bra   $L__BB1_22;\n"
    "  div.rn.f32 %f151, %f77, %f162;\n"
    "  cvt.rni.f32.f32 %f166, %f151;\n"
    "$L__BB1_22:\n"
    "  max.f32 %f156, %f166, %f146;\n"
    "  min.f32 %f159, %f156, %f149;\n"
    "  cvt.rzi.s32.f32   %r114, %f159;\n"
    "  add.s32   %r115, %r114, 8;\n"
    "  add.s32   %r117, %r97, 12;\n"
    "  and.b32    %r118, %r117, 28;\n"
    "  shl.b32   %r119, %r115, %r118;\n"
    "  or.b32    %r112, %r119, %r17;\n"
    "  mov.u32   %r113, 1;\n"
    "  shfl.sync.bfly.b32 %r111, %r112, %r113, 31, -1;\n"
    "  or.b32    %r18, %r111, %r112;\n"
    "  add.s32   %r120, %r3, %r22;\n"
    "  cvt.u64.u32   %rd7, %r120;\n"
    "  and.b32    %r121, %r23, 1;\n"
    "  setp.eq.b32   %p12, %r121, 1;\n"
    "  mov.pred   %p13, 0;\n"
    "  xor.pred    %p14, %p12, %p13;\n"
    "  @%p14 bra   $L__BB1_24;\n"
    "  shr.u32   %r122, %r19, 3;\n"
    "  cvt.u64.u32   %rd37, %r122;\n"
    "  mul.lo.s64   %rd38, %rd7, %rd37;\n"
    "  shr.u32   %r123, %r2, 1;\n"
    "  cvt.u64.u32   %rd39, %r123;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  shl.b64   %rd41, %rd6, 4;\n"
    "  add.s64   %rd42, %rd40, %rd41;\n"
    "  cvta.to.global.u64   %rd43, %rd10;\n"
    "  shl.b64   %rd44, %rd42, 2;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  st.global.u32   [%rd45], %r18;\n"
    "$L__BB1_24:\n"
    "  setp.ne.s32   %p15, %r2, 0;\n"
    "  @%p15 bra   $L__BB1_27;\n"
    "  setp.le.f32   %p16, %f107, 0f7F7FFFFF;\n"
    "  mul.lo.s64   %rd47, %rd7, %rd2;\n"
    "  add.s64   %rd48, %rd47, %rd6;\n"
    "  cvta.to.global.u64   %rd49, %rd11;\n"
    "  shl.b64   %rd50, %rd48, 2;\n"
    "  add.s64   %rd51, %rd49, %rd50;\n"
    "  st.global.f32   [%rd51], %f162;\n"
    "  @%p16 bra   $L__BB1_27;\n"
    "  mov.u32   %r125, 1;\n"
    "  red.global.or.b32 [%rd12], %r125;\n"
    "$L__BB1_27:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry kimi_route(\n"
    "  .param .u64 kimi_route_param_0,\n"
    "  .param .u64 kimi_route_param_1,\n"
    "  .param .u64 kimi_route_param_2,\n"
    "  .param .u64 kimi_route_param_3,\n"
    "  .param .u32 kimi_route_param_4,\n"
    "  .param .u32 kimi_route_param_5,\n"
    "  .param .u32 kimi_route_param_6,\n"
    "  .param .u32 kimi_route_param_7,\n"
    "  .param .u32 kimi_route_param_8,\n"
    "  .param .f32 kimi_route_param_9\n"
    ")\n"
    ".maxntid 512, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<119>;\n"
    "  .reg .f32   %f<119>;\n"
    "  .reg .b32   %r<230>;\n"
    "  .reg .b64   %rd<22>;\n"
    "  .shared .align 4 .b8 _ZZ10kimi_routeE2ss[2048];\n"
    "  .shared .align 4 .b8 _ZZ10kimi_routeE2cc[2048];\n"
    "  .shared .align 4 .b8 _ZZ10kimi_routeE2gs[256];\n"
    "  .shared .align 4 .b8 _ZZ10kimi_routeE2ws[64];\n"
    "  .shared .align 4 .b8 _ZZ10kimi_routeE2is[64];\n"
    "  .shared .align 4 .b8 _ZZ10kimi_routeE4gsel[256];\n"
    "  ld.param.u64   %rd1, [kimi_route_param_0];\n"
    "  ld.param.u64   %rd2, [kimi_route_param_1];\n"
    "  ld.param.u64   %rd3, [kimi_route_param_2];\n"
    "  ld.param.u64   %rd4, [kimi_route_param_3];\n"
    "  ld.param.u32   %r81, [kimi_route_param_4];\n"
    "  ld.param.u32   %r82, [kimi_route_param_5];\n"
    "  ld.param.u32   %r83, [kimi_route_param_6];\n"
    "  ld.param.u32   %r84, [kimi_route_param_7];\n"
    "  ld.param.u32   %r85, [kimi_route_param_8];\n"
    "  ld.param.f32   %f49, [kimi_route_param_9];\n"
    "  mov.u32 %r86, %ctaid.x;\n"
    "  mov.u32 %r87, %tid.x;\n"
    "  div.u32   %r3, %r81, %r82;\n"
    "  setp.ge.u32   %p23, %r87, %r81;\n"
    "  mov.f32   %f99, 0f80000000;\n"
    "  @%p23 bra   $L__BB2_2;\n"
    "  cvta.to.global.u64   %rd5, %rd1;\n"
    "  mul.wide.u32   %rd6, %r86, %r81;\n"
    "  cvt.u64.u32   %rd7, %r87;\n"
    "  add.s64   %rd8, %rd6, %rd7;\n"
    "  shl.b64   %rd9, %rd8, 2;\n"
    "  add.s64   %rd10, %rd5, %rd9;\n"
    "  ld.global.nc.f32   %f51, [%rd10];\n"
    "  mul.f32   %f99, %f51, 0fBFB8AA3B;\n"
    "$L__BB2_2:\n"
    "  ex2.approx.f32 %f52, %f99;\n"
    "  add.f32   %f56, %f52, 0f3F800000;\n"
    "  mov.f32   %f55, 0f3F800000;\n"
    "  div.rn.f32 %f54, %f55, %f56;\n"
    "  setp.num.f32   %p24, %f54, %f54;\n"
    "  setp.lt.u32   %p25, %r87, %r81;\n"
    "  and.pred    %p1, %p25, %p24;\n"
    "  @%p1 bra   $L__BB2_4;\n"
    "  bra.uni   $L__BB2_3;\n"
    "$L__BB2_4:\n"
    "  cvta.to.global.u64   %rd11, %rd2;\n"
    "  mul.wide.u32   %rd12, %r87, 4;\n"
    "  add.s64   %rd13, %rd11, %rd12;\n"
    "  ld.global.nc.f32   %f58, [%rd13];\n"
    "  add.f32   %f101, %f54, %f58;\n"
    "  bra.uni   $L__BB2_5;\n"
    "$L__BB2_3:\n"
    "  mov.u32   %r88, -8388608;\n"
    "  mov.b32 %f101, %r88;\n"
    "$L__BB2_5:\n"
    "  shl.b32   %r89, %r87, 2;\n"
    "  mov.u32   %r90, _ZZ10kimi_routeE2ss;\n"
    "  add.s32   %r91, %r90, %r89;\n"
    "  selp.f32   %f59, %f54, 0f00000000, %p1;\n"
    "  st.shared.f32   [%r91], %f59;\n"
    "  setp.num.f32   %p26, %f101, %f101;\n"
    "  @%p26 bra   $L__BB2_7;\n"
    "  mov.u32   %r92, -8388608;\n"
    "  mov.b32 %f101, %r92;\n"
    "$L__BB2_7:\n"
    "  mov.u32   %r94, _ZZ10kimi_routeE2cc;\n"
    "  add.s32   %r95, %r94, %r89;\n"
    "  st.shared.f32   [%r95], %f101;\n"
    "  mov.u32   %r96, _ZZ10kimi_routeE2ws;\n"
    "  add.s32   %r4, %r96, %r89;\n"
    "  mov.u32   %r97, _ZZ10kimi_routeE2is;\n"
    "  add.s32   %r5, %r97, %r89;\n"
    "  setp.gt.u32   %p27, %r87, 15;\n"
    "  @%p27 bra   $L__BB2_9;\n"
    "  mov.u32   %r98, 0;\n"
    "  st.shared.u32   [%r4], %r98;\n"
    "  st.shared.u32   [%r5], %r98;\n"
    "$L__BB2_9:\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p29, %r87, %r82;\n"
    "  mov.pred   %p108, 0;\n"
    "  @%p29 bra   $L__BB2_18;\n"
    "  mov.u32   %r100, -8388608;\n"
    "  mov.b32 %f104, %r100;\n"
    "  mov.b32 %f111, %r100;\n"
    "  setp.gt.u32   %p30, %r82, %r81;\n"
    "  @%p30 bra   $L__BB2_17;\n"
    "  mul.lo.s32   %r6, %r3, %r87;\n"
    "  max.u32   %r7, %r3, 1;\n"
    "  add.s32   %r102, %r7, -1;\n"
    "  and.b32    %r202, %r7, 3;\n"
    "  setp.lt.u32   %p31, %r102, 3;\n"
    "  mov.u32   %r200, 0;\n"
    "  @%p31 bra   $L__BB2_14;\n"
    "  sub.s32   %r199, %r7, %r202;\n"
    "  mov.u32   %r200, 0;\n"
    "$L__BB2_13:\n"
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
    "  @%p40 bra   $L__BB2_13;\n"
    "$L__BB2_14:\n"
    "  setp.eq.s32   %p41, %r202, 0;\n"
    "  @%p41 bra   $L__BB2_17;\n"
    "  mov.f32   %f109, %f104;\n"
    "$L__BB2_16:\n"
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
    "  @%p44 bra   $L__BB2_16;\n"
    "$L__BB2_17:\n"
    "  mov.u32   %r113, _ZZ10kimi_routeE2gs;\n"
    "  add.s32   %r114, %r113, %r89;\n"
    "  add.f32   %f80, %f104, %f111;\n"
    "  st.shared.f32   [%r114], %f80;\n"
    "  mov.pred   %p108, -1;\n"
    "$L__BB2_18:\n"
    "  bar.sync 0;\n"
    "  not.pred   %p46, %p108;\n"
    "  @%p46 bra   $L__BB2_37;\n"
    "  mov.u32   %r117, _ZZ10kimi_routeE2gs;\n"
    "  add.s32   %r118, %r117, %r89;\n"
    "  ld.shared.f32   %f25, [%r118];\n"
    "  mov.u32   %r213, 0;\n"
    "  setp.eq.s32   %p47, %r82, 0;\n"
    "  @%p47 bra   $L__BB2_36;\n"
    "  add.s32   %r122, %r82, -1;\n"
    "  setp.lt.u32   %p48, %r122, 3;\n"
    "  mov.u32   %r207, 0;\n"
    "  mov.u32   %r213, %r207;\n"
    "  @%p48 bra   $L__BB2_31;\n"
    "  and.b32    %r125, %r82, 3;\n"
    "  sub.s32   %r205, %r82, %r125;\n"
    "  mov.u32   %r207, 0;\n"
    "$L__BB2_22:\n"
    "  shl.b32   %r126, %r207, 2;\n"
    "  add.s32   %r23, %r117, %r126;\n"
    "  ld.shared.f32   %f26, [%r23];\n"
    "  setp.gt.f32   %p50, %f26, %f25;\n"
    "  mov.pred   %p110, -1;\n"
    "  mov.pred   %p109, %p110;\n"
    "  @%p50 bra   $L__BB2_24;\n"
    "  setp.eq.f32   %p51, %f26, %f25;\n"
    "  setp.lt.u32   %p52, %r207, %r87;\n"
    "  and.pred    %p109, %p52, %p51;\n"
    "$L__BB2_24:\n"
    "  selp.u32   %r128, 1, 0, %p109;\n"
    "  add.s32   %r24, %r213, %r128;\n"
    "  ld.shared.f32   %f27, [%r23+4];\n"
    "  setp.gt.f32   %p54, %f27, %f25;\n"
    "  @%p54 bra   $L__BB2_26;\n"
    "  setp.eq.f32   %p55, %f27, %f25;\n"
    "  add.s32   %r129, %r207, 1;\n"
    "  setp.lt.u32   %p56, %r129, %r87;\n"
    "  and.pred    %p110, %p56, %p55;\n"
    "$L__BB2_26:\n"
    "  selp.u32   %r130, 1, 0, %p110;\n"
    "  add.s32   %r25, %r24, %r130;\n"
    "  ld.shared.f32   %f28, [%r23+8];\n"
    "  setp.gt.f32   %p58, %f28, %f25;\n"
    "  mov.pred   %p112, -1;\n"
    "  mov.pred   %p111, %p112;\n"
    "  @%p58 bra   $L__BB2_28;\n"
    "  setp.eq.f32   %p59, %f28, %f25;\n"
    "  add.s32   %r131, %r207, 2;\n"
    "  setp.lt.u32   %p60, %r131, %r87;\n"
    "  and.pred    %p111, %p60, %p59;\n"
    "$L__BB2_28:\n"
    "  selp.u32   %r132, 1, 0, %p111;\n"
    "  add.s32   %r26, %r25, %r132;\n"
    "  ld.shared.f32   %f29, [%r23+12];\n"
    "  setp.gt.f32   %p62, %f29, %f25;\n"
    "  @%p62 bra   $L__BB2_30;\n"
    "  setp.eq.f32   %p63, %f29, %f25;\n"
    "  add.s32   %r133, %r207, 3;\n"
    "  setp.lt.u32   %p64, %r133, %r87;\n"
    "  and.pred    %p112, %p64, %p63;\n"
    "$L__BB2_30:\n"
    "  selp.u32   %r134, 1, 0, %p112;\n"
    "  add.s32   %r213, %r26, %r134;\n"
    "  add.s32   %r207, %r207, 4;\n"
    "  add.s32   %r205, %r205, -4;\n"
    "  setp.ne.s32   %p65, %r205, 0;\n"
    "  @%p65 bra   $L__BB2_22;\n"
    "$L__BB2_31:\n"
    "  and.b32    %r212, %r82, 3;\n"
    "  setp.eq.s32   %p66, %r212, 0;\n"
    "  @%p66 bra   $L__BB2_36;\n"
    "  shl.b32   %r136, %r207, 2;\n"
    "  add.s32   %r209, %r117, %r136;\n"
    "$L__BB2_33:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.shared.f32   %f30, [%r209];\n"
    "  setp.gt.f32   %p68, %f30, %f25;\n"
    "  mov.pred   %p113, -1;\n"
    "  @%p68 bra   $L__BB2_35;\n"
    "  setp.eq.f32   %p69, %f30, %f25;\n"
    "  setp.lt.u32   %p70, %r207, %r87;\n"
    "  and.pred    %p113, %p70, %p69;\n"
    "$L__BB2_35:\n"
    "  selp.u32   %r138, 1, 0, %p113;\n"
    "  add.s32   %r213, %r213, %r138;\n"
    "  add.s32   %r207, %r207, 1;\n"
    "  add.s32   %r209, %r209, 4;\n"
    "  add.s32   %r212, %r212, -1;\n"
    "  setp.ne.s32   %p71, %r212, 0;\n"
    "  @%p71 bra   $L__BB2_33;\n"
    "$L__BB2_36:\n"
    "  setp.lt.u32   %p72, %r213, %r83;\n"
    "  selp.u32   %r139, 1, 0, %p72;\n"
    "  mov.u32   %r141, _ZZ10kimi_routeE4gsel;\n"
    "  add.s32   %r142, %r141, %r89;\n"
    "  st.shared.u32   [%r142], %r139;\n"
    "$L__BB2_37:\n"
    "  bar.sync 0;\n"
    "  @%p23 bra   $L__BB2_40;\n"
    "  div.u32   %r143, %r87, %r3;\n"
    "  shl.b32   %r144, %r143, 2;\n"
    "  mov.u32   %r145, _ZZ10kimi_routeE4gsel;\n"
    "  add.s32   %r146, %r145, %r144;\n"
    "  ld.shared.u32   %r147, [%r146];\n"
    "  setp.eq.s32   %p74, %r147, 0;\n"
    "  @%p74 bra   $L__BB2_40;\n"
    "  ld.shared.f32   %f112, [%r95];\n"
    "  bra.uni   $L__BB2_41;\n"
    "$L__BB2_40:\n"
    "  mov.u32   %r151, -8388608;\n"
    "  mov.b32 %f112, %r151;\n"
    "$L__BB2_41:\n"
    "  bar.sync 0;\n"
    "  st.shared.f32   [%r95], %f112;\n"
    "  bar.sync 0;\n"
    "  mov.u32   %r152, -8388608;\n"
    "  mov.b32 %f82, %r152;\n"
    "  setp.eq.f32   %p75, %f112, %f82;\n"
    "  @%p75 bra   $L__BB2_61;\n"
    "  setp.eq.s32   %p76, %r81, 0;\n"
    "  mov.u32   %r224, 0;\n"
    "  @%p76 bra   $L__BB2_59;\n"
    "  add.s32   %r160, %r81, -1;\n"
    "  and.b32    %r223, %r81, 3;\n"
    "  setp.lt.u32   %p77, %r160, 3;\n"
    "  mov.u32   %r218, 0;\n"
    "  mov.u32   %r224, %r218;\n"
    "  @%p77 bra   $L__BB2_54;\n"
    "  sub.s32   %r216, %r81, %r223;\n"
    "  mov.u32   %r218, 0;\n"
    "$L__BB2_45:\n"
    "  shl.b32   %r163, %r218, 2;\n"
    "  add.s32   %r49, %r94, %r163;\n"
    "  ld.shared.f32   %f34, [%r49];\n"
    "  setp.gt.f32   %p79, %f34, %f112;\n"
    "  mov.pred   %p115, -1;\n"
    "  mov.pred   %p114, %p115;\n"
    "  @%p79 bra   $L__BB2_47;\n"
    "  setp.eq.f32   %p80, %f34, %f112;\n"
    "  setp.lt.u32   %p81, %r218, %r87;\n"
    "  and.pred    %p114, %p81, %p80;\n"
    "$L__BB2_47:\n"
    "  selp.u32   %r165, 1, 0, %p114;\n"
    "  add.s32   %r50, %r224, %r165;\n"
    "  ld.shared.f32   %f35, [%r49+4];\n"
    "  setp.gt.f32   %p83, %f35, %f112;\n"
    "  @%p83 bra   $L__BB2_49;\n"
    "  setp.eq.f32   %p84, %f35, %f112;\n"
    "  add.s32   %r166, %r218, 1;\n"
    "  setp.lt.u32   %p85, %r166, %r87;\n"
    "  and.pred    %p115, %p85, %p84;\n"
    "$L__BB2_49:\n"
    "  selp.u32   %r167, 1, 0, %p115;\n"
    "  add.s32   %r51, %r50, %r167;\n"
    "  ld.shared.f32   %f36, [%r49+8];\n"
    "  setp.gt.f32   %p87, %f36, %f112;\n"
    "  mov.pred   %p117, -1;\n"
    "  mov.pred   %p116, %p117;\n"
    "  @%p87 bra   $L__BB2_51;\n"
    "  setp.eq.f32   %p88, %f36, %f112;\n"
    "  add.s32   %r168, %r218, 2;\n"
    "  setp.lt.u32   %p89, %r168, %r87;\n"
    "  and.pred    %p116, %p89, %p88;\n"
    "$L__BB2_51:\n"
    "  selp.u32   %r169, 1, 0, %p116;\n"
    "  add.s32   %r52, %r51, %r169;\n"
    "  ld.shared.f32   %f37, [%r49+12];\n"
    "  setp.gt.f32   %p91, %f37, %f112;\n"
    "  @%p91 bra   $L__BB2_53;\n"
    "  setp.eq.f32   %p92, %f37, %f112;\n"
    "  add.s32   %r170, %r218, 3;\n"
    "  setp.lt.u32   %p93, %r170, %r87;\n"
    "  and.pred    %p117, %p93, %p92;\n"
    "$L__BB2_53:\n"
    "  selp.u32   %r171, 1, 0, %p117;\n"
    "  add.s32   %r224, %r52, %r171;\n"
    "  add.s32   %r218, %r218, 4;\n"
    "  add.s32   %r216, %r216, -4;\n"
    "  setp.ne.s32   %p94, %r216, 0;\n"
    "  @%p94 bra   $L__BB2_45;\n"
    "$L__BB2_54:\n"
    "  setp.eq.s32   %p95, %r223, 0;\n"
    "  @%p95 bra   $L__BB2_59;\n"
    "  shl.b32   %r172, %r218, 2;\n"
    "  add.s32   %r220, %r94, %r172;\n"
    "$L__BB2_56:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.shared.f32   %f38, [%r220];\n"
    "  setp.gt.f32   %p97, %f38, %f112;\n"
    "  mov.pred   %p118, -1;\n"
    "  @%p97 bra   $L__BB2_58;\n"
    "  setp.eq.f32   %p98, %f38, %f112;\n"
    "  setp.lt.u32   %p99, %r218, %r87;\n"
    "  and.pred    %p118, %p99, %p98;\n"
    "$L__BB2_58:\n"
    "  selp.u32   %r174, 1, 0, %p118;\n"
    "  add.s32   %r224, %r224, %r174;\n"
    "  add.s32   %r218, %r218, 1;\n"
    "  add.s32   %r220, %r220, 4;\n"
    "  add.s32   %r223, %r223, -1;\n"
    "  setp.ne.s32   %p100, %r223, 0;\n"
    "  @%p100 bra   $L__BB2_56;\n"
    "$L__BB2_59:\n"
    "  setp.ge.u32   %p101, %r224, %r84;\n"
    "  @%p101 bra   $L__BB2_61;\n"
    "  shl.b32   %r175, %r224, 2;\n"
    "  add.s32   %r177, %r97, %r175;\n"
    "  st.shared.u32   [%r177], %r87;\n"
    "  ld.shared.f32   %f83, [%r91];\n"
    "  add.s32   %r182, %r96, %r175;\n"
    "  st.shared.f32   [%r182], %f83;\n"
    "$L__BB2_61:\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p102, %r87, %r84;\n"
    "  @%p102 bra   $L__BB2_71;\n"
    "  add.s32   %r184, %r84, -1;\n"
    "  and.b32    %r229, %r84, 3;\n"
    "  setp.lt.u32   %p103, %r184, 3;\n"
    "  mov.f32   %f117, 0f00000000;\n"
    "  mov.u32   %r227, 0;\n"
    "  @%p103 bra   $L__BB2_65;\n"
    "  sub.s32   %r226, %r84, %r229;\n"
    "  mov.f32   %f117, 0f00000000;\n"
    "  mov.u32   %r227, 0;\n"
    "$L__BB2_64:\n"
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
    "  @%p104 bra   $L__BB2_64;\n"
    "$L__BB2_65:\n"
    "  setp.eq.s32   %p105, %r229, 0;\n"
    "  @%p105 bra   $L__BB2_68;\n"
    "  shl.b32   %r189, %r227, 2;\n"
    "  add.s32   %r228, %r96, %r189;\n"
    "$L__BB2_67:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.shared.f32   %f94, [%r228];\n"
    "  add.f32   %f117, %f117, %f94;\n"
    "  add.s32   %r228, %r228, 4;\n"
    "  add.s32   %r229, %r229, -1;\n"
    "  setp.ne.s32   %p106, %r229, 0;\n"
    "  @%p106 bra   $L__BB2_67;\n"
    "$L__BB2_68:\n"
    "  ld.shared.f32   %f118, [%r4];\n"
    "  setp.eq.s32   %p107, %r85, 0;\n"
    "  @%p107 bra   $L__BB2_70;\n"
    "  add.f32   %f97, %f117, 0f1E3CE508;\n"
    "  div.rn.f32 %f118, %f118, %f97;\n"
    "$L__BB2_70:\n"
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
    "$L__BB2_71:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry kimi_moe_group(\n"
    "  .param .u64 kimi_moe_group_param_0,\n"
    "  .param .u64 kimi_moe_group_param_1,\n"
    "  .param .u64 kimi_moe_group_param_2,\n"
    "  .param .u32 kimi_moe_group_param_3,\n"
    "  .param .u32 kimi_moe_group_param_4,\n"
    "  .param .u32 kimi_moe_group_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<21>;\n"
    "  .reg .b32   %r<116>;\n"
    "  .reg .b64   %rd<24>;\n"
    "  .shared .align 4 .b8 _ZZ14kimi_moe_groupE3cnt[2048];\n"
    "  .shared .align 4 .b8 _ZZ14kimi_moe_groupE3pos[2048];\n"
    "  .shared .align 4 .b8 _ZZ14kimi_moe_groupE4wsum[32];\n"
    "  ld.param.u64   %rd5, [kimi_moe_group_param_0];\n"
    "  ld.param.u64   %rd3, [kimi_moe_group_param_1];\n"
    "  ld.param.u64   %rd4, [kimi_moe_group_param_2];\n"
    "  ld.param.u32   %r39, [kimi_moe_group_param_3];\n"
    "  ld.param.u32   %r37, [kimi_moe_group_param_4];\n"
    "  ld.param.u32   %r40, [kimi_moe_group_param_5];\n"
    "  cvta.to.global.u64   %rd1, %rd5;\n"
    "  mov.u32 %r115, %tid.x;\n"
    "  shr.u32   %r2, %r115, 5;\n"
    "  shl.b32   %r41, %r115, 3;\n"
    "  mov.u32   %r42, _ZZ14kimi_moe_groupE3cnt;\n"
    "  add.s32   %r43, %r42, %r41;\n"
    "  mov.u32   %r44, 0;\n"
    "  st.shared.u32   [%r43], %r44;\n"
    "  st.shared.u32   [%r43+4], %r44;\n"
    "  bar.sync 0;\n"
    "  mul.lo.s32   %r3, %r40, %r39;\n"
    "  setp.ge.u32   %p1, %r115, %r3;\n"
    "  @%p1 bra   $L__BB3_5;\n"
    "  mov.u32   %r103, %r115;\n"
    "$L__BB3_2:\n"
    "  mul.wide.u32   %rd6, %r103, 4;\n"
    "  add.s64   %rd7, %rd1, %rd6;\n"
    "  ld.global.nc.u32   %r5, [%rd7];\n"
    "  setp.ge.u32   %p2, %r5, %r37;\n"
    "  @%p2 bra   $L__BB3_4;\n"
    "  mul.wide.u32   %rd9, %r5, 4;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r42;\n"
    "    cvta.shared.u64   %rd10, %tmp; }\n"
    "  add.s64   %rd8, %rd10, %rd9;\n"
    "  mov.u32   %r46, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd8; atom.shared.add.u32 %r45, [sa], %r46; }\n"
    "$L__BB3_4:\n"
    "  add.s32   %r103, %r103, 256;\n"
    "  setp.lt.u32   %p3, %r103, %r3;\n"
    "  @%p3 bra   $L__BB3_2;\n"
    "$L__BB3_5:\n"
    "  bar.sync 0;\n"
    "  mov.u32   %r50, 1;\n"
    "  mov.u32   %r53, 2;\n"
    "  mov.u32   %r56, 4;\n"
    "  ld.shared.u32   %r66, [%r43+4];\n"
    "  ld.shared.u32   %r7, [%r43];\n"
    "  add.s32   %r49, %r66, %r7;\n"
    "  shfl.sync.up.b32 %r48, %r49, %r50, 0, -1;\n"
    "  and.b32    %r67, %r115, 31;\n"
    "  setp.eq.s32   %p4, %r67, 0;\n"
    "  selp.b32   %r68, 0, %r48, %p4;\n"
    "  add.s32   %r52, %r68, %r49;\n"
    "  shfl.sync.up.b32 %r51, %r52, %r53, 0, -1;\n"
    "  setp.lt.u32   %p5, %r67, 2;\n"
    "  selp.b32   %r69, 0, %r51, %p5;\n"
    "  add.s32   %r55, %r69, %r52;\n"
    "  shfl.sync.up.b32 %r54, %r55, %r56, 0, -1;\n"
    "  setp.lt.u32   %p6, %r67, 4;\n"
    "  selp.b32   %r70, 0, %r54, %p6;\n"
    "  add.s32   %r58, %r70, %r55;\n"
    "  mov.u32   %r59, 8;\n"
    "  shfl.sync.up.b32 %r57, %r58, %r59, 0, -1;\n"
    "  setp.lt.u32   %p7, %r67, 8;\n"
    "  selp.b32   %r71, 0, %r57, %p7;\n"
    "  add.s32   %r61, %r71, %r58;\n"
    "  mov.u32   %r62, 16;\n"
    "  shfl.sync.up.b32 %r60, %r61, %r62, 0, -1;\n"
    "  setp.lt.u32   %p8, %r67, 16;\n"
    "  selp.b32   %r72, 0, %r60, %p8;\n"
    "  add.s32   %r9, %r72, %r61;\n"
    "  setp.ne.s32   %p9, %r67, 31;\n"
    "  @%p9 bra   $L__BB3_7;\n"
    "  shl.b32   %r73, %r2, 2;\n"
    "  mov.u32   %r74, _ZZ14kimi_moe_groupE4wsum;\n"
    "  add.s32   %r75, %r74, %r73;\n"
    "  st.shared.u32   [%r75], %r9;\n"
    "$L__BB3_7:\n"
    "  bar.sync 0;\n"
    "  setp.eq.s32   %p10, %r2, 0;\n"
    "  mov.u32   %r114, 0;\n"
    "  @%p10 bra   $L__BB3_14;\n"
    "  add.s32   %r80, %r2, -1;\n"
    "  and.b32    %r113, %r2, 3;\n"
    "  setp.lt.u32   %p11, %r80, 3;\n"
    "  mov.u32   %r109, 0;\n"
    "  mov.u32   %r114, %r109;\n"
    "  @%p11 bra   $L__BB3_11;\n"
    "  sub.s32   %r107, %r2, %r113;\n"
    "  mov.u32   %r109, 0;\n"
    "  mov.u32   %r104, _ZZ14kimi_moe_groupE4wsum;\n"
    "$L__BB3_10:\n"
    "  ld.shared.u32   %r84, [%r104];\n"
    "  add.s32   %r85, %r84, %r114;\n"
    "  ld.shared.u32   %r86, [%r104+4];\n"
    "  add.s32   %r87, %r86, %r85;\n"
    "  ld.shared.u32   %r88, [%r104+8];\n"
    "  add.s32   %r89, %r88, %r87;\n"
    "  ld.shared.u32   %r90, [%r104+12];\n"
    "  add.s32   %r114, %r90, %r89;\n"
    "  add.s32   %r109, %r109, 4;\n"
    "  add.s32   %r104, %r104, 16;\n"
    "  add.s32   %r107, %r107, -4;\n"
    "  setp.ne.s32   %p12, %r107, 0;\n"
    "  @%p12 bra   $L__BB3_10;\n"
    "$L__BB3_11:\n"
    "  setp.eq.s32   %p13, %r113, 0;\n"
    "  @%p13 bra   $L__BB3_14;\n"
    "  shl.b32   %r91, %r109, 2;\n"
    "  mov.u32   %r92, _ZZ14kimi_moe_groupE4wsum;\n"
    "  add.s32   %r111, %r92, %r91;\n"
    "$L__BB3_13:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.shared.u32   %r93, [%r111];\n"
    "  add.s32   %r114, %r93, %r114;\n"
    "  add.s32   %r111, %r111, 4;\n"
    "  add.s32   %r113, %r113, -1;\n"
    "  setp.ne.s32   %p14, %r113, 0;\n"
    "  @%p14 bra   $L__BB3_13;\n"
    "$L__BB3_14:\n"
    "  add.s32   %r31, %r114, %r9;\n"
    "  sub.s32   %r32, %r31, %r49;\n"
    "  shl.b32   %r94, %r115, 1;\n"
    "  mov.u32   %r96, _ZZ14kimi_moe_groupE3pos;\n"
    "  add.s32   %r97, %r96, %r41;\n"
    "  st.shared.u32   [%r97], %r32;\n"
    "  add.s32   %r33, %r32, %r7;\n"
    "  st.shared.u32   [%r97+4], %r33;\n"
    "  setp.ge.u32   %p15, %r94, %r37;\n"
    "  cvta.to.global.u64   %rd11, %rd3;\n"
    "  mul.wide.u32   %rd12, %r94, 4;\n"
    "  add.s64   %rd2, %rd11, %rd12;\n"
    "  @%p15 bra   $L__BB3_16;\n"
    "  st.global.u32   [%rd2], %r32;\n"
    "$L__BB3_16:\n"
    "  or.b32    %r99, %r94, 1;\n"
    "  setp.ge.u32   %p16, %r99, %r37;\n"
    "  @%p16 bra   $L__BB3_18;\n"
    "  st.global.u32   [%rd2+4], %r33;\n"
    "$L__BB3_18:\n"
    "  setp.ne.s32   %p17, %r115, 255;\n"
    "  @%p17 bra   $L__BB3_20;\n"
    "  mul.wide.u32   %rd14, %r37, 4;\n"
    "  add.s64   %rd15, %rd11, %rd14;\n"
    "  st.global.u32   [%rd15], %r31;\n"
    "$L__BB3_20:\n"
    "  bar.sync 0;\n"
    "  @%p1 bra   $L__BB3_25;\n"
    "  cvta.to.global.u64   %rd21, %rd4;\n"
    "$L__BB3_22:\n"
    "  mul.wide.u32   %rd16, %r115, 4;\n"
    "  add.s64   %rd17, %rd1, %rd16;\n"
    "  ld.global.nc.u32   %r35, [%rd17];\n"
    "  setp.ge.u32   %p19, %r35, %r37;\n"
    "  @%p19 bra   $L__BB3_24;\n"
    "  mul.wide.u32   %rd19, %r35, 4;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r96;\n"
    "    cvta.shared.u64   %rd20, %tmp; }\n"
    "  add.s64   %rd18, %rd20, %rd19;\n"
    "  mov.u32   %r101, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd18; atom.shared.add.u32 %r100, [sa], %r101; }\n"
    "  mul.wide.u32   %rd22, %r100, 4;\n"
    "  add.s64   %rd23, %rd21, %rd22;\n"
    "  st.global.u32   [%rd23], %r115;\n"
    "$L__BB3_24:\n"
    "  add.s32   %r115, %r115, 256;\n"
    "  setp.lt.u32   %p20, %r115, %r3;\n"
    "  @%p20 bra   $L__BB3_22;\n"
    "$L__BB3_25:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry kimi_embed_vp(\n"
    "  .param .u64 kimi_embed_vp_param_0,\n"
    "  .param .u64 kimi_embed_vp_param_1,\n"
    "  .param .u64 kimi_embed_vp_param_2,\n"
    "  .param .u32 kimi_embed_vp_param_3,\n"
    "  .param .u32 kimi_embed_vp_param_4,\n"
    "  .param .u32 kimi_embed_vp_param_5\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<7>;\n"
    "  .reg .b32   %r<24>;\n"
    "  .reg .b64   %rd<25>;\n"
    "  ld.param.u64   %rd6, [kimi_embed_vp_param_0];\n"
    "  ld.param.u64   %rd7, [kimi_embed_vp_param_1];\n"
    "  ld.param.u64   %rd8, [kimi_embed_vp_param_2];\n"
    "  ld.param.u32   %r7, [kimi_embed_vp_param_3];\n"
    "  ld.param.u32   %r8, [kimi_embed_vp_param_4];\n"
    "  ld.param.u32   %r9, [kimi_embed_vp_param_5];\n"
    "  cvta.to.global.u64   %rd1, %rd8;\n"
    "  mov.u32 %r10, %ctaid.x;\n"
    "  cvta.to.global.u64   %rd9, %rd7;\n"
    "  mul.wide.u32   %rd10, %r10, 4;\n"
    "  add.s64   %rd11, %rd9, %rd10;\n"
    "  ld.global.nc.u32   %r1, [%rd11];\n"
    "  cvt.u64.u32   %rd2, %r7;\n"
    "  mul.wide.u32   %rd3, %r10, %r7;\n"
    "  mov.u32 %r22, %tid.x;\n"
    "  setp.ge.u32   %p1, %r22, %r7;\n"
    "  @%p1 bra   $L__BB4_5;\n"
    "  sub.s32   %r12, %r1, %r8;\n"
    "  setp.lt.s32   %p2, %r12, %r9;\n"
    "  setp.gt.s32   %p3, %r12, -1;\n"
    "  and.pred    %p4, %p3, %p2;\n"
    "  cvt.s64.s32   %rd12, %r12;\n"
    "  selp.b64   %rd13, %rd12, 0, %p4;\n"
    "  mul.lo.s64   %rd4, %rd13, %rd2;\n"
    "  @%p4 bra   $L__BB4_3;\n"
    "  bra.uni   $L__BB4_2;\n"
    "$L__BB4_3:\n"
    "  cvta.to.global.u64   %rd5, %rd6;\n"
    "$L__BB4_4:\n"
    "  cvt.u64.u32   %rd18, %r22;\n"
    "  add.s64   %rd19, %rd4, %rd18;\n"
    "  shl.b64   %rd20, %rd19, 4;\n"
    "  add.s64   %rd21, %rd5, %rd20;\n"
    "  add.s64   %rd22, %rd3, %rd18;\n"
    "  shl.b64   %rd23, %rd22, 4;\n"
    "  add.s64   %rd24, %rd1, %rd23;\n"
    "  ld.global.nc.v4.u32   {%r14, %r15, %r16, %r17}, [%rd21];\n"
    "  st.global.v4.u32   [%rd24], {%r14, %r15, %r16, %r17};\n"
    "  add.s32   %r22, %r22, 128;\n"
    "  setp.lt.u32   %p6, %r22, %r7;\n"
    "  @%p6 bra   $L__BB4_4;\n"
    "  bra.uni   $L__BB4_5;\n"
    "$L__BB4_2:\n"
    "  cvt.u64.u32   %rd14, %r22;\n"
    "  add.s64   %rd15, %rd3, %rd14;\n"
    "  shl.b64   %rd16, %rd15, 4;\n"
    "  add.s64   %rd17, %rd1, %rd16;\n"
    "  mov.u32   %r13, 0;\n"
    "  st.global.v4.u32   [%rd17], {%r13, %r13, %r13, %r13};\n"
    "  add.s32   %r22, %r22, 128;\n"
    "  setp.lt.u32   %p5, %r22, %r7;\n"
    "  @%p5 bra   $L__BB4_2;\n"
    "$L__BB4_5:\n"
    "  ret;\n"
    "}\n";
/* END GENERATED RT_KIMI_PTX */

enum { RT_KM_FN_DEQ, RT_KM_FN_W4, RT_KM_FN_ROUTE, RT_KM_FN_GROUP, RT_KM_FN_EMBED, RT_KM_FN_COUNT };

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_KM_FN_COUNT];
} RtKimiState;

#define RT_KM_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_KM_MAX_E 512

/* Loads the module once per session (never during a capture). */
static bool rt_km_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtKimiState *km = (RtKimiState *)st->km_state;
    if (km && km->mod) return true;
    if (st->cu.is_capturing) {
        RT_KM_ERR("ERR_CAPTURE", "run KIMI_PREPARE before CUDA Graph capture");
        return false;
    }
    if (!km) {
        km = (RtKimiState *)calloc(1, sizeof(*km));
        if (!km) {
            RT_KM_ERR("ERR_OOM", "Kimi FP8 state allocation failed");
            return false;
        }
        st->km_state = km;
    }
    static const char *const names[RT_KM_FN_COUNT] = {"ds_fp8_to_bf16", "ds_fp8_to_w4", "kimi_route", "kimi_moe_group",
                                                      "kimi_embed_vp"};
    CUmodule mod = NULL;
    bool ok = st->cu.cuModuleLoadDataEx(&mod, RT_KIMI_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mod;
    for (int i = 0; ok && i < RT_KM_FN_COUNT; ++i)
        ok = st->cu.cuModuleGetFunction(&km->fn[i], mod, names[i]) == CUDA_SUCCESS;
    if (!ok) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        memset(km, 0, sizeof(*km));
        RT_KM_ERR("ERR_CUDA", "Kimi FP8 module load failed");
        return false;
    }
    km->mod = mod;
    return true;
}

static int rt_km_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params, char *errcode,
                        char *errbuf, size_t errsz) {
    RtKimiState *km = (RtKimiState *)st->km_state;
    CUresult r = st->cu.cuLaunchKernel(km->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_KM_ERR("ERR_CUDA", "Kimi kernel %d launch failed: %d", fn, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* ceil(n / 128). */
static uint64_t rt_km_blocks(uint64_t n) {
    return (n + 127u) / 128u;
}

/* Grid for a grid-stride launch of n 256-thread work items (capped at 65535 blocks). */
static unsigned rt_km_grid(uint64_t n) {
    uint64_t g = (n + 255u) / 256u;
    return g == 0 ? 1u : (g > 65535u ? 65535u : (unsigned)g);
}

/* Launches ds_fp8_to_bf16 over a dense window [nr, nc]; sc points at the window's first scale block. */
static bool rt_km_deq_launch(RtState *st, CUdeviceptr src, CUdeviceptr sc, CUdeviceptr out, uint32_t nr, uint32_t nc,
                             uint32_t r0, uint32_t c0, uint32_t sp, uint32_t out_f32, char *errcode, char *errbuf,
                             size_t errsz) {
    void *params[] = {&src, &sc, &out, &nr, &nc, &r0, &c0, &sp, &out_f32};
    return rt_km_launch(st, RT_KM_FN_DEQ, rt_km_grid((uint64_t)nr * (nc / 4u)), 1u, 256u, params, errcode, errbuf,
                        errsz) > 0;
}

/* Launches ds_fp8_to_w4 over a dense window [nr, nc] (one warp per (row, group)). */
static bool rt_km_w4_launch(RtState *st, CUdeviceptr src, CUdeviceptr sc, CUdeviceptr codes, CUdeviceptr scales,
                            uint32_t nr, uint32_t nc, uint32_t r0, uint32_t sp, uint32_t row_off, CUdeviceptr err,
                            char *errcode, char *errbuf, size_t errsz) {
    uint64_t warps = (uint64_t)nr * (nc / 128u), blocks = (warps + 7u) / 8u;
    if (blocks == 0 || blocks > 0x7fffffffu) {
        RT_KM_ERR("ERR_INVALID_ARG", "ds_fp8_to_w4: window too large");
        return false;
    }
    void *params[] = {&src, &sc, &codes, &scales, &nr, &nc, &r0, &sp, &row_off, &err};
    return rt_km_launch(st, RT_KM_FN_W4, (unsigned)blocks, 1u, 256u, params, errcode, errbuf, errsz) > 0;
}

/* Packs n x k codes (W4T_PACK input) into the L3 W4T layout at dst. */
static bool rt_km_pack(RtState *st, CUdeviceptr codes, CUdeviceptr dst, uint32_t n, uint32_t k,
                       char *errcode, char *errbuf, size_t errsz) {
    void *pp[] = {&codes, &dst, &n, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, rt_w4t_packed_words(n, k), pp, errcode, errbuf, errsz) > 0;
}

/* Reads back the device error flag after a sync: false (with errcode set) on a sync failure or a raised flag. */
static bool rt_km_check_flag(RtState *st, CUdeviceptr err, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    uint32_t flag = 0;
    bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
    if (!cp || sr != CUDA_SUCCESS) {
        st->poisoned = st->poisoned || sr != RT_CUDA_ERROR_DIST_TIMEOUT;
        RT_KM_ERR(cp ? rt_cuda_sync_errcode(st, sr) : "ERR_SESSION_POISONED", "%s: stream sync / flag readback failed",
                  verb);
        return false;
    }
    if (flag) {
        RT_KM_ERR("ERR_INVALID_ARG", "%s: non-finite FP8 weight or scale", verb);
        return false;
    }
    return true;
}

/* DS_FP8_TO_BF16 src scale out N K: dense FP8 [N, K] (u8 slot) with f32 block scales [ceil(N/128), ceil(K/128)] into
 * bf16 or f32 out [N, K] (K % 4 == 0, N * K < 2^32). Stream-ordered and capturable. */
static int rt_km_fp8_to_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    int d[2];
    static const int lo[2] = {1, 4}, hi[2] = {1 << 30, 1 << 30};
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_ints(a + 3, 2, d, lo, hi) || (d[1] & 3)) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_BF16 expects src scale out N K(%%4)");
        return -1;
    }
    uint64_t N = (uint64_t)d[0], K = (uint64_t)d[1], n = 0, nsc = 0;
    if (!rt_ds_mul3(N, K, 1, &n) || n >= ((uint64_t)1 << 32) || !rt_ds_mul3(rt_km_blocks(N), rt_km_blocks(K), 1, &nsc) ||
        !rt_ds_fits(s[0], DT_U8, n) || !rt_ds_fits(s[1], DT_F32, nsc) ||
        !(rt_ds_fits(s[2], DT_BF16, n) || rt_ds_fits(s[2], DT_F32, n)) || rt_l3_overlap(s[2], s[0]) ||
        rt_l3_overlap(s[2], s[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_BF16: u8 src[N*K], f32 scale[ceil(N/128)*ceil(K/128)], distinct bf16|f32 "
                                     "out[N*K] (16-byte aligned, N*K < 2^32) required");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    return rt_km_deq_launch(st, s[0]->dev_ptr, s[1]->dev_ptr, s[2]->dev_ptr, (uint32_t)N, (uint32_t)K, 0u, 0u,
                            (uint32_t)rt_km_blocks(K), s[2]->dtype == DT_F32 ? 1u : 0u, errcode, errbuf, errsz)
               ? 1
               : -1;
}

/* DS_FP8_TO_W4T src scale packed scales N K: dense FP8 [N, K] -> W4T (L3 layout) u32 packed [rt_w4t_packed_words] and
 * f32 scales [N, K / 128] (N % 16 == 0, K % 128 == 0). Synchronous (temporary codes, non-finite check). */
static int rt_km_fp8_to_w4t(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    int d[2];
    static const int lo[2] = {16, 128}, hi[2] = {1 << 24, 1 << 20};
    if (st->cu.is_capturing) {
        RT_KM_ERR("ERR_CAPTURE", "DS_FP8_TO_W4T is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_ints(a + 4, 2, d, lo, hi) || (d[0] & 15) || (d[1] & 127)) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_W4T expects src scale packed scales N(%%16) K(%%128)");
        return -1;
    }
    uint64_t N = (uint64_t)d[0], K = (uint64_t)d[1], n = 0, nsc = 0;
    uint64_t words = rt_w4t_packed_words((uint32_t)N, (uint32_t)K), ng = N * (K / 128u);
    if (!rt_ds_mul3(N, K, 1, &n) || n >= ((uint64_t)1 << 32) || !rt_ds_mul3(rt_km_blocks(N), rt_km_blocks(K), 1, &nsc) ||
        !rt_ds_fits(s[0], DT_U8, n) || !rt_ds_fits(s[1], DT_F32, nsc) || !rt_ds_fits(s[2], DT_U32, words) ||
        !rt_ds_fits(s[3], DT_F32, ng) || rt_l3_overlap(s[2], s[3])) {
        RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_W4T: u8 src[N*K], f32 scale blocks, distinct u32 packed / f32 scales "
                                     "outputs (16-byte aligned) required");
        return -1;
    }
    for (int i = 2; i < 4; ++i) {
        if (rt_l3_overlap(s[i], s[0]) || rt_l3_overlap(s[i], s[1])) {
            RT_KM_ERR("ERR_INVALID_ARG", "DS_FP8_TO_W4T: outputs must not alias an input");
            return -1;
        }
    }
    RtStState *ss = rt_st_state(st);
    if (!ss || !rt_w4t_supported(st) || !rt_st_ensure_module(st, ss, errcode, errbuf, errsz) ||
        !rt_w4t_ensure_module(st, errcode, errbuf, errsz) || !rt_km_ensure_module(st, errcode, errbuf, errsz)) {
        if (!errcode[0]) RT_KM_ERR("ERR_UNSUPPORTED", "DS_FP8_TO_W4T requires an sm_80+ CUDA device");
        return -1;
    }
    CUdeviceptr codes = 0, err = 0;
    size_t ca = 0, ea = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)(n / 2u), &codes, &ca) && rt_cuda_alloc_dev(st, 4, &err, &ea) &&
              st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) == CUDA_SUCCESS;
    if (!ok) RT_KM_ERR("ERR_OOM", "DS_FP8_TO_W4T: temporary device buffer allocation failed");
    bool launched = ok && rt_km_w4_launch(st, s[0]->dev_ptr, s[1]->dev_ptr, codes, s[3]->dev_ptr, (uint32_t)N, (uint32_t)K, 0u,
                               (uint32_t)rt_km_blocks(K), 0u, err, errcode, errbuf, errsz);
    ok = launched &&
         rt_km_pack(st, codes, s[2]->dev_ptr, (uint32_t)N, (uint32_t)K, errcode, errbuf, errsz) &&
         rt_km_check_flag(st, err, "DS_FP8_TO_W4T", errcode, errbuf, errsz);
    if (!ok && launched && !st->poisoned) (void)rt_cuda_sync(st);
    if (codes) rt_cuda_free_dev(st, codes, ca);
    if (err) rt_cuda_free_dev(st, err, ea);
    return ok ? 1 : -1;
}

/* True when tensor t holds F8_E4M3 codes. */
static bool rt_km_is_fp8(const RtStTensor *t) {
    return strcmp(rt_st_dtypes[t->dtype].name, "F8_E4M3") == 0;
}

/* Index of the F32 NAME.weight_scale_inv of the 2-D FP8 tensor t (named NAME.weight) with shape
 * [ceil(R / 128), ceil(C / 128)], or -1 (errcode set). */
static int rt_km_scale_tensor(const RtStFile *f, const RtStTensor *t, char *errcode, char *errbuf, size_t errsz) {
    static const char suffix[] = ".weight";
    char name[RT_ST_MAX_NAME + 16];
    size_t sl = sizeof(suffix) - 1u;
    if (t->rank != 2 || t->name_len < sl || t->name_len + 10u >= sizeof(name) ||
        memcmp(t->name + t->name_len - sl, suffix, sl) != 0) {
        RT_KM_ERR("ERR_INVALID_ARG", "FP8 weight must be a 2-D tensor named NAME.weight");
        return -1;
    }
    memcpy(name, t->name, t->name_len);
    memcpy(name + t->name_len, "_scale_inv", 11u);
    int i = rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, t->name_len + 10u);
    if (i < 0) {
        RT_KM_ERR("ERR_NOT_FOUND", "FP8 weight %.*s has no weight_scale_inv", (int)(t->name_len < 150u ? t->name_len : 150u),
                  t->name);
        return -1;
    }
    const RtStTensor *c = &f->tensors[i];
    if (rt_st_dtypes[c->dtype].rt != (int)DT_F32 || c->rank != 2 || c->shape[0] != rt_km_blocks(t->shape[0]) ||
        c->shape[1] != rt_km_blocks(t->shape[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "weight_scale_inv of %.*s must be F32 [ceil(R/128), ceil(C/128)]",
                  (int)(t->name_len < 150u ? t->name_len : 150u), t->name);
        return -1;
    }
    return i;
}

/* Uploads rows [r0, r0 + nr) x bytes [c0 * es, (c0 + nc) * es) of tensor t into dense device rows at dst. */
static bool rt_km_upload_window(RtState *st, RtStState *s, const RtStFile *f, const RtStTensor *t, uint64_t r0,
                                uint64_t nr, uint64_t c0, uint64_t nc, CUdeviceptr dst, char *errcode, char *errbuf,
                                size_t errsz) {
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t es = rt_st_dtypes[t->dtype].size, pitch = t->shape[1] * es;
    uint64_t off = sh->data_off + t->begin + r0 * pitch;
    if (c0 == 0 && nc == t->shape[1]) return rt_st_upload(st, s, sh, off, nr * pitch, dst, NULL, errcode, errbuf, errsz);
    return rt_ds_upload_strided(st, s, sh, off, nr, pitch, c0 * es, nc * es, dst, errcode, errbuf, errsz);
}

/* Temporary device buffers of one FP8 loader call: raw codes, scale window, W4 codes and the error flag. */
typedef struct {
    CUdeviceptr raw, sc, codes, err;
    size_t raw_a, sc_a, codes_a, err_a;
} RtKmTmp;

/* Allocates the loader temporaries (codes / err only when codes_bytes > 0). */
static bool rt_km_tmp_alloc(RtState *st, RtKmTmp *t, uint64_t raw_bytes, uint64_t sc_bytes, uint64_t codes_bytes,
                            char *errcode, char *errbuf, size_t errsz) {
    memset(t, 0, sizeof(*t));
    bool ok = rt_cuda_alloc_dev(st, (size_t)raw_bytes, &t->raw, &t->raw_a) &&
              rt_cuda_alloc_dev(st, (size_t)sc_bytes, &t->sc, &t->sc_a);
    if (ok && codes_bytes > 0)
        ok = rt_cuda_alloc_dev(st, (size_t)codes_bytes, &t->codes, &t->codes_a) &&
             rt_cuda_alloc_dev(st, 4, &t->err, &t->err_a) &&
             st->cu.cuMemsetD32Async(t->err, 0u, 1, st->cu.stream) == CUDA_SUCCESS;
    if (!ok) RT_KM_ERR("ERR_OOM", "FP8 loader: temporary device buffer allocation failed");
    return ok;
}

static void rt_km_tmp_free(RtState *st, RtKmTmp *t) {
    if (t->raw) rt_cuda_free_dev(st, t->raw, t->raw_a);
    if (t->sc) rt_cuda_free_dev(st, t->sc, t->sc_a);
    if (t->codes) rt_cuda_free_dev(st, t->codes, t->codes_a);
    if (t->err) rt_cuda_free_dev(st, t->err, t->err_a);
    memset(t, 0, sizeof(*t));
}

/* Uploads the FP8 window [r0, r0 + nr) x [c0, c0 + nc) of tensor tw and the scale blocks covering it (tensor ts) into
 * tmp->raw / tmp->sc (dense); *sp = scale blocks per window row. */
static bool rt_km_stage(RtState *st, RtStState *s, const RtStFile *f, const RtStTensor *tw, const RtStTensor *ts,
                        uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc, const RtKmTmp *tmp, uint32_t *sp,
                        char *errcode, char *errbuf, size_t errsz) {
    uint64_t rb0 = r0 / 128u, rb1 = (r0 + nr - 1u) / 128u, cb0 = c0 / 128u, cb1 = (c0 + nc - 1u) / 128u;
    *sp = (uint32_t)(cb1 - cb0 + 1u);
    return rt_km_upload_window(st, s, f, tw, r0, nr, c0, nc, tmp->raw, errcode, errbuf, errsz) &&
           rt_km_upload_window(st, s, f, ts, rb0, rb1 - rb0 + 1u, cb0, cb1 - cb0 + 1u, tmp->sc, errcode, errbuf, errsz);
}

/* KIMI_LOAD_WINDOW fid name[@r0:nr:c0:nc] dst elem_off: DS_LOAD_WINDOW for FP8 weights. An F8_E4M3 NAME.weight is
 * staged raw with its covering weight_scale_inv blocks and dequantized on the GPU into the bf16 / f32 slot (nc % 4 == 0,
 * c0 % 4 == 0, elem_off % 4 == 0); any other dtype takes DS_LOAD_WINDOW's path. */
static int rt_km_load_window(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "KIMI_LOAD_WINDOW", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtStQuantSrc q;
    int ti = rt_st_quant_src(f, a[1], &q);
    if (ti >= 0 && !rt_km_is_fp8(&f->tensors[ti])) return rt_ds_load_window(st, a, errcode, errbuf, errsz);
    RtSlot *dst = NULL;
    uint64_t off = 0, n = 0, end = 0;
    if (ti < 0 || !rt_l3_slot(st, a[2], false, &dst) || !rt_parse_u64(a[3], &off)) {
        RT_KM_ERR(ti == -1 ? "ERR_NOT_FOUND" : "ERR_INVALID_ARG", "KIMI_LOAD_WINDOW: unknown tensor, bad window or slot");
        return -1;
    }
    const RtStTensor *t = &f->tensors[ti];
    int si = rt_km_scale_tensor(f, t, errcode, errbuf, errsz);
    if (si < 0) return -1;
    if (!rt_ds_mul3(q.nr, q.nc, 1, &n) || n >= ((uint64_t)1 << 32) || (q.nc & 3u) || (q.c0 & 3u) || (off & 3u) ||
        __builtin_add_overflow(off, n, &end) || end > (uint64_t)dst->numel ||
        (dst->dtype != DT_BF16 && dst->dtype != DT_F32) || (dst->dev_ptr & 15u)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_WINDOW: FP8 window (nc %% 4, c0 %% 4, < 2^32 elements) must fit the "
                                     "bf16|f32 slot at a 4-element offset");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t sc_bytes = (rt_km_blocks(q.nr) + 1u) * (rt_km_blocks(q.nc) + 1u) * 4u;
    RtKmTmp tmp;
    uint32_t sp = 0;
    bool ok = rt_km_tmp_alloc(st, &tmp, n, sc_bytes, 0, errcode, errbuf, errsz) &&
              rt_km_stage(st, s, f, t, &f->tensors[si], q.r0, q.nr, q.c0, q.nc, &tmp, &sp, errcode, errbuf, errsz) &&
              rt_km_deq_launch(st, tmp.raw, tmp.sc, dst->dev_ptr + (CUdeviceptr)(off * rt_dtype_size(dst->dtype)),
                               (uint32_t)q.nr, (uint32_t)q.nc, (uint32_t)(q.r0 & 127u), (uint32_t)(q.c0 & 127u), sp,
                               dst->dtype == DT_F32 ? 1u : 0u, errcode, errbuf, errsz);
    if (ok) {
        CUresult sr = rt_cuda_sync(st);
        if (sr != CUDA_SUCCESS) {
            st->poisoned = st->poisoned || sr != RT_CUDA_ERROR_DIST_TIMEOUT;
            RT_KM_ERR(rt_cuda_sync_errcode(st, sr), "KIMI_LOAD_WINDOW: stream sync failed");
            ok = false;
        }
    } else if (!st->poisoned && (tmp.raw || tmp.sc)) {
        (void)rt_cuda_sync(st);
    }
    rt_km_tmp_free(st, &tmp);
    if (ok) s->tensors_loaded++;
    return ok ? 1 : -1;
}

/* Index of the FP8 weight NAME (dtype F8_E4M3, shape [rows, cols]) and its scale tensor, or false (errcode set). */
static bool rt_km_fp8_pair(const RtStFile *f, const char *name, uint64_t rows, uint64_t cols, int *iw, int *is,
                           char *errcode, char *errbuf, size_t errsz) {
    int w = rt_st_lookup(f, name);
    if (w < 0) {
        RT_KM_ERR("ERR_NOT_FOUND", "FP8 expert weight %.150s not found", name);
        return false;
    }
    const RtStTensor *t = &f->tensors[w];
    if (!rt_km_is_fp8(t) || t->rank != 2 || t->shape[0] != rows || t->shape[1] != cols) {
        RT_KM_ERR("ERR_INVALID_ARG", "FP8 expert weight %.150s: expected F8_E4M3 [%" PRIu64 ", %" PRIu64 "]", name, rows,
                  cols);
        return false;
    }
    *iw = w;
    *is = rt_km_scale_tensor(f, t, errcode, errbuf, errsz);
    return *is >= 0;
}

/* Geometry of one KIMI_LOAD_MOE_FP8_W4 call: local slice [i0, i0 + I) of experts with intermediate size If, hidden D. */
typedef struct {
    int layer;
    uint32_t I, i0, If, D;
} RtKmMoeGeom;

/* Quantizes window rows [r0, r0 + nr) x [c0, c0 + nc) of one FP8 projection into code rows [row_off, row_off + nr) of
 * tmp->codes and f32 scales at dsc (rows row_off ..). */
static bool rt_km_quant_window(RtState *st, RtStState *s, const RtStFile *f, int iw, int is, uint64_t r0, uint64_t nr,
                               uint64_t c0, uint64_t nc, uint32_t row_off, CUdeviceptr dsc, const RtKmTmp *tmp,
                               char *errcode, char *errbuf, size_t errsz) {
    uint32_t sp = 0;
    return rt_km_stage(st, s, f, &f->tensors[iw], &f->tensors[is], r0, nr, c0, nc, tmp, &sp, errcode, errbuf, errsz) &&
           rt_km_w4_launch(st, tmp->raw, tmp->sc, tmp->codes, dsc, (uint32_t)nr, (uint32_t)nc, (uint32_t)(r0 & 127u), sp,
                           row_off, tmp->err, errcode, errbuf, errsz);
}

/* Expert ge: gate then up rows [i0, i0 + I) into one [2I, D] W4T matrix (dpgu / dsgu), down columns [i0, i0 + I) into
 * [D, I] (dpdn / dsdn). */
static bool rt_km_load_expert(RtState *st, RtStState *s, const RtStFile *f, const RtKmMoeGeom *g, int ge,
                              CUdeviceptr dpgu, CUdeviceptr dsgu, CUdeviceptr dpdn, CUdeviceptr dsdn, const RtKmTmp *tmp,
                              char *errcode, char *errbuf, size_t errsz) {
    static const char *const proj[3] = {"gate_proj", "up_proj", "down_proj"};
    int iw[3], is[3];
    for (int k = 0; k < 3; ++k) {
        char name[160];
        snprintf(name, sizeof(name), "model.layers.%d.mlp.experts.%d.%s.weight", g->layer, ge, proj[k]);
        if (!rt_km_fp8_pair(f, name, k < 2 ? g->If : g->D, k < 2 ? g->D : g->If, &iw[k], &is[k], errcode, errbuf, errsz))
            return false;
    }
    return rt_km_quant_window(st, s, f, iw[0], is[0], g->i0, g->I, 0, g->D, 0u, dsgu, tmp, errcode, errbuf, errsz) &&
           rt_km_quant_window(st, s, f, iw[1], is[1], g->i0, g->I, 0, g->D, g->I, dsgu, tmp, errcode, errbuf, errsz) &&
           rt_km_pack(st, tmp->codes, dpgu, 2u * g->I, g->D, errcode, errbuf, errsz) &&
           rt_km_quant_window(st, s, f, iw[2], is[2], 0, g->D, g->i0, g->I, 0u, dsdn, tmp, errcode, errbuf, errsz) &&
           rt_km_pack(st, tmp->codes, dpdn, g->D, g->I, errcode, errbuf, errsz);
}

/* KIMI_LOAD_MOE_FP8_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s: the FP8 experts e0 .. e0 + E - 1 of one layer
 * quantized straight from the shards into the Q3 MoE W4T layout (local slots 0 .. E - 1, intermediate slice
 * [i0, i0 + I) of I_full: gate / up rows, down columns; DS_LOAD_MOE_W4's buffer shapes). Rejects non-finite weights. */
static int rt_km_load_moe(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = rt_ds_loader_file(st, a[0], "KIMI_LOAD_MOE_FP8_W4", &s, errcode, errbuf, errsz);
    if (!f) return -1;
    RtSlot *sl[4];
    int d[7];
    static const int lo[7] = {0, 1, 0, 128, 0, 128, 128}, hi[7] = {4096, RT_KM_MAX_E, 4096, 65536, 65536, 65536, 65536};
    if (!rt_ds_ints(a + 1, 7, d, lo, hi) || !rt_ds_slots(st, a + 8, 4, sl, NULL) || (d[3] & 127) || (d[4] & 127) ||
        (d[5] & 127) || (d[6] & 127) || d[4] + d[3] > d[5] || d[2] + d[1] > 4096) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_MOE_FP8_W4 expects fid layer E(1..512) e0 I(%%128) i0(%%128) I_full(%%128) "
                                     "D(%%128) gu_p gu_s dn_p dn_s with i0 + I <= I_full, e0 + E <= 4096");
        return -1;
    }
    RtKmMoeGeom g = {d[0], (uint32_t)d[3], (uint32_t)d[4], (uint32_t)d[5], (uint32_t)d[6]};
    uint64_t E = (uint64_t)d[1], guw = rt_w4t_packed_words(2u * g.I, g.D), dnw = rt_w4t_packed_words(g.D, g.I);
    uint64_t gus = 2ull * g.I * (g.D / 128u), dns = (uint64_t)g.D * (g.I / 128u), raw = (uint64_t)g.I * g.D;
    if (!rt_ds_fits(sl[0], DT_U32, E * guw) || !rt_ds_fits(sl[1], DT_F32, E * gus) || !rt_ds_fits(sl[2], DT_U32, E * dnw) ||
        !rt_ds_fits(sl[3], DT_F32, E * dns)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_MOE_FP8_W4: destination buffer shape mismatch");
        return -1;
    }
    for (int i = 0; i < 4; ++i) {
        for (int j = i + 1; j < 4; ++j) {
            if (rt_l3_overlap(sl[i], sl[j])) {
                RT_KM_ERR("ERR_INVALID_ARG", "KIMI_LOAD_MOE_FP8_W4: destination buffers must be distinct");
                return -1;
            }
        }
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t sc_bytes = (rt_km_blocks(g.D) + 1u) * (rt_km_blocks(g.I) + 1u) * 4u;
    RtKmTmp tmp;
    bool ok = rt_km_tmp_alloc(st, &tmp, raw, sc_bytes, (guw > dnw ? guw : dnw) * 4u, errcode, errbuf, errsz);
    for (uint64_t e = 0; ok && e < E; ++e) {
        ok = rt_km_load_expert(st, s, f, &g, d[2] + (int)e, sl[0]->dev_ptr + e * guw * 4u, sl[1]->dev_ptr + e * gus * 4u,
                               sl[2]->dev_ptr + e * dnw * 4u, sl[3]->dev_ptr + e * dns * 4u, &tmp, errcode, errbuf,
                               errsz);
    }
    ok = ok && rt_km_check_flag(st, tmp.err, "KIMI_LOAD_MOE_FP8_W4", errcode, errbuf, errsz);
    if (!ok && !st->poisoned && (tmp.raw || tmp.sc || tmp.codes || tmp.err)) (void)rt_cuda_sync(st);
    rt_km_tmp_free(st, &tmp);
    if (ok) s->tensors_loaded += E * 6u;
    return ok ? 1 : -1;
}

/* KIMI_ROUTE logits bias ids wts T E ngroup topk_group K norm rscale: DS_ROUTE for E <= 512. */
static int rt_km_route(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[4];
    int d[6];
    static const int lo[6] = {1, 2, 1, 1, 1, 0}, hi[6] = {1 << 24, RT_KM_MAX_E, 64, 64, 16, 1};
    double rs = 0;
    if (!rt_ds_slots(st, a, 4, s, NULL) || !rt_ds_ints(a + 4, 6, d, lo, hi) || !rt_ds_parse_f64(a[10], &rs) ||
        !(rs > 0.0) || rs > 1e6 || d[1] % d[2] != 0 || d[1] / d[2] < 2 || d[3] > d[2] || d[4] > d[3] * (d[1] / d[2])) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTE expects logits bias ids wts T E(<=512) ngroup(|E, E/ngroup>=2) "
                                     "topk_group(<=ngroup) K(<=16, <=topk_group*E/ngroup) norm(0|1) rscale>0");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], E = (uint64_t)d[1], K = (uint64_t)d[4], te = 0, tk = 0;
    if (!rt_ds_mul3(T, E, 1, &te) || !rt_ds_mul3(T, K, 1, &tk) || !rt_ds_fits(s[0], DT_F32, te) ||
        !rt_ds_fits(s[1], DT_F32, E) || !rt_ds_fits(s[2], DT_I32, tk) || !rt_ds_fits(s[3], DT_F32, tk) ||
        rt_l3_overlap(s[2], s[3]) || rt_l3_overlap(s[2], s[0]) || rt_l3_overlap(s[2], s[1]) ||
        rt_l3_overlap(s[3], s[0]) || rt_l3_overlap(s[3], s[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTE: f32 logits[T*E] bias[E], i32 ids / f32 wts [T*K] (distinct) required");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 4, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    uint32_t uE = (uint32_t)E, ug = (uint32_t)d[2], utg = (uint32_t)d[3], uK = (uint32_t)K, un = (uint32_t)d[5];
    float frs = (float)rs;
    void *params[] = {&p0, &p1, &p2, &p3, &uE, &ug, &utg, &uK, &un, &frs};
    return rt_km_launch(st, RT_KM_FN_ROUTE, (unsigned)T, 1u, 512u, params, errcode, errbuf, errsz);
}

/* KIMI_ROUTER_GEMV x w logits T E D: f32 logits [T, E] = x [T, D] @ w [E, D]^T (bf16), Q3's router GEMV kernel. */
static int rt_km_router_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    int d[3];
    static const int lo[3] = {1, 1, 8}, hi[3] = {65535, RT_KM_MAX_E, 65536};
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_ints(a + 3, 3, d, lo, hi) || (d[2] & 7)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTER_GEMV expects x w logits T E(<=512) D(%%8)");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], E = (uint64_t)d[1], D = (uint64_t)d[2];
    if (!rt_ds_fits(s[0], DT_BF16, T * D) || !rt_ds_fits(s[1], DT_BF16, E * D) || !rt_ds_fits(s[2], DT_F32, T * E) ||
        rt_l3_overlap(s[2], s[0]) || rt_l3_overlap(s[2], s[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_ROUTER_GEMV: bf16 x[T*D] w[E*D], distinct f32 logits[T*E] required");
        return -1;
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = s[0]->dev_ptr, pw = s[1]->dev_ptr, pl = s[2]->dev_ptr;
    uint32_t ut = (uint32_t)T, ue = (uint32_t)E, ud = (uint32_t)D;
    void *params[] = {&px, &pw, &pl, &ut, &ue, &ud};
    return rt_q3_launch(st, RT_Q3_FN_ROUTER_GEMV, ue, ut, 64u, params, errcode, errbuf, errsz);
}

/* KIMI_MOE_GU_W4 x packed scales ids inter T I D E K: DS_MOE_GU_W4 (split-K gate / up + SiLU) for E <= 512. */
static int rt_km_moe_gu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[5];
    int d[5];
    static const int lo[5] = {1, 8, 128, 1, 1}, hi[5] = {65535, 65536, 16384, RT_KM_MAX_E, 16};
    if (!rt_ds_slots(st, a, 5, s, NULL) || !rt_ds_ints(a + 5, 5, d, lo, hi) || (d[1] & 7) || (d[2] & 127) ||
        (uint64_t)d[0] * (uint64_t)d[4] > 65535u) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_GU_W4 expects x packed scales ids inter T I(%%8) D(%%128, <=16384) E(<=512) "
                                     "K, T*K <= 65535");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], I = (uint64_t)d[1], D = (uint64_t)d[2], E = (uint64_t)d[3], K = (uint64_t)d[4];
    uint64_t words = E * rt_w4t_packed_words((uint32_t)(2u * I), (uint32_t)D), sc = E * 2u * I * (D / 128u);
    if (!rt_ds_fits(s[0], DT_BF16, T * D) || !rt_ds_fits(s[1], DT_U32, words) || !rt_ds_fits(s[2], DT_F32, sc) ||
        !rt_ds_fits(s[3], DT_I32, T * K) || !rt_ds_fits(s[4], DT_BF16, T * K * I)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_GU_W4: slot dtype / size / 16-byte alignment mismatch");
        return -1;
    }
    for (int i = 0; i < 4; ++i) {
        if (rt_l3_overlap(s[4], s[i])) {
            RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_GU_W4: inter must not alias an input");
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

/* Shared argument checks of the wide gate / up and down verbs: the optional grouping buffers (offs [E + 1], pairs
 * [T * K]) are both given or both absent, distinct from each other and from `out`. */
static bool rt_km_group_bufs(const RtSlot *offs, const RtSlot *pairs, const RtSlot *out, uint64_t E, uint64_t total) {
    if (!offs && !pairs) return true;
    return offs && pairs && rt_ds_fits(offs, DT_U32, E + 1u) && rt_ds_fits(pairs, DT_U32, total) &&
           !rt_l3_overlap(offs, pairs) && !rt_l3_overlap(offs, out) && !rt_l3_overlap(pairs, out);
}

/* KIMI_MOE_W4_GATE_UP_SILU x pgu sgu ids offs|0 pairs|0 inter T I D E K: Q3_MOE_W4_GATE_UP_SILU for E <= 512. With the
 * grouping buffers and T > 2 the pairs are grouped by kimi_moe_group (which the grouped down launch then reuses) and
 * Q3's grouped kernel runs; otherwise Q3's direct kernel (T * K <= 65535). */
static int rt_km_moe_gate_up(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[7];
    int d[5];
    static const bool opt[7] = {false, false, false, false, true, true, false};
    static const int lo[5] = {1, 8, 128, 1, 1}, hi[5] = {1 << 16, 65536, 65536, RT_KM_MAX_E, 16};
    if (!rt_ds_slots(st, a, 7, s, opt) || !rt_ds_ints(a + 7, 5, d, lo, hi) || (d[1] & 7) || (d[2] & 127)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_GATE_UP_SILU expects x pgu sgu ids offs|0 pairs|0 inter T I(%%8) D(%%128) "
                                     "E(<=512) K");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], I = (uint64_t)d[1], D = (uint64_t)d[2], E = (uint64_t)d[3], K = (uint64_t)d[4];
    uint64_t total = T * K, words = E * rt_w4t_packed_words((uint32_t)(2u * I), (uint32_t)D), sc = E * 2u * I * (D / 128u);
    if (!rt_ds_fits(s[0], DT_BF16, T * D) || !rt_ds_fits(s[1], DT_U32, words) || !rt_ds_fits(s[2], DT_F32, sc) ||
        !rt_ds_fits(s[3], DT_I32, total) || !rt_ds_fits(s[6], DT_BF16, total * I) ||
        !rt_km_group_bufs(s[4], s[5], s[6], E, total)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_GATE_UP_SILU: dtype / shape / group-buffer mismatch");
        return -1;
    }
    for (int i = 0; i < 6; ++i) {
        if (rt_l3_overlap(s[6], s[i]) || (i < 4 && s[4] && (rt_l3_overlap(s[4], s[i]) || rt_l3_overlap(s[5], s[i])))) {
            RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_GATE_UP_SILU: outputs must not alias an input");
            return -1;
        }
    }
    bool grouped = T > 2u && s[4] != NULL;
    if (!grouped && total > 65535u) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_GATE_UP_SILU: direct path requires T*K <= 65535 (pass group buffers)");
        return -1;
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz) || !rt_km_ensure_module(st, errcode, errbuf, errsz) ||
        !rt_ds_capture(st, a, 7, errcode, errbuf, errsz))
        return -1;
    CUdeviceptr px = s[0]->dev_ptr, pp = s[1]->dev_ptr, ps = s[2]->dev_ptr, pi = s[3]->dev_ptr, pout = s[6]->dev_ptr;
    uint32_t ut = (uint32_t)T, ui = (uint32_t)I, ud = (uint32_t)D, ue = (uint32_t)E, uk = (uint32_t)K;
    if (!grouped) {
        void *params[] = {&px, &pp, &ps, &pi, &pout, &ut, &ui, &ud, &ue, &uk};
        return rt_q3_launch(st, RT_Q3_FN_GU_DIRECT, ui / 8u, (unsigned)total, 128u, params, errcode, errbuf,
                            errsz);
    }
    CUdeviceptr po = s[4]->dev_ptr, psrt = s[5]->dev_ptr;
    void *gparams[] = {&pi, &po, &psrt, &ut, &ue, &uk};
    if (rt_km_launch(st, RT_KM_FN_GROUP, 1u, 1u, 256u, gparams, errcode, errbuf, errsz) < 0) return -1;
    void *params[] = {&px, &pp, &ps, &po, &psrt, &pout, &ut, &ui, &ud, &ue, &uk};
    return rt_q3_launch(st, RT_Q3_FN_GU_GROUPED, (ui / 8u + 3u) / 4u, ue, 128u, params, errcode, errbuf, errsz);
}

/* KIMI_MOE_W4_DOWN_ACC inter pdn sdn ids wts offs|0 pairs|0 dtmp|0 out T D I E K: Q3_MOE_W4_DOWN_ACC for E <= 512
 * (grouped when the grouping buffers, dtmp and T > 2 are given: it reads the grouping of the preceding wide gate / up
 * launch). */
static int rt_km_moe_down(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[9];
    int d[5];
    static const bool opt[9] = {false, false, false, false, false, true, true, true, false};
    static const int lo[5] = {1, 16, 128, 1, 1}, hi[5] = {65535, 65536, 65536, RT_KM_MAX_E, 16};
    if (!rt_ds_slots(st, a, 9, s, opt) || !rt_ds_ints(a + 9, 5, d, lo, hi) || (d[1] & 15) || (d[2] & 127)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_DOWN_ACC expects inter pdn sdn ids wts offs|0 pairs|0 dtmp|0 out T "
                                     "D(%%16) I(%%128) E(<=512) K");
        return -1;
    }
    uint64_t T = (uint64_t)d[0], D = (uint64_t)d[1], I = (uint64_t)d[2], E = (uint64_t)d[3], K = (uint64_t)d[4];
    uint64_t total = T * K, words = E * rt_w4t_packed_words((uint32_t)D, (uint32_t)I), sc = E * D * (I / 128u);
    bool grouped = T > 2u && s[5] != NULL && s[7] != NULL;
    if (!rt_ds_fits(s[0], DT_BF16, total * I) || !rt_ds_fits(s[1], DT_U32, words) || !rt_ds_fits(s[2], DT_F32, sc) ||
        !rt_ds_fits(s[3], DT_I32, total) || !rt_ds_fits(s[4], DT_F32, total) || !rt_ds_fits(s[8], DT_BF16, T * D) ||
        !rt_km_group_bufs(s[5], s[6], s[8], E, total) || (s[7] && !rt_ds_fits(s[7], DT_F32, total * D))) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_DOWN_ACC: dtype / shape / workspace mismatch");
        return -1;
    }
    for (int i = 0; i < 8; ++i) {
        if (rt_l3_overlap(s[8], s[i]) || (s[7] && i != 7 && rt_l3_overlap(s[7], s[i]))) {
            RT_KM_ERR("ERR_INVALID_ARG", "KIMI_MOE_W4_DOWN_ACC: outputs must not alias an input");
            return -1;
        }
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 9, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pin = s[0]->dev_ptr, pp = s[1]->dev_ptr, ps = s[2]->dev_ptr, pi = s[3]->dev_ptr, pw = s[4]->dev_ptr;
    CUdeviceptr pout = s[8]->dev_ptr;
    uint32_t ut = (uint32_t)T, ud = (uint32_t)D, ui = (uint32_t)I, ue = (uint32_t)E, uk = (uint32_t)K;
    if (!grouped) {
        void *params[] = {&pin, &pp, &ps, &pi, &pw, &pout, &ut, &ud, &ui, &ue, &uk};
        return rt_q3_launch(st, RT_Q3_FN_DN_DIRECT, ud / 8u, ut, 128u, params, errcode, errbuf, errsz);
    }
    CUdeviceptr po = s[5]->dev_ptr, psrt = s[6]->dev_ptr, pdt = s[7]->dev_ptr;
    void *params[] = {&pin, &pp, &ps, &pw, &po, &psrt, &pdt, &ut, &ud, &ui, &ue, &uk};
    if (rt_q3_launch(st, RT_Q3_FN_DN_GROUPED, (ud / 8u + 3u) / 4u, ue, 128u, params, errcode, errbuf, errsz) < 0) return -1;
    void *rparams[] = {&pdt, &pout, &ut, &ud, &uk};
    return rt_q3_launch(st, RT_Q3_FN_REDUCE_TOPK, (ud + 255u) / 256u, ut, 256u, rparams, errcode, errbuf, errsz);
}

/* KIMI_EMBED_VP table ids out N D v0 vl: vocab-parallel embedding rows (kimi_embed_vp) of a rank holding bf16 table
 * rows [v0, v0 + vl) (D % 8 == 0); out [N, D] bf16 gets zeros for the IDs another rank owns. Capturable. */
static int rt_km_embed_vp(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s[3];
    int d[4];
    static const int lo[4] = {1, 8, 0, 1}, hi[4] = {1 << 24, 65536, 1 << 30, 1 << 30};
    if (!rt_ds_slots(st, a, 3, s, NULL) || !rt_ds_ints(a + 3, 4, d, lo, hi) || (d[1] & 7)) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_EMBED_VP expects table ids out N D(%%8) v0 vl");
        return -1;
    }
    uint64_t N = (uint64_t)d[0], D = (uint64_t)d[1], tv = 0, nd = 0;
    if (!rt_ds_mul3((uint64_t)d[3], D, 1, &tv) || !rt_ds_mul3(N, D, 1, &nd) || !rt_ds_fits(s[0], DT_BF16, tv) ||
        !rt_ds_fits(s[1], DT_I32, N) || !rt_ds_fits(s[2], DT_BF16, nd) || rt_l3_overlap(s[2], s[0]) ||
        rt_l3_overlap(s[2], s[1])) {
        RT_KM_ERR("ERR_INVALID_ARG", "KIMI_EMBED_VP: bf16 table[vl*D], i32 ids[N], distinct bf16 out[N*D] required");
        return -1;
    }
    if (!rt_km_ensure_module(st, errcode, errbuf, errsz) || !rt_ds_capture(st, a, 3, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr;
    uint32_t d8 = (uint32_t)(D / 8u);
    int32_t v0 = d[2], vl = d[3];
    void *params[] = {&p0, &p1, &p2, &d8, &v0, &vl};
    return rt_km_launch(st, RT_KM_FN_EMBED, (unsigned)N, 1u, 128u, params, errcode, errbuf, errsz);
}

/* KIMI_PREPARE: this module plus the DS and Q3 modules the wide verbs launch (all before any capture). */
static int rt_km_prepare(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    return rt_km_ensure_module(st, errcode, errbuf, errsz) && rt_ds_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_q3_ensure_module(st, errcode, errbuf, errsz)
               ? 1
               : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a Kimi verb (KIMI_*, DS_FP8_TO_BF16, DS_FP8_TO_W4T). */
static int rt_cuda_kimi_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                     char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    static const struct { const char *name; int nargs; } verbs[] = {
        {"KIMI_PREPARE", 0}, {"DS_FP8_TO_BF16", 5}, {"DS_FP8_TO_W4T", 6}, {"KIMI_LOAD_WINDOW", 4},
        {"KIMI_LOAD_MOE_FP8_W4", 12}, {"KIMI_ROUTE", 11}, {"KIMI_ROUTER_GEMV", 6}, {"KIMI_MOE_GU_W4", 10},
        {"KIMI_MOE_W4_GATE_UP_SILU", 12}, {"KIMI_MOE_W4_DOWN_ACC", 14}, {"KIMI_EMBED_VP", 7},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        if (strncmp(verb, "KIMI_", 5) != 0) return 0;
        RT_KM_ERR("ERR_PARSE", "unknown KIMI verb");
        return -1;
    }
    payload[0] = '\0';
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_KM_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_KM_ERR("ERR_UNSUPPORTED", "Kimi verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_km_prepare(st, errcode, errbuf, errsz);
        case 1: return rt_km_fp8_to_bf16(st, a, errcode, errbuf, errsz);
        case 2: return rt_km_fp8_to_w4t(st, a, errcode, errbuf, errsz);
        case 3: return rt_km_load_window(st, a, errcode, errbuf, errsz);
        case 4: return rt_km_load_moe(st, a, errcode, errbuf, errsz);
        case 5: return rt_km_route(st, a, errcode, errbuf, errsz);
        case 6: return rt_km_router_gemv(st, a, errcode, errbuf, errsz);
        case 7: return rt_km_moe_gu(st, a, errcode, errbuf, errsz);
        case 8: return rt_km_moe_gate_up(st, a, errcode, errbuf, errsz);
        case 9: return rt_km_moe_down(st, a, errcode, errbuf, errsz);
        default: return rt_km_embed_vp(st, a, errcode, errbuf, errsz);
    }
}

/* Session teardown: unloads the module. */
static void rt_km_cleanup(RtState *st) {
    RtKimiState *km = st ? (RtKimiState *)st->km_state : NULL;
    if (!km) return;
    if (km->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(km->mod);
    } else if (km->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)km->mod);
    }
    free(km);
    st->km_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_KIMI_FP8_H */
