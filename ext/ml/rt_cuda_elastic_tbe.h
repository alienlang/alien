#ifndef ALIEN_ML_RT_CUDA_ELASTIC_TBE_H
#define ALIEN_ML_RT_CUDA_ELASTIC_TBE_H

/* -------------------------------------------------------------------------
 * 8-GPU Elastic Fault-Tolerant Giant-TBE RecSys Training Extensions
 *
 * Provides:
 *   1. Zero-spill PTX 7.0 kernels (compiled from CUDA C source below via
 *      nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3; 0 spills, 0 stack sm_80/90):
 *      - ETBE_INIT_TABLES: fast deterministic stateless GPU table init
 *        (BF16/F32, 64-bit u64 addressing for >25 GiB/GPU tables).
 *      - ETBE_FWD: CR5-style warp-per-bag vectorized 128-bit TBE forward
 *        with shfl.sync index broadcast & 4-deep row unroll (BF16 & F32).
 *      - ETBE_BWD_UPDATE: fused deterministic sort-grouped sparse backward +
 *        in-place Rowwise-AdaGrad or SGD update (zero atomics, zero active_grads
 *        HBM buffer, optional deduplicated dirty-row emission).
 *      - ETBE_SHARD_UNPACK_VAR / ETBE_SHARD_PACK_VAR: single-kernel uneven
 *        shard pack/unpack for elastic world sizes (W=1..16, e.g. 8 -> 7 -> 8).
 *      - ETBE_SCALE_INPLACE: vectorized gradient scaling for uneven B_local.
 *      - ETBE_LN_RES_FWD / ETBE_LN_RES_BWD: fused Residual+LayerNorm for
 *        Wukong-8L (D=1024) dense overarch.
 *      - Dirty-row gather/scatter kernels for <1.5% overhead double-buffered
 *        async delta checkpointing & elastic shard-remapped recovery.
 *   2. Non-blocking variable-length NCCL All-to-All (ETBE_ALLTOALLV) on the
 *      dedicated high-priority comm lane with wait/done event sync & watchdog
 *      abort safety, plus GPU-to-GPU P2P table shard migration
 *      (ETBE_TABLE_MIGRATE_P2P) for zero-disk 7 -> 8 rejoin.
 *   3. Truly non-blocking double-buffered async D2H + background POSIX writer
 *      delta checkpoint engine (ETBE_DELTA_CKPT_*) confined by rt_path_guard.h.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include "rt_path_guard.h"

#define RT_ETBE_MAX_WORLD 16
#define RT_ETBE_MAX_DENSE 128
#define RT_ETBE_DELTA_MAGIC "ETBD0001"
#define RT_ETBE_DELTA_VER 1u
#define RT_ETBE_MAX_PINNED (2ULL * 1024ULL * 1024ULL * 1024ULL)

#if 0
---- etbe_kernels.cu (CUDA C reference source of RT_ETBE_PTX) ----
// Alien-ML Elastic Giant-TBE RecSys CUDA Kernels (sm_80 / sm_90, 0 spills, 0 stack).
// Build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 etbe_kernels.cu, ".version" pinned to 7.0.

typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned long long u64;
typedef int i32;
typedef long long i64;
struct __align__(16) u32x4 { u32 x, y, z, w; };
struct __align__(16) f32x4 { float x, y, z, w; };
// Variable-shard map passed BY VALUE as one kernel parameter (W <= 16 peers): no device metadata buffer,
// so every launch (and every CUDA Graph node) carries exactly the metadata its bounds were validated against.
struct EtbeVarMap { u32 t_cnts[16]; u32 t_offs[16]; u64 peer_offs[16]; };

static __device__ __forceinline__ u32 et_tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 et_ntid_x() { u32 r; asm("mov.u32 %0, %%ntid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 et_ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 et_ctaid_y() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 et_ctaid_z() { u32 r; asm("mov.u32 %0, %%ctaid.z;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 et_nctaid_x() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ void et_bar() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ float et_bits_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u32 et_f_bits(float x) { u32 r; asm("mov.b32 %0, %1;" : "=r"(r) : "f"(x)); return r; }
static __device__ __forceinline__ u16 et_f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ u32 et_f2bf2(float lo, float hi) {
    u32 r;
    asm("cvt.rn.bf16x2.f32 %0, %1, %2;" : "=r"(r) : "f"(hi), "f"(lo));
    return r;
}
static __device__ __forceinline__ float et_bf_lo(u32 w) { return et_bits_f(w << 16); }
static __device__ __forceinline__ float et_bf_hi(u32 w) { return et_bits_f(w & 0xFFFF0000u); }
static __device__ __forceinline__ float et_bf2f(u16 h) { return et_bits_f(((u32)h) << 16); }
static __device__ __forceinline__ float et_fma(float a, float b, float c) {
    float r;
    asm("fma.rn.f32 %0, %1, %2, %3;" : "=f"(r) : "f"(a), "f"(b), "f"(c));
    return r;
}
static __device__ __forceinline__ float et_div_rn(float a, float b) {
    float r;
    asm("div.rn.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b));
    return r;
}
static __device__ __forceinline__ float et_sqrt_rn(float x) {
    float r;
    asm("sqrt.rn.f32 %0, %1;" : "=f"(r) : "f"(x));
    return r;
}
static __device__ __forceinline__ float et_rsqrt(float x) {
    float r;
    asm("rsqrt.approx.f32 %0, %1;" : "=f"(r) : "f"(x));
    return r;
}
static __device__ __forceinline__ u32 et_shfl_idx_u32(u32 v, u32 lane, u32 c, u32 mask) {
    u32 r;
    asm volatile("shfl.sync.idx.b32 %0, %1, %2, %3, %4;" : "=r"(r) : "r"(v), "r"(lane), "r"(c), "r"(mask));
    return r;
}
static __device__ __forceinline__ u32 et_shfl_bfly_u32(u32 v, u32 delta, u32 c, u32 mask) {
    u32 r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, %3, %4;" : "=r"(r) : "r"(v), "r"(delta), "r"(c), "r"(mask));
    return r;
}
static __device__ __forceinline__ float et_shfl_bfly_f32(float v, u32 delta, u32 c, u32 mask) {
    return et_bits_f(et_shfl_bfly_u32(et_f_bits(v), delta, c, mask));
}
static __device__ __forceinline__ u32 et_match_any_u32(u32 mask, u32 v) {
    u32 r;
    asm volatile("match.any.sync.b32 %0, %1, %2;" : "=r"(r) : "r"(v), "r"(mask));
    return r;
}
static __device__ __forceinline__ u32 et_popc(u32 x) {
    u32 r;
    asm("popc.b32 %0, %1;" : "=r"(r) : "r"(x));
    return r;
}
static __device__ __forceinline__ u32 et_bfind(u32 x) {
    u32 r;
    asm("bfind.u32 %0, %1;" : "=r"(r) : "r"(x));
    return r;
}
static __device__ __forceinline__ u32 et_brev(u32 x) {
    u32 r;
    asm("brev.b32 %0, %1;" : "=r"(r) : "r"(x));
    return r;
}
static __device__ __forceinline__ u32 et_ctz(u32 x) {
    return 31u - et_bfind(et_brev(x));
}
static __device__ __forceinline__ void et_ld_nc_u4(const void *p, u32 &x, u32 &y, u32 &z, u32 &w) {
    asm("ld.global.nc.v4.u32 {%0, %1, %2, %3}, [%4];"
        : "=r"(x), "=r"(y), "=r"(z), "=r"(w) : "l"(p));
}
static __device__ __forceinline__ void et_ld_nc_f4(const void *p, float &x, float &y, float &z, float &w) {
    asm("ld.global.nc.v4.f32 {%0, %1, %2, %3}, [%4];"
        : "=f"(x), "=f"(y), "=f"(z), "=f"(w) : "l"(p));
}
static __device__ __forceinline__ void et_st_u4(void *p, u32 x, u32 y, u32 z, u32 w) {
    asm volatile("st.global.v4.u32 [%0], {%1, %2, %3, %4};"
                 :: "l"(p), "r"(x), "r"(y), "r"(z), "r"(w) : "memory");
}
static __device__ __forceinline__ void et_st_f4(void *p, float x, float y, float z, float w) {
    asm volatile("st.global.v4.f32 [%0], {%1, %2, %3, %4};"
                 :: "l"(p), "f"(x), "f"(y), "f"(z), "f"(w) : "memory");
}
static __device__ __forceinline__ u32 et_atom_add_smem_u32(u32 *p, u32 v) {
    u32 o;
    asm volatile("{ .reg .u64 sa; cvta.to.shared.u64 sa, %1; atom.shared.add.u32 %0, [sa], %2; }"
                 : "=r"(o) : "l"(p), "r"(v) : "memory");
    return o;
}
static __device__ __forceinline__ u32 et_atom_add_glob_u32(u32 *p, u32 v) {
    u32 o;
    asm volatile("atom.global.add.u32 %0, [%1], %2;" : "=r"(o) : "l"(p), "r"(v) : "memory");
    return o;
}
static __device__ __forceinline__ void et_red_add_glob_f32(float *p, float v) {
    asm volatile("red.global.add.f32 [%0], %1;" :: "l"(p), "f"(v) : "memory");
}

static __device__ __forceinline__ float et_hash_val(u64 row, u64 col, u64 seed, float scale) {
    u64 key = ((row * 2654435761ULL) ^ (col * 2246822519ULL) ^ (seed * 3266489917ULL)) & 0xFFFFFFFFULL;
    key = ((key ^ (key >> 16)) * 0x45d9f3bULL) & 0xFFFFFFFFULL;
    key = (key ^ (key >> 16)) & 0xFFFFFFFFULL;
    return ((float)(key & 0xFFFFu) * (1.0f / 32768.0f) - 1.0f) * scale;
}

// 1a. Fast Deterministic Table Init (BF16, 64-bit u64 addressing)
extern "C" __global__ void __launch_bounds__(256)
etbe_init_tables_bf16(u16 *__restrict__ tables, u64 global_row_off, u64 n_rows, u32 D, u64 seed, float scale) {
    u64 total = n_rows * (u64)D;
    u64 idx = (u64)et_ctaid_x() * (u64)et_ntid_x() + (u64)et_tid_x();
    u64 stride = (u64)et_nctaid_x() * (u64)et_ntid_x();
    u64 d64 = (u64)D;
    for (u64 i = idx; i < total; i += stride) {
        u64 r = i / d64;
        u64 c = i - r * d64;
        tables[i] = et_f2bf(et_hash_val(global_row_off + r, c, seed, scale));
    }
}

// 1b. Fast Deterministic Table Init (F32, 64-bit u64 addressing)
extern "C" __global__ void __launch_bounds__(256)
etbe_init_tables_f32(float *__restrict__ tables, u64 global_row_off, u64 n_rows, u32 D, u64 seed, float scale) {
    u64 total = n_rows * (u64)D;
    u64 idx = (u64)et_ctaid_x() * (u64)et_ntid_x() + (u64)et_tid_x();
    u64 stride = (u64)et_nctaid_x() * (u64)et_ntid_x();
    u64 d64 = (u64)D;
    for (u64 i = idx; i < total; i += stride) {
        u64 r = i / d64;
        u64 c = i - r * d64;
        tables[i] = et_hash_val(global_row_off + r, c, seed, scale);
    }
}

// 2a. CR5-style Warp-Per-Bag Vectorized BF16 Forward (D in {32, 64, 128, 256}, 128-bit u32x4 loads, 4-deep unroll)
extern "C" __global__ void __launch_bounds__(256)
etbe_fwd_bf16_warp(
    const u16 *__restrict__ tables,
    const u64 *__restrict__ row_offs,
    const i32 *__restrict__ indices,
    const i32 *__restrict__ offsets,
    const float *__restrict__ psw,
    u16 *__restrict__ out,
    u32 B, u32 T, u32 D, u32 out_F, u32 out_f_off,
    u32 mode_mean, u64 total_rows, u32 nnz_cap, u32 lg)
{
    u32 G = 1u << lg;
    u32 lane = et_tid_x() & 31u;
    u32 glane = lane & (G - 1u);
    u32 seg = lane - glane;
    u32 mask = ((G == 32u) ? 0xFFFFFFFFu : ((1u << G) - 1u)) << seg;
    u32 shc = ((32u - G) << 8) | 31u;

    u64 tid_g = (u64)et_ctaid_x() * 256ULL + (u64)et_tid_x();
    u64 tb = tid_g >> lg;
    u64 n_bags = (u64)B * (u64)T;
    if (tb >= n_bags) return;

    u32 t = (u32)(tb / (u64)B);
    u32 b = (u32)(tb - (u64)t * (u64)B);
    i32 s0 = offsets[tb];
    i32 s1 = offsets[tb + 1ULL];
    if (s1 < 0) s1 = 0;
    if ((u32)s1 > nnz_cap) s1 = (i32)nnz_cap;
    if (s0 < 0) s0 = 0;
    if (s0 > s1) s0 = s1;

    u64 r0 = row_offs[t];
    u64 r1 = (t + 1u < T) ? row_offs[t + 1u] : total_rows;
    u64 t_rows = (r1 <= total_rows && r0 <= r1) ? (r1 - r0) : 0ULL;

    float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f;
    float a4 = 0.0f, a5 = 0.0f, a6 = 0.0f, a7 = 0.0f;
    u64 row_bytes = (u64)D * 2ULL;
    u64 lane_off = (u64)glane * 16ULL;
    const char *tbase = (const char *)tables + lane_off;
    bool has_psw = (psw != 0);

    for (u32 pos = (u32)s0; pos < (u32)s1; pos += G) {
        u32 k = pos + glane;
        u32 grow = 0xFFFFFFFFu;
        float wgt = 1.0f;
        if (k < (u32)s1) {
            i32 ix = indices[k];
            if (ix >= 0 && (u64)ix < t_rows) {
                u64 gr = r0 + (u64)ix;
                if (gr < total_rows) grow = (u32)gr;
            }
            if (has_psw) wgt = psw[k];
        }
        u32 lim = ((u32)s1 - pos < G) ? ((u32)s1 - pos) : G;
        for (u32 j = 0; j < lim; j += 2u) {
            u32 g0 = et_shfl_idx_u32(grow, j, shc, mask);
            u32 g1 = (j + 1u < lim) ? et_shfl_idx_u32(grow, j + 1u, shc, mask) : 0xFFFFFFFFu;
            u32 x0 = 0u, y0 = 0u, z0 = 0u, w0 = 0u;
            u32 x1 = 0u, y1 = 0u, z1 = 0u, w1 = 0u;
            if (g0 != 0xFFFFFFFFu) et_ld_nc_u4(tbase + (u64)g0 * row_bytes, x0, y0, z0, w0);
            if (g1 != 0xFFFFFFFFu) et_ld_nc_u4(tbase + (u64)g1 * row_bytes, x1, y1, z1, w1);
            if (g0 != 0xFFFFFFFFu) {
                float s_0 = has_psw ? et_bits_f(et_shfl_idx_u32(et_f_bits(wgt), j, shc, mask)) : 1.0f;
                a0 = et_fma(et_bf_lo(x0), s_0, a0); a1 = et_fma(et_bf_hi(x0), s_0, a1);
                a2 = et_fma(et_bf_lo(y0), s_0, a2); a3 = et_fma(et_bf_hi(y0), s_0, a3);
                a4 = et_fma(et_bf_lo(z0), s_0, a4); a5 = et_fma(et_bf_hi(z0), s_0, a5);
                a6 = et_fma(et_bf_lo(w0), s_0, a6); a7 = et_fma(et_bf_hi(w0), s_0, a7);
            }
            if (g1 != 0xFFFFFFFFu) {
                float s_1 = has_psw ? et_bits_f(et_shfl_idx_u32(et_f_bits(wgt), j + 1u, shc, mask)) : 1.0f;
                a0 = et_fma(et_bf_lo(x1), s_1, a0); a1 = et_fma(et_bf_hi(x1), s_1, a1);
                a2 = et_fma(et_bf_lo(y1), s_1, a2); a3 = et_fma(et_bf_hi(y1), s_1, a3);
                a4 = et_fma(et_bf_lo(z1), s_1, a4); a5 = et_fma(et_bf_hi(z1), s_1, a5);
                a6 = et_fma(et_bf_lo(w1), s_1, a6); a7 = et_fma(et_bf_hi(w1), s_1, a7);
            }
        }
    }

    if (mode_mean != 0u && s1 > s0) {
        float inv = et_div_rn(1.0f, (float)(s1 - s0));
        a0 *= inv; a1 *= inv; a2 *= inv; a3 *= inv;
        a4 *= inv; a5 *= inv; a6 *= inv; a7 *= inv;
    }

    u64 out_row = (u64)b * (u64)out_F + (u64)(out_f_off + t);
    et_st_u4((char *)out + out_row * row_bytes + lane_off,
             et_f2bf2(a0, a1), et_f2bf2(a2, a3), et_f2bf2(a4, a5), et_f2bf2(a6, a7));
}

// 2b. CR5-style Warp-Per-Bag Vectorized F32 Forward (D in {16, 32, 64, 128}, 128-bit f32x4 loads)
extern "C" __global__ void __launch_bounds__(256)
etbe_fwd_f32_warp(
    const float *__restrict__ tables,
    const u64 *__restrict__ row_offs,
    const i32 *__restrict__ indices,
    const i32 *__restrict__ offsets,
    const float *__restrict__ psw,
    float *__restrict__ out,
    u32 B, u32 T, u32 D, u32 out_F, u32 out_f_off,
    u32 mode_mean, u64 total_rows, u32 nnz_cap, u32 lg)
{
    u32 G = 1u << lg;
    u32 lane = et_tid_x() & 31u;
    u32 glane = lane & (G - 1u);
    u32 seg = lane - glane;
    u32 mask = ((G == 32u) ? 0xFFFFFFFFu : ((1u << G) - 1u)) << seg;
    u32 shc = ((32u - G) << 8) | 31u;

    u64 tid_g = (u64)et_ctaid_x() * 256ULL + (u64)et_tid_x();
    u64 tb = tid_g >> lg;
    u64 n_bags = (u64)B * (u64)T;
    if (tb >= n_bags) return;

    u32 t = (u32)(tb / (u64)B);
    u32 b = (u32)(tb - (u64)t * (u64)B);
    i32 s0 = offsets[tb];
    i32 s1 = offsets[tb + 1ULL];
    if (s1 < 0) s1 = 0;
    if ((u32)s1 > nnz_cap) s1 = (i32)nnz_cap;
    if (s0 < 0) s0 = 0;
    if (s0 > s1) s0 = s1;

    u64 r0 = row_offs[t];
    u64 r1 = (t + 1u < T) ? row_offs[t + 1u] : total_rows;
    u64 t_rows = (r1 <= total_rows && r0 <= r1) ? (r1 - r0) : 0ULL;

    float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f;
    u64 row_bytes = (u64)D * 4ULL;
    u64 lane_off = (u64)glane * 16ULL;
    const char *tbase = (const char *)tables + lane_off;
    bool has_psw = (psw != 0);

    for (u32 pos = (u32)s0; pos < (u32)s1; pos += G) {
        u32 k = pos + glane;
        u32 grow = 0xFFFFFFFFu;
        float wgt = 1.0f;
        if (k < (u32)s1) {
            i32 ix = indices[k];
            if (ix >= 0 && (u64)ix < t_rows) {
                u64 gr = r0 + (u64)ix;
                if (gr < total_rows) grow = (u32)gr;
            }
            if (has_psw) wgt = psw[k];
        }
        u32 lim = ((u32)s1 - pos < G) ? ((u32)s1 - pos) : G;
        for (u32 j = 0; j < lim; j += 2u) {
            u32 g0 = et_shfl_idx_u32(grow, j, shc, mask);
            u32 g1 = (j + 1u < lim) ? et_shfl_idx_u32(grow, j + 1u, shc, mask) : 0xFFFFFFFFu;
            float x0 = 0.0f, y0 = 0.0f, z0 = 0.0f, w0 = 0.0f;
            float x1 = 0.0f, y1 = 0.0f, z1 = 0.0f, w1 = 0.0f;
            if (g0 != 0xFFFFFFFFu) et_ld_nc_f4(tbase + (u64)g0 * row_bytes, x0, y0, z0, w0);
            if (g1 != 0xFFFFFFFFu) et_ld_nc_f4(tbase + (u64)g1 * row_bytes, x1, y1, z1, w1);
            if (g0 != 0xFFFFFFFFu) {
                float s_0 = has_psw ? et_bits_f(et_shfl_idx_u32(et_f_bits(wgt), j, shc, mask)) : 1.0f;
                a0 = et_fma(x0, s_0, a0); a1 = et_fma(y0, s_0, a1);
                a2 = et_fma(z0, s_0, a2); a3 = et_fma(w0, s_0, a3);
            }
            if (g1 != 0xFFFFFFFFu) {
                float s_1 = has_psw ? et_bits_f(et_shfl_idx_u32(et_f_bits(wgt), j + 1u, shc, mask)) : 1.0f;
                a0 = et_fma(x1, s_1, a0); a1 = et_fma(y1, s_1, a1);
                a2 = et_fma(z1, s_1, a2); a3 = et_fma(w1, s_1, a3);
            }
        }
    }

    if (mode_mean != 0u && s1 > s0) {
        float inv = et_div_rn(1.0f, (float)(s1 - s0));
        a0 *= inv; a1 *= inv; a2 *= inv; a3 *= inv;
    }

    u64 out_row = (u64)b * (u64)out_F + (u64)(out_f_off + t);
    et_st_f4((char *)out + out_row * row_bytes + lane_off, a0, a1, a2, a3);
}

// 3a. Backward Pair Emission: warp-per-bag emits (key=global_row, val=(scale<<32)|out_row)
extern "C" __global__ void __launch_bounds__(256)
etbe_bwd_emit_pairs(
    const u64 *__restrict__ row_offs,
    const i32 *__restrict__ indices,
    const i32 *__restrict__ offsets,
    const float *__restrict__ psw,
    u32 *__restrict__ keys,
    u64 *__restrict__ vals,
    u32 B, u32 T, u32 out_F, u32 out_f_off,
    u32 mode_mean, u64 total_rows, u32 nnz_cap)
{
    u32 warp_g = et_ctaid_x() * 8u + (et_tid_x() >> 5);
    u32 lane = et_tid_x() & 31u;
    u64 n_bags = (u64)B * (u64)T;
    if ((u64)warp_g >= n_bags) return;

    u32 t = warp_g / B;
    u32 b = warp_g - t * B;
    i32 s0 = offsets[warp_g];
    i32 s1 = offsets[warp_g + 1u];
    if (s1 < 0) s1 = 0;
    if ((u32)s1 > nnz_cap) s1 = (i32)nnz_cap;
    if (s0 < 0) s0 = 0;
    if (s0 > s1) s0 = s1;

    u64 r0 = row_offs[t];
    u64 r1 = (t + 1u < T) ? row_offs[t + 1u] : total_rows;
    u64 t_rows = (r1 <= total_rows && r0 <= r1) ? (r1 - r0) : 0ULL;

    u32 out_row = b * out_F + out_f_off + t;
    float base_sc = (mode_mean != 0u && s1 > s0) ? et_div_rn(1.0f, (float)(s1 - s0)) : 1.0f;
    bool has_psw = (psw != 0);

    for (u32 k = (u32)s0 + lane; k < (u32)s1; k += 32u) {
        i32 ix = indices[k];
        if (ix >= 0 && (u64)ix < t_rows) {
            u64 gr = r0 + (u64)ix;
            if (gr < total_rows) {
                float sc = has_psw ? (psw[k] * base_sc) : base_sc;
                keys[k] = (u32)gr;
                vals[k] = ((u64)et_f_bits(sc) << 32) | (u64)out_row;
            }
        }
    }
}

// 3b. Stable 8-bit LSD Radix Sort: Histogram (2048 keys/tile, coalesced hist[tile*256 + d])
extern "C" __global__ void __launch_bounds__(256)
etbe_rs_hist(const u32 *__restrict__ keys, u32 *__restrict__ hist, u32 nnz, u32 shift) {
    __shared__ u32 s_h[256];
    u32 tid = et_tid_x();
    s_h[tid] = 0u;
    et_bar();

    u32 tile = et_ctaid_x();
    u32 base = tile * 2048u;
    for (u32 w = 0; w < 8u; ++w) {
        u32 i = base + w * 256u + tid;
        if (i < nnz) {
            u32 d = (keys[i] >> shift) & 255u;
            et_atom_add_smem_u32(&s_h[d], 1u);
        }
    }
    et_bar();
    hist[(u64)tile * 256ULL + (u64)tid] = s_h[tid];
}

// 3c. Stable 8-bit LSD Radix Sort: Coalesced Prefix Scan over hist[ntiles * 256] (1 CTA of 256 threads)
extern "C" __global__ void __launch_bounds__(256)
etbe_rs_scan(u32 *__restrict__ hist, u32 ntiles) {
    __shared__ u32 s_tot[256];
    u32 d = et_tid_x();
    u32 sum = 0u;
    for (u32 t = 0; t < ntiles; ++t) {
        u64 idx = (u64)t * 256ULL + (u64)d;
        u32 c = hist[idx];
        hist[idx] = sum;
        sum += c;
    }
    s_tot[d] = sum;
    et_bar();

    // Inclusive Hillis-Steele scan on 256 elements, then convert to exclusive
    u32 val = s_tot[d];
    for (u32 off = 1u; off < 256u; off <<= 1) {
        u32 add = (d >= off) ? s_tot[d - off] : 0u;
        et_bar();
        val += add;
        s_tot[d] = val;
        et_bar();
    }
    u32 base_off = val - sum;
    for (u32 t = 0; t < ntiles; ++t) {
        hist[(u64)t * 256ULL + (u64)d] += base_off;
    }
}

// 3d. Stable 8-bit LSD Radix Sort: Zero-Atomic Stable Scatter via native match.any.sync.b32
extern "C" __global__ void __launch_bounds__(256)
etbe_rs_scatter(
    const u32 *__restrict__ kin, const u64 *__restrict__ vin,
    u32 *__restrict__ kout, u64 *__restrict__ vout,
    const u32 *__restrict__ hist, u32 nnz, u32 shift)
{
    __shared__ u32 s_base[256];
    __shared__ u32 s_wh[8 * 256];
    u32 tid = et_tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 tile = et_ctaid_x();

    s_base[tid] = hist[(u64)tile * 256ULL + (u64)tid];
    et_bar();

    u32 base = tile * 2048u;
    u32 lt_mask = (1u << lane) - 1u;
    for (u32 w = 0; w < 8u; ++w) {
        for (u32 r = 0; r < 8u; ++r) s_wh[r * 256u + tid] = 0u;
        et_bar();

        u32 i = base + w * 256u + tid;
        bool valid = (i < nnz);
        u32 key = valid ? kin[i] : 0u;
        u64 val = valid ? vin[i] : 0ULL;
        u32 dig = valid ? ((key >> shift) & 255u) : 256u;

        u32 peers = et_match_any_u32(0xFFFFFFFFu, dig);
        u32 lrank = et_popc(peers & lt_mask);
        if (valid && et_ctz(peers) == lane) {
            s_wh[warp * 256u + dig] = et_popc(peers);
        }
        et_bar();

        // Thread tid owns digit tid across the 8 warps
        u32 acc = s_base[tid];
        for (u32 r = 0; r < 8u; ++r) {
            u32 c = s_wh[r * 256u + tid];
            s_wh[r * 256u + tid] = acc;
            acc += c;
        }
        s_base[tid] = acc;
        et_bar();

        if (valid) {
            u32 dst = s_wh[warp * 256u + dig] + lrank;
            kout[dst] = key;
            vout[dst] = val;
        }
        et_bar();
    }
}

// 3e. Identify unique active-row run starts & emit deduplicated dirty row IDs
extern "C" __global__ void __launch_bounds__(256)
etbe_bwd_find_runs(
    const u32 *__restrict__ keys,
    u32 *__restrict__ run_starts,
    u32 *__restrict__ dirty_rows,
    u32 *__restrict__ n_runs_out,
    u32 nnz, u32 total_rows)
{
    __shared__ u32 s_cnt;
    __shared__ u32 s_base;
    u32 tid = et_tid_x();
    if (tid == 0u) s_cnt = 0u;
    et_bar();

    u32 i = et_ctaid_x() * 256u + tid;
    bool is_head = false;
    u32 key = 0u;
    if (i < nnz) {
        key = keys[i];
        if (key < total_rows && (i == 0u || key != keys[i - 1u])) is_head = true;
    }
    u32 local_pos = 0u;
    if (is_head) local_pos = et_atom_add_smem_u32(&s_cnt, 1u);
    et_bar();

    if (tid == 0u && s_cnt > 0u) {
        s_base = et_atom_add_glob_u32(n_runs_out, s_cnt);
    }
    et_bar();

    if (is_head) {
        u32 pos = s_base + local_pos;
        run_starts[pos] = i;
        if (dirty_rows != 0) dirty_rows[pos] = key;
    }
}

// 3f. Fused Deterministic Backward + In-Place Rowwise-AdaGrad / SGD Update (BF16, 128-bit u32x4)
extern "C" __global__ void __launch_bounds__(128, 4)
etbe_bwd_update_bf16_warp(
    u16 *__restrict__ tables,
    float *__restrict__ row_acc,
    const u32 *__restrict__ keys,
    const u64 *__restrict__ vals,
    const u32 *__restrict__ run_starts,
    const u32 *__restrict__ n_runs_ptr,
    const u16 *__restrict__ dout,
    u32 nnz, u32 D, u32 opt_mode, float lr, float eps, float wd, u32 lg)
{
    u32 n_runs = *n_runs_ptr;
    u32 G = 1u << lg;
    u32 lane = et_tid_x() & 31u;
    u32 glane = lane & (G - 1u);
    u32 seg = lane - glane;
    u32 mask = ((G == 32u) ? 0xFFFFFFFFu : ((1u << G) - 1u)) << seg;
    u32 shc = ((32u - G) << 8) | 31u;

    u32 g_tid = et_ctaid_x() * 128u + et_tid_x();
    u32 run_idx = g_tid >> lg;
    u32 run_stride = (et_nctaid_x() * 128u) >> lg;

    u64 row_bytes = (u64)D * 2ULL;
    u64 lane_off = (u64)glane * 16ULL;
    const char *dbase = (const char *)dout + lane_off;
    char *tbase = (char *)tables + lane_off;

    for (u32 r = run_idx; r < n_runs; r += run_stride) {
        u32 k = run_starts[r];
        u32 row = keys[k];
        float g0 = 0.0f, g1 = 0.0f, g2 = 0.0f, g3 = 0.0f;
        float g4 = 0.0f, g5 = 0.0f, g6 = 0.0f, g7 = 0.0f;

        while (k < nnz && keys[k] == row) {
            u64 v = vals[k];
            u32 bag_row = (u32)v;
            float sc = et_bits_f((u32)(v >> 32));
            u32 dx, dy, dz, dw;
            et_ld_nc_u4(dbase + (u64)bag_row * row_bytes, dx, dy, dz, dw);
            g0 = et_fma(et_bf_lo(dx), sc, g0); g1 = et_fma(et_bf_hi(dx), sc, g1);
            g2 = et_fma(et_bf_lo(dy), sc, g2); g3 = et_fma(et_bf_hi(dy), sc, g3);
            g4 = et_fma(et_bf_lo(dz), sc, g4); g5 = et_fma(et_bf_hi(dz), sc, g5);
            g6 = et_fma(et_bf_lo(dw), sc, g6); g7 = et_fma(et_bf_hi(dw), sc, g7);
            k++;
        }

        void *wptr = (void *)(tbase + (u64)row * row_bytes);
        u32 wx, wy, wz, ww;
        et_ld_nc_u4(wptr, wx, wy, wz, ww);

        if (wd != 0.0f) {
            g0 = et_fma(wd, et_bf_lo(wx), g0); g1 = et_fma(wd, et_bf_hi(wx), g1);
            g2 = et_fma(wd, et_bf_lo(wy), g2); g3 = et_fma(wd, et_bf_hi(wy), g3);
            g4 = et_fma(wd, et_bf_lo(wz), g4); g5 = et_fma(wd, et_bf_hi(wz), g5);
            g6 = et_fma(wd, et_bf_lo(ww), g6); g7 = et_fma(wd, et_bf_hi(ww), g7);
        }

        float step = -lr;
        if (opt_mode == 0u) {
            float sq = g0 * g0 + g1 * g1 + g2 * g2 + g3 * g3 + g4 * g4 + g5 * g5 + g6 * g6 + g7 * g7;
            if (G >= 32u) sq += et_shfl_bfly_f32(sq, 16u, shc, mask);
            if (G >= 16u) sq += et_shfl_bfly_f32(sq, 8u, shc, mask);
            if (G >= 8u)  sq += et_shfl_bfly_f32(sq, 4u, shc, mask);
            if (G >= 4u)  sq += et_shfl_bfly_f32(sq, 2u, shc, mask);
            if (G >= 2u)  sq += et_shfl_bfly_f32(sq, 1u, shc, mask);
            if (glane == 0u) {
                float mean_sq = et_div_rn(sq, (float)D);
                float acc = row_acc[row] + mean_sq;
                row_acc[row] = acc;
                step = -et_div_rn(lr, et_sqrt_rn(acc) + eps);
            }
            step = et_bits_f(et_shfl_idx_u32(et_f_bits(step), 0u, shc, mask));
        }

        et_st_u4(wptr,
                 et_f2bf2(et_fma(step, g0, et_bf_lo(wx)), et_fma(step, g1, et_bf_hi(wx))),
                 et_f2bf2(et_fma(step, g2, et_bf_lo(wy)), et_fma(step, g3, et_bf_hi(wy))),
                 et_f2bf2(et_fma(step, g4, et_bf_lo(wz)), et_fma(step, g5, et_bf_hi(wz))),
                 et_f2bf2(et_fma(step, g6, et_bf_lo(ww)), et_fma(step, g7, et_bf_hi(ww))));
    }
}

// 3g. Fused Deterministic Backward + In-Place Rowwise-AdaGrad / SGD Update (F32, 128-bit f32x4)
extern "C" __global__ void __launch_bounds__(128)
etbe_bwd_update_f32_warp(
    float *__restrict__ tables,
    float *__restrict__ row_acc,
    const u32 *__restrict__ keys,
    const u64 *__restrict__ vals,
    const u32 *__restrict__ run_starts,
    const u32 *__restrict__ n_runs_ptr,
    const float *__restrict__ dout,
    u32 nnz, u32 D, u32 opt_mode, float lr, float eps, float wd, u32 lg)
{
    u32 n_runs = *n_runs_ptr;
    u32 G = 1u << lg;
    u32 lane = et_tid_x() & 31u;
    u32 glane = lane & (G - 1u);
    u32 seg = lane - glane;
    u32 mask = ((G == 32u) ? 0xFFFFFFFFu : ((1u << G) - 1u)) << seg;
    u32 shc = ((32u - G) << 8) | 31u;

    u32 g_tid = et_ctaid_x() * 128u + et_tid_x();
    u32 run_idx = g_tid >> lg;
    u32 run_stride = (et_nctaid_x() * 128u) >> lg;

    u64 row_bytes = (u64)D * 4ULL;
    u64 lane_off = (u64)glane * 16ULL;
    const char *dbase = (const char *)dout + lane_off;
    char *tbase = (char *)tables + lane_off;

    for (u32 r = run_idx; r < n_runs; r += run_stride) {
        u32 k = run_starts[r];
        u32 row = keys[k];
        float g0 = 0.0f, g1 = 0.0f, g2 = 0.0f, g3 = 0.0f;

        while (k < nnz && keys[k] == row) {
            u64 v = vals[k];
            u32 bag_row = (u32)v;
            float sc = et_bits_f((u32)(v >> 32));
            float dx, dy, dz, dw;
            et_ld_nc_f4(dbase + (u64)bag_row * row_bytes, dx, dy, dz, dw);
            g0 = et_fma(dx, sc, g0); g1 = et_fma(dy, sc, g1);
            g2 = et_fma(dz, sc, g2); g3 = et_fma(dw, sc, g3);
            k++;
        }

        void *wptr = (void *)(tbase + (u64)row * row_bytes);
        float wx, wy, wz, ww;
        et_ld_nc_f4(wptr, wx, wy, wz, ww);

        if (wd != 0.0f) {
            g0 = et_fma(wd, wx, g0); g1 = et_fma(wd, wy, g1);
            g2 = et_fma(wd, wz, g2); g3 = et_fma(wd, ww, g3);
        }

        float step = -lr;
        if (opt_mode == 0u) {
            float sq = g0 * g0 + g1 * g1 + g2 * g2 + g3 * g3;
            if (G >= 32u) sq += et_shfl_bfly_f32(sq, 16u, shc, mask);
            if (G >= 16u) sq += et_shfl_bfly_f32(sq, 8u, shc, mask);
            if (G >= 8u)  sq += et_shfl_bfly_f32(sq, 4u, shc, mask);
            if (G >= 4u)  sq += et_shfl_bfly_f32(sq, 2u, shc, mask);
            if (G >= 2u)  sq += et_shfl_bfly_f32(sq, 1u, shc, mask);
            if (glane == 0u) {
                float mean_sq = et_div_rn(sq, (float)D);
                float acc = row_acc[row] + mean_sq;
                row_acc[row] = acc;
                step = -et_div_rn(lr, et_sqrt_rn(acc) + eps);
            }
            step = et_bits_f(et_shfl_idx_u32(et_f_bits(step), 0u, shc, mask));
        }

        et_st_f4(wptr, et_fma(step, g0, wx), et_fma(step, g1, wy),
                 et_fma(step, g2, wz), et_fma(step, g3, ww));
    }
}

// 4a. Vectorized 128-bit Variable-Shard Unpack BF16 (8 bf16/thread when D%8==0, 64-bit u64 offsets)
extern "C" __global__ void __launch_bounds__(256)
etbe_unpack_var_bf16(
    const u16 *__restrict__ recv_buf,
    u16 *__restrict__ all_f,
    const EtbeVarMap vm,
    u32 B_loc, u32 D, u32 F_tot, u32 f_off)
{
    u32 p = et_ctaid_z();
    u32 b = et_ctaid_y();
    if (b >= B_loc) return;
    u32 tp = vm.t_cnts[p];
    u32 toff = vm.t_offs[p];
    u64 pbase = vm.peer_offs[p];
    u64 n_elem = (u64)tp * (u64)D;
    u64 tid = (u64)et_ctaid_x() * 256ULL + (u64)et_tid_x();
    if ((D & 7u) == 0u) {
        u64 n_vec = n_elem >> 3;
        if (tid >= n_vec) return;
        u64 elem_i = tid << 3;
        u64 src_i = pbase + (u64)b * n_elem + elem_i;
        u64 dst_i = ((u64)b * (u64)F_tot + (u64)(f_off + toff)) * (u64)D + elem_i;
        u32 x, y, z, w;
        et_ld_nc_u4(recv_buf + src_i, x, y, z, w);
        et_st_u4(all_f + dst_i, x, y, z, w);
    } else {
        if (tid >= n_elem) return;
        u64 src_i = pbase + (u64)b * n_elem + tid;
        u64 dst_i = ((u64)b * (u64)F_tot + (u64)(f_off + toff)) * (u64)D + tid;
        all_f[dst_i] = recv_buf[src_i];
    }
}

// 4b. Variable-Shard Unpack F32
extern "C" __global__ void __launch_bounds__(256)
etbe_unpack_var_f32(
    const float *__restrict__ recv_buf,
    float *__restrict__ all_f,
    const EtbeVarMap vm,
    u32 B_loc, u32 D, u32 F_tot, u32 f_off)
{
    u32 p = et_ctaid_z();
    u32 b = et_ctaid_y();
    if (b >= B_loc) return;
    u32 tp = vm.t_cnts[p];
    u32 toff = vm.t_offs[p];
    u64 pbase = vm.peer_offs[p];
    u64 n_elem = (u64)tp * (u64)D;
    u64 idx = (u64)et_ctaid_x() * 256ULL + (u64)et_tid_x();
    if (idx >= n_elem) return;

    u64 src_i = pbase + (u64)b * n_elem + idx;
    u64 dst_i = ((u64)b * (u64)F_tot + (u64)(f_off + toff)) * (u64)D + idx;
    all_f[dst_i] = recv_buf[src_i];
}

// 4c. Vectorized 128-bit Variable-Shard Scaled Pack BF16 (8 bf16/thread when D%8==0)
extern "C" __global__ void __launch_bounds__(256)
etbe_pack_var_bf16(
    const u16 *__restrict__ d_all_f,
    u16 *__restrict__ send_buf,
    const EtbeVarMap vm,
    u32 B_loc, u32 D, u32 F_tot, u32 f_off, float scale)
{
    u32 p = et_ctaid_z();
    u32 b = et_ctaid_y();
    if (b >= B_loc) return;
    u32 tp = vm.t_cnts[p];
    u32 toff = vm.t_offs[p];
    u64 pbase = vm.peer_offs[p];
    u64 n_elem = (u64)tp * (u64)D;
    u64 tid = (u64)et_ctaid_x() * 256ULL + (u64)et_tid_x();
    if ((D & 7u) == 0u) {
        u64 n_vec = n_elem >> 3;
        if (tid >= n_vec) return;
        u64 elem_i = tid << 3;
        u64 src_i = ((u64)b * (u64)F_tot + (u64)(f_off + toff)) * (u64)D + elem_i;
        u64 dst_i = pbase + (u64)b * n_elem + elem_i;
        u32 x, y, z, w;
        et_ld_nc_u4(d_all_f + src_i, x, y, z, w);
        et_st_u4(send_buf + dst_i,
                 et_f2bf2(et_bf_lo(x) * scale, et_bf_hi(x) * scale),
                 et_f2bf2(et_bf_lo(y) * scale, et_bf_hi(y) * scale),
                 et_f2bf2(et_bf_lo(z) * scale, et_bf_hi(z) * scale),
                 et_f2bf2(et_bf_lo(w) * scale, et_bf_hi(w) * scale));
    } else {
        if (tid >= n_elem) return;
        u64 src_i = ((u64)b * (u64)F_tot + (u64)(f_off + toff)) * (u64)D + tid;
        u64 dst_i = pbase + (u64)b * n_elem + tid;
        send_buf[dst_i] = et_f2bf(et_bf2f(d_all_f[src_i]) * scale);
    }
}

// 4d. Variable-Shard Scaled Pack F32
extern "C" __global__ void __launch_bounds__(256)
etbe_pack_var_f32(
    const float *__restrict__ d_all_f,
    float *__restrict__ send_buf,
    const EtbeVarMap vm,
    u32 B_loc, u32 D, u32 F_tot, u32 f_off, float scale)
{
    u32 p = et_ctaid_z();
    u32 b = et_ctaid_y();
    if (b >= B_loc) return;
    u32 tp = vm.t_cnts[p];
    u32 toff = vm.t_offs[p];
    u64 pbase = vm.peer_offs[p];
    u64 n_elem = (u64)tp * (u64)D;
    u64 idx = (u64)et_ctaid_x() * 256ULL + (u64)et_tid_x();
    if (idx >= n_elem) return;

    u64 src_i = ((u64)b * (u64)F_tot + (u64)(f_off + toff)) * (u64)D + idx;
    u64 dst_i = pbase + (u64)b * n_elem + idx;
    send_buf[dst_i] = d_all_f[src_i] * scale;
}

// 5a. In-place Scale F32
extern "C" __global__ void __launch_bounds__(256)
etbe_scale_inplace_f32(float *__restrict__ buf, u64 n, float scale) {
    u64 i = (u64)et_ctaid_x() * 256ULL + (u64)et_tid_x();
    u64 stride = (u64)et_nctaid_x() * 256ULL;
    for (; i < n; i += stride) buf[i] *= scale;
}

// 5b. Vectorized 128-bit In-place Scale BF16
extern "C" __global__ void __launch_bounds__(256)
etbe_scale_inplace_bf16(u16 *__restrict__ buf, u64 n, float scale) {
    u64 i = (u64)et_ctaid_x() * 256ULL + (u64)et_tid_x();
    u64 stride = (u64)et_nctaid_x() * 256ULL;
    u64 nv = n >> 3;
    for (u64 v = i; v < nv; v += stride) {
        u64 off = v << 3;
        u32 x, y, z, w;
        et_ld_nc_u4(buf + off, x, y, z, w);
        et_st_u4(buf + off,
                 et_f2bf2(et_bf_lo(x) * scale, et_bf_hi(x) * scale),
                 et_f2bf2(et_bf_lo(y) * scale, et_bf_hi(y) * scale),
                 et_f2bf2(et_bf_lo(z) * scale, et_bf_hi(z) * scale),
                 et_f2bf2(et_bf_lo(w) * scale, et_bf_hi(w) * scale));
    }
    u64 tail = (nv << 3) + i;
    if (tail < n) buf[tail] = et_f2bf(et_bf2f(buf[tail]) * scale);
}

// 6a. Wukong Residual + LayerNorm Forward (BF16 / F32, 1 CTA of 256 threads per row)
extern "C" __global__ void __launch_bounds__(256)
etbe_ln_res_fwd_bf16(
    const u16 *__restrict__ x, const u16 *__restrict__ res,
    const float *__restrict__ gamma, const float *__restrict__ beta,
    u16 *__restrict__ x_sum_out, u16 *__restrict__ y_out,
    float *__restrict__ mean_out, float *__restrict__ rstd_out,
    u32 rows, u32 D, float eps)
{
    __shared__ float s_sum[8];
    __shared__ float s_sq[8];
    u32 r = et_ctaid_x();
    if (r >= rows) return;
    u32 tid = et_tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u64 row_off = (u64)r * (u64)D;

    float sum = 0.0f, sq = 0.0f;
    for (u32 c = tid; c < D; c += 256u) {
        float v = et_bf2f(x[row_off + c]);
        if (res != 0) v += et_bf2f(res[row_off + c]);
        if (x_sum_out != 0) x_sum_out[row_off + c] = et_f2bf(v);
        sum += v;
        sq = et_fma(v, v, sq);
    }
    for (u32 d = 16u; d >= 1u; d >>= 1) {
        sum += et_shfl_bfly_f32(sum, d, 31u, 0xFFFFFFFFu);
        sq += et_shfl_bfly_f32(sq, d, 31u, 0xFFFFFFFFu);
    }
    if (lane == 0u) { s_sum[warp] = sum; s_sq[warp] = sq; }
    et_bar();

    if (warp == 0u) {
        float a = (lane < 8u) ? s_sum[lane] : 0.0f;
        float b = (lane < 8u) ? s_sq[lane] : 0.0f;
        a += et_shfl_bfly_f32(a, 4u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 4u, 31u, 0xFFFFFFFFu);
        a += et_shfl_bfly_f32(a, 2u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 2u, 31u, 0xFFFFFFFFu);
        a += et_shfl_bfly_f32(a, 1u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 1u, 31u, 0xFFFFFFFFu);
        if (lane == 0u) {
            float m = et_div_rn(a, (float)D);
            float var = et_div_rn(b, (float)D) - m * m;
            if (var < 0.0f) var = 0.0f;
            float rstd = et_div_rn(1.0f, et_sqrt_rn(var + eps));
            s_sum[0] = m;
            s_sq[0] = rstd;
            mean_out[r] = m;
            rstd_out[r] = rstd;
        }
    }
    et_bar();

    float m = s_sum[0], rstd = s_sq[0];
    for (u32 c = tid; c < D; c += 256u) {
        float v = (x_sum_out != 0) ? et_bf2f(x_sum_out[row_off + c])
                                   : (et_bf2f(x[row_off + c]) + (res != 0 ? et_bf2f(res[row_off + c]) : 0.0f));
        float y = et_fma((v - m) * rstd, gamma[c], beta[c]);
        y_out[row_off + c] = et_f2bf(y);
    }
}

extern "C" __global__ void __launch_bounds__(256)
etbe_ln_res_fwd_f32(
    const float *__restrict__ x, const float *__restrict__ res,
    const float *__restrict__ gamma, const float *__restrict__ beta,
    float *__restrict__ x_sum_out, float *__restrict__ y_out,
    float *__restrict__ mean_out, float *__restrict__ rstd_out,
    u32 rows, u32 D, float eps)
{
    __shared__ float s_sum[8];
    __shared__ float s_sq[8];
    u32 r = et_ctaid_x();
    if (r >= rows) return;
    u32 tid = et_tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u64 row_off = (u64)r * (u64)D;

    float sum = 0.0f, sq = 0.0f;
    for (u32 c = tid; c < D; c += 256u) {
        float v = x[row_off + c] + (res != 0 ? res[row_off + c] : 0.0f);
        if (x_sum_out != 0) x_sum_out[row_off + c] = v;
        sum += v;
        sq = et_fma(v, v, sq);
    }
    for (u32 d = 16u; d >= 1u; d >>= 1) {
        sum += et_shfl_bfly_f32(sum, d, 31u, 0xFFFFFFFFu);
        sq += et_shfl_bfly_f32(sq, d, 31u, 0xFFFFFFFFu);
    }
    if (lane == 0u) { s_sum[warp] = sum; s_sq[warp] = sq; }
    et_bar();

    if (warp == 0u) {
        float a = (lane < 8u) ? s_sum[lane] : 0.0f;
        float b = (lane < 8u) ? s_sq[lane] : 0.0f;
        a += et_shfl_bfly_f32(a, 4u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 4u, 31u, 0xFFFFFFFFu);
        a += et_shfl_bfly_f32(a, 2u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 2u, 31u, 0xFFFFFFFFu);
        a += et_shfl_bfly_f32(a, 1u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 1u, 31u, 0xFFFFFFFFu);
        if (lane == 0u) {
            float m = et_div_rn(a, (float)D);
            float var = et_div_rn(b, (float)D) - m * m;
            if (var < 0.0f) var = 0.0f;
            float rstd = et_div_rn(1.0f, et_sqrt_rn(var + eps));
            s_sum[0] = m;
            s_sq[0] = rstd;
            mean_out[r] = m;
            rstd_out[r] = rstd;
        }
    }
    et_bar();

    float m = s_sum[0], rstd = s_sq[0];
    for (u32 c = tid; c < D; c += 256u) {
        float v = (x_sum_out != 0) ? x_sum_out[row_off + c]
                                   : (x[row_off + c] + (res != 0 ? res[row_off + c] : 0.0f));
        y_out[row_off + c] = et_fma((v - m) * rstd, gamma[c], beta[c]);
    }
}

// 6b. Wukong LayerNorm Backward (BF16 / F32)
extern "C" __global__ void __launch_bounds__(256)
etbe_ln_res_bwd_bf16(
    const u16 *__restrict__ dy, const u16 *__restrict__ x_sum,
    const float *__restrict__ gamma, const float *__restrict__ mean, const float *__restrict__ rstd,
    u16 *__restrict__ dx_out, float *__restrict__ dgamma, float *__restrict__ dbeta,
    u32 rows, u32 D)
{
    __shared__ float s1[8];
    __shared__ float s2[8];
    u32 r = et_ctaid_x();
    if (r >= rows) return;
    u32 tid = et_tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u64 row_off = (u64)r * (u64)D;
    float m = mean[r], rs = rstd[r];

    float c1 = 0.0f, c2 = 0.0f;
    for (u32 c = tid; c < D; c += 256u) {
        float g = et_bf2f(dy[row_off + c]);
        float xh = (et_bf2f(x_sum[row_off + c]) - m) * rs;
        float gg = g * gamma[c];
        c1 += gg;
        c2 = et_fma(gg, xh, c2);
        if (dgamma != 0) et_red_add_glob_f32(&dgamma[c], g * xh);
        if (dbeta != 0) et_red_add_glob_f32(&dbeta[c], g);
    }
    for (u32 d = 16u; d >= 1u; d >>= 1) {
        c1 += et_shfl_bfly_f32(c1, d, 31u, 0xFFFFFFFFu);
        c2 += et_shfl_bfly_f32(c2, d, 31u, 0xFFFFFFFFu);
    }
    if (lane == 0u) { s1[warp] = c1; s2[warp] = c2; }
    et_bar();
    if (warp == 0u) {
        float a = (lane < 8u) ? s1[lane] : 0.0f;
        float b = (lane < 8u) ? s2[lane] : 0.0f;
        a += et_shfl_bfly_f32(a, 4u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 4u, 31u, 0xFFFFFFFFu);
        a += et_shfl_bfly_f32(a, 2u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 2u, 31u, 0xFFFFFFFFu);
        a += et_shfl_bfly_f32(a, 1u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 1u, 31u, 0xFFFFFFFFu);
        if (lane == 0u) { s1[0] = et_div_rn(a, (float)D); s2[0] = et_div_rn(b, (float)D); }
    }
    et_bar();
    float m1 = s1[0], m2 = s2[0];
    for (u32 c = tid; c < D; c += 256u) {
        float g = et_bf2f(dy[row_off + c]);
        float xh = (et_bf2f(x_sum[row_off + c]) - m) * rs;
        float dx = (g * gamma[c] - m1 - xh * m2) * rs;
        dx_out[row_off + c] = et_f2bf(dx);
    }
}

extern "C" __global__ void __launch_bounds__(256)
etbe_ln_res_bwd_f32(
    const float *__restrict__ dy, const float *__restrict__ x_sum,
    const float *__restrict__ gamma, const float *__restrict__ mean, const float *__restrict__ rstd,
    float *__restrict__ dx_out, float *__restrict__ dgamma, float *__restrict__ dbeta,
    u32 rows, u32 D)
{
    __shared__ float s1[8];
    __shared__ float s2[8];
    u32 r = et_ctaid_x();
    if (r >= rows) return;
    u32 tid = et_tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u64 row_off = (u64)r * (u64)D;
    float m = mean[r], rs = rstd[r];

    float c1 = 0.0f, c2 = 0.0f;
    for (u32 c = tid; c < D; c += 256u) {
        float g = dy[row_off + c];
        float xh = (x_sum[row_off + c] - m) * rs;
        float gg = g * gamma[c];
        c1 += gg;
        c2 = et_fma(gg, xh, c2);
        if (dgamma != 0) et_red_add_glob_f32(&dgamma[c], g * xh);
        if (dbeta != 0) et_red_add_glob_f32(&dbeta[c], g);
    }
    for (u32 d = 16u; d >= 1u; d >>= 1) {
        c1 += et_shfl_bfly_f32(c1, d, 31u, 0xFFFFFFFFu);
        c2 += et_shfl_bfly_f32(c2, d, 31u, 0xFFFFFFFFu);
    }
    if (lane == 0u) { s1[warp] = c1; s2[warp] = c2; }
    et_bar();
    if (warp == 0u) {
        float a = (lane < 8u) ? s1[lane] : 0.0f;
        float b = (lane < 8u) ? s2[lane] : 0.0f;
        a += et_shfl_bfly_f32(a, 4u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 4u, 31u, 0xFFFFFFFFu);
        a += et_shfl_bfly_f32(a, 2u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 2u, 31u, 0xFFFFFFFFu);
        a += et_shfl_bfly_f32(a, 1u, 31u, 0xFFFFFFFFu);
        b += et_shfl_bfly_f32(b, 1u, 31u, 0xFFFFFFFFu);
        if (lane == 0u) { s1[0] = et_div_rn(a, (float)D); s2[0] = et_div_rn(b, (float)D); }
    }
    et_bar();
    float m1 = s1[0], m2 = s2[0];
    for (u32 c = tid; c < D; c += 256u) {
        float g = dy[row_off + c];
        float xh = (x_sum[row_off + c] - m) * rs;
        dx_out[row_off + c] = (g * gamma[c] - m1 - xh * m2) * rs;
    }
}

// 7a. Dirty-Row Gather for Ultra-Fast Async Delta Checkpointing (BF16 & F32)
extern "C" __global__ void __launch_bounds__(256)
etbe_gather_dirty_bf16(
    const u16 *__restrict__ tables, const float *__restrict__ row_acc,
    const u32 *__restrict__ dirty_rows, const u32 *__restrict__ n_dirty_ptr,
    u16 *__restrict__ pack_w, float *__restrict__ pack_acc, u32 *__restrict__ pack_rows,
    u32 max_dirty, u32 D, u64 rows_bound)
{
    u32 n = *n_dirty_ptr;
    if (n > max_dirty) n = max_dirty;
    u32 i = et_ctaid_x();
    if (i >= n) return;
    u32 row = dirty_rows[i];
    u32 tid = et_tid_x();
    u64 dst_off = (u64)i * (u64)D;
    // Rows outside the table (a hostile or stale dirty-row list) are never read: the packed id is set to the
    // 0xFFFFFFFF skip sentinel that the recovery scatter ignores, and the packed payload is zeroed.
    if ((u64)row >= rows_bound) {
        if (tid == 0u) { pack_rows[i] = 0xFFFFFFFFu; pack_acc[i] = 0.0f; }
        for (u32 c = tid; c < D; c += 256u) pack_w[dst_off + c] = (u16)0;
        return;
    }
    if (tid == 0u) { pack_rows[i] = row; pack_acc[i] = row_acc[row]; }
    u64 src_off = (u64)row * (u64)D;
    for (u32 c = tid; c < D; c += 256u) pack_w[dst_off + c] = tables[src_off + c];
}

extern "C" __global__ void __launch_bounds__(256)
etbe_gather_dirty_f32(
    const float *__restrict__ tables, const float *__restrict__ row_acc,
    const u32 *__restrict__ dirty_rows, const u32 *__restrict__ n_dirty_ptr,
    float *__restrict__ pack_w, float *__restrict__ pack_acc, u32 *__restrict__ pack_rows,
    u32 max_dirty, u32 D, u64 rows_bound)
{
    u32 n = *n_dirty_ptr;
    if (n > max_dirty) n = max_dirty;
    u32 i = et_ctaid_x();
    if (i >= n) return;
    u32 row = dirty_rows[i];
    u32 tid = et_tid_x();
    u64 dst_off = (u64)i * (u64)D;
    // Rows outside the table (a hostile or stale dirty-row list) are never read: the packed id is set to the
    // 0xFFFFFFFF skip sentinel that the recovery scatter ignores, and the packed payload is zeroed.
    if ((u64)row >= rows_bound) {
        if (tid == 0u) { pack_rows[i] = 0xFFFFFFFFu; pack_acc[i] = 0.0f; }
        for (u32 c = tid; c < D; c += 256u) pack_w[dst_off + c] = (float)0.0f;
        return;
    }
    if (tid == 0u) { pack_rows[i] = row; pack_acc[i] = row_acc[row]; }
    u64 src_off = (u64)row * (u64)D;
    for (u32 c = tid; c < D; c += 256u) pack_w[dst_off + c] = tables[src_off + c];
}

// 7b. Dirty-Row Selective Scatter for Elastic Shard-Remapped Recovery (BF16 & F32)
// Only applies rows with src_base + local_row in [dst_global_base, dst_global_base + dst_row_cnt) (the host
// checks that range against the table and accumulator); 0xFFFFFFFF skip-sentinel rows are ignored.
extern "C" __global__ void __launch_bounds__(256)
etbe_scatter_dirty_bf16(
    u16 *__restrict__ tables, float *__restrict__ row_acc,
    const u32 *__restrict__ dirty_rows, const u16 *__restrict__ pack_w, const float *__restrict__ pack_acc,
    u32 n_dirty, u32 D, u64 src_global_base, u64 dst_global_base, u64 dst_row_cnt, u64 dst_local_off)
{
    u32 i = et_ctaid_x();
    if (i >= n_dirty) return;
    u32 srow = dirty_rows[i];
    if (srow == 0xFFFFFFFFu) return;
    u64 grow = src_global_base + (u64)srow;
    if (grow < dst_global_base || grow >= dst_global_base + dst_row_cnt) return;
    u64 lrow = dst_local_off + (grow - dst_global_base);
    u32 tid = et_tid_x();
    if (tid == 0u) row_acc[lrow] = pack_acc[i];
    u64 src_off = (u64)i * (u64)D;
    u64 dst_off = lrow * (u64)D;
    for (u32 c = tid; c < D; c += 256u) tables[dst_off + c] = pack_w[src_off + c];
}

extern "C" __global__ void __launch_bounds__(256)
etbe_scatter_dirty_f32(
    float *__restrict__ tables, float *__restrict__ row_acc,
    const u32 *__restrict__ dirty_rows, const float *__restrict__ pack_w, const float *__restrict__ pack_acc,
    u32 n_dirty, u32 D, u64 src_global_base, u64 dst_global_base, u64 dst_row_cnt, u64 dst_local_off)
{
    u32 i = et_ctaid_x();
    if (i >= n_dirty) return;
    u32 srow = dirty_rows[i];
    if (srow == 0xFFFFFFFFu) return;
    u64 grow = src_global_base + (u64)srow;
    if (grow < dst_global_base || grow >= dst_global_base + dst_row_cnt) return;
    u64 lrow = dst_local_off + (grow - dst_global_base);
    u32 tid = et_tid_x();
    if (tid == 0u) row_acc[lrow] = pack_acc[i];
    u64 src_off = (u64)i * (u64)D;
    u64 dst_off = lrow * (u64)D;
    for (u32 c = tid; c < D; c += 256u) tables[dst_off + c] = pack_w[src_off + c];
}
#endif

static const char RT_ETBE_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry etbe_init_tables_bf16(\n"
    "  .param .u64 etbe_init_tables_bf16_param_0,\n"
    "  .param .u64 etbe_init_tables_bf16_param_1,\n"
    "  .param .u64 etbe_init_tables_bf16_param_2,\n"
    "  .param .u32 etbe_init_tables_bf16_param_3,\n"
    "  .param .u64 etbe_init_tables_bf16_param_4,\n"
    "  .param .f32 etbe_init_tables_bf16_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<4>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<5>;\n"
    "  .reg .b32   %r<11>;\n"
    "  .reg .b64   %rd<38>;\n"
    "  ld.param.u64   %rd12, [etbe_init_tables_bf16_param_0];\n"
    "  ld.param.u64   %rd13, [etbe_init_tables_bf16_param_1];\n"
    "  ld.param.u64   %rd15, [etbe_init_tables_bf16_param_2];\n"
    "  ld.param.u32   %rd1, [etbe_init_tables_bf16_param_3];\n"
    "  ld.param.u64   %rd14, [etbe_init_tables_bf16_param_4];\n"
    "  ld.param.f32   %f1, [etbe_init_tables_bf16_param_5];\n"
    "  mul.lo.s64   %rd2, %rd1, %rd15;\n"
    "  mov.u32 %r3, %ctaid.x;\n"
    "  mov.u32 %r4, %ntid.x;\n"
    "  mul.wide.u32   %rd16, %r4, %r3;\n"
    "  mov.u32 %r5, %tid.x;\n"
    "  cvt.u64.u32   %rd17, %r5;\n"
    "  add.s64   %rd36, %rd16, %rd17;\n"
    "  mov.u32 %r6, %nctaid.x;\n"
    "  mov.u32 %r7, %ntid.x;\n"
    "  setp.ge.u64   %p1, %rd36, %rd2;\n"
    "  @%p1 bra   $L__BB0_6;\n"
    "  mul.lo.s64   %rd4, %rd14, 3266489917;\n"
    "  mul.wide.u32   %rd5, %r7, %r6;\n"
    "  cvta.to.global.u64   %rd6, %rd12;\n"
    "  cvt.u32.u64   %r8, %rd1;\n"
    "$L__BB0_2:\n"
    "  and.b64    %rd18, %rd36, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd18, 0;\n"
    "  @%p2 bra   $L__BB0_4;\n"
    "  div.u64   %rd37, %rd36, %rd1;\n"
    "  bra.uni   $L__BB0_5;\n"
    "$L__BB0_4:\n"
    "  cvt.u32.u64   %r9, %rd36;\n"
    "  div.u32   %r10, %r9, %r8;\n"
    "  cvt.u64.u32   %rd37, %r10;\n"
    "$L__BB0_5:\n"
    "  mul.lo.s64   %rd19, %rd37, %rd1;\n"
    "  sub.s64   %rd20, %rd36, %rd19;\n"
    "  add.s64   %rd21, %rd37, %rd13;\n"
    "  mul.lo.s64   %rd22, %rd21, 2654435761;\n"
    "  mul.lo.s64   %rd23, %rd20, 2246822519;\n"
    "  xor.b64    %rd24, %rd22, %rd4;\n"
    "  xor.b64    %rd25, %rd24, %rd23;\n"
    "  and.b64    %rd26, %rd25, 4294967295;\n"
    "  shr.u64   %rd27, %rd26, 16;\n"
    "  xor.b64    %rd28, %rd27, %rd26;\n"
    "  mul.lo.s64   %rd29, %rd28, 73244475;\n"
    "  and.b64    %rd30, %rd29, 4294901760;\n"
    "  shr.u64   %rd31, %rd30, 16;\n"
    "  and.b64    %rd32, %rd29, 65535;\n"
    "  xor.b64    %rd33, %rd31, %rd32;\n"
    "  cvt.rn.f32.u64   %f3, %rd33;\n"
    "  fma.rn.f32   %f4, %f3, 0f38000000, 0fBF800000;\n"
    "  mul.f32   %f2, %f4, %f1;\n"
    "  cvt.rn.bf16.f32 %rs1, %f2;\n"
    "  shl.b64   %rd34, %rd36, 1;\n"
    "  add.s64   %rd35, %rd6, %rd34;\n"
    "  st.global.u16   [%rd35], %rs1;\n"
    "  add.s64   %rd36, %rd36, %rd5;\n"
    "  setp.lt.u64   %p3, %rd36, %rd2;\n"
    "  @%p3 bra   $L__BB0_2;\n"
    "$L__BB0_6:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_init_tables_f32(\n"
    "  .param .u64 etbe_init_tables_f32_param_0,\n"
    "  .param .u64 etbe_init_tables_f32_param_1,\n"
    "  .param .u64 etbe_init_tables_f32_param_2,\n"
    "  .param .u32 etbe_init_tables_f32_param_3,\n"
    "  .param .u64 etbe_init_tables_f32_param_4,\n"
    "  .param .f32 etbe_init_tables_f32_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<4>;\n"
    "  .reg .f32   %f<5>;\n"
    "  .reg .b32   %r<11>;\n"
    "  .reg .b64   %rd<38>;\n"
    "  ld.param.u64   %rd12, [etbe_init_tables_f32_param_0];\n"
    "  ld.param.u64   %rd13, [etbe_init_tables_f32_param_1];\n"
    "  ld.param.u64   %rd15, [etbe_init_tables_f32_param_2];\n"
    "  ld.param.u32   %rd1, [etbe_init_tables_f32_param_3];\n"
    "  ld.param.u64   %rd14, [etbe_init_tables_f32_param_4];\n"
    "  ld.param.f32   %f1, [etbe_init_tables_f32_param_5];\n"
    "  mul.lo.s64   %rd2, %rd1, %rd15;\n"
    "  mov.u32 %r3, %ctaid.x;\n"
    "  mov.u32 %r4, %ntid.x;\n"
    "  mul.wide.u32   %rd16, %r4, %r3;\n"
    "  mov.u32 %r5, %tid.x;\n"
    "  cvt.u64.u32   %rd17, %r5;\n"
    "  add.s64   %rd36, %rd16, %rd17;\n"
    "  mov.u32 %r6, %nctaid.x;\n"
    "  mov.u32 %r7, %ntid.x;\n"
    "  setp.ge.u64   %p1, %rd36, %rd2;\n"
    "  @%p1 bra   $L__BB1_6;\n"
    "  mul.lo.s64   %rd4, %rd14, 3266489917;\n"
    "  mul.wide.u32   %rd5, %r7, %r6;\n"
    "  cvta.to.global.u64   %rd6, %rd12;\n"
    "  cvt.u32.u64   %r8, %rd1;\n"
    "$L__BB1_2:\n"
    "  and.b64    %rd18, %rd36, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd18, 0;\n"
    "  @%p2 bra   $L__BB1_4;\n"
    "  div.u64   %rd37, %rd36, %rd1;\n"
    "  bra.uni   $L__BB1_5;\n"
    "$L__BB1_4:\n"
    "  cvt.u32.u64   %r9, %rd36;\n"
    "  div.u32   %r10, %r9, %r8;\n"
    "  cvt.u64.u32   %rd37, %r10;\n"
    "$L__BB1_5:\n"
    "  mul.lo.s64   %rd19, %rd37, %rd1;\n"
    "  sub.s64   %rd20, %rd36, %rd19;\n"
    "  add.s64   %rd21, %rd37, %rd13;\n"
    "  mul.lo.s64   %rd22, %rd21, 2654435761;\n"
    "  mul.lo.s64   %rd23, %rd20, 2246822519;\n"
    "  xor.b64    %rd24, %rd22, %rd4;\n"
    "  xor.b64    %rd25, %rd24, %rd23;\n"
    "  and.b64    %rd26, %rd25, 4294967295;\n"
    "  shr.u64   %rd27, %rd26, 16;\n"
    "  xor.b64    %rd28, %rd27, %rd26;\n"
    "  mul.lo.s64   %rd29, %rd28, 73244475;\n"
    "  and.b64    %rd30, %rd29, 4294901760;\n"
    "  shr.u64   %rd31, %rd30, 16;\n"
    "  and.b64    %rd32, %rd29, 65535;\n"
    "  xor.b64    %rd33, %rd31, %rd32;\n"
    "  cvt.rn.f32.u64   %f2, %rd33;\n"
    "  fma.rn.f32   %f3, %f2, 0f38000000, 0fBF800000;\n"
    "  mul.f32   %f4, %f3, %f1;\n"
    "  shl.b64   %rd34, %rd36, 2;\n"
    "  add.s64   %rd35, %rd6, %rd34;\n"
    "  st.global.f32   [%rd35], %f4;\n"
    "  add.s64   %rd36, %rd36, %rd5;\n"
    "  setp.lt.u64   %p3, %rd36, %rd2;\n"
    "  @%p3 bra   $L__BB1_2;\n"
    "$L__BB1_6:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_fwd_bf16_warp(\n"
    "  .param .u64 etbe_fwd_bf16_warp_param_0,\n"
    "  .param .u64 etbe_fwd_bf16_warp_param_1,\n"
    "  .param .u64 etbe_fwd_bf16_warp_param_2,\n"
    "  .param .u64 etbe_fwd_bf16_warp_param_3,\n"
    "  .param .u64 etbe_fwd_bf16_warp_param_4,\n"
    "  .param .u64 etbe_fwd_bf16_warp_param_5,\n"
    "  .param .u32 etbe_fwd_bf16_warp_param_6,\n"
    "  .param .u32 etbe_fwd_bf16_warp_param_7,\n"
    "  .param .u32 etbe_fwd_bf16_warp_param_8,\n"
    "  .param .u32 etbe_fwd_bf16_warp_param_9,\n"
    "  .param .u32 etbe_fwd_bf16_warp_param_10,\n"
    "  .param .u32 etbe_fwd_bf16_warp_param_11,\n"
    "  .param .u64 etbe_fwd_bf16_warp_param_12,\n"
    "  .param .u32 etbe_fwd_bf16_warp_param_13,\n"
    "  .param .u32 etbe_fwd_bf16_warp_param_14\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<35>;\n"
    "  .reg .f32   %f<262>;\n"
    "  .reg .b32   %r<217>;\n"
    "  .reg .b64   %rd<68>;\n"
    "  ld.param.u64   %rd14, [etbe_fwd_bf16_warp_param_0];\n"
    "  ld.param.u64   %rd20, [etbe_fwd_bf16_warp_param_1];\n"
    "  ld.param.u64   %rd15, [etbe_fwd_bf16_warp_param_2];\n"
    "  ld.param.u64   %rd16, [etbe_fwd_bf16_warp_param_3];\n"
    "  ld.param.u64   %rd17, [etbe_fwd_bf16_warp_param_4];\n"
    "  ld.param.u32   %r42, [etbe_fwd_bf16_warp_param_6];\n"
    "  ld.param.u32   %r32, [etbe_fwd_bf16_warp_param_7];\n"
    "  ld.param.u32   %r33, [etbe_fwd_bf16_warp_param_8];\n"
    "  ld.param.u64   %rd19, [etbe_fwd_bf16_warp_param_12];\n"
    "  ld.param.u32   %r37, [etbe_fwd_bf16_warp_param_13];\n"
    "  ld.param.u32   %r38, [etbe_fwd_bf16_warp_param_14];\n"
    "  cvta.to.global.u64   %rd1, %rd20;\n"
    "  mov.u32 %r39, %tid.x;\n"
    "  and.b32    %r1, %r39, 31;\n"
    "  mov.u32 %r40, %ctaid.x;\n"
    "  mul.wide.u32   %rd21, %r40, 256;\n"
    "  mov.u32 %r41, %tid.x;\n"
    "  cvt.u64.u32   %rd22, %r41;\n"
    "  add.s64   %rd23, %rd21, %rd22;\n"
    "  shr.u64   %rd2, %rd23, %r38;\n"
    "  cvt.u64.u32   %rd3, %r42;\n"
    "  mul.wide.u32   %rd24, %r32, %r42;\n"
    "  setp.ge.u64   %p1, %rd2, %rd24;\n"
    "  @%p1 bra   $L__BB2_32;\n"
    "  and.b64    %rd25, %rd2, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd25, 0;\n"
    "  @%p2 bra   $L__BB2_3;\n"
    "  div.u64   %rd66, %rd2, %rd3;\n"
    "  bra.uni   $L__BB2_4;\n"
    "$L__BB2_3:\n"
    "  cvt.u32.u64   %r43, %rd3;\n"
    "  cvt.u32.u64   %r44, %rd2;\n"
    "  div.u32   %r45, %r44, %r43;\n"
    "  cvt.u64.u32   %rd66, %r45;\n"
    "$L__BB2_4:\n"
    "  and.b64    %rd26, %rd66, 4294967295;\n"
    "  mul.lo.s64   %rd27, %rd26, %rd3;\n"
    "  sub.s64   %rd7, %rd2, %rd27;\n"
    "  cvta.to.global.u64   %rd28, %rd16;\n"
    "  shl.b64   %rd29, %rd2, 2;\n"
    "  add.s64   %rd30, %rd28, %rd29;\n"
    "  ld.global.nc.u32   %r46, [%rd30+4];\n"
    "  max.s32   %r47, %r46, 0;\n"
    "  min.u32   %r2, %r47, %r37;\n"
    "  ld.global.nc.u32   %r48, [%rd30];\n"
    "  max.s32   %r3, %r48, 0;\n"
    "  min.s32   %r4, %r3, %r2;\n"
    "  shl.b64   %rd31, %rd66, 3;\n"
    "  and.b64    %rd32, %rd31, 34359738360;\n"
    "  add.s64   %rd33, %rd1, %rd32;\n"
    "  ld.global.nc.u64   %rd8, [%rd33];\n"
    "  cvt.u32.u64   %r5, %rd66;\n"
    "  add.s32   %r49, %r5, 1;\n"
    "  setp.ge.u32   %p3, %r49, %r32;\n"
    "  mov.u64   %rd67, %rd19;\n"
    "  @%p3 bra   $L__BB2_6;\n"
    "  mul.wide.u32   %rd34, %r49, 8;\n"
    "  add.s64   %rd35, %rd1, %rd34;\n"
    "  ld.global.nc.u64   %rd67, [%rd35];\n"
    "$L__BB2_6:\n"
    "  mov.u32   %r51, 1;\n"
    "  shl.b32   %r52, %r51, %r38;\n"
    "  add.s32   %r53, %r52, -1;\n"
    "  and.b32    %r54, %r1, %r53;\n"
    "  shl.b32   %r55, %r54, 4;\n"
    "  cvt.u64.u32   %rd11, %r55;\n"
    "  setp.le.u32   %p4, %r2, %r4;\n"
    "  mov.f32   %f221, 0f00000000;\n"
    "  mov.f32   %f222, %f221;\n"
    "  mov.f32   %f223, %f221;\n"
    "  mov.f32   %f224, %f221;\n"
    "  mov.f32   %f225, %f221;\n"
    "  mov.f32   %f226, %f221;\n"
    "  mov.f32   %f227, %f221;\n"
    "  mov.f32   %f228, %f221;\n"
    "  @%p4 bra   $L__BB2_29;\n"
    "  sub.s64   %rd36, %rd67, %rd8;\n"
    "  setp.le.u64   %p5, %rd67, %rd19;\n"
    "  setp.ge.u64   %p6, %rd67, %rd8;\n"
    "  and.pred    %p7, %p6, %p5;\n"
    "  selp.b64   %rd12, %rd36, 0, %p7;\n"
    "  mov.f32   %f228, 0f00000000;\n"
    "  cvta.to.global.u64   %rd37, %rd15;\n"
    "  mov.u32   %r205, %r4;\n"
    "  mov.f32   %f227, %f228;\n"
    "  mov.f32   %f226, %f228;\n"
    "  mov.f32   %f225, %f228;\n"
    "  mov.f32   %f224, %f228;\n"
    "  mov.f32   %f223, %f228;\n"
    "  mov.f32   %f222, %f228;\n"
    "  mov.f32   %f221, %f228;\n"
    "$L__BB2_8:\n"
    "  mov.u32   %r57, 1;\n"
    "  shl.b32   %r58, %r57, %r38;\n"
    "  add.s32   %r59, %r58, -1;\n"
    "  mov.u32   %r206, -1;\n"
    "  and.b32    %r60, %r1, %r59;\n"
    "  add.s32   %r7, %r205, %r60;\n"
    "  setp.ge.u32   %p8, %r7, %r2;\n"
    "  mov.f32   %f211, 0f3F800000;\n"
    "  @%p8 bra   $L__BB2_11;\n"
    "  ld.param.u64   %rd64, [etbe_fwd_bf16_warp_param_12];\n"
    "  setp.eq.s64   %p9, %rd17, 0;\n"
    "  mul.wide.u32   %rd38, %r7, 4;\n"
    "  add.s64   %rd39, %rd37, %rd38;\n"
    "  ld.global.nc.u32   %r61, [%rd39];\n"
    "  setp.gt.s32   %p10, %r61, -1;\n"
    "  cvt.s64.s32   %rd40, %r61;\n"
    "  setp.gt.u64   %p11, %rd12, %rd40;\n"
    "  and.pred    %p12, %p10, %p11;\n"
    "  add.s64   %rd41, %rd8, %rd40;\n"
    "  setp.lt.u64   %p13, %rd41, %rd64;\n"
    "  cvt.u32.u64   %r62, %rd41;\n"
    "  and.pred    %p14, %p12, %p13;\n"
    "  selp.b32   %r206, %r62, -1, %p14;\n"
    "  @%p9 bra   $L__BB2_11;\n"
    "  mov.u32   %r204, 1;\n"
    "  shl.b32   %r203, %r204, %r38;\n"
    "  add.s32   %r198, %r203, -1;\n"
    "  and.b32    %r197, %r1, %r198;\n"
    "  add.s32   %r196, %r205, %r197;\n"
    "  cvt.u64.u32   %rd65, %r196;\n"
    "  cvta.to.global.u64   %rd42, %rd17;\n"
    "  shl.b64   %rd43, %rd65, 2;\n"
    "  add.s64   %rd44, %rd42, %rd43;\n"
    "  ld.global.nc.f32   %f211, [%rd44];\n"
    "$L__BB2_11:\n"
    "  mov.u32   %r202, 1;\n"
    "  shl.b32   %r201, %r202, %r38;\n"
    "  sub.s32   %r65, %r2, %r205;\n"
    "  min.u32   %r66, %r65, %r201;\n"
    "  setp.eq.s32   %p15, %r66, 0;\n"
    "  @%p15 bra   $L__BB2_28;\n"
    "  mov.u32   %r207, 0;\n"
    "$L__BB2_13:\n"
    "  sub.s32   %r200, %r2, %r205;\n"
    "  mov.u32   %r74, 1;\n"
    "  shl.b32   %r75, %r74, %r38;\n"
    "  shl.b32   %r76, %r75, 8;\n"
    "  mov.u32   %r77, 8192;\n"
    "  sub.s32   %r78, %r77, %r76;\n"
    "  or.b32    %r71, %r78, 31;\n"
    "  mov.u32   %r208, -1;\n"
    "  shl.b32   %r79, %r208, %r75;\n"
    "  not.b32   %r80, %r79;\n"
    "  setp.eq.s32   %p16, %r38, 5;\n"
    "  selp.b32   %r81, -1, %r80, %p16;\n"
    "  add.s32   %r82, %r75, -1;\n"
    "  and.b32    %r83, %r1, %r82;\n"
    "  sub.s32   %r84, %r1, %r83;\n"
    "  shl.b32   %r72, %r81, %r84;\n"
    "  shfl.sync.idx.b32 %r68, %r206, %r207, %r71, %r72;\n"
    "  setp.lt.u32   %p17, %r200, %r75;\n"
    "  selp.b32   %r86, %r200, %r75, %p17;\n"
    "  add.s32   %r87, %r207, 1;\n"
    "  setp.ge.u32   %p18, %r87, %r86;\n"
    "  @%p18 bra   $L__BB2_15;\n"
    "  add.s32   %r195, %r207, 1;\n"
    "  mov.u32   %r98, -1;\n"
    "  shl.b32   %r99, %r98, %r75;\n"
    "  not.b32   %r100, %r99;\n"
    "  selp.b32   %r101, -1, %r100, %p16;\n"
    "  shl.b32   %r92, %r101, %r84;\n"
    "  shfl.sync.idx.b32 %r208, %r206, %r195, %r71, %r92;\n"
    "$L__BB2_15:\n"
    "  setp.eq.s32   %p20, %r68, -1;\n"
    "  mov.u32   %r213, 0;\n"
    "  mov.u32   %r209, %r213;\n"
    "  mov.u32   %r210, %r213;\n"
    "  mov.u32   %r211, %r213;\n"
    "  mov.u32   %r212, %r213;\n"
    "  @%p20 bra   $L__BB2_17;\n"
    "  mul.wide.u32   %rd46, %r33, %r68;\n"
    "  shl.b64   %rd47, %rd46, 1;\n"
    "  add.s64   %rd48, %rd47, %rd11;\n"
    "  add.s64   %rd45, %rd14, %rd48;\n"
    "  ld.global.nc.v4.u32 {%r209, %r210, %r211, %r212}, [%rd45];\n"
    "$L__BB2_17:\n"
    "  setp.eq.s32   %p21, %r208, -1;\n"
    "  mov.u32   %r214, %r213;\n"
    "  mov.u32   %r215, %r213;\n"
    "  mov.u32   %r216, %r213;\n"
    "  @%p21 bra   $L__BB2_19;\n"
    "  mul.wide.u32   %rd50, %r33, %r208;\n"
    "  shl.b64   %rd51, %rd50, 1;\n"
    "  add.s64   %rd52, %rd51, %rd11;\n"
    "  add.s64   %rd49, %rd14, %rd52;\n"
    "  ld.global.nc.v4.u32 {%r213, %r214, %r215, %r216}, [%rd49];\n"
    "$L__BB2_19:\n"
    "  setp.eq.s32   %p33, %r68, -1;\n"
    "  @%p33 bra   $L__BB2_23;\n"
    "  setp.eq.s64   %p23, %rd17, 0;\n"
    "  mov.f32   %f220, 0f3F800000;\n"
    "  @%p23 bra   $L__BB2_22;\n"
    "  mov.b32 %r121, %f211;\n"
    "  mov.u32   %r128, 1;\n"
    "  shl.b32   %r129, %r128, %r38;\n"
    "  shl.b32   %r130, %r129, 8;\n"
    "  mov.u32   %r131, 8192;\n"
    "  sub.s32   %r132, %r131, %r130;\n"
    "  or.b32    %r125, %r132, 31;\n"
    "  mov.u32   %r133, -1;\n"
    "  shl.b32   %r134, %r133, %r129;\n"
    "  not.b32   %r135, %r134;\n"
    "  selp.b32   %r136, -1, %r135, %p16;\n"
    "  add.s32   %r137, %r129, -1;\n"
    "  and.b32    %r138, %r1, %r137;\n"
    "  sub.s32   %r139, %r1, %r138;\n"
    "  shl.b32   %r126, %r136, %r139;\n"
    "  shfl.sync.idx.b32 %r122, %r121, %r207, %r125, %r126;\n"
    "  mov.b32 %f220, %r122;\n"
    "$L__BB2_22:\n"
    "  shl.b32   %r140, %r209, 16;\n"
    "  mov.b32 %f108, %r140;\n"
    "  fma.rn.f32 %f221, %f108, %f220, %f221;\n"
    "  and.b32    %r141, %r209, -65536;\n"
    "  mov.b32 %f113, %r141;\n"
    "  fma.rn.f32 %f222, %f113, %f220, %f222;\n"
    "  shl.b32   %r142, %r210, 16;\n"
    "  mov.b32 %f118, %r142;\n"
    "  fma.rn.f32 %f223, %f118, %f220, %f223;\n"
    "  and.b32    %r143, %r210, -65536;\n"
    "  mov.b32 %f123, %r143;\n"
    "  fma.rn.f32 %f224, %f123, %f220, %f224;\n"
    "  shl.b32   %r144, %r211, 16;\n"
    "  mov.b32 %f128, %r144;\n"
    "  fma.rn.f32 %f225, %f128, %f220, %f225;\n"
    "  and.b32    %r145, %r211, -65536;\n"
    "  mov.b32 %f133, %r145;\n"
    "  fma.rn.f32 %f226, %f133, %f220, %f226;\n"
    "  shl.b32   %r146, %r212, 16;\n"
    "  mov.b32 %f138, %r146;\n"
    "  fma.rn.f32 %f227, %f138, %f220, %f227;\n"
    "  and.b32    %r147, %r212, -65536;\n"
    "  mov.b32 %f143, %r147;\n"
    "  fma.rn.f32 %f228, %f143, %f220, %f228;\n"
    "$L__BB2_23:\n"
    "  setp.eq.s32   %p34, %r208, -1;\n"
    "  @%p34 bra   $L__BB2_27;\n"
    "  setp.eq.s64   %p26, %rd17, 0;\n"
    "  mov.f32   %f229, 0f3F800000;\n"
    "  @%p26 bra   $L__BB2_26;\n"
    "  add.s32   %r191, %r207, 1;\n"
    "  mov.b32 %r148, %f211;\n"
    "  mov.u32   %r155, 1;\n"
    "  shl.b32   %r156, %r155, %r38;\n"
    "  shl.b32   %r157, %r156, 8;\n"
    "  mov.u32   %r158, 8192;\n"
    "  sub.s32   %r159, %r158, %r157;\n"
    "  or.b32    %r152, %r159, 31;\n"
    "  mov.u32   %r160, -1;\n"
    "  shl.b32   %r161, %r160, %r156;\n"
    "  not.b32   %r162, %r161;\n"
    "  selp.b32   %r163, -1, %r162, %p16;\n"
    "  add.s32   %r164, %r156, -1;\n"
    "  and.b32    %r165, %r1, %r164;\n"
    "  sub.s32   %r166, %r1, %r165;\n"
    "  shl.b32   %r153, %r163, %r166;\n"
    "  shfl.sync.idx.b32 %r149, %r148, %r191, %r152, %r153;\n"
    "  mov.b32 %f229, %r149;\n"
    "$L__BB2_26:\n"
    "  shl.b32   %r167, %r213, 16;\n"
    "  mov.b32 %f151, %r167;\n"
    "  fma.rn.f32 %f221, %f151, %f229, %f221;\n"
    "  and.b32    %r168, %r213, -65536;\n"
    "  mov.b32 %f156, %r168;\n"
    "  fma.rn.f32 %f222, %f156, %f229, %f222;\n"
    "  shl.b32   %r169, %r214, 16;\n"
    "  mov.b32 %f161, %r169;\n"
    "  fma.rn.f32 %f223, %f161, %f229, %f223;\n"
    "  and.b32    %r170, %r214, -65536;\n"
    "  mov.b32 %f166, %r170;\n"
    "  fma.rn.f32 %f224, %f166, %f229, %f224;\n"
    "  shl.b32   %r171, %r215, 16;\n"
    "  mov.b32 %f171, %r171;\n"
    "  fma.rn.f32 %f225, %f171, %f229, %f225;\n"
    "  and.b32    %r172, %r215, -65536;\n"
    "  mov.b32 %f176, %r172;\n"
    "  fma.rn.f32 %f226, %f176, %f229, %f226;\n"
    "  shl.b32   %r173, %r216, 16;\n"
    "  mov.b32 %f181, %r173;\n"
    "  fma.rn.f32 %f227, %f181, %f229, %f227;\n"
    "  and.b32    %r174, %r216, -65536;\n"
    "  mov.b32 %f186, %r174;\n"
    "  fma.rn.f32 %f228, %f186, %f229, %f228;\n"
    "$L__BB2_27:\n"
    "  sub.s32   %r199, %r2, %r205;\n"
    "  mov.u32   %r175, 1;\n"
    "  shl.b32   %r176, %r175, %r38;\n"
    "  min.u32   %r178, %r199, %r176;\n"
    "  add.s32   %r207, %r207, 2;\n"
    "  setp.lt.u32   %p28, %r207, %r178;\n"
    "  @%p28 bra   $L__BB2_13;\n"
    "$L__BB2_28:\n"
    "  mov.u32   %r179, 1;\n"
    "  shl.b32   %r180, %r179, %r38;\n"
    "  add.s32   %r205, %r205, %r180;\n"
    "  setp.gt.u32   %p29, %r2, %r205;\n"
    "  @%p29 bra   $L__BB2_8;\n"
    "$L__BB2_29:\n"
    "  ld.param.u32   %r192, [etbe_fwd_bf16_warp_param_11];\n"
    "  setp.le.s32   %p30, %r2, %r3;\n"
    "  setp.eq.s32   %p31, %r192, 0;\n"
    "  or.pred    %p32, %p31, %p30;\n"
    "  @%p32 bra   $L__BB2_31;\n"
    "  sub.s32   %r181, %r2, %r4;\n"
    "  cvt.rn.f32.s32   %f193, %r181;\n"
    "  mov.f32   %f192, 0f3F800000;\n"
    "  div.rn.f32 %f191, %f192, %f193;\n"
    "  mul.f32   %f221, %f221, %f191;\n"
    "  mul.f32   %f222, %f222, %f191;\n"
    "  mul.f32   %f223, %f223, %f191;\n"
    "  mul.f32   %f224, %f224, %f191;\n"
    "  mul.f32   %f225, %f225, %f191;\n"
    "  mul.f32   %f226, %f226, %f191;\n"
    "  mul.f32   %f227, %f227, %f191;\n"
    "  mul.f32   %f228, %f228, %f191;\n"
    "$L__BB2_31:\n"
    "  ld.param.u64   %rd63, [etbe_fwd_bf16_warp_param_5];\n"
    "  ld.param.u32   %r194, [etbe_fwd_bf16_warp_param_10];\n"
    "  ld.param.u32   %r193, [etbe_fwd_bf16_warp_param_9];\n"
    "  cvt.u64.u32   %rd54, %r193;\n"
    "  and.b64    %rd55, %rd7, 4294967295;\n"
    "  mul.lo.s64   %rd56, %rd55, %rd54;\n"
    "  add.s32   %r190, %r5, %r194;\n"
    "  cvt.u64.u32   %rd57, %r190;\n"
    "  add.s64   %rd58, %rd56, %rd57;\n"
    "  cvt.u64.u32   %rd59, %r33;\n"
    "  mul.lo.s64   %rd60, %rd59, %rd58;\n"
    "  shl.b64   %rd61, %rd60, 1;\n"
    "  add.s64   %rd62, %rd61, %rd11;\n"
    "  add.s64   %rd53, %rd63, %rd62;\n"
    "  cvt.rn.bf16x2.f32 %r182, %f222, %f221;\n"
    "  cvt.rn.bf16x2.f32 %r183, %f224, %f223;\n"
    "  cvt.rn.bf16x2.f32 %r184, %f226, %f225;\n"
    "  cvt.rn.bf16x2.f32 %r185, %f228, %f227;\n"
    "  st.global.v4.u32 [%rd53], {%r182, %r183, %r184, %r185};\n"
    "$L__BB2_32:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_fwd_f32_warp(\n"
    "  .param .u64 etbe_fwd_f32_warp_param_0,\n"
    "  .param .u64 etbe_fwd_f32_warp_param_1,\n"
    "  .param .u64 etbe_fwd_f32_warp_param_2,\n"
    "  .param .u64 etbe_fwd_f32_warp_param_3,\n"
    "  .param .u64 etbe_fwd_f32_warp_param_4,\n"
    "  .param .u64 etbe_fwd_f32_warp_param_5,\n"
    "  .param .u32 etbe_fwd_f32_warp_param_6,\n"
    "  .param .u32 etbe_fwd_f32_warp_param_7,\n"
    "  .param .u32 etbe_fwd_f32_warp_param_8,\n"
    "  .param .u32 etbe_fwd_f32_warp_param_9,\n"
    "  .param .u32 etbe_fwd_f32_warp_param_10,\n"
    "  .param .u32 etbe_fwd_f32_warp_param_11,\n"
    "  .param .u64 etbe_fwd_f32_warp_param_12,\n"
    "  .param .u32 etbe_fwd_f32_warp_param_13,\n"
    "  .param .u32 etbe_fwd_f32_warp_param_14\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<33>;\n"
    "  .reg .f32   %f<174>;\n"
    "  .reg .b32   %r<139>;\n"
    "  .reg .b64   %rd<65>;\n"
    "  ld.param.u64   %rd14, [etbe_fwd_f32_warp_param_0];\n"
    "  ld.param.u64   %rd20, [etbe_fwd_f32_warp_param_1];\n"
    "  ld.param.u64   %rd15, [etbe_fwd_f32_warp_param_2];\n"
    "  ld.param.u64   %rd16, [etbe_fwd_f32_warp_param_3];\n"
    "  ld.param.u64   %rd17, [etbe_fwd_f32_warp_param_4];\n"
    "  ld.param.u64   %rd18, [etbe_fwd_f32_warp_param_5];\n"
    "  ld.param.u32   %r26, [etbe_fwd_f32_warp_param_6];\n"
    "  ld.param.u32   %r16, [etbe_fwd_f32_warp_param_7];\n"
    "  ld.param.u32   %r17, [etbe_fwd_f32_warp_param_8];\n"
    "  ld.param.u32   %r18, [etbe_fwd_f32_warp_param_9];\n"
    "  ld.param.u32   %r19, [etbe_fwd_f32_warp_param_10];\n"
    "  ld.param.u32   %r20, [etbe_fwd_f32_warp_param_11];\n"
    "  ld.param.u64   %rd19, [etbe_fwd_f32_warp_param_12];\n"
    "  ld.param.u32   %r21, [etbe_fwd_f32_warp_param_13];\n"
    "  ld.param.u32   %r22, [etbe_fwd_f32_warp_param_14];\n"
    "  cvta.to.global.u64   %rd1, %rd20;\n"
    "  mov.u32 %r23, %tid.x;\n"
    "  and.b32    %r1, %r23, 31;\n"
    "  mov.u32 %r24, %ctaid.x;\n"
    "  mul.wide.u32   %rd21, %r24, 256;\n"
    "  mov.u32 %r25, %tid.x;\n"
    "  cvt.u64.u32   %rd22, %r25;\n"
    "  add.s64   %rd23, %rd21, %rd22;\n"
    "  shr.u64   %rd2, %rd23, %r22;\n"
    "  cvt.u64.u32   %rd3, %r26;\n"
    "  mul.wide.u32   %rd24, %r16, %r26;\n"
    "  setp.ge.u64   %p1, %rd2, %rd24;\n"
    "  @%p1 bra   $L__BB3_32;\n"
    "  and.b64    %rd25, %rd2, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd25, 0;\n"
    "  @%p2 bra   $L__BB3_3;\n"
    "  div.u64   %rd63, %rd2, %rd3;\n"
    "  bra.uni   $L__BB3_4;\n"
    "$L__BB3_3:\n"
    "  cvt.u32.u64   %r27, %rd3;\n"
    "  cvt.u32.u64   %r28, %rd2;\n"
    "  div.u32   %r29, %r28, %r27;\n"
    "  cvt.u64.u32   %rd63, %r29;\n"
    "$L__BB3_4:\n"
    "  and.b64    %rd26, %rd63, 4294967295;\n"
    "  mul.lo.s64   %rd27, %rd26, %rd3;\n"
    "  sub.s64   %rd7, %rd2, %rd27;\n"
    "  cvta.to.global.u64   %rd28, %rd16;\n"
    "  shl.b64   %rd29, %rd2, 2;\n"
    "  add.s64   %rd30, %rd28, %rd29;\n"
    "  ld.global.nc.u32   %r30, [%rd30+4];\n"
    "  max.s32   %r31, %r30, 0;\n"
    "  min.u32   %r2, %r31, %r21;\n"
    "  ld.global.nc.u32   %r32, [%rd30];\n"
    "  max.s32   %r3, %r32, 0;\n"
    "  min.s32   %r4, %r3, %r2;\n"
    "  shl.b64   %rd31, %rd63, 3;\n"
    "  and.b64    %rd32, %rd31, 34359738360;\n"
    "  add.s64   %rd33, %rd1, %rd32;\n"
    "  ld.global.nc.u64   %rd8, [%rd33];\n"
    "  cvt.u32.u64   %r5, %rd63;\n"
    "  add.s32   %r33, %r5, 1;\n"
    "  setp.ge.u32   %p3, %r33, %r16;\n"
    "  mov.u64   %rd64, %rd19;\n"
    "  @%p3 bra   $L__BB3_6;\n"
    "  mul.wide.u32   %rd34, %r33, 8;\n"
    "  add.s64   %rd35, %rd1, %rd34;\n"
    "  ld.global.nc.u64   %rd64, [%rd35];\n"
    "$L__BB3_6:\n"
    "  mov.u32   %r35, 1;\n"
    "  shl.b32   %r36, %r35, %r22;\n"
    "  add.s32   %r37, %r36, -1;\n"
    "  and.b32    %r38, %r1, %r37;\n"
    "  shl.b32   %r39, %r38, 4;\n"
    "  cvt.u64.u32   %rd11, %r39;\n"
    "  setp.le.u32   %p4, %r2, %r4;\n"
    "  mov.f32   %f153, 0f00000000;\n"
    "  mov.f32   %f154, %f153;\n"
    "  mov.f32   %f155, %f153;\n"
    "  mov.f32   %f156, %f153;\n"
    "  @%p4 bra   $L__BB3_29;\n"
    "  sub.s64   %rd36, %rd64, %rd8;\n"
    "  setp.le.u64   %p5, %rd64, %rd19;\n"
    "  setp.ge.u64   %p6, %rd64, %rd8;\n"
    "  and.pred    %p7, %p6, %p5;\n"
    "  selp.b64   %rd12, %rd36, 0, %p7;\n"
    "  mov.f32   %f156, 0f00000000;\n"
    "  cvta.to.global.u64   %rd37, %rd15;\n"
    "  mov.u32   %r135, %r4;\n"
    "  mov.f32   %f155, %f156;\n"
    "  mov.f32   %f154, %f156;\n"
    "  mov.f32   %f153, %f156;\n"
    "$L__BB3_8:\n"
    "  mov.u32   %r41, 1;\n"
    "  shl.b32   %r42, %r41, %r22;\n"
    "  add.s32   %r43, %r42, -1;\n"
    "  mov.u32   %r136, -1;\n"
    "  and.b32    %r44, %r1, %r43;\n"
    "  add.s32   %r7, %r135, %r44;\n"
    "  setp.ge.u32   %p8, %r7, %r2;\n"
    "  mov.f32   %f139, 0f3F800000;\n"
    "  @%p8 bra   $L__BB3_11;\n"
    "  setp.eq.s64   %p9, %rd17, 0;\n"
    "  cvt.u64.u32   %rd13, %r7;\n"
    "  mul.wide.u32   %rd38, %r7, 4;\n"
    "  add.s64   %rd39, %rd37, %rd38;\n"
    "  ld.global.nc.u32   %r45, [%rd39];\n"
    "  setp.gt.s32   %p10, %r45, -1;\n"
    "  cvt.s64.s32   %rd40, %r45;\n"
    "  setp.gt.u64   %p11, %rd12, %rd40;\n"
    "  and.pred    %p12, %p10, %p11;\n"
    "  add.s64   %rd41, %rd8, %rd40;\n"
    "  setp.lt.u64   %p13, %rd41, %rd19;\n"
    "  cvt.u32.u64   %r46, %rd41;\n"
    "  and.pred    %p14, %p12, %p13;\n"
    "  selp.b32   %r136, %r46, -1, %p14;\n"
    "  @%p9 bra   $L__BB3_11;\n"
    "  cvta.to.global.u64   %rd42, %rd17;\n"
    "  shl.b64   %rd43, %rd13, 2;\n"
    "  add.s64   %rd44, %rd42, %rd43;\n"
    "  ld.global.nc.f32   %f139, [%rd44];\n"
    "$L__BB3_11:\n"
    "  sub.s32   %r49, %r2, %r135;\n"
    "  min.u32   %r50, %r49, %r42;\n"
    "  setp.eq.s32   %p15, %r50, 0;\n"
    "  @%p15 bra   $L__BB3_28;\n"
    "  mov.u32   %r137, 0;\n"
    "$L__BB3_13:\n"
    "  mov.u32   %r58, 1;\n"
    "  shl.b32   %r59, %r58, %r22;\n"
    "  shl.b32   %r60, %r59, 8;\n"
    "  mov.u32   %r61, 8192;\n"
    "  sub.s32   %r62, %r61, %r60;\n"
    "  or.b32    %r55, %r62, 31;\n"
    "  mov.u32   %r138, -1;\n"
    "  shl.b32   %r63, %r138, %r59;\n"
    "  not.b32   %r64, %r63;\n"
    "  setp.eq.s32   %p16, %r22, 5;\n"
    "  selp.b32   %r65, -1, %r64, %p16;\n"
    "  add.s32   %r66, %r59, -1;\n"
    "  and.b32    %r67, %r1, %r66;\n"
    "  sub.s32   %r68, %r1, %r67;\n"
    "  shl.b32   %r56, %r65, %r68;\n"
    "  shfl.sync.idx.b32 %r52, %r136, %r137, %r55, %r56;\n"
    "  setp.lt.u32   %p17, %r49, %r59;\n"
    "  selp.b32   %r70, %r49, %r59, %p17;\n"
    "  add.s32   %r71, %r137, 1;\n"
    "  setp.ge.u32   %p18, %r71, %r70;\n"
    "  @%p18 bra   $L__BB3_15;\n"
    "  mov.u32   %r82, -1;\n"
    "  shl.b32   %r83, %r82, %r59;\n"
    "  not.b32   %r84, %r83;\n"
    "  selp.b32   %r85, -1, %r84, %p16;\n"
    "  shl.b32   %r76, %r85, %r68;\n"
    "  shfl.sync.idx.b32 %r138, %r136, %r71, %r55, %r76;\n"
    "$L__BB3_15:\n"
    "  setp.eq.s32   %p20, %r52, -1;\n"
    "  mov.f32   %f148, 0f00000000;\n"
    "  mov.f32   %f144, %f148;\n"
    "  mov.f32   %f145, %f148;\n"
    "  mov.f32   %f146, %f148;\n"
    "  mov.f32   %f147, %f148;\n"
    "  @%p20 bra   $L__BB3_17;\n"
    "  mul.wide.u32   %rd46, %r17, %r52;\n"
    "  shl.b64   %rd47, %rd46, 2;\n"
    "  add.s64   %rd48, %rd47, %rd11;\n"
    "  add.s64   %rd45, %rd14, %rd48;\n"
    "  ld.global.nc.v4.f32 {%f144, %f145, %f146, %f147}, [%rd45];\n"
    "$L__BB3_17:\n"
    "  setp.eq.s32   %p21, %r138, -1;\n"
    "  mov.f32   %f149, %f148;\n"
    "  mov.f32   %f150, %f148;\n"
    "  mov.f32   %f151, %f148;\n"
    "  @%p21 bra   $L__BB3_19;\n"
    "  mul.wide.u32   %rd50, %r17, %r138;\n"
    "  shl.b64   %rd51, %rd50, 2;\n"
    "  add.s64   %rd52, %rd51, %rd11;\n"
    "  add.s64   %rd49, %rd14, %rd52;\n"
    "  ld.global.nc.v4.f32 {%f148, %f149, %f150, %f151}, [%rd49];\n"
    "$L__BB3_19:\n"
    "  @%p20 bra   $L__BB3_23;\n"
    "  setp.eq.s64   %p23, %rd17, 0;\n"
    "  mov.f32   %f152, 0f3F800000;\n"
    "  @%p23 bra   $L__BB3_22;\n"
    "  mov.b32 %r89, %f139;\n"
    "  mov.u32   %r96, 1;\n"
    "  shl.b32   %r97, %r96, %r22;\n"
    "  shl.b32   %r98, %r97, 8;\n"
    "  mov.u32   %r99, 8192;\n"
    "  sub.s32   %r100, %r99, %r98;\n"
    "  or.b32    %r93, %r100, 31;\n"
    "  mov.u32   %r101, -1;\n"
    "  shl.b32   %r102, %r101, %r97;\n"
    "  not.b32   %r103, %r102;\n"
    "  selp.b32   %r104, -1, %r103, %p16;\n"
    "  add.s32   %r105, %r97, -1;\n"
    "  and.b32    %r106, %r1, %r105;\n"
    "  sub.s32   %r107, %r1, %r106;\n"
    "  shl.b32   %r94, %r104, %r107;\n"
    "  shfl.sync.idx.b32 %r90, %r89, %r137, %r93, %r94;\n"
    "  mov.b32 %f152, %r90;\n"
    "$L__BB3_22:\n"
    "  fma.rn.f32 %f153, %f144, %f152, %f153;\n"
    "  fma.rn.f32 %f154, %f145, %f152, %f154;\n"
    "  fma.rn.f32 %f155, %f146, %f152, %f155;\n"
    "  fma.rn.f32 %f156, %f147, %f152, %f156;\n"
    "$L__BB3_23:\n"
    "  @%p21 bra   $L__BB3_27;\n"
    "  setp.eq.s64   %p26, %rd17, 0;\n"
    "  mov.f32   %f157, 0f3F800000;\n"
    "  @%p26 bra   $L__BB3_26;\n"
    "  mov.b32 %r108, %f139;\n"
    "  mov.u32   %r115, 1;\n"
    "  shl.b32   %r116, %r115, %r22;\n"
    "  shl.b32   %r117, %r116, 8;\n"
    "  mov.u32   %r118, 8192;\n"
    "  sub.s32   %r119, %r118, %r117;\n"
    "  or.b32    %r112, %r119, 31;\n"
    "  mov.u32   %r120, -1;\n"
    "  shl.b32   %r121, %r120, %r116;\n"
    "  not.b32   %r122, %r121;\n"
    "  selp.b32   %r123, -1, %r122, %p16;\n"
    "  add.s32   %r124, %r116, -1;\n"
    "  and.b32    %r125, %r1, %r124;\n"
    "  sub.s32   %r126, %r1, %r125;\n"
    "  shl.b32   %r113, %r123, %r126;\n"
    "  shfl.sync.idx.b32 %r109, %r108, %r71, %r112, %r113;\n"
    "  mov.b32 %f157, %r109;\n"
    "$L__BB3_26:\n"
    "  fma.rn.f32 %f153, %f148, %f157, %f153;\n"
    "  fma.rn.f32 %f154, %f149, %f157, %f154;\n"
    "  fma.rn.f32 %f155, %f150, %f157, %f155;\n"
    "  fma.rn.f32 %f156, %f151, %f157, %f156;\n"
    "$L__BB3_27:\n"
    "  mov.u32   %r127, 1;\n"
    "  shl.b32   %r128, %r127, %r22;\n"
    "  min.u32   %r130, %r49, %r128;\n"
    "  add.s32   %r137, %r137, 2;\n"
    "  setp.lt.u32   %p28, %r137, %r130;\n"
    "  @%p28 bra   $L__BB3_13;\n"
    "$L__BB3_28:\n"
    "  mov.u32   %r131, 1;\n"
    "  shl.b32   %r132, %r131, %r22;\n"
    "  add.s32   %r135, %r135, %r132;\n"
    "  setp.gt.u32   %p29, %r2, %r135;\n"
    "  @%p29 bra   $L__BB3_8;\n"
    "$L__BB3_29:\n"
    "  setp.le.s32   %p30, %r2, %r3;\n"
    "  setp.eq.s32   %p31, %r20, 0;\n"
    "  or.pred    %p32, %p31, %p30;\n"
    "  @%p32 bra   $L__BB3_31;\n"
    "  sub.s32   %r133, %r2, %r4;\n"
    "  cvt.rn.f32.s32   %f129, %r133;\n"
    "  mov.f32   %f128, 0f3F800000;\n"
    "  div.rn.f32 %f127, %f128, %f129;\n"
    "  mul.f32   %f153, %f153, %f127;\n"
    "  mul.f32   %f154, %f154, %f127;\n"
    "  mul.f32   %f155, %f155, %f127;\n"
    "  mul.f32   %f156, %f156, %f127;\n"
    "$L__BB3_31:\n"
    "  cvt.u64.u32   %rd54, %r18;\n"
    "  and.b64    %rd55, %rd7, 4294967295;\n"
    "  mul.lo.s64   %rd56, %rd55, %rd54;\n"
    "  add.s32   %r134, %r5, %r19;\n"
    "  cvt.u64.u32   %rd57, %r134;\n"
    "  add.s64   %rd58, %rd56, %rd57;\n"
    "  cvt.u64.u32   %rd59, %r17;\n"
    "  mul.lo.s64   %rd60, %rd59, %rd58;\n"
    "  shl.b64   %rd61, %rd60, 2;\n"
    "  add.s64   %rd62, %rd61, %rd11;\n"
    "  add.s64   %rd53, %rd18, %rd62;\n"
    "  st.global.v4.f32 [%rd53], {%f153, %f154, %f155, %f156};\n"
    "$L__BB3_32:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_bwd_emit_pairs(\n"
    "  .param .u64 etbe_bwd_emit_pairs_param_0,\n"
    "  .param .u64 etbe_bwd_emit_pairs_param_1,\n"
    "  .param .u64 etbe_bwd_emit_pairs_param_2,\n"
    "  .param .u64 etbe_bwd_emit_pairs_param_3,\n"
    "  .param .u64 etbe_bwd_emit_pairs_param_4,\n"
    "  .param .u64 etbe_bwd_emit_pairs_param_5,\n"
    "  .param .u32 etbe_bwd_emit_pairs_param_6,\n"
    "  .param .u32 etbe_bwd_emit_pairs_param_7,\n"
    "  .param .u32 etbe_bwd_emit_pairs_param_8,\n"
    "  .param .u32 etbe_bwd_emit_pairs_param_9,\n"
    "  .param .u32 etbe_bwd_emit_pairs_param_10,\n"
    "  .param .u64 etbe_bwd_emit_pairs_param_11,\n"
    "  .param .u32 etbe_bwd_emit_pairs_param_12\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<59>;\n"
    "  .reg .f32   %f<23>;\n"
    "  .reg .b32   %r<102>;\n"
    "  .reg .b64   %rd<215>;\n"
    "  ld.param.u64   %rd84, [etbe_bwd_emit_pairs_param_0];\n"
    "  ld.param.u64   %rd78, [etbe_bwd_emit_pairs_param_1];\n"
    "  ld.param.u64   %rd79, [etbe_bwd_emit_pairs_param_2];\n"
    "  ld.param.u64   %rd80, [etbe_bwd_emit_pairs_param_3];\n"
    "  ld.param.u64   %rd81, [etbe_bwd_emit_pairs_param_4];\n"
    "  ld.param.u64   %rd82, [etbe_bwd_emit_pairs_param_5];\n"
    "  ld.param.u32   %r27, [etbe_bwd_emit_pairs_param_6];\n"
    "  ld.param.u32   %r28, [etbe_bwd_emit_pairs_param_7];\n"
    "  ld.param.u32   %r29, [etbe_bwd_emit_pairs_param_8];\n"
    "  ld.param.u32   %r30, [etbe_bwd_emit_pairs_param_9];\n"
    "  ld.param.u32   %r31, [etbe_bwd_emit_pairs_param_10];\n"
    "  ld.param.u64   %rd83, [etbe_bwd_emit_pairs_param_11];\n"
    "  ld.param.u32   %r32, [etbe_bwd_emit_pairs_param_12];\n"
    "  cvta.to.global.u64   %rd1, %rd84;\n"
    "  mov.u32 %r33, %ctaid.x;\n"
    "  shl.b32   %r36, %r33, 3;\n"
    "  mov.u32 %r34, %tid.x;\n"
    "  shr.u32   %r37, %r34, 5;\n"
    "  add.s32   %r38, %r37, %r36;\n"
    "  mov.u32 %r35, %tid.x;\n"
    "  and.b32    %r1, %r35, 31;\n"
    "  mul.wide.u32   %rd85, %r28, %r27;\n"
    "  cvt.u64.u32   %rd2, %r38;\n"
    "  setp.le.u64   %p1, %rd85, %rd2;\n"
    "  @%p1 bra   $L__BB4_49;\n"
    "  cvta.to.global.u64   %rd86, %rd79;\n"
    "  cvt.u32.u64   %r39, %rd2;\n"
    "  div.u32   %r2, %r39, %r27;\n"
    "  add.s32   %r40, %r39, 1;\n"
    "  mul.wide.u32   %rd87, %r40, 4;\n"
    "  add.s64   %rd88, %rd86, %rd87;\n"
    "  ld.global.nc.u32   %r41, [%rd88];\n"
    "  max.s32   %r42, %r41, 0;\n"
    "  min.u32   %r3, %r42, %r32;\n"
    "  shl.b64   %rd89, %rd2, 2;\n"
    "  add.s64   %rd90, %rd86, %rd89;\n"
    "  ld.global.nc.u32   %r43, [%rd90];\n"
    "  max.s32   %r4, %r43, 0;\n"
    "  min.s32   %r5, %r4, %r3;\n"
    "  mul.wide.u32   %rd91, %r2, 8;\n"
    "  add.s64   %rd92, %rd1, %rd91;\n"
    "  ld.global.nc.u64   %rd3, [%rd92];\n"
    "  add.s32   %r6, %r2, 1;\n"
    "  setp.ge.u32   %p2, %r6, %r28;\n"
    "  mov.u64   %rd200, %rd83;\n"
    "  @%p2 bra   $L__BB4_3;\n"
    "  mul.wide.u32   %rd93, %r6, 8;\n"
    "  add.s64   %rd94, %rd1, %rd93;\n"
    "  ld.global.nc.u64   %rd200, [%rd94];\n"
    "$L__BB4_3:\n"
    "  setp.ge.u64   %p3, %rd200, %rd3;\n"
    "  setp.le.u64   %p4, %rd200, %rd83;\n"
    "  and.pred    %p5, %p3, %p4;\n"
    "  sub.s64   %rd95, %rd200, %rd3;\n"
    "  selp.b64   %rd6, %rd95, 0, %p5;\n"
    "  add.s32   %r44, %r2, %r30;\n"
    "  mul.lo.s32   %r46, %r2, %r27;\n"
    "  sub.s32   %r47, %r39, %r46;\n"
    "  mad.lo.s32   %r7, %r47, %r29, %r44;\n"
    "  setp.le.s32   %p6, %r3, %r4;\n"
    "  setp.eq.s32   %p7, %r31, 0;\n"
    "  mov.f32   %f22, 0f3F800000;\n"
    "  or.pred    %p8, %p7, %p6;\n"
    "  @%p8 bra   $L__BB4_5;\n"
    "  sub.s32   %r48, %r3, %r5;\n"
    "  cvt.rn.f32.s32   %f6, %r48;\n"
    "  mov.f32   %f5, 0f3F800000;\n"
    "  div.rn.f32 %f22, %f5, %f6;\n"
    "$L__BB4_5:\n"
    "  add.s32   %r100, %r5, %r1;\n"
    "  setp.ge.u32   %p9, %r100, %r3;\n"
    "  @%p9 bra   $L__BB4_49;\n"
    "  setp.eq.s64   %p10, %rd80, 0;\n"
    "  cvt.u64.u32   %rd7, %r7;\n"
    "  mov.u32   %r49, -2;\n"
    "  sub.s32   %r50, %r49, %r5;\n"
    "  sub.s32   %r51, %r50, %r1;\n"
    "  not.b32   %r9, %r3;\n"
    "  sub.s32   %r10, %r51, %r9;\n"
    "  shr.u32   %r52, %r10, 5;\n"
    "  add.s32   %r53, %r52, 1;\n"
    "  and.b32    %r95, %r53, 3;\n"
    "  @%p10 bra   $L__BB4_28;\n"
    "  setp.eq.s32   %p11, %r95, 0;\n"
    "  @%p11 bra   $L__BB4_13;\n"
    "  add.s32   %r54, %r1, -1;\n"
    "  not.b32   %r55, %r4;\n"
    "  max.s32   %r56, %r9, %r55;\n"
    "  sub.s32   %r57, %r54, %r56;\n"
    "  cvta.to.global.u64   %rd96, %rd82;\n"
    "  mul.wide.u32   %rd97, %r57, 8;\n"
    "  add.s64   %rd204, %rd96, %rd97;\n"
    "  cvta.to.global.u64   %rd98, %rd81;\n"
    "  mul.wide.u32   %rd99, %r57, 4;\n"
    "  add.s64   %rd203, %rd98, %rd99;\n"
    "  cvta.to.global.u64   %rd100, %rd80;\n"
    "  add.s64   %rd202, %rd100, %rd99;\n"
    "  cvta.to.global.u64   %rd101, %rd78;\n"
    "  add.s64   %rd201, %rd101, %rd99;\n"
    "$L__BB4_9:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.u32   %r58, [%rd201];\n"
    "  setp.lt.s32   %p12, %r58, 0;\n"
    "  cvt.s64.s32   %rd16, %r58;\n"
    "  setp.le.u64   %p13, %rd6, %rd16;\n"
    "  or.pred    %p14, %p12, %p13;\n"
    "  @%p14 bra   $L__BB4_12;\n"
    "  add.s64   %rd17, %rd3, %rd16;\n"
    "  setp.ge.u64   %p15, %rd17, %rd83;\n"
    "  @%p15 bra   $L__BB4_12;\n"
    "  ld.global.nc.f32   %f8, [%rd202];\n"
    "  mul.f32   %f7, %f22, %f8;\n"
    "  st.global.u32   [%rd203], %rd17;\n"
    "  mov.b32 %r59, %f7;\n"
    "  cvt.u64.u32   %rd102, %r59;\n"
    "  shl.b64   %rd103, %rd102, 32;\n"
    "  or.b64    %rd104, %rd103, %rd7;\n"
    "  st.global.u64   [%rd204], %rd104;\n"
    "$L__BB4_12:\n"
    "  add.s32   %r100, %r100, 32;\n"
    "  add.s64   %rd204, %rd204, 256;\n"
    "  add.s64   %rd203, %rd203, 128;\n"
    "  add.s64   %rd202, %rd202, 128;\n"
    "  add.s64   %rd201, %rd201, 128;\n"
    "  add.s32   %r95, %r95, -1;\n"
    "  setp.ne.s32   %p16, %r95, 0;\n"
    "  @%p16 bra   $L__BB4_9;\n"
    "$L__BB4_13:\n"
    "  setp.lt.u32   %p17, %r10, 96;\n"
    "  @%p17 bra   $L__BB4_49;\n"
    "  cvta.to.global.u64   %rd105, %rd82;\n"
    "  mul.wide.u32   %rd106, %r100, 8;\n"
    "  add.s64   %rd208, %rd105, %rd106;\n"
    "  cvta.to.global.u64   %rd107, %rd81;\n"
    "  mul.wide.u32   %rd108, %r100, 4;\n"
    "  add.s64   %rd207, %rd107, %rd108;\n"
    "  cvta.to.global.u64   %rd109, %rd80;\n"
    "  add.s64   %rd206, %rd109, %rd108;\n"
    "  cvta.to.global.u64   %rd25, %rd78;\n"
    "  add.s64   %rd205, %rd25, %rd108;\n"
    "$L__BB4_15:\n"
    "  ld.global.nc.u32   %r60, [%rd205];\n"
    "  setp.lt.s32   %p18, %r60, 0;\n"
    "  cvt.s64.s32   %rd31, %r60;\n"
    "  setp.le.u64   %p19, %rd6, %rd31;\n"
    "  or.pred    %p20, %p18, %p19;\n"
    "  @%p20 bra   $L__BB4_18;\n"
    "  add.s64   %rd32, %rd3, %rd31;\n"
    "  setp.ge.u64   %p21, %rd32, %rd83;\n"
    "  @%p21 bra   $L__BB4_18;\n"
    "  ld.global.nc.f32   %f10, [%rd206];\n"
    "  mul.f32   %f9, %f22, %f10;\n"
    "  st.global.u32   [%rd207], %rd32;\n"
    "  mov.b32 %r61, %f9;\n"
    "  cvt.u64.u32   %rd110, %r61;\n"
    "  shl.b64   %rd111, %rd110, 32;\n"
    "  or.b64    %rd112, %rd111, %rd7;\n"
    "  st.global.u64   [%rd208], %rd112;\n"
    "$L__BB4_18:\n"
    "  add.s32   %r62, %r100, 32;\n"
    "  cvt.u64.u32   %rd33, %r62;\n"
    "  mul.wide.u32   %rd113, %r62, 4;\n"
    "  add.s64   %rd114, %rd25, %rd113;\n"
    "  ld.global.nc.u32   %r63, [%rd114];\n"
    "  setp.lt.s32   %p22, %r63, 0;\n"
    "  cvt.s64.s32   %rd34, %r63;\n"
    "  setp.le.u64   %p23, %rd6, %rd34;\n"
    "  or.pred    %p24, %p22, %p23;\n"
    "  @%p24 bra   $L__BB4_21;\n"
    "  add.s64   %rd35, %rd3, %rd34;\n"
    "  setp.ge.u64   %p25, %rd35, %rd83;\n"
    "  @%p25 bra   $L__BB4_21;\n"
    "  shl.b64   %rd116, %rd33, 2;\n"
    "  add.s64   %rd117, %rd109, %rd116;\n"
    "  ld.global.nc.f32   %f12, [%rd117];\n"
    "  mul.f32   %f11, %f22, %f12;\n"
    "  add.s64   %rd119, %rd107, %rd116;\n"
    "  st.global.u32   [%rd119], %rd35;\n"
    "  mov.b32 %r64, %f11;\n"
    "  cvt.u64.u32   %rd120, %r64;\n"
    "  shl.b64   %rd121, %rd120, 32;\n"
    "  or.b64    %rd122, %rd121, %rd7;\n"
    "  shl.b64   %rd124, %rd33, 3;\n"
    "  add.s64   %rd125, %rd105, %rd124;\n"
    "  st.global.u64   [%rd125], %rd122;\n"
    "$L__BB4_21:\n"
    "  add.s32   %r65, %r100, 64;\n"
    "  cvt.u64.u32   %rd36, %r65;\n"
    "  mul.wide.u32   %rd126, %r65, 4;\n"
    "  add.s64   %rd127, %rd25, %rd126;\n"
    "  ld.global.nc.u32   %r66, [%rd127];\n"
    "  setp.lt.s32   %p26, %r66, 0;\n"
    "  cvt.s64.s32   %rd37, %r66;\n"
    "  setp.le.u64   %p27, %rd6, %rd37;\n"
    "  or.pred    %p28, %p26, %p27;\n"
    "  @%p28 bra   $L__BB4_24;\n"
    "  add.s64   %rd38, %rd3, %rd37;\n"
    "  setp.ge.u64   %p29, %rd38, %rd83;\n"
    "  @%p29 bra   $L__BB4_24;\n"
    "  shl.b64   %rd129, %rd36, 2;\n"
    "  add.s64   %rd130, %rd109, %rd129;\n"
    "  ld.global.nc.f32   %f14, [%rd130];\n"
    "  mul.f32   %f13, %f22, %f14;\n"
    "  add.s64   %rd132, %rd107, %rd129;\n"
    "  st.global.u32   [%rd132], %rd38;\n"
    "  mov.b32 %r67, %f13;\n"
    "  cvt.u64.u32   %rd133, %r67;\n"
    "  shl.b64   %rd134, %rd133, 32;\n"
    "  or.b64    %rd135, %rd134, %rd7;\n"
    "  shl.b64   %rd137, %rd36, 3;\n"
    "  add.s64   %rd138, %rd105, %rd137;\n"
    "  st.global.u64   [%rd138], %rd135;\n"
    "$L__BB4_24:\n"
    "  add.s32   %r68, %r100, 96;\n"
    "  cvt.u64.u32   %rd39, %r68;\n"
    "  mul.wide.u32   %rd139, %r68, 4;\n"
    "  add.s64   %rd140, %rd25, %rd139;\n"
    "  ld.global.nc.u32   %r69, [%rd140];\n"
    "  setp.lt.s32   %p30, %r69, 0;\n"
    "  cvt.s64.s32   %rd40, %r69;\n"
    "  setp.le.u64   %p31, %rd6, %rd40;\n"
    "  or.pred    %p32, %p30, %p31;\n"
    "  @%p32 bra   $L__BB4_27;\n"
    "  add.s64   %rd41, %rd3, %rd40;\n"
    "  setp.ge.u64   %p33, %rd41, %rd83;\n"
    "  @%p33 bra   $L__BB4_27;\n"
    "  shl.b64   %rd142, %rd39, 2;\n"
    "  add.s64   %rd143, %rd109, %rd142;\n"
    "  ld.global.nc.f32   %f16, [%rd143];\n"
    "  mul.f32   %f15, %f22, %f16;\n"
    "  add.s64   %rd145, %rd107, %rd142;\n"
    "  st.global.u32   [%rd145], %rd41;\n"
    "  mov.b32 %r70, %f15;\n"
    "  cvt.u64.u32   %rd146, %r70;\n"
    "  shl.b64   %rd147, %rd146, 32;\n"
    "  or.b64    %rd148, %rd147, %rd7;\n"
    "  shl.b64   %rd150, %rd39, 3;\n"
    "  add.s64   %rd151, %rd105, %rd150;\n"
    "  st.global.u64   [%rd151], %rd148;\n"
    "$L__BB4_27:\n"
    "  add.s32   %r100, %r100, 128;\n"
    "  add.s64   %rd208, %rd208, 1024;\n"
    "  add.s64   %rd207, %rd207, 512;\n"
    "  add.s64   %rd206, %rd206, 512;\n"
    "  add.s64   %rd205, %rd205, 512;\n"
    "  setp.lt.u32   %p34, %r100, %r3;\n"
    "  @%p34 bra   $L__BB4_15;\n"
    "  bra.uni   $L__BB4_49;\n"
    "$L__BB4_28:\n"
    "  and.b32    %r99, %r53, 3;\n"
    "  setp.eq.s32   %p35, %r99, 0;\n"
    "  @%p35 bra   $L__BB4_34;\n"
    "  add.s32   %r74, %r1, -1;\n"
    "  not.b32   %r76, %r4;\n"
    "  max.s32   %r77, %r9, %r76;\n"
    "  sub.s32   %r78, %r74, %r77;\n"
    "  cvta.to.global.u64   %rd152, %rd82;\n"
    "  mul.wide.u32   %rd153, %r78, 8;\n"
    "  add.s64   %rd211, %rd152, %rd153;\n"
    "  cvta.to.global.u64   %rd154, %rd81;\n"
    "  mul.wide.u32   %rd155, %r78, 4;\n"
    "  add.s64   %rd210, %rd154, %rd155;\n"
    "  cvta.to.global.u64   %rd156, %rd78;\n"
    "  add.s64   %rd209, %rd156, %rd155;\n"
    "  mov.b32 %r82, %f22;\n"
    "$L__BB4_30:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.u32   %r81, [%rd209];\n"
    "  setp.lt.s32   %p36, %r81, 0;\n"
    "  cvt.s64.s32   %rd52, %r81;\n"
    "  setp.le.u64   %p37, %rd6, %rd52;\n"
    "  or.pred    %p38, %p36, %p37;\n"
    "  @%p38 bra   $L__BB4_33;\n"
    "  add.s64   %rd53, %rd3, %rd52;\n"
    "  setp.ge.u64   %p39, %rd53, %rd83;\n"
    "  @%p39 bra   $L__BB4_33;\n"
    "  st.global.u32   [%rd210], %rd53;\n"
    "  cvt.u64.u32   %rd157, %r82;\n"
    "  shl.b64   %rd158, %rd157, 32;\n"
    "  or.b64    %rd159, %rd158, %rd7;\n"
    "  st.global.u64   [%rd211], %rd159;\n"
    "$L__BB4_33:\n"
    "  add.s32   %r100, %r100, 32;\n"
    "  add.s64   %rd211, %rd211, 256;\n"
    "  add.s64   %rd210, %rd210, 128;\n"
    "  add.s64   %rd209, %rd209, 128;\n"
    "  add.s32   %r99, %r99, -1;\n"
    "  setp.ne.s32   %p40, %r99, 0;\n"
    "  @%p40 bra   $L__BB4_30;\n"
    "$L__BB4_34:\n"
    "  setp.lt.u32   %p41, %r10, 96;\n"
    "  @%p41 bra   $L__BB4_49;\n"
    "  cvta.to.global.u64   %rd160, %rd82;\n"
    "  mul.wide.u32   %rd161, %r100, 8;\n"
    "  add.s64   %rd214, %rd160, %rd161;\n"
    "  cvta.to.global.u64   %rd162, %rd81;\n"
    "  mul.wide.u32   %rd163, %r100, 4;\n"
    "  add.s64   %rd213, %rd162, %rd163;\n"
    "  cvta.to.global.u64   %rd59, %rd78;\n"
    "  add.s64   %rd212, %rd59, %rd163;\n"
    "  mov.b32 %r84, %f22;\n"
    "$L__BB4_36:\n"
    "  ld.global.nc.u32   %r83, [%rd212];\n"
    "  setp.lt.s32   %p42, %r83, 0;\n"
    "  cvt.s64.s32   %rd64, %r83;\n"
    "  setp.le.u64   %p43, %rd6, %rd64;\n"
    "  or.pred    %p44, %p42, %p43;\n"
    "  @%p44 bra   $L__BB4_39;\n"
    "  add.s64   %rd65, %rd3, %rd64;\n"
    "  setp.ge.u64   %p45, %rd65, %rd83;\n"
    "  @%p45 bra   $L__BB4_39;\n"
    "  st.global.u32   [%rd213], %rd65;\n"
    "  cvt.u64.u32   %rd164, %r84;\n"
    "  shl.b64   %rd165, %rd164, 32;\n"
    "  or.b64    %rd166, %rd165, %rd7;\n"
    "  st.global.u64   [%rd214], %rd166;\n"
    "$L__BB4_39:\n"
    "  add.s32   %r85, %r100, 32;\n"
    "  cvt.u64.u32   %rd66, %r85;\n"
    "  mul.wide.u32   %rd167, %r85, 4;\n"
    "  add.s64   %rd168, %rd59, %rd167;\n"
    "  ld.global.nc.u32   %r86, [%rd168];\n"
    "  setp.lt.s32   %p46, %r86, 0;\n"
    "  cvt.s64.s32   %rd67, %r86;\n"
    "  setp.le.u64   %p47, %rd6, %rd67;\n"
    "  or.pred    %p48, %p46, %p47;\n"
    "  @%p48 bra   $L__BB4_42;\n"
    "  add.s64   %rd68, %rd3, %rd67;\n"
    "  setp.ge.u64   %p49, %rd68, %rd83;\n"
    "  @%p49 bra   $L__BB4_42;\n"
    "  shl.b64   %rd170, %rd66, 2;\n"
    "  add.s64   %rd171, %rd162, %rd170;\n"
    "  st.global.u32   [%rd171], %rd68;\n"
    "  cvt.u64.u32   %rd172, %r84;\n"
    "  shl.b64   %rd173, %rd172, 32;\n"
    "  or.b64    %rd174, %rd173, %rd7;\n"
    "  shl.b64   %rd176, %rd66, 3;\n"
    "  add.s64   %rd177, %rd160, %rd176;\n"
    "  st.global.u64   [%rd177], %rd174;\n"
    "$L__BB4_42:\n"
    "  add.s32   %r88, %r100, 64;\n"
    "  cvt.u64.u32   %rd69, %r88;\n"
    "  mul.wide.u32   %rd178, %r88, 4;\n"
    "  add.s64   %rd179, %rd59, %rd178;\n"
    "  ld.global.nc.u32   %r89, [%rd179];\n"
    "  setp.lt.s32   %p50, %r89, 0;\n"
    "  cvt.s64.s32   %rd70, %r89;\n"
    "  setp.le.u64   %p51, %rd6, %rd70;\n"
    "  or.pred    %p52, %p50, %p51;\n"
    "  @%p52 bra   $L__BB4_45;\n"
    "  add.s64   %rd71, %rd3, %rd70;\n"
    "  setp.ge.u64   %p53, %rd71, %rd83;\n"
    "  @%p53 bra   $L__BB4_45;\n"
    "  shl.b64   %rd181, %rd69, 2;\n"
    "  add.s64   %rd182, %rd162, %rd181;\n"
    "  st.global.u32   [%rd182], %rd71;\n"
    "  cvt.u64.u32   %rd183, %r84;\n"
    "  shl.b64   %rd184, %rd183, 32;\n"
    "  or.b64    %rd185, %rd184, %rd7;\n"
    "  shl.b64   %rd187, %rd69, 3;\n"
    "  add.s64   %rd188, %rd160, %rd187;\n"
    "  st.global.u64   [%rd188], %rd185;\n"
    "$L__BB4_45:\n"
    "  add.s32   %r91, %r100, 96;\n"
    "  cvt.u64.u32   %rd72, %r91;\n"
    "  mul.wide.u32   %rd189, %r91, 4;\n"
    "  add.s64   %rd190, %rd59, %rd189;\n"
    "  ld.global.nc.u32   %r92, [%rd190];\n"
    "  setp.lt.s32   %p54, %r92, 0;\n"
    "  cvt.s64.s32   %rd73, %r92;\n"
    "  setp.le.u64   %p55, %rd6, %rd73;\n"
    "  or.pred    %p56, %p54, %p55;\n"
    "  @%p56 bra   $L__BB4_48;\n"
    "  add.s64   %rd74, %rd3, %rd73;\n"
    "  setp.ge.u64   %p57, %rd74, %rd83;\n"
    "  @%p57 bra   $L__BB4_48;\n"
    "  shl.b64   %rd192, %rd72, 2;\n"
    "  add.s64   %rd193, %rd162, %rd192;\n"
    "  st.global.u32   [%rd193], %rd74;\n"
    "  cvt.u64.u32   %rd194, %r84;\n"
    "  shl.b64   %rd195, %rd194, 32;\n"
    "  or.b64    %rd196, %rd195, %rd7;\n"
    "  shl.b64   %rd198, %rd72, 3;\n"
    "  add.s64   %rd199, %rd160, %rd198;\n"
    "  st.global.u64   [%rd199], %rd196;\n"
    "$L__BB4_48:\n"
    "  add.s32   %r100, %r100, 128;\n"
    "  add.s64   %rd214, %rd214, 1024;\n"
    "  add.s64   %rd213, %rd213, 512;\n"
    "  add.s64   %rd212, %rd212, 512;\n"
    "  setp.lt.u32   %p58, %r100, %r3;\n"
    "  @%p58 bra   $L__BB4_36;\n"
    "$L__BB4_49:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_rs_hist(\n"
    "  .param .u64 etbe_rs_hist_param_0,\n"
    "  .param .u64 etbe_rs_hist_param_1,\n"
    "  .param .u32 etbe_rs_hist_param_2,\n"
    "  .param .u32 etbe_rs_hist_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<9>;\n"
    "  .reg .b32   %r<72>;\n"
    "  .reg .b64   %rd<65>;\n"
    "  .shared .align 4 .b8 _ZZ12etbe_rs_histE3s_h[1024];\n"
    "  ld.param.u64   %rd1, [etbe_rs_hist_param_0];\n"
    "  ld.param.u64   %rd2, [etbe_rs_hist_param_1];\n"
    "  ld.param.u32   %r11, [etbe_rs_hist_param_2];\n"
    "  ld.param.u32   %r12, [etbe_rs_hist_param_3];\n"
    "  mov.u32 %r13, %tid.x;\n"
    "  shl.b32   %r15, %r13, 2;\n"
    "  mov.u32   %r16, _ZZ12etbe_rs_histE3s_h;\n"
    "  add.s32   %r17, %r16, %r15;\n"
    "  mov.u32   %r18, 0;\n"
    "  st.shared.u32   [%r17], %r18;\n"
    "  bar.sync 0;\n"
    "  mov.u32 %r14, %ctaid.x;\n"
    "  shl.b32   %r19, %r14, 11;\n"
    "  add.s32   %r3, %r19, %r13;\n"
    "  setp.ge.u32   %p1, %r3, %r11;\n"
    "  @%p1 bra   $L__BB5_2;\n"
    "  cvta.to.global.u64   %rd4, %rd1;\n"
    "  mul.wide.u32   %rd5, %r3, 4;\n"
    "  add.s64   %rd6, %rd4, %rd5;\n"
    "  ld.global.nc.u32   %r22, [%rd6];\n"
    "  shr.u32   %r23, %r22, %r12;\n"
    "  shl.b32   %r24, %r23, 2;\n"
    "  cvt.u64.u32   %rd7, %r24;\n"
    "  and.b64    %rd8, %rd7, 1020;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r16;\n"
    "    cvta.shared.u64   %rd9, %tmp; }\n"
    "  add.s64   %rd3, %rd9, %rd8;\n"
    "  mov.u32   %r21, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd3; atom.shared.add.u32 %r20, [sa], %r21; }\n"
    "$L__BB5_2:\n"
    "  add.s32   %r4, %r3, 256;\n"
    "  setp.ge.u32   %p2, %r4, %r11;\n"
    "  @%p2 bra   $L__BB5_4;\n"
    "  cvta.to.global.u64   %rd11, %rd1;\n"
    "  mul.wide.u32   %rd12, %r4, 4;\n"
    "  add.s64   %rd13, %rd11, %rd12;\n"
    "  ld.global.nc.u32   %r28, [%rd13];\n"
    "  shr.u32   %r29, %r28, %r12;\n"
    "  shl.b32   %r30, %r29, 2;\n"
    "  cvt.u64.u32   %rd14, %r30;\n"
    "  and.b64    %rd15, %rd14, 1020;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r16;\n"
    "    cvta.shared.u64   %rd16, %tmp; }\n"
    "  add.s64   %rd10, %rd16, %rd15;\n"
    "  mov.u32   %r27, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd10; atom.shared.add.u32 %r26, [sa], %r27; }\n"
    "$L__BB5_4:\n"
    "  add.s32   %r5, %r3, 512;\n"
    "  setp.ge.u32   %p3, %r5, %r11;\n"
    "  @%p3 bra   $L__BB5_6;\n"
    "  cvta.to.global.u64   %rd18, %rd1;\n"
    "  mul.wide.u32   %rd19, %r5, 4;\n"
    "  add.s64   %rd20, %rd18, %rd19;\n"
    "  ld.global.nc.u32   %r34, [%rd20];\n"
    "  shr.u32   %r35, %r34, %r12;\n"
    "  shl.b32   %r36, %r35, 2;\n"
    "  cvt.u64.u32   %rd21, %r36;\n"
    "  and.b64    %rd22, %rd21, 1020;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r16;\n"
    "    cvta.shared.u64   %rd23, %tmp; }\n"
    "  add.s64   %rd17, %rd23, %rd22;\n"
    "  mov.u32   %r33, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd17; atom.shared.add.u32 %r32, [sa], %r33; }\n"
    "$L__BB5_6:\n"
    "  add.s32   %r6, %r3, 768;\n"
    "  setp.ge.u32   %p4, %r6, %r11;\n"
    "  @%p4 bra   $L__BB5_8;\n"
    "  cvta.to.global.u64   %rd25, %rd1;\n"
    "  mul.wide.u32   %rd26, %r6, 4;\n"
    "  add.s64   %rd27, %rd25, %rd26;\n"
    "  ld.global.nc.u32   %r40, [%rd27];\n"
    "  shr.u32   %r41, %r40, %r12;\n"
    "  shl.b32   %r42, %r41, 2;\n"
    "  cvt.u64.u32   %rd28, %r42;\n"
    "  and.b64    %rd29, %rd28, 1020;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r16;\n"
    "    cvta.shared.u64   %rd30, %tmp; }\n"
    "  add.s64   %rd24, %rd30, %rd29;\n"
    "  mov.u32   %r39, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd24; atom.shared.add.u32 %r38, [sa], %r39; }\n"
    "$L__BB5_8:\n"
    "  add.s32   %r7, %r3, 1024;\n"
    "  setp.ge.u32   %p5, %r7, %r11;\n"
    "  @%p5 bra   $L__BB5_10;\n"
    "  cvta.to.global.u64   %rd32, %rd1;\n"
    "  mul.wide.u32   %rd33, %r7, 4;\n"
    "  add.s64   %rd34, %rd32, %rd33;\n"
    "  ld.global.nc.u32   %r46, [%rd34];\n"
    "  shr.u32   %r47, %r46, %r12;\n"
    "  shl.b32   %r48, %r47, 2;\n"
    "  cvt.u64.u32   %rd35, %r48;\n"
    "  and.b64    %rd36, %rd35, 1020;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r16;\n"
    "    cvta.shared.u64   %rd37, %tmp; }\n"
    "  add.s64   %rd31, %rd37, %rd36;\n"
    "  mov.u32   %r45, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd31; atom.shared.add.u32 %r44, [sa], %r45; }\n"
    "$L__BB5_10:\n"
    "  add.s32   %r8, %r3, 1280;\n"
    "  setp.ge.u32   %p6, %r8, %r11;\n"
    "  @%p6 bra   $L__BB5_12;\n"
    "  cvta.to.global.u64   %rd39, %rd1;\n"
    "  mul.wide.u32   %rd40, %r8, 4;\n"
    "  add.s64   %rd41, %rd39, %rd40;\n"
    "  ld.global.nc.u32   %r52, [%rd41];\n"
    "  shr.u32   %r53, %r52, %r12;\n"
    "  shl.b32   %r54, %r53, 2;\n"
    "  cvt.u64.u32   %rd42, %r54;\n"
    "  and.b64    %rd43, %rd42, 1020;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r16;\n"
    "    cvta.shared.u64   %rd44, %tmp; }\n"
    "  add.s64   %rd38, %rd44, %rd43;\n"
    "  mov.u32   %r51, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd38; atom.shared.add.u32 %r50, [sa], %r51; }\n"
    "$L__BB5_12:\n"
    "  add.s32   %r9, %r3, 1536;\n"
    "  setp.ge.u32   %p7, %r9, %r11;\n"
    "  @%p7 bra   $L__BB5_14;\n"
    "  cvta.to.global.u64   %rd46, %rd1;\n"
    "  mul.wide.u32   %rd47, %r9, 4;\n"
    "  add.s64   %rd48, %rd46, %rd47;\n"
    "  ld.global.nc.u32   %r58, [%rd48];\n"
    "  shr.u32   %r59, %r58, %r12;\n"
    "  shl.b32   %r60, %r59, 2;\n"
    "  cvt.u64.u32   %rd49, %r60;\n"
    "  and.b64    %rd50, %rd49, 1020;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r16;\n"
    "    cvta.shared.u64   %rd51, %tmp; }\n"
    "  add.s64   %rd45, %rd51, %rd50;\n"
    "  mov.u32   %r57, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd45; atom.shared.add.u32 %r56, [sa], %r57; }\n"
    "$L__BB5_14:\n"
    "  add.s32   %r10, %r3, 1792;\n"
    "  setp.ge.u32   %p8, %r10, %r11;\n"
    "  @%p8 bra   $L__BB5_16;\n"
    "  cvta.to.global.u64   %rd53, %rd1;\n"
    "  mul.wide.u32   %rd54, %r10, 4;\n"
    "  add.s64   %rd55, %rd53, %rd54;\n"
    "  ld.global.nc.u32   %r64, [%rd55];\n"
    "  shr.u32   %r65, %r64, %r12;\n"
    "  shl.b32   %r66, %r65, 2;\n"
    "  cvt.u64.u32   %rd56, %r66;\n"
    "  and.b64    %rd57, %rd56, 1020;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r16;\n"
    "    cvta.shared.u64   %rd58, %tmp; }\n"
    "  add.s64   %rd52, %rd58, %rd57;\n"
    "  mov.u32   %r63, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd52; atom.shared.add.u32 %r62, [sa], %r63; }\n"
    "$L__BB5_16:\n"
    "  cvta.to.global.u64   %rd59, %rd2;\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32   %r71, [%r17];\n"
    "  mul.wide.u32   %rd60, %r14, 256;\n"
    "  cvt.u64.u32   %rd61, %r13;\n"
    "  add.s64   %rd62, %rd60, %rd61;\n"
    "  shl.b64   %rd63, %rd62, 2;\n"
    "  add.s64   %rd64, %rd59, %rd63;\n"
    "  st.global.u32   [%rd64], %r71;\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_rs_scan(\n"
    "  .param .u64 etbe_rs_scan_param_0,\n"
    "  .param .u32 etbe_rs_scan_param_1\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<19>;\n"
    "  .reg .b32   %r<116>;\n"
    "  .reg .b64   %rd<27>;\n"
    "  .shared .align 4 .b8 _ZZ12etbe_rs_scanE5s_tot[1024];\n"
    "  ld.param.u64   %rd10, [etbe_rs_scan_param_0];\n"
    "  ld.param.u32   %r54, [etbe_rs_scan_param_1];\n"
    "  cvta.to.global.u64   %rd1, %rd10;\n"
    "  mov.u32 %r55, %tid.x;\n"
    "  setp.eq.s32   %p1, %r54, 0;\n"
    "  mov.u32   %r104, 0;\n"
    "  mov.u32   %r103, %r104;\n"
    "  @%p1 bra   $L__BB6_7;\n"
    "  cvt.u64.u32   %rd2, %r55;\n"
    "  and.b32    %r102, %r54, 3;\n"
    "  add.s32   %r60, %r54, -1;\n"
    "  setp.lt.u32   %p2, %r60, 3;\n"
    "  mov.u32   %r99, 0;\n"
    "  mov.u32   %r103, %r99;\n"
    "  @%p2 bra   $L__BB6_4;\n"
    "  sub.s32   %r97, %r54, %r102;\n"
    "  mov.u32   %r99, 0;\n"
    "$L__BB6_3:\n"
    "  mul.wide.u32   %rd11, %r99, 256;\n"
    "  add.s64   %rd12, %rd11, %rd2;\n"
    "  shl.b64   %rd13, %rd12, 2;\n"
    "  add.s64   %rd14, %rd1, %rd13;\n"
    "  ld.global.u32   %r63, [%rd14];\n"
    "  st.global.u32   [%rd14], %r103;\n"
    "  add.s32   %r64, %r63, %r103;\n"
    "  ld.global.u32   %r65, [%rd14+1024];\n"
    "  st.global.u32   [%rd14+1024], %r64;\n"
    "  add.s32   %r66, %r65, %r64;\n"
    "  ld.global.u32   %r67, [%rd14+2048];\n"
    "  st.global.u32   [%rd14+2048], %r66;\n"
    "  add.s32   %r68, %r67, %r66;\n"
    "  ld.global.u32   %r69, [%rd14+3072];\n"
    "  st.global.u32   [%rd14+3072], %r68;\n"
    "  add.s32   %r103, %r69, %r68;\n"
    "  add.s32   %r99, %r99, 4;\n"
    "  add.s32   %r97, %r97, -4;\n"
    "  setp.ne.s32   %p3, %r97, 0;\n"
    "  @%p3 bra   $L__BB6_3;\n"
    "$L__BB6_4:\n"
    "  setp.eq.s32   %p4, %r102, 0;\n"
    "  @%p4 bra   $L__BB6_7;\n"
    "  mul.wide.u32   %rd15, %r99, 256;\n"
    "  add.s64   %rd16, %rd15, %rd2;\n"
    "  shl.b64   %rd17, %rd16, 2;\n"
    "  add.s64   %rd25, %rd1, %rd17;\n"
    "$L__BB6_6:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.u32   %r70, [%rd25];\n"
    "  st.global.u32   [%rd25], %r103;\n"
    "  add.s32   %r103, %r70, %r103;\n"
    "  add.s64   %rd25, %rd25, 1024;\n"
    "  add.s32   %r102, %r102, -1;\n"
    "  setp.ne.s32   %p5, %r102, 0;\n"
    "  @%p5 bra   $L__BB6_6;\n"
    "$L__BB6_7:\n"
    "  shl.b32   %r72, %r55, 2;\n"
    "  mov.u32   %r73, _ZZ12etbe_rs_scanE5s_tot;\n"
    "  add.s32   %r19, %r73, %r72;\n"
    "  st.shared.u32   [%r19], %r103;\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32   %r20, [%r19];\n"
    "  setp.eq.s32   %p6, %r55, 0;\n"
    "  @%p6 bra   $L__BB6_9;\n"
    "  ld.shared.u32   %r104, [%r19+-4];\n"
    "$L__BB6_9:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r23, %r104, %r20;\n"
    "  mov.u32   %r106, 0;\n"
    "  st.shared.u32   [%r19], %r23;\n"
    "  bar.sync 0;\n"
    "  setp.lt.u32   %p7, %r55, 2;\n"
    "  mov.u32   %r105, %r106;\n"
    "  @%p7 bra   $L__BB6_11;\n"
    "  ld.shared.u32   %r105, [%r19+-8];\n"
    "$L__BB6_11:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r26, %r105, %r23;\n"
    "  st.shared.u32   [%r19], %r26;\n"
    "  bar.sync 0;\n"
    "  setp.lt.u32   %p8, %r55, 4;\n"
    "  @%p8 bra   $L__BB6_13;\n"
    "  ld.shared.u32   %r106, [%r19+-16];\n"
    "$L__BB6_13:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r29, %r106, %r26;\n"
    "  mov.u32   %r108, 0;\n"
    "  st.shared.u32   [%r19], %r29;\n"
    "  bar.sync 0;\n"
    "  setp.lt.u32   %p9, %r55, 8;\n"
    "  mov.u32   %r107, %r108;\n"
    "  @%p9 bra   $L__BB6_15;\n"
    "  ld.shared.u32   %r107, [%r19+-32];\n"
    "$L__BB6_15:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r32, %r107, %r29;\n"
    "  st.shared.u32   [%r19], %r32;\n"
    "  bar.sync 0;\n"
    "  setp.lt.u32   %p10, %r55, 16;\n"
    "  @%p10 bra   $L__BB6_17;\n"
    "  ld.shared.u32   %r108, [%r19+-64];\n"
    "$L__BB6_17:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r35, %r108, %r32;\n"
    "  mov.u32   %r110, 0;\n"
    "  st.shared.u32   [%r19], %r35;\n"
    "  bar.sync 0;\n"
    "  setp.lt.u32   %p11, %r55, 32;\n"
    "  mov.u32   %r109, %r110;\n"
    "  @%p11 bra   $L__BB6_19;\n"
    "  ld.shared.u32   %r109, [%r19+-128];\n"
    "$L__BB6_19:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r38, %r109, %r35;\n"
    "  st.shared.u32   [%r19], %r38;\n"
    "  bar.sync 0;\n"
    "  setp.lt.u32   %p12, %r55, 64;\n"
    "  @%p12 bra   $L__BB6_21;\n"
    "  ld.shared.u32   %r110, [%r19+-256];\n"
    "$L__BB6_21:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r41, %r110, %r38;\n"
    "  mov.u32   %r111, 0;\n"
    "  st.shared.u32   [%r19], %r41;\n"
    "  bar.sync 0;\n"
    "  setp.lt.u32   %p13, %r55, 128;\n"
    "  @%p13 bra   $L__BB6_23;\n"
    "  ld.shared.u32   %r111, [%r19+-512];\n"
    "$L__BB6_23:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r81, %r111, %r41;\n"
    "  st.shared.u32   [%r19], %r81;\n"
    "  bar.sync 0;\n"
    "  sub.s32   %r44, %r81, %r103;\n"
    "  @%p1 bra   $L__BB6_30;\n"
    "  cvt.u64.u32   %rd6, %r55;\n"
    "  and.b32    %r115, %r54, 3;\n"
    "  add.s32   %r83, %r54, -1;\n"
    "  setp.lt.u32   %p15, %r83, 3;\n"
    "  mov.u32   %r114, 0;\n"
    "  @%p15 bra   $L__BB6_27;\n"
    "  sub.s32   %r113, %r54, %r115;\n"
    "  mov.u32   %r114, 0;\n"
    "$L__BB6_26:\n"
    "  mul.wide.u32   %rd18, %r114, 256;\n"
    "  add.s64   %rd19, %rd18, %rd6;\n"
    "  shl.b64   %rd20, %rd19, 2;\n"
    "  add.s64   %rd21, %rd1, %rd20;\n"
    "  ld.global.u32   %r85, [%rd21];\n"
    "  add.s32   %r86, %r44, %r85;\n"
    "  st.global.u32   [%rd21], %r86;\n"
    "  ld.global.u32   %r87, [%rd21+1024];\n"
    "  add.s32   %r88, %r44, %r87;\n"
    "  st.global.u32   [%rd21+1024], %r88;\n"
    "  ld.global.u32   %r89, [%rd21+2048];\n"
    "  add.s32   %r90, %r44, %r89;\n"
    "  st.global.u32   [%rd21+2048], %r90;\n"
    "  ld.global.u32   %r91, [%rd21+3072];\n"
    "  add.s32   %r92, %r44, %r91;\n"
    "  st.global.u32   [%rd21+3072], %r92;\n"
    "  add.s32   %r114, %r114, 4;\n"
    "  add.s32   %r113, %r113, -4;\n"
    "  setp.ne.s32   %p16, %r113, 0;\n"
    "  @%p16 bra   $L__BB6_26;\n"
    "$L__BB6_27:\n"
    "  setp.eq.s32   %p17, %r115, 0;\n"
    "  @%p17 bra   $L__BB6_30;\n"
    "  mul.wide.u32   %rd22, %r114, 256;\n"
    "  add.s64   %rd23, %rd22, %rd6;\n"
    "  shl.b64   %rd24, %rd23, 2;\n"
    "  add.s64   %rd26, %rd1, %rd24;\n"
    "$L__BB6_29:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.u32   %r93, [%rd26];\n"
    "  add.s32   %r94, %r44, %r93;\n"
    "  st.global.u32   [%rd26], %r94;\n"
    "  add.s64   %rd26, %rd26, 1024;\n"
    "  add.s32   %r115, %r115, -1;\n"
    "  setp.ne.s32   %p18, %r115, 0;\n"
    "  @%p18 bra   $L__BB6_29;\n"
    "$L__BB6_30:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_rs_scatter(\n"
    "  .param .u64 etbe_rs_scatter_param_0,\n"
    "  .param .u64 etbe_rs_scatter_param_1,\n"
    "  .param .u64 etbe_rs_scatter_param_2,\n"
    "  .param .u64 etbe_rs_scatter_param_3,\n"
    "  .param .u64 etbe_rs_scatter_param_4,\n"
    "  .param .u32 etbe_rs_scatter_param_5,\n"
    "  .param .u32 etbe_rs_scatter_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<7>;\n"
    "  .reg .b32   %r<70>;\n"
    "  .reg .b64   %rd<28>;\n"
    "  .shared .align 4 .b8 _ZZ15etbe_rs_scatterE6s_base[1024];\n"
    "  .shared .align 4 .b8 _ZZ15etbe_rs_scatterE4s_wh[8192];\n"
    "  ld.param.u64   %rd5, [etbe_rs_scatter_param_0];\n"
    "  ld.param.u64   %rd6, [etbe_rs_scatter_param_1];\n"
    "  ld.param.u64   %rd7, [etbe_rs_scatter_param_2];\n"
    "  ld.param.u64   %rd8, [etbe_rs_scatter_param_3];\n"
    "  ld.param.u64   %rd9, [etbe_rs_scatter_param_4];\n"
    "  ld.param.u32   %r16, [etbe_rs_scatter_param_5];\n"
    "  ld.param.u32   %r17, [etbe_rs_scatter_param_6];\n"
    "  cvta.to.global.u64   %rd1, %rd8;\n"
    "  cvta.to.global.u64   %rd2, %rd7;\n"
    "  mov.u32 %r18, %tid.x;\n"
    "  and.b32    %r1, %r18, 31;\n"
    "  mov.u32 %r19, %ctaid.x;\n"
    "  mul.wide.u32   %rd10, %r19, 256;\n"
    "  cvt.u64.u32   %rd11, %r18;\n"
    "  add.s64   %rd12, %rd10, %rd11;\n"
    "  cvta.to.global.u64   %rd13, %rd9;\n"
    "  shl.b64   %rd14, %rd12, 2;\n"
    "  add.s64   %rd15, %rd13, %rd14;\n"
    "  ld.global.nc.u32   %r21, [%rd15];\n"
    "  shl.b32   %r22, %r18, 2;\n"
    "  mov.u32   %r23, _ZZ15etbe_rs_scatterE6s_base;\n"
    "  add.s32   %r2, %r23, %r22;\n"
    "  mov.u32   %r20, 0;\n"
    "  st.shared.u32   [%r2], %r21;\n"
    "  bar.sync 0;\n"
    "  shl.b32   %r24, %r19, 11;\n"
    "  mov.u32   %r25, -1;\n"
    "  shl.b32   %r26, %r25, %r1;\n"
    "  not.b32   %r3, %r26;\n"
    "  shl.b32   %r27, %r18, 3;\n"
    "  and.b32    %r4, %r27, -256;\n"
    "  mov.u32   %r28, _ZZ15etbe_rs_scatterE4s_wh;\n"
    "  add.s32   %r5, %r28, %r22;\n"
    "  add.s32   %r67, %r18, %r24;\n"
    "  cvta.to.global.u64   %rd17, %rd5;\n"
    "  cvta.to.global.u64   %rd20, %rd6;\n"
    "  mov.u32   %r68, %r20;\n"
    "$L__BB7_1:\n"
    "  st.shared.u32   [%r5], %r20;\n"
    "  st.shared.u32   [%r5+1024], %r20;\n"
    "  st.shared.u32   [%r5+2048], %r20;\n"
    "  st.shared.u32   [%r5+3072], %r20;\n"
    "  st.shared.u32   [%r5+4096], %r20;\n"
    "  st.shared.u32   [%r5+5120], %r20;\n"
    "  st.shared.u32   [%r5+6144], %r20;\n"
    "  st.shared.u32   [%r5+7168], %r20;\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p1, %r67, %r16;\n"
    "  mov.u64   %rd27, 0;\n"
    "  mov.u32   %r69, %r20;\n"
    "  @%p1 bra   $L__BB7_3;\n"
    "  mul.wide.u32   %rd18, %r67, 4;\n"
    "  add.s64   %rd19, %rd17, %rd18;\n"
    "  ld.global.nc.u32   %r69, [%rd19];\n"
    "  mul.wide.u32   %rd21, %r67, 8;\n"
    "  add.s64   %rd22, %rd20, %rd21;\n"
    "  ld.global.nc.u64   %rd27, [%rd22];\n"
    "$L__BB7_3:\n"
    "  shr.u32   %r35, %r69, %r17;\n"
    "  and.b32    %r36, %r35, 255;\n"
    "  setp.lt.u32   %p3, %r67, %r16;\n"
    "  selp.b32   %r31, %r36, 256, %p3;\n"
    "  mov.u32   %r32, -1;\n"
    "  match.any.sync.b32 %r30, %r31, %r32;\n"
    "  and.b32    %r34, %r30, %r3;\n"
    "  popc.b32 %r33, %r34;\n"
    "  add.s32   %r37, %r31, %r4;\n"
    "  shl.b32   %r38, %r37, 2;\n"
    "  add.s32   %r13, %r28, %r38;\n"
    "  @%p1 bra   $L__BB7_6;\n"
    "  brev.b32 %r40, %r30;\n"
    "  bfind.u32 %r42, %r40;\n"
    "  mov.u32   %r44, 31;\n"
    "  sub.s32   %r45, %r44, %r42;\n"
    "  setp.ne.s32   %p4, %r45, %r1;\n"
    "  @%p4 bra   $L__BB7_6;\n"
    "  popc.b32 %r46, %r30;\n"
    "  st.shared.u32   [%r13], %r46;\n"
    "$L__BB7_6:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32   %r48, [%r2];\n"
    "  ld.shared.u32   %r49, [%r5];\n"
    "  st.shared.u32   [%r5], %r48;\n"
    "  add.s32   %r50, %r49, %r48;\n"
    "  ld.shared.u32   %r51, [%r5+1024];\n"
    "  st.shared.u32   [%r5+1024], %r50;\n"
    "  add.s32   %r52, %r51, %r50;\n"
    "  ld.shared.u32   %r53, [%r5+2048];\n"
    "  st.shared.u32   [%r5+2048], %r52;\n"
    "  add.s32   %r54, %r53, %r52;\n"
    "  ld.shared.u32   %r55, [%r5+3072];\n"
    "  st.shared.u32   [%r5+3072], %r54;\n"
    "  add.s32   %r56, %r55, %r54;\n"
    "  ld.shared.u32   %r57, [%r5+4096];\n"
    "  st.shared.u32   [%r5+4096], %r56;\n"
    "  add.s32   %r58, %r57, %r56;\n"
    "  ld.shared.u32   %r59, [%r5+5120];\n"
    "  st.shared.u32   [%r5+5120], %r58;\n"
    "  add.s32   %r60, %r59, %r58;\n"
    "  ld.shared.u32   %r61, [%r5+6144];\n"
    "  st.shared.u32   [%r5+6144], %r60;\n"
    "  add.s32   %r62, %r61, %r60;\n"
    "  ld.shared.u32   %r63, [%r5+7168];\n"
    "  st.shared.u32   [%r5+7168], %r62;\n"
    "  add.s32   %r64, %r63, %r62;\n"
    "  st.shared.u32   [%r2], %r64;\n"
    "  bar.sync 0;\n"
    "  @%p1 bra   $L__BB7_8;\n"
    "  ld.shared.u32   %r65, [%r13];\n"
    "  add.s32   %r66, %r65, %r33;\n"
    "  mul.wide.u32   %rd23, %r66, 4;\n"
    "  add.s64   %rd24, %rd2, %rd23;\n"
    "  st.global.u32   [%rd24], %r69;\n"
    "  mul.wide.u32   %rd25, %r66, 8;\n"
    "  add.s64   %rd26, %rd1, %rd25;\n"
    "  st.global.u64   [%rd26], %rd27;\n"
    "$L__BB7_8:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r67, %r67, 256;\n"
    "  add.s32   %r68, %r68, 1;\n"
    "  setp.ne.s32   %p6, %r68, 8;\n"
    "  @%p6 bra   $L__BB7_1;\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_bwd_find_runs(\n"
    "  .param .u64 etbe_bwd_find_runs_param_0,\n"
    "  .param .u64 etbe_bwd_find_runs_param_1,\n"
    "  .param .u64 etbe_bwd_find_runs_param_2,\n"
    "  .param .u64 etbe_bwd_find_runs_param_3,\n"
    "  .param .u32 etbe_bwd_find_runs_param_4,\n"
    "  .param .u32 etbe_bwd_find_runs_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<17>;\n"
    "  .reg .b32   %r<29>;\n"
    "  .reg .b64   %rd<20>;\n"
    "  .shared .align 4 .u32 _ZZ18etbe_bwd_find_runsE5s_cnt;\n"
    "  .shared .align 4 .u32 _ZZ18etbe_bwd_find_runsE6s_base;\n"
    "  ld.param.u64   %rd2, [etbe_bwd_find_runs_param_0];\n"
    "  ld.param.u64   %rd3, [etbe_bwd_find_runs_param_1];\n"
    "  ld.param.u64   %rd4, [etbe_bwd_find_runs_param_2];\n"
    "  ld.param.u64   %rd5, [etbe_bwd_find_runs_param_3];\n"
    "  ld.param.u32   %r8, [etbe_bwd_find_runs_param_4];\n"
    "  ld.param.u32   %r9, [etbe_bwd_find_runs_param_5];\n"
    "  mov.u32 %r10, %tid.x;\n"
    "  setp.ne.s32   %p2, %r10, 0;\n"
    "  @%p2 bra   $L__BB8_2;\n"
    "  mov.u32   %r11, 0;\n"
    "  st.shared.u32   [_ZZ18etbe_bwd_find_runsE5s_cnt], %r11;\n"
    "$L__BB8_2:\n"
    "  bar.sync 0;\n"
    "  mov.u32 %r12, %ctaid.x;\n"
    "  shl.b32   %r15, %r12, 8;\n"
    "  add.s32   %r2, %r15, %r10;\n"
    "  setp.ge.u32   %p4, %r2, %r8;\n"
    "  mov.u32   %r28, 0;\n"
    "  mov.pred   %p16, 0;\n"
    "  mov.u32   %r27, %r28;\n"
    "  @%p4 bra   $L__BB8_7;\n"
    "  cvta.to.global.u64   %rd6, %rd2;\n"
    "  mul.wide.u32   %rd7, %r2, 4;\n"
    "  add.s64   %rd8, %rd6, %rd7;\n"
    "  ld.global.nc.u32   %r27, [%rd8];\n"
    "  setp.ge.u32   %p6, %r27, %r9;\n"
    "  @%p6 bra   $L__BB8_7;\n"
    "  setp.eq.s32   %p7, %r2, 0;\n"
    "  @%p7 bra   $L__BB8_6;\n"
    "  add.s32   %r18, %r2, -1;\n"
    "  mul.wide.u32   %rd10, %r18, 4;\n"
    "  add.s64   %rd11, %rd6, %rd10;\n"
    "  ld.global.nc.u32   %r19, [%rd11];\n"
    "  setp.eq.s32   %p9, %r27, %r19;\n"
    "  @%p9 bra   $L__BB8_7;\n"
    "$L__BB8_6:\n"
    "  mov.u32   %r22, _ZZ18etbe_bwd_find_runsE5s_cnt;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r22;\n"
    "    cvta.shared.u64   %rd12, %tmp; }\n"
    "  mov.u32   %r21, 1;\n"
    "  { .reg .u64 sa; cvta.to.shared.u64 sa, %rd12; atom.shared.add.u32 %r28, [sa], %r21; }\n"
    "  mov.pred   %p16, -1;\n"
    "$L__BB8_7:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32   %r7, [_ZZ18etbe_bwd_find_runsE5s_cnt];\n"
    "  setp.eq.s32   %p11, %r7, 0;\n"
    "  or.pred    %p13, %p2, %p11;\n"
    "  @%p13 bra   $L__BB8_9;\n"
    "  atom.global.add.u32 %r23, [%rd5], %r7;\n"
    "  st.shared.u32   [_ZZ18etbe_bwd_find_runsE6s_base], %r23;\n"
    "$L__BB8_9:\n"
    "  bar.sync 0;\n"
    "  not.pred   %p14, %p16;\n"
    "  @%p14 bra   $L__BB8_12;\n"
    "  ld.shared.u32   %r25, [_ZZ18etbe_bwd_find_runsE6s_base];\n"
    "  add.s32   %r26, %r25, %r28;\n"
    "  cvt.u64.u32   %rd1, %r26;\n"
    "  cvta.to.global.u64   %rd14, %rd3;\n"
    "  mul.wide.u32   %rd15, %r26, 4;\n"
    "  add.s64   %rd16, %rd14, %rd15;\n"
    "  st.global.u32   [%rd16], %r2;\n"
    "  setp.eq.s64   %p15, %rd4, 0;\n"
    "  @%p15 bra   $L__BB8_12;\n"
    "  cvta.to.global.u64   %rd17, %rd4;\n"
    "  shl.b64   %rd18, %rd1, 2;\n"
    "  add.s64   %rd19, %rd17, %rd18;\n"
    "  st.global.u32   [%rd19], %r27;\n"
    "$L__BB8_12:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_bwd_update_bf16_warp(\n"
    "  .param .u64 etbe_bwd_update_bf16_warp_param_0,\n"
    "  .param .u64 etbe_bwd_update_bf16_warp_param_1,\n"
    "  .param .u64 etbe_bwd_update_bf16_warp_param_2,\n"
    "  .param .u64 etbe_bwd_update_bf16_warp_param_3,\n"
    "  .param .u64 etbe_bwd_update_bf16_warp_param_4,\n"
    "  .param .u64 etbe_bwd_update_bf16_warp_param_5,\n"
    "  .param .u64 etbe_bwd_update_bf16_warp_param_6,\n"
    "  .param .u32 etbe_bwd_update_bf16_warp_param_7,\n"
    "  .param .u32 etbe_bwd_update_bf16_warp_param_8,\n"
    "  .param .u32 etbe_bwd_update_bf16_warp_param_9,\n"
    "  .param .f32 etbe_bwd_update_bf16_warp_param_10,\n"
    "  .param .f32 etbe_bwd_update_bf16_warp_param_11,\n"
    "  .param .f32 etbe_bwd_update_bf16_warp_param_12,\n"
    "  .param .u32 etbe_bwd_update_bf16_warp_param_13\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    ".minnctapersm 4\n"
    "{\n"
    "  .reg .pred   %p<15>;\n"
    "  .reg .f32   %f<266>;\n"
    "  .reg .b32   %r<131>;\n"
    "  .reg .b64   %rd<40>;\n"
    "  ld.param.u64   %rd8, [etbe_bwd_update_bf16_warp_param_1];\n"
    "  ld.param.u64   %rd12, [etbe_bwd_update_bf16_warp_param_2];\n"
    "  ld.param.u64   %rd9, [etbe_bwd_update_bf16_warp_param_3];\n"
    "  ld.param.u64   %rd10, [etbe_bwd_update_bf16_warp_param_4];\n"
    "  ld.param.u64   %rd13, [etbe_bwd_update_bf16_warp_param_5];\n"
    "  ld.param.u32   %r17, [etbe_bwd_update_bf16_warp_param_7];\n"
    "  ld.param.u32   %r18, [etbe_bwd_update_bf16_warp_param_8];\n"
    "  ld.param.f32   %f59, [etbe_bwd_update_bf16_warp_param_10];\n"
    "  ld.param.f32   %f60, [etbe_bwd_update_bf16_warp_param_11];\n"
    "  ld.param.f32   %f61, [etbe_bwd_update_bf16_warp_param_12];\n"
    "  ld.param.u32   %r20, [etbe_bwd_update_bf16_warp_param_13];\n"
    "  cvta.to.global.u64   %rd1, %rd12;\n"
    "  cvta.to.global.u64   %rd14, %rd13;\n"
    "  ld.global.nc.u32   %r1, [%rd14];\n"
    "  mov.u32 %r21, %tid.x;\n"
    "  and.b32    %r25, %r21, 31;\n"
    "  mov.u32   %r26, 1;\n"
    "  shl.b32   %r27, %r26, %r20;\n"
    "  add.s32   %r28, %r27, -1;\n"
    "  mov.u32   %r29, -1;\n"
    "  and.b32    %r2, %r25, %r28;\n"
    "  sub.s32   %r30, %r25, %r2;\n"
    "  shl.b32   %r31, %r29, %r27;\n"
    "  not.b32   %r32, %r31;\n"
    "  setp.eq.s32   %p1, %r20, 5;\n"
    "  selp.b32   %r33, -1, %r32, %p1;\n"
    "  shl.b32   %r3, %r33, %r30;\n"
    "  shl.b32   %r34, %r27, 8;\n"
    "  mov.u32   %r35, 8192;\n"
    "  sub.s32   %r36, %r35, %r34;\n"
    "  or.b32    %r4, %r36, 31;\n"
    "  mov.u32 %r22, %ctaid.x;\n"
    "  shl.b32   %r37, %r22, 7;\n"
    "  mov.u32 %r23, %tid.x;\n"
    "  add.s32   %r38, %r37, %r23;\n"
    "  shr.u32   %r129, %r38, %r20;\n"
    "  mov.u32 %r24, %nctaid.x;\n"
    "  mul.wide.u32   %rd2, %r18, 2;\n"
    "  shl.b32   %r39, %r2, 4;\n"
    "  cvt.u64.u32   %rd3, %r39;\n"
    "  setp.ge.u32   %p2, %r129, %r1;\n"
    "  @%p2 bra   $L__BB9_23;\n"
    "  cvt.rn.f32.u32   %f1, %r18;\n"
    "  shl.b32   %r40, %r24, 7;\n"
    "  shr.u32   %r7, %r40, %r20;\n"
    "  cvta.to.global.u64   %rd15, %rd10;\n"
    "  cvta.to.global.u64   %rd23, %rd9;\n"
    "  cvta.to.global.u64   %rd34, %rd8;\n"
    "$L__BB9_2:\n"
    "  mul.wide.u32   %rd16, %r129, 4;\n"
    "  add.s64   %rd17, %rd15, %rd16;\n"
    "  ld.global.nc.u32   %r130, [%rd17];\n"
    "  mul.wide.u32   %rd18, %r130, 4;\n"
    "  add.s64   %rd19, %rd1, %rd18;\n"
    "  ld.global.nc.u32   %r41, [%rd19];\n"
    "  cvt.u64.u32   %rd4, %r41;\n"
    "  setp.ge.u32   %p3, %r130, %r17;\n"
    "  mov.f32   %f243, 0f00000000;\n"
    "  mov.f32   %f244, %f243;\n"
    "  mov.f32   %f245, %f243;\n"
    "  mov.f32   %f246, %f243;\n"
    "  mov.f32   %f247, %f243;\n"
    "  mov.f32   %f248, %f243;\n"
    "  mov.f32   %f249, %f243;\n"
    "  mov.f32   %f250, %f243;\n"
    "  @%p3 bra   $L__BB9_6;\n"
    "  mov.f32   %f250, 0f00000000;\n"
    "  mov.f32   %f249, %f250;\n"
    "  mov.f32   %f248, %f250;\n"
    "  mov.f32   %f247, %f250;\n"
    "  mov.f32   %f246, %f250;\n"
    "  mov.f32   %f245, %f250;\n"
    "  mov.f32   %f244, %f250;\n"
    "  mov.f32   %f243, %f250;\n"
    "$L__BB9_4:\n"
    "  cvt.u64.u32   %rd5, %r130;\n"
    "  mul.wide.u32   %rd20, %r130, 4;\n"
    "  add.s64   %rd21, %rd1, %rd20;\n"
    "  ld.global.nc.u32   %r42, [%rd21];\n"
    "  cvt.u32.u64   %r43, %rd4;\n"
    "  setp.ne.s32   %p4, %r42, %r43;\n"
    "  @%p4 bra   $L__BB9_6;\n"
    "  ld.param.u64   %rd39, [etbe_bwd_update_bf16_warp_param_6];\n"
    "  cvt.u32.u64   %r57, %rd5;\n"
    "  shl.b64   %rd24, %rd5, 3;\n"
    "  add.s64   %rd25, %rd23, %rd24;\n"
    "  ld.global.nc.u64   %rd26, [%rd25];\n"
    "  shr.u64   %rd27, %rd26, 32;\n"
    "  cvt.u32.u64   %r44, %rd27;\n"
    "  mov.b32 %f78, %r44;\n"
    "  and.b64    %rd28, %rd26, 4294967295;\n"
    "  mul.lo.s64   %rd29, %rd28, %rd2;\n"
    "  add.s64   %rd30, %rd29, %rd3;\n"
    "  add.s64   %rd22, %rd39, %rd30;\n"
    "  ld.global.nc.v4.u32 {%r45, %r46, %r47, %r48}, [%rd22];\n"
    "  shl.b32   %r49, %r45, 16;\n"
    "  mov.b32 %f79, %r49;\n"
    "  fma.rn.f32 %f243, %f79, %f78, %f243;\n"
    "  and.b32    %r50, %r45, -65536;\n"
    "  mov.b32 %f84, %r50;\n"
    "  fma.rn.f32 %f244, %f84, %f78, %f244;\n"
    "  shl.b32   %r51, %r46, 16;\n"
    "  mov.b32 %f89, %r51;\n"
    "  fma.rn.f32 %f245, %f89, %f78, %f245;\n"
    "  and.b32    %r52, %r46, -65536;\n"
    "  mov.b32 %f94, %r52;\n"
    "  fma.rn.f32 %f246, %f94, %f78, %f246;\n"
    "  shl.b32   %r53, %r47, 16;\n"
    "  mov.b32 %f99, %r53;\n"
    "  fma.rn.f32 %f247, %f99, %f78, %f247;\n"
    "  and.b32    %r54, %r47, -65536;\n"
    "  mov.b32 %f104, %r54;\n"
    "  fma.rn.f32 %f248, %f104, %f78, %f248;\n"
    "  shl.b32   %r55, %r48, 16;\n"
    "  mov.b32 %f109, %r55;\n"
    "  fma.rn.f32 %f249, %f109, %f78, %f249;\n"
    "  and.b32    %r56, %r48, -65536;\n"
    "  mov.b32 %f114, %r56;\n"
    "  fma.rn.f32 %f250, %f114, %f78, %f250;\n"
    "  add.s32   %r130, %r57, 1;\n"
    "  setp.lt.u32   %p5, %r130, %r17;\n"
    "  @%p5 bra   $L__BB9_4;\n"
    "$L__BB9_6:\n"
    "  ld.param.u64   %rd38, [etbe_bwd_update_bf16_warp_param_0];\n"
    "  mul.lo.s64   %rd32, %rd2, %rd4;\n"
    "  add.s64   %rd33, %rd32, %rd3;\n"
    "  add.s64   %rd31, %rd38, %rd33;\n"
    "  ld.global.nc.v4.u32 {%r58, %r59, %r60, %r61}, [%rd31];\n"
    "  setp.eq.f32   %p6, %f61, 0f00000000;\n"
    "  @%p6 bra   $L__BB9_8;\n"
    "  shl.b32   %r62, %r58, 16;\n"
    "  mov.b32 %f119, %r62;\n"
    "  fma.rn.f32 %f243, %f61, %f119, %f243;\n"
    "  and.b32    %r63, %r58, -65536;\n"
    "  mov.b32 %f124, %r63;\n"
    "  fma.rn.f32 %f244, %f61, %f124, %f244;\n"
    "  shl.b32   %r64, %r59, 16;\n"
    "  mov.b32 %f129, %r64;\n"
    "  fma.rn.f32 %f245, %f61, %f129, %f245;\n"
    "  and.b32    %r65, %r59, -65536;\n"
    "  mov.b32 %f134, %r65;\n"
    "  fma.rn.f32 %f246, %f61, %f134, %f246;\n"
    "  shl.b32   %r66, %r60, 16;\n"
    "  mov.b32 %f139, %r66;\n"
    "  fma.rn.f32 %f247, %f61, %f139, %f247;\n"
    "  and.b32    %r67, %r60, -65536;\n"
    "  mov.b32 %f144, %r67;\n"
    "  fma.rn.f32 %f248, %f61, %f144, %f248;\n"
    "  shl.b32   %r68, %r61, 16;\n"
    "  mov.b32 %f149, %r68;\n"
    "  fma.rn.f32 %f249, %f61, %f149, %f249;\n"
    "  and.b32    %r69, %r61, -65536;\n"
    "  mov.b32 %f154, %r69;\n"
    "  fma.rn.f32 %f250, %f61, %f154, %f250;\n"
    "$L__BB9_8:\n"
    "  ld.param.u32   %r128, [etbe_bwd_update_bf16_warp_param_9];\n"
    "  neg.f32   %f265, %f59;\n"
    "  setp.ne.s32   %p7, %r128, 0;\n"
    "  @%p7 bra   $L__BB9_22;\n"
    "  setp.lt.u32   %p8, %r20, 5;\n"
    "  mul.f32   %f159, %f244, %f244;\n"
    "  fma.rn.f32   %f160, %f243, %f243, %f159;\n"
    "  fma.rn.f32   %f161, %f245, %f245, %f160;\n"
    "  fma.rn.f32   %f162, %f246, %f246, %f161;\n"
    "  fma.rn.f32   %f163, %f247, %f247, %f162;\n"
    "  fma.rn.f32   %f164, %f248, %f248, %f163;\n"
    "  fma.rn.f32   %f165, %f249, %f249, %f164;\n"
    "  fma.rn.f32   %f260, %f250, %f250, %f165;\n"
    "  @%p8 bra   $L__BB9_11;\n"
    "  mov.b32 %r70, %f260;\n"
    "  mov.u32   %r73, 16;\n"
    "  shfl.sync.bfly.b32 %r71, %r70, %r73, %r4, %r3;\n"
    "  mov.b32 %f167, %r71;\n"
    "  add.f32   %f260, %f260, %f167;\n"
    "$L__BB9_11:\n"
    "  setp.lt.u32   %p9, %r20, 4;\n"
    "  @%p9 bra   $L__BB9_13;\n"
    "  mov.b32 %r77, %f260;\n"
    "  mov.u32   %r80, 8;\n"
    "  shfl.sync.bfly.b32 %r78, %r77, %r80, %r4, %r3;\n"
    "  mov.b32 %f169, %r78;\n"
    "  add.f32   %f260, %f260, %f169;\n"
    "$L__BB9_13:\n"
    "  setp.lt.u32   %p10, %r20, 3;\n"
    "  @%p10 bra   $L__BB9_15;\n"
    "  mov.b32 %r84, %f260;\n"
    "  mov.u32   %r87, 4;\n"
    "  shfl.sync.bfly.b32 %r85, %r84, %r87, %r4, %r3;\n"
    "  mov.b32 %f171, %r85;\n"
    "  add.f32   %f260, %f260, %f171;\n"
    "$L__BB9_15:\n"
    "  setp.lt.u32   %p11, %r20, 2;\n"
    "  @%p11 bra   $L__BB9_17;\n"
    "  mov.b32 %r91, %f260;\n"
    "  mov.u32   %r94, 2;\n"
    "  shfl.sync.bfly.b32 %r92, %r91, %r94, %r4, %r3;\n"
    "  mov.b32 %f173, %r92;\n"
    "  add.f32   %f260, %f260, %f173;\n"
    "$L__BB9_17:\n"
    "  setp.eq.s32   %p12, %r20, 0;\n"
    "  @%p12 bra   $L__BB9_19;\n"
    "  mov.b32 %r98, %f260;\n"
    "  mov.u32   %r101, 1;\n"
    "  shfl.sync.bfly.b32 %r99, %r98, %r101, %r4, %r3;\n"
    "  mov.b32 %f175, %r99;\n"
    "  add.f32   %f260, %f260, %f175;\n"
    "$L__BB9_19:\n"
    "  neg.f32   %f264, %f59;\n"
    "  setp.ne.s32   %p13, %r2, 0;\n"
    "  @%p13 bra   $L__BB9_21;\n"
    "  div.rn.f32 %f176, %f260, %f1;\n"
    "  shl.b64   %rd35, %rd4, 2;\n"
    "  add.s64   %rd36, %rd34, %rd35;\n"
    "  ld.global.f32   %f184, [%rd36];\n"
    "  add.f32   %f180, %f176, %f184;\n"
    "  st.global.f32   [%rd36], %f180;\n"
    "  sqrt.rn.f32 %f179, %f180;\n"
    "  add.f32   %f183, %f179, %f60;\n"
    "  div.rn.f32 %f181, %f59, %f183;\n"
    "  neg.f32   %f264, %f181;\n"
    "$L__BB9_21:\n"
    "  mov.b32 %r105, %f264;\n"
    "  mov.u32   %r108, 0;\n"
    "  shfl.sync.idx.b32 %r106, %r105, %r108, %r4, %r3;\n"
    "  mov.b32 %f265, %r106;\n"
    "$L__BB9_22:\n"
    "  shl.b32   %r112, %r58, 16;\n"
    "  mov.b32 %f187, %r112;\n"
    "  fma.rn.f32 %f188, %f265, %f243, %f187;\n"
    "  and.b32    %r113, %r58, -65536;\n"
    "  mov.b32 %f192, %r113;\n"
    "  fma.rn.f32 %f193, %f265, %f244, %f192;\n"
    "  cvt.rn.bf16x2.f32 %r114, %f193, %f188;\n"
    "  shl.b32   %r115, %r59, 16;\n"
    "  mov.b32 %f199, %r115;\n"
    "  fma.rn.f32 %f200, %f265, %f245, %f199;\n"
    "  and.b32    %r116, %r59, -65536;\n"
    "  mov.b32 %f204, %r116;\n"
    "  fma.rn.f32 %f205, %f265, %f246, %f204;\n"
    "  cvt.rn.bf16x2.f32 %r117, %f205, %f200;\n"
    "  shl.b32   %r118, %r60, 16;\n"
    "  mov.b32 %f211, %r118;\n"
    "  fma.rn.f32 %f212, %f265, %f247, %f211;\n"
    "  and.b32    %r119, %r60, -65536;\n"
    "  mov.b32 %f216, %r119;\n"
    "  fma.rn.f32 %f217, %f265, %f248, %f216;\n"
    "  cvt.rn.bf16x2.f32 %r120, %f217, %f212;\n"
    "  shl.b32   %r121, %r61, 16;\n"
    "  mov.b32 %f223, %r121;\n"
    "  fma.rn.f32 %f224, %f265, %f249, %f223;\n"
    "  and.b32    %r122, %r61, -65536;\n"
    "  mov.b32 %f228, %r122;\n"
    "  fma.rn.f32 %f229, %f265, %f250, %f228;\n"
    "  cvt.rn.bf16x2.f32 %r123, %f229, %f224;\n"
    "  st.global.v4.u32 [%rd31], {%r114, %r117, %r120, %r123};\n"
    "  add.s32   %r129, %r129, %r7;\n"
    "  setp.lt.u32   %p14, %r129, %r1;\n"
    "  @%p14 bra   $L__BB9_2;\n"
    "$L__BB9_23:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_bwd_update_f32_warp(\n"
    "  .param .u64 etbe_bwd_update_f32_warp_param_0,\n"
    "  .param .u64 etbe_bwd_update_f32_warp_param_1,\n"
    "  .param .u64 etbe_bwd_update_f32_warp_param_2,\n"
    "  .param .u64 etbe_bwd_update_f32_warp_param_3,\n"
    "  .param .u64 etbe_bwd_update_f32_warp_param_4,\n"
    "  .param .u64 etbe_bwd_update_f32_warp_param_5,\n"
    "  .param .u64 etbe_bwd_update_f32_warp_param_6,\n"
    "  .param .u32 etbe_bwd_update_f32_warp_param_7,\n"
    "  .param .u32 etbe_bwd_update_f32_warp_param_8,\n"
    "  .param .u32 etbe_bwd_update_f32_warp_param_9,\n"
    "  .param .f32 etbe_bwd_update_f32_warp_param_10,\n"
    "  .param .f32 etbe_bwd_update_f32_warp_param_11,\n"
    "  .param .f32 etbe_bwd_update_f32_warp_param_12,\n"
    "  .param .u32 etbe_bwd_update_f32_warp_param_13\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<15>;\n"
    "  .reg .f32   %f<158>;\n"
    "  .reg .b32   %r<86>;\n"
    "  .reg .b64   %rd<38>;\n"
    "  ld.param.u64   %rd8, [etbe_bwd_update_f32_warp_param_0];\n"
    "  ld.param.u64   %rd9, [etbe_bwd_update_f32_warp_param_1];\n"
    "  ld.param.u64   %rd13, [etbe_bwd_update_f32_warp_param_2];\n"
    "  ld.param.u64   %rd10, [etbe_bwd_update_f32_warp_param_3];\n"
    "  ld.param.u64   %rd11, [etbe_bwd_update_f32_warp_param_4];\n"
    "  ld.param.u64   %rd14, [etbe_bwd_update_f32_warp_param_5];\n"
    "  ld.param.u64   %rd12, [etbe_bwd_update_f32_warp_param_6];\n"
    "  ld.param.u32   %r13, [etbe_bwd_update_f32_warp_param_7];\n"
    "  ld.param.u32   %r14, [etbe_bwd_update_f32_warp_param_8];\n"
    "  ld.param.u32   %r15, [etbe_bwd_update_f32_warp_param_9];\n"
    "  ld.param.f32   %f43, [etbe_bwd_update_f32_warp_param_10];\n"
    "  ld.param.f32   %f44, [etbe_bwd_update_f32_warp_param_11];\n"
    "  ld.param.f32   %f45, [etbe_bwd_update_f32_warp_param_12];\n"
    "  ld.param.u32   %r16, [etbe_bwd_update_f32_warp_param_13];\n"
    "  cvta.to.global.u64   %rd1, %rd13;\n"
    "  cvta.to.global.u64   %rd15, %rd14;\n"
    "  ld.global.nc.u32   %r1, [%rd15];\n"
    "  mov.u32 %r17, %tid.x;\n"
    "  and.b32    %r21, %r17, 31;\n"
    "  mov.u32   %r22, 1;\n"
    "  shl.b32   %r23, %r22, %r16;\n"
    "  add.s32   %r24, %r23, -1;\n"
    "  mov.u32   %r25, -1;\n"
    "  and.b32    %r2, %r21, %r24;\n"
    "  sub.s32   %r26, %r21, %r2;\n"
    "  shl.b32   %r27, %r25, %r23;\n"
    "  not.b32   %r28, %r27;\n"
    "  setp.eq.s32   %p1, %r16, 5;\n"
    "  selp.b32   %r29, -1, %r28, %p1;\n"
    "  shl.b32   %r3, %r29, %r26;\n"
    "  shl.b32   %r30, %r23, 8;\n"
    "  mov.u32   %r31, 8192;\n"
    "  sub.s32   %r32, %r31, %r30;\n"
    "  or.b32    %r4, %r32, 31;\n"
    "  mov.u32 %r18, %ctaid.x;\n"
    "  shl.b32   %r33, %r18, 7;\n"
    "  mov.u32 %r19, %tid.x;\n"
    "  add.s32   %r34, %r33, %r19;\n"
    "  shr.u32   %r84, %r34, %r16;\n"
    "  mov.u32 %r20, %nctaid.x;\n"
    "  mul.wide.u32   %rd2, %r14, 4;\n"
    "  shl.b32   %r35, %r2, 4;\n"
    "  cvt.u64.u32   %rd3, %r35;\n"
    "  setp.ge.u32   %p2, %r84, %r1;\n"
    "  @%p2 bra   $L__BB10_23;\n"
    "  cvt.rn.f32.u32   %f1, %r14;\n"
    "  shl.b32   %r36, %r20, 7;\n"
    "  shr.u32   %r7, %r36, %r16;\n"
    "  cvta.to.global.u64   %rd4, %rd10;\n"
    "  cvta.to.global.u64   %rd16, %rd11;\n"
    "  cvta.to.global.u64   %rd34, %rd9;\n"
    "$L__BB10_2:\n"
    "  mul.wide.u32   %rd17, %r84, 4;\n"
    "  add.s64   %rd18, %rd16, %rd17;\n"
    "  ld.global.nc.u32   %r85, [%rd18];\n"
    "  mul.wide.u32   %rd19, %r85, 4;\n"
    "  add.s64   %rd20, %rd1, %rd19;\n"
    "  ld.global.nc.u32   %r37, [%rd20];\n"
    "  cvt.u64.u32   %rd5, %r37;\n"
    "  setp.ge.u32   %p3, %r85, %r13;\n"
    "  mov.f32   %f143, 0f00000000;\n"
    "  mov.f32   %f144, %f143;\n"
    "  mov.f32   %f145, %f143;\n"
    "  mov.f32   %f146, %f143;\n"
    "  @%p3 bra   $L__BB10_6;\n"
    "  mov.f32   %f146, 0f00000000;\n"
    "  mov.f32   %f145, %f146;\n"
    "  mov.f32   %f144, %f146;\n"
    "  mov.f32   %f143, %f146;\n"
    "$L__BB10_4:\n"
    "  cvt.u64.u32   %rd6, %r85;\n"
    "  mul.wide.u32   %rd21, %r85, 4;\n"
    "  add.s64   %rd22, %rd1, %rd21;\n"
    "  ld.global.nc.u32   %r38, [%rd22];\n"
    "  cvt.u32.u64   %r39, %rd5;\n"
    "  setp.ne.s32   %p4, %r38, %r39;\n"
    "  @%p4 bra   $L__BB10_6;\n"
    "  cvt.u32.u64   %r41, %rd6;\n"
    "  shl.b64   %rd24, %rd6, 3;\n"
    "  add.s64   %rd25, %rd4, %rd24;\n"
    "  ld.global.nc.u64   %rd26, [%rd25];\n"
    "  shr.u64   %rd27, %rd26, 32;\n"
    "  cvt.u32.u64   %r40, %rd27;\n"
    "  mov.b32 %f54, %r40;\n"
    "  and.b64    %rd28, %rd26, 4294967295;\n"
    "  mul.lo.s64   %rd29, %rd28, %rd2;\n"
    "  add.s64   %rd30, %rd29, %rd3;\n"
    "  add.s64   %rd23, %rd12, %rd30;\n"
    "  ld.global.nc.v4.f32 {%f55, %f56, %f57, %f58}, [%rd23];\n"
    "  fma.rn.f32 %f143, %f55, %f54, %f143;\n"
    "  fma.rn.f32 %f144, %f56, %f54, %f144;\n"
    "  fma.rn.f32 %f145, %f57, %f54, %f145;\n"
    "  fma.rn.f32 %f146, %f58, %f54, %f146;\n"
    "  add.s32   %r85, %r41, 1;\n"
    "  setp.lt.u32   %p5, %r85, %r13;\n"
    "  @%p5 bra   $L__BB10_4;\n"
    "$L__BB10_6:\n"
    "  mul.lo.s64   %rd32, %rd2, %rd5;\n"
    "  add.s64   %rd33, %rd32, %rd3;\n"
    "  add.s64   %rd31, %rd8, %rd33;\n"
    "  ld.global.nc.v4.f32 {%f75, %f76, %f77, %f78}, [%rd31];\n"
    "  setp.eq.f32   %p6, %f45, 0f00000000;\n"
    "  @%p6 bra   $L__BB10_8;\n"
    "  fma.rn.f32 %f143, %f45, %f75, %f143;\n"
    "  fma.rn.f32 %f144, %f45, %f76, %f144;\n"
    "  fma.rn.f32 %f145, %f45, %f77, %f145;\n"
    "  fma.rn.f32 %f146, %f45, %f78, %f146;\n"
    "$L__BB10_8:\n"
    "  neg.f32   %f157, %f43;\n"
    "  setp.ne.s32   %p7, %r15, 0;\n"
    "  @%p7 bra   $L__BB10_22;\n"
    "  setp.lt.u32   %p8, %r16, 5;\n"
    "  mul.f32   %f95, %f144, %f144;\n"
    "  fma.rn.f32   %f96, %f143, %f143, %f95;\n"
    "  fma.rn.f32   %f97, %f145, %f145, %f96;\n"
    "  fma.rn.f32   %f152, %f146, %f146, %f97;\n"
    "  @%p8 bra   $L__BB10_11;\n"
    "  mov.b32 %r42, %f152;\n"
    "  mov.u32   %r45, 16;\n"
    "  shfl.sync.bfly.b32 %r43, %r42, %r45, %r4, %r3;\n"
    "  mov.b32 %f99, %r43;\n"
    "  add.f32   %f152, %f152, %f99;\n"
    "$L__BB10_11:\n"
    "  setp.lt.u32   %p9, %r16, 4;\n"
    "  @%p9 bra   $L__BB10_13;\n"
    "  mov.b32 %r49, %f152;\n"
    "  mov.u32   %r52, 8;\n"
    "  shfl.sync.bfly.b32 %r50, %r49, %r52, %r4, %r3;\n"
    "  mov.b32 %f101, %r50;\n"
    "  add.f32   %f152, %f152, %f101;\n"
    "$L__BB10_13:\n"
    "  setp.lt.u32   %p10, %r16, 3;\n"
    "  @%p10 bra   $L__BB10_15;\n"
    "  mov.b32 %r56, %f152;\n"
    "  mov.u32   %r59, 4;\n"
    "  shfl.sync.bfly.b32 %r57, %r56, %r59, %r4, %r3;\n"
    "  mov.b32 %f103, %r57;\n"
    "  add.f32   %f152, %f152, %f103;\n"
    "$L__BB10_15:\n"
    "  setp.lt.u32   %p11, %r16, 2;\n"
    "  @%p11 bra   $L__BB10_17;\n"
    "  mov.b32 %r63, %f152;\n"
    "  mov.u32   %r66, 2;\n"
    "  shfl.sync.bfly.b32 %r64, %r63, %r66, %r4, %r3;\n"
    "  mov.b32 %f105, %r64;\n"
    "  add.f32   %f152, %f152, %f105;\n"
    "$L__BB10_17:\n"
    "  setp.eq.s32   %p12, %r16, 0;\n"
    "  @%p12 bra   $L__BB10_19;\n"
    "  mov.b32 %r70, %f152;\n"
    "  mov.u32   %r73, 1;\n"
    "  shfl.sync.bfly.b32 %r71, %r70, %r73, %r4, %r3;\n"
    "  mov.b32 %f107, %r71;\n"
    "  add.f32   %f152, %f152, %f107;\n"
    "$L__BB10_19:\n"
    "  neg.f32   %f156, %f43;\n"
    "  setp.ne.s32   %p13, %r2, 0;\n"
    "  @%p13 bra   $L__BB10_21;\n"
    "  div.rn.f32 %f108, %f152, %f1;\n"
    "  shl.b64   %rd35, %rd5, 2;\n"
    "  add.s64   %rd36, %rd34, %rd35;\n"
    "  ld.global.f32   %f116, [%rd36];\n"
    "  add.f32   %f112, %f108, %f116;\n"
    "  st.global.f32   [%rd36], %f112;\n"
    "  sqrt.rn.f32 %f111, %f112;\n"
    "  add.f32   %f115, %f111, %f44;\n"
    "  div.rn.f32 %f113, %f43, %f115;\n"
    "  neg.f32   %f156, %f113;\n"
    "$L__BB10_21:\n"
    "  mov.b32 %r77, %f156;\n"
    "  mov.u32   %r80, 0;\n"
    "  shfl.sync.idx.b32 %r78, %r77, %r80, %r4, %r3;\n"
    "  mov.b32 %f157, %r78;\n"
    "$L__BB10_22:\n"
    "  fma.rn.f32 %f119, %f157, %f143, %f75;\n"
    "  fma.rn.f32 %f123, %f157, %f144, %f76;\n"
    "  fma.rn.f32 %f127, %f157, %f145, %f77;\n"
    "  fma.rn.f32 %f131, %f157, %f146, %f78;\n"
    "  st.global.v4.f32 [%rd31], {%f119, %f123, %f127, %f131};\n"
    "  add.s32   %r84, %r84, %r7;\n"
    "  setp.lt.u32   %p14, %r84, %r1;\n"
    "  @%p14 bra   $L__BB10_2;\n"
    "$L__BB10_23:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_unpack_var_bf16(\n"
    "  .param .u64 etbe_unpack_var_bf16_param_0,\n"
    "  .param .u64 etbe_unpack_var_bf16_param_1,\n"
    "  .param .align 8 .b8 etbe_unpack_var_bf16_param_2[256],\n"
    "  .param .u32 etbe_unpack_var_bf16_param_3,\n"
    "  .param .u32 etbe_unpack_var_bf16_param_4,\n"
    "  .param .u32 etbe_unpack_var_bf16_param_5,\n"
    "  .param .u32 etbe_unpack_var_bf16_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<5>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .b32   %r<24>;\n"
    "  .reg .b64   %rd<45>;\n"
    "  ld.param.u64   %rd5, [etbe_unpack_var_bf16_param_0];\n"
    "  ld.param.u64   %rd6, [etbe_unpack_var_bf16_param_1];\n"
    "  mov.b64   %rd7, etbe_unpack_var_bf16_param_2;\n"
    "  ld.param.u32   %r9, [etbe_unpack_var_bf16_param_3];\n"
    "  ld.param.u32   %r4, [etbe_unpack_var_bf16_param_4];\n"
    "  ld.param.u32   %r5, [etbe_unpack_var_bf16_param_5];\n"
    "  ld.param.u32   %r6, [etbe_unpack_var_bf16_param_6];\n"
    "  mov.u32 %r7, %ctaid.z;\n"
    "  mov.u32 %r8, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r8, %r9;\n"
    "  @%p1 bra   $L__BB11_6;\n"
    "  mul.wide.u32   %rd9, %r7, 4;\n"
    "  add.s64   %rd10, %rd7, %rd9;\n"
    "  ld.param.u32   %r3, [%rd10+64];\n"
    "  mul.wide.u32   %rd11, %r7, 8;\n"
    "  add.s64   %rd12, %rd7, %rd11;\n"
    "  ld.param.u64   %rd1, [%rd12+128];\n"
    "  ld.param.u32   %r12, [%rd10];\n"
    "  cvt.u64.u32   %rd2, %r4;\n"
    "  mul.wide.u32   %rd3, %r12, %r4;\n"
    "  mov.u32 %r10, %ctaid.x;\n"
    "  mul.wide.u32   %rd13, %r10, 256;\n"
    "  mov.u32 %r11, %tid.x;\n"
    "  cvt.u64.u32   %rd14, %r11;\n"
    "  add.s64   %rd4, %rd13, %rd14;\n"
    "  and.b32    %r13, %r4, 7;\n"
    "  setp.eq.s32   %p2, %r13, 0;\n"
    "  @%p2 bra   $L__BB11_4;\n"
    "  setp.ge.u64   %p3, %rd4, %rd3;\n"
    "  @%p3 bra   $L__BB11_6;\n"
    "  cvt.u64.u32   %rd15, %r8;\n"
    "  mul.lo.s64   %rd16, %rd3, %rd15;\n"
    "  add.s64   %rd17, %rd16, %rd1;\n"
    "  add.s64   %rd18, %rd17, %rd4;\n"
    "  mul.wide.u32   %rd19, %r8, %r5;\n"
    "  add.s32   %r14, %r3, %r6;\n"
    "  cvt.u64.u32   %rd20, %r14;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  mul.lo.s64   %rd22, %rd21, %rd2;\n"
    "  add.s64   %rd23, %rd4, %rd22;\n"
    "  cvta.to.global.u64   %rd24, %rd5;\n"
    "  shl.b64   %rd25, %rd18, 1;\n"
    "  add.s64   %rd26, %rd24, %rd25;\n"
    "  ld.global.u16   %rs1, [%rd26];\n"
    "  cvta.to.global.u64   %rd27, %rd6;\n"
    "  shl.b64   %rd28, %rd23, 1;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  st.global.u16   [%rd29], %rs1;\n"
    "  bra.uni   $L__BB11_6;\n"
    "$L__BB11_4:\n"
    "  shr.u64   %rd30, %rd3, 3;\n"
    "  setp.ge.u64   %p4, %rd4, %rd30;\n"
    "  @%p4 bra   $L__BB11_6;\n"
    "  shl.b64   %rd33, %rd4, 3;\n"
    "  cvt.u64.u32   %rd34, %r8;\n"
    "  mul.lo.s64   %rd35, %rd3, %rd34;\n"
    "  add.s64   %rd36, %rd35, %rd1;\n"
    "  add.s64   %rd37, %rd36, %rd33;\n"
    "  mul.wide.u32   %rd38, %r8, %r5;\n"
    "  add.s32   %r23, %r3, %r6;\n"
    "  cvt.u64.u32   %rd39, %r23;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  mul.lo.s64   %rd41, %rd40, %rd2;\n"
    "  add.s64   %rd42, %rd33, %rd41;\n"
    "  shl.b64   %rd43, %rd37, 1;\n"
    "  add.s64   %rd31, %rd5, %rd43;\n"
    "  ld.global.nc.v4.u32 {%r15, %r16, %r17, %r18}, [%rd31];\n"
    "  shl.b64   %rd44, %rd42, 1;\n"
    "  add.s64   %rd32, %rd6, %rd44;\n"
    "  st.global.v4.u32 [%rd32], {%r15, %r16, %r17, %r18};\n"
    "$L__BB11_6:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_unpack_var_f32(\n"
    "  .param .u64 etbe_unpack_var_f32_param_0,\n"
    "  .param .u64 etbe_unpack_var_f32_param_1,\n"
    "  .param .align 8 .b8 etbe_unpack_var_f32_param_2[256],\n"
    "  .param .u32 etbe_unpack_var_f32_param_3,\n"
    "  .param .u32 etbe_unpack_var_f32_param_4,\n"
    "  .param .u32 etbe_unpack_var_f32_param_5,\n"
    "  .param .u32 etbe_unpack_var_f32_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .f32   %f<2>;\n"
    "  .reg .b32   %r<14>;\n"
    "  .reg .b64   %rd<30>;\n"
    "  ld.param.u64   %rd5, [etbe_unpack_var_f32_param_0];\n"
    "  ld.param.u64   %rd6, [etbe_unpack_var_f32_param_1];\n"
    "  mov.b64   %rd7, etbe_unpack_var_f32_param_2;\n"
    "  ld.param.u32   %r9, [etbe_unpack_var_f32_param_3];\n"
    "  ld.param.u32   %r4, [etbe_unpack_var_f32_param_4];\n"
    "  ld.param.u32   %r5, [etbe_unpack_var_f32_param_5];\n"
    "  ld.param.u32   %r6, [etbe_unpack_var_f32_param_6];\n"
    "  mov.u32 %r7, %ctaid.z;\n"
    "  mov.u32 %r8, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r8, %r9;\n"
    "  @%p1 bra   $L__BB12_3;\n"
    "  mul.wide.u32   %rd9, %r7, 4;\n"
    "  add.s64   %rd10, %rd7, %rd9;\n"
    "  ld.param.u32   %r3, [%rd10+64];\n"
    "  mul.wide.u32   %rd11, %r7, 8;\n"
    "  add.s64   %rd12, %rd7, %rd11;\n"
    "  ld.param.u64   %rd1, [%rd12+128];\n"
    "  ld.param.u32   %r12, [%rd10];\n"
    "  cvt.u64.u32   %rd2, %r4;\n"
    "  mul.wide.u32   %rd3, %r12, %r4;\n"
    "  mov.u32 %r10, %ctaid.x;\n"
    "  mul.wide.u32   %rd13, %r10, 256;\n"
    "  mov.u32 %r11, %tid.x;\n"
    "  cvt.u64.u32   %rd14, %r11;\n"
    "  add.s64   %rd4, %rd13, %rd14;\n"
    "  setp.ge.u64   %p2, %rd4, %rd3;\n"
    "  @%p2 bra   $L__BB12_3;\n"
    "  cvt.u64.u32   %rd15, %r8;\n"
    "  mul.lo.s64   %rd16, %rd3, %rd15;\n"
    "  add.s64   %rd17, %rd16, %rd1;\n"
    "  add.s64   %rd18, %rd17, %rd4;\n"
    "  mul.wide.u32   %rd19, %r8, %r5;\n"
    "  add.s32   %r13, %r3, %r6;\n"
    "  cvt.u64.u32   %rd20, %r13;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  mul.lo.s64   %rd22, %rd21, %rd2;\n"
    "  add.s64   %rd23, %rd4, %rd22;\n"
    "  cvta.to.global.u64   %rd24, %rd5;\n"
    "  shl.b64   %rd25, %rd18, 2;\n"
    "  add.s64   %rd26, %rd24, %rd25;\n"
    "  ld.global.nc.f32   %f1, [%rd26];\n"
    "  cvta.to.global.u64   %rd27, %rd6;\n"
    "  shl.b64   %rd28, %rd23, 2;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  st.global.f32   [%rd29], %f1;\n"
    "$L__BB12_3:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_pack_var_bf16(\n"
    "  .param .u64 etbe_pack_var_bf16_param_0,\n"
    "  .param .u64 etbe_pack_var_bf16_param_1,\n"
    "  .param .align 8 .b8 etbe_pack_var_bf16_param_2[256],\n"
    "  .param .u32 etbe_pack_var_bf16_param_3,\n"
    "  .param .u32 etbe_pack_var_bf16_param_4,\n"
    "  .param .u32 etbe_pack_var_bf16_param_5,\n"
    "  .param .u32 etbe_pack_var_bf16_param_6,\n"
    "  .param .f32 etbe_pack_var_bf16_param_7\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<5>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<20>;\n"
    "  .reg .b32   %r<38>;\n"
    "  .reg .b64   %rd<45>;\n"
    "  ld.param.u64   %rd5, [etbe_pack_var_bf16_param_0];\n"
    "  ld.param.u64   %rd6, [etbe_pack_var_bf16_param_1];\n"
    "  mov.b64   %rd7, etbe_pack_var_bf16_param_2;\n"
    "  ld.param.u32   %r9, [etbe_pack_var_bf16_param_3];\n"
    "  ld.param.u32   %r4, [etbe_pack_var_bf16_param_4];\n"
    "  ld.param.u32   %r5, [etbe_pack_var_bf16_param_5];\n"
    "  ld.param.u32   %r6, [etbe_pack_var_bf16_param_6];\n"
    "  ld.param.f32   %f1, [etbe_pack_var_bf16_param_7];\n"
    "  mov.u32 %r7, %ctaid.z;\n"
    "  mov.u32 %r8, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r8, %r9;\n"
    "  @%p1 bra   $L__BB13_6;\n"
    "  mul.wide.u32   %rd9, %r7, 4;\n"
    "  add.s64   %rd10, %rd7, %rd9;\n"
    "  ld.param.u32   %r3, [%rd10+64];\n"
    "  mul.wide.u32   %rd11, %r7, 8;\n"
    "  add.s64   %rd12, %rd7, %rd11;\n"
    "  ld.param.u64   %rd1, [%rd12+128];\n"
    "  ld.param.u32   %r12, [%rd10];\n"
    "  cvt.u64.u32   %rd2, %r4;\n"
    "  mul.wide.u32   %rd3, %r12, %r4;\n"
    "  mov.u32 %r10, %ctaid.x;\n"
    "  mul.wide.u32   %rd13, %r10, 256;\n"
    "  mov.u32 %r11, %tid.x;\n"
    "  cvt.u64.u32   %rd14, %r11;\n"
    "  add.s64   %rd4, %rd13, %rd14;\n"
    "  and.b32    %r13, %r4, 7;\n"
    "  setp.eq.s32   %p2, %r13, 0;\n"
    "  @%p2 bra   $L__BB13_4;\n"
    "  setp.ge.u64   %p3, %rd4, %rd3;\n"
    "  @%p3 bra   $L__BB13_6;\n"
    "  cvt.u64.u32   %rd15, %r8;\n"
    "  mul.wide.u32   %rd16, %r8, %r5;\n"
    "  add.s32   %r15, %r3, %r6;\n"
    "  cvt.u64.u32   %rd17, %r15;\n"
    "  add.s64   %rd18, %rd16, %rd17;\n"
    "  mul.lo.s64   %rd19, %rd18, %rd2;\n"
    "  add.s64   %rd20, %rd4, %rd19;\n"
    "  mul.lo.s64   %rd21, %rd3, %rd15;\n"
    "  add.s64   %rd22, %rd21, %rd1;\n"
    "  add.s64   %rd23, %rd22, %rd4;\n"
    "  cvta.to.global.u64   %rd24, %rd5;\n"
    "  shl.b64   %rd25, %rd20, 1;\n"
    "  add.s64   %rd26, %rd24, %rd25;\n"
    "  ld.global.u16   %r16, [%rd26];\n"
    "  shl.b32   %r14, %r16, 16;\n"
    "  mov.b32 %f2, %r14;\n"
    "  mul.f32   %f3, %f2, %f1;\n"
    "  cvt.rn.bf16.f32 %rs1, %f3;\n"
    "  cvta.to.global.u64   %rd27, %rd6;\n"
    "  shl.b64   %rd28, %rd23, 1;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  st.global.u16   [%rd29], %rs1;\n"
    "  bra.uni   $L__BB13_6;\n"
    "$L__BB13_4:\n"
    "  shr.u64   %rd30, %rd3, 3;\n"
    "  setp.ge.u64   %p4, %rd4, %rd30;\n"
    "  @%p4 bra   $L__BB13_6;\n"
    "  shl.b64   %rd33, %rd4, 3;\n"
    "  cvt.u64.u32   %rd34, %r8;\n"
    "  mul.wide.u32   %rd35, %r8, %r5;\n"
    "  add.s32   %r37, %r3, %r6;\n"
    "  cvt.u64.u32   %rd36, %r37;\n"
    "  add.s64   %rd37, %rd35, %rd36;\n"
    "  mul.lo.s64   %rd38, %rd37, %rd2;\n"
    "  add.s64   %rd39, %rd33, %rd38;\n"
    "  mul.lo.s64   %rd40, %rd3, %rd34;\n"
    "  add.s64   %rd41, %rd40, %rd1;\n"
    "  add.s64   %rd42, %rd41, %rd33;\n"
    "  shl.b64   %rd43, %rd39, 1;\n"
    "  add.s64   %rd31, %rd5, %rd43;\n"
    "  ld.global.nc.v4.u32 {%r17, %r18, %r19, %r20}, [%rd31];\n"
    "  shl.b64   %rd44, %rd42, 1;\n"
    "  add.s64   %rd32, %rd6, %rd44;\n"
    "  shl.b32   %r21, %r17, 16;\n"
    "  mov.b32 %f4, %r21;\n"
    "  mul.f32   %f7, %f4, %f1;\n"
    "  and.b32    %r22, %r17, -65536;\n"
    "  mov.b32 %f5, %r22;\n"
    "  mul.f32   %f6, %f5, %f1;\n"
    "  cvt.rn.bf16x2.f32 %r23, %f6, %f7;\n"
    "  shl.b32   %r24, %r18, 16;\n"
    "  mov.b32 %f8, %r24;\n"
    "  mul.f32   %f11, %f8, %f1;\n"
    "  and.b32    %r25, %r18, -65536;\n"
    "  mov.b32 %f9, %r25;\n"
    "  mul.f32   %f10, %f9, %f1;\n"
    "  cvt.rn.bf16x2.f32 %r26, %f10, %f11;\n"
    "  shl.b32   %r27, %r19, 16;\n"
    "  mov.b32 %f12, %r27;\n"
    "  mul.f32   %f15, %f12, %f1;\n"
    "  and.b32    %r28, %r19, -65536;\n"
    "  mov.b32 %f13, %r28;\n"
    "  mul.f32   %f14, %f13, %f1;\n"
    "  cvt.rn.bf16x2.f32 %r29, %f14, %f15;\n"
    "  shl.b32   %r30, %r20, 16;\n"
    "  mov.b32 %f16, %r30;\n"
    "  mul.f32   %f19, %f16, %f1;\n"
    "  and.b32    %r31, %r20, -65536;\n"
    "  mov.b32 %f17, %r31;\n"
    "  mul.f32   %f18, %f17, %f1;\n"
    "  cvt.rn.bf16x2.f32 %r32, %f18, %f19;\n"
    "  st.global.v4.u32 [%rd32], {%r23, %r26, %r29, %r32};\n"
    "$L__BB13_6:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_pack_var_f32(\n"
    "  .param .u64 etbe_pack_var_f32_param_0,\n"
    "  .param .u64 etbe_pack_var_f32_param_1,\n"
    "  .param .align 8 .b8 etbe_pack_var_f32_param_2[256],\n"
    "  .param .u32 etbe_pack_var_f32_param_3,\n"
    "  .param .u32 etbe_pack_var_f32_param_4,\n"
    "  .param .u32 etbe_pack_var_f32_param_5,\n"
    "  .param .u32 etbe_pack_var_f32_param_6,\n"
    "  .param .f32 etbe_pack_var_f32_param_7\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .f32   %f<4>;\n"
    "  .reg .b32   %r<14>;\n"
    "  .reg .b64   %rd<30>;\n"
    "  ld.param.u64   %rd5, [etbe_pack_var_f32_param_0];\n"
    "  ld.param.u64   %rd6, [etbe_pack_var_f32_param_1];\n"
    "  mov.b64   %rd7, etbe_pack_var_f32_param_2;\n"
    "  ld.param.u32   %r9, [etbe_pack_var_f32_param_3];\n"
    "  ld.param.u32   %r4, [etbe_pack_var_f32_param_4];\n"
    "  ld.param.u32   %r5, [etbe_pack_var_f32_param_5];\n"
    "  ld.param.u32   %r6, [etbe_pack_var_f32_param_6];\n"
    "  ld.param.f32   %f1, [etbe_pack_var_f32_param_7];\n"
    "  mov.u32 %r7, %ctaid.z;\n"
    "  mov.u32 %r8, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r8, %r9;\n"
    "  @%p1 bra   $L__BB14_3;\n"
    "  mul.wide.u32   %rd9, %r7, 4;\n"
    "  add.s64   %rd10, %rd7, %rd9;\n"
    "  ld.param.u32   %r3, [%rd10+64];\n"
    "  mul.wide.u32   %rd11, %r7, 8;\n"
    "  add.s64   %rd12, %rd7, %rd11;\n"
    "  ld.param.u64   %rd1, [%rd12+128];\n"
    "  ld.param.u32   %r12, [%rd10];\n"
    "  cvt.u64.u32   %rd2, %r4;\n"
    "  mul.wide.u32   %rd3, %r12, %r4;\n"
    "  mov.u32 %r10, %ctaid.x;\n"
    "  mul.wide.u32   %rd13, %r10, 256;\n"
    "  mov.u32 %r11, %tid.x;\n"
    "  cvt.u64.u32   %rd14, %r11;\n"
    "  add.s64   %rd4, %rd13, %rd14;\n"
    "  setp.ge.u64   %p2, %rd4, %rd3;\n"
    "  @%p2 bra   $L__BB14_3;\n"
    "  cvt.u64.u32   %rd15, %r8;\n"
    "  mul.wide.u32   %rd16, %r8, %r5;\n"
    "  add.s32   %r13, %r3, %r6;\n"
    "  cvt.u64.u32   %rd17, %r13;\n"
    "  add.s64   %rd18, %rd16, %rd17;\n"
    "  mul.lo.s64   %rd19, %rd18, %rd2;\n"
    "  add.s64   %rd20, %rd4, %rd19;\n"
    "  mul.lo.s64   %rd21, %rd3, %rd15;\n"
    "  add.s64   %rd22, %rd21, %rd1;\n"
    "  add.s64   %rd23, %rd22, %rd4;\n"
    "  cvta.to.global.u64   %rd24, %rd5;\n"
    "  shl.b64   %rd25, %rd20, 2;\n"
    "  add.s64   %rd26, %rd24, %rd25;\n"
    "  ld.global.nc.f32   %f2, [%rd26];\n"
    "  mul.f32   %f3, %f2, %f1;\n"
    "  cvta.to.global.u64   %rd27, %rd6;\n"
    "  shl.b64   %rd28, %rd23, 2;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  st.global.f32   [%rd29], %f3;\n"
    "$L__BB14_3:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_scale_inplace_f32(\n"
    "  .param .u64 etbe_scale_inplace_f32_param_0,\n"
    "  .param .u64 etbe_scale_inplace_f32_param_1,\n"
    "  .param .f32 etbe_scale_inplace_f32_param_2\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .f32   %f<4>;\n"
    "  .reg .b32   %r<5>;\n"
    "  .reg .b64   %rd<13>;\n"
    "  ld.param.u64   %rd6, [etbe_scale_inplace_f32_param_0];\n"
    "  ld.param.u64   %rd7, [etbe_scale_inplace_f32_param_1];\n"
    "  ld.param.f32   %f1, [etbe_scale_inplace_f32_param_2];\n"
    "  mov.u32 %r2, %ctaid.x;\n"
    "  mul.wide.u32   %rd8, %r2, 256;\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  cvt.u64.u32   %rd9, %r3;\n"
    "  add.s64   %rd12, %rd8, %rd9;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  setp.ge.u64   %p1, %rd12, %rd7;\n"
    "  @%p1 bra   $L__BB15_3;\n"
    "  cvta.to.global.u64   %rd2, %rd6;\n"
    "  mul.wide.u32   %rd3, %r4, 256;\n"
    "$L__BB15_2:\n"
    "  shl.b64   %rd10, %rd12, 2;\n"
    "  add.s64   %rd11, %rd2, %rd10;\n"
    "  ld.global.f32   %f2, [%rd11];\n"
    "  mul.f32   %f3, %f2, %f1;\n"
    "  st.global.f32   [%rd11], %f3;\n"
    "  add.s64   %rd12, %rd12, %rd3;\n"
    "  setp.lt.u64   %p2, %rd12, %rd7;\n"
    "  @%p2 bra   $L__BB15_2;\n"
    "$L__BB15_3:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_scale_inplace_bf16(\n"
    "  .param .u64 etbe_scale_inplace_bf16_param_0,\n"
    "  .param .u64 etbe_scale_inplace_bf16_param_1,\n"
    "  .param .f32 etbe_scale_inplace_bf16_param_2\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<4>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<20>;\n"
    "  .reg .b32   %r<27>;\n"
    "  .reg .b64   %rd<19>;\n"
    "  ld.param.u64   %rd7, [etbe_scale_inplace_bf16_param_0];\n"
    "  ld.param.u64   %rd8, [etbe_scale_inplace_bf16_param_1];\n"
    "  ld.param.f32   %f1, [etbe_scale_inplace_bf16_param_2];\n"
    "  mov.u32 %r2, %ctaid.x;\n"
    "  mul.wide.u32   %rd9, %r2, 256;\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  cvt.u64.u32   %rd10, %r3;\n"
    "  add.s64   %rd1, %rd9, %rd10;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  shr.u64   %rd2, %rd8, 3;\n"
    "  setp.ge.u64   %p1, %rd1, %rd2;\n"
    "  @%p1 bra   $L__BB16_3;\n"
    "  mul.wide.u32   %rd3, %r4, 256;\n"
    "  mov.u64   %rd18, %rd1;\n"
    "$L__BB16_2:\n"
    "  shl.b64   %rd13, %rd18, 4;\n"
    "  add.s64   %rd12, %rd7, %rd13;\n"
    "  ld.global.nc.v4.u32 {%r5, %r6, %r7, %r8}, [%rd12];\n"
    "  shl.b32   %r9, %r5, 16;\n"
    "  mov.b32 %f2, %r9;\n"
    "  mul.f32   %f5, %f2, %f1;\n"
    "  and.b32    %r10, %r5, -65536;\n"
    "  mov.b32 %f3, %r10;\n"
    "  mul.f32   %f4, %f3, %f1;\n"
    "  cvt.rn.bf16x2.f32 %r11, %f4, %f5;\n"
    "  shl.b32   %r12, %r6, 16;\n"
    "  mov.b32 %f6, %r12;\n"
    "  mul.f32   %f9, %f6, %f1;\n"
    "  and.b32    %r13, %r6, -65536;\n"
    "  mov.b32 %f7, %r13;\n"
    "  mul.f32   %f8, %f7, %f1;\n"
    "  cvt.rn.bf16x2.f32 %r14, %f8, %f9;\n"
    "  shl.b32   %r15, %r7, 16;\n"
    "  mov.b32 %f10, %r15;\n"
    "  mul.f32   %f13, %f10, %f1;\n"
    "  and.b32    %r16, %r7, -65536;\n"
    "  mov.b32 %f11, %r16;\n"
    "  mul.f32   %f12, %f11, %f1;\n"
    "  cvt.rn.bf16x2.f32 %r17, %f12, %f13;\n"
    "  shl.b32   %r18, %r8, 16;\n"
    "  mov.b32 %f14, %r18;\n"
    "  mul.f32   %f17, %f14, %f1;\n"
    "  and.b32    %r19, %r8, -65536;\n"
    "  mov.b32 %f15, %r19;\n"
    "  mul.f32   %f16, %f15, %f1;\n"
    "  cvt.rn.bf16x2.f32 %r20, %f16, %f17;\n"
    "  st.global.v4.u32 [%rd12], {%r11, %r14, %r17, %r20};\n"
    "  add.s64   %rd18, %rd18, %rd3;\n"
    "  setp.lt.u64   %p2, %rd18, %rd2;\n"
    "  @%p2 bra   $L__BB16_2;\n"
    "$L__BB16_3:\n"
    "  and.b64    %rd14, %rd8, -8;\n"
    "  add.s64   %rd6, %rd1, %rd14;\n"
    "  setp.ge.u64   %p3, %rd6, %rd8;\n"
    "  @%p3 bra   $L__BB16_5;\n"
    "  cvta.to.global.u64   %rd15, %rd7;\n"
    "  shl.b64   %rd16, %rd6, 1;\n"
    "  add.s64   %rd17, %rd15, %rd16;\n"
    "  ld.global.u16   %r26, [%rd17];\n"
    "  shl.b32   %r25, %r26, 16;\n"
    "  mov.b32 %f18, %r25;\n"
    "  mul.f32   %f19, %f18, %f1;\n"
    "  cvt.rn.bf16.f32 %rs1, %f19;\n"
    "  st.global.u16   [%rd17], %rs1;\n"
    "$L__BB16_5:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_ln_res_fwd_bf16(\n"
    "  .param .u64 etbe_ln_res_fwd_bf16_param_0,\n"
    "  .param .u64 etbe_ln_res_fwd_bf16_param_1,\n"
    "  .param .u64 etbe_ln_res_fwd_bf16_param_2,\n"
    "  .param .u64 etbe_ln_res_fwd_bf16_param_3,\n"
    "  .param .u64 etbe_ln_res_fwd_bf16_param_4,\n"
    "  .param .u64 etbe_ln_res_fwd_bf16_param_5,\n"
    "  .param .u64 etbe_ln_res_fwd_bf16_param_6,\n"
    "  .param .u64 etbe_ln_res_fwd_bf16_param_7,\n"
    "  .param .u32 etbe_ln_res_fwd_bf16_param_8,\n"
    "  .param .u32 etbe_ln_res_fwd_bf16_param_9,\n"
    "  .param .f32 etbe_ln_res_fwd_bf16_param_10\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<20>;\n"
    "  .reg .b16   %rs<13>;\n"
    "  .reg .f32   %f<135>;\n"
    "  .reg .b32   %r<166>;\n"
    "  .reg .b64   %rd<70>;\n"
    "  .shared .align 4 .b8 _ZZ20etbe_ln_res_fwd_bf16E5s_sum[32];\n"
    "  .shared .align 4 .b8 _ZZ20etbe_ln_res_fwd_bf16E4s_sq[32];\n"
    "  ld.param.u64   %rd23, [etbe_ln_res_fwd_bf16_param_0];\n"
    "  ld.param.u64   %rd16, [etbe_ln_res_fwd_bf16_param_1];\n"
    "  ld.param.u64   %rd17, [etbe_ln_res_fwd_bf16_param_2];\n"
    "  ld.param.u64   %rd18, [etbe_ln_res_fwd_bf16_param_3];\n"
    "  ld.param.u64   %rd19, [etbe_ln_res_fwd_bf16_param_4];\n"
    "  ld.param.u64   %rd20, [etbe_ln_res_fwd_bf16_param_5];\n"
    "  ld.param.u64   %rd21, [etbe_ln_res_fwd_bf16_param_6];\n"
    "  ld.param.u64   %rd22, [etbe_ln_res_fwd_bf16_param_7];\n"
    "  ld.param.u32   %r18, [etbe_ln_res_fwd_bf16_param_8];\n"
    "  ld.param.u32   %r16, [etbe_ln_res_fwd_bf16_param_9];\n"
    "  ld.param.f32   %f26, [etbe_ln_res_fwd_bf16_param_10];\n"
    "  cvta.to.global.u64   %rd1, %rd23;\n"
    "  cvta.to.global.u64   %rd2, %rd19;\n"
    "  mov.u32 %r17, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r17, %r18;\n"
    "  @%p1 bra   $L__BB17_28;\n"
    "  mov.u32 %r163, %tid.x;\n"
    "  and.b32    %r3, %r163, 31;\n"
    "  cvt.u64.u32   %rd3, %r17;\n"
    "  mul.wide.u32   %rd4, %r17, %r16;\n"
    "  setp.ge.u32   %p2, %r163, %r16;\n"
    "  mov.f32   %f131, 0f00000000;\n"
    "  mov.f32   %f132, %f131;\n"
    "  @%p2 bra   $L__BB17_12;\n"
    "  mov.f32   %f132, 0f00000000;\n"
    "  setp.eq.s64   %p3, %rd16, 0;\n"
    "  @%p3 bra   $L__BB17_7;\n"
    "  cvta.to.global.u64   %rd27, %rd16;\n"
    "  mov.u32   %r160, %r163;\n"
    "  mov.f32   %f131, %f132;\n"
    "$L__BB17_4:\n"
    "  cvt.u64.u32   %rd24, %r160;\n"
    "  add.s64   %rd5, %rd4, %rd24;\n"
    "  shl.b64   %rd25, %rd5, 1;\n"
    "  add.s64   %rd26, %rd1, %rd25;\n"
    "  ld.global.nc.u16   %rs1, [%rd26];\n"
    "  cvt.u32.u16   %r22, %rs1;\n"
    "  shl.b32   %r20, %r22, 16;\n"
    "  mov.b32 %f31, %r20;\n"
    "  add.s64   %rd28, %rd27, %rd25;\n"
    "  ld.global.nc.u16   %rs2, [%rd28];\n"
    "  cvt.u32.u16   %r23, %rs2;\n"
    "  shl.b32   %r21, %r23, 16;\n"
    "  mov.b32 %f32, %r21;\n"
    "  add.f32   %f3, %f31, %f32;\n"
    "  setp.eq.s64   %p4, %rd19, 0;\n"
    "  @%p4 bra   $L__BB17_6;\n"
    "  cvt.rn.bf16.f32 %rs3, %f3;\n"
    "  add.s64   %rd30, %rd2, %rd25;\n"
    "  st.global.u16   [%rd30], %rs3;\n"
    "$L__BB17_6:\n"
    "  add.f32   %f131, %f131, %f3;\n"
    "  fma.rn.f32 %f132, %f3, %f3, %f132;\n"
    "  add.s32   %r160, %r160, 256;\n"
    "  setp.lt.u32   %p5, %r160, %r16;\n"
    "  @%p5 bra   $L__BB17_4;\n"
    "  bra.uni   $L__BB17_12;\n"
    "$L__BB17_7:\n"
    "  setp.eq.s64   %p6, %rd19, 0;\n"
    "  @%p6 bra   $L__BB17_10;\n"
    "  mov.u32   %r161, %r163;\n"
    "  mov.f32   %f131, %f132;\n"
    "$L__BB17_9:\n"
    "  cvt.u64.u32   %rd31, %r161;\n"
    "  add.s64   %rd32, %rd4, %rd31;\n"
    "  shl.b64   %rd33, %rd32, 1;\n"
    "  add.s64   %rd34, %rd1, %rd33;\n"
    "  ld.global.nc.u16   %rs5, [%rd34];\n"
    "  cvt.u32.u16   %r25, %rs5;\n"
    "  shl.b32   %r24, %r25, 16;\n"
    "  mov.b32 %f40, %r24;\n"
    "  cvt.rn.bf16.f32 %rs4, %f40;\n"
    "  add.s64   %rd35, %rd2, %rd33;\n"
    "  st.global.u16   [%rd35], %rs4;\n"
    "  add.f32   %f131, %f131, %f40;\n"
    "  fma.rn.f32 %f132, %f40, %f40, %f132;\n"
    "  add.s32   %r161, %r161, 256;\n"
    "  setp.lt.u32   %p7, %r161, %r16;\n"
    "  @%p7 bra   $L__BB17_9;\n"
    "  bra.uni   $L__BB17_12;\n"
    "$L__BB17_10:\n"
    "  mov.u32   %r162, %r163;\n"
    "  mov.f32   %f131, %f132;\n"
    "$L__BB17_11:\n"
    "  cvt.u64.u32   %rd36, %r162;\n"
    "  add.s64   %rd37, %rd4, %rd36;\n"
    "  shl.b64   %rd38, %rd37, 1;\n"
    "  add.s64   %rd39, %rd1, %rd38;\n"
    "  ld.global.nc.u16   %rs6, [%rd39];\n"
    "  cvt.u32.u16   %r27, %rs6;\n"
    "  shl.b32   %r26, %r27, 16;\n"
    "  mov.b32 %f48, %r26;\n"
    "  add.f32   %f131, %f131, %f48;\n"
    "  fma.rn.f32 %f132, %f48, %f48, %f132;\n"
    "  add.s32   %r162, %r162, 256;\n"
    "  setp.lt.u32   %p8, %r162, %r16;\n"
    "  @%p8 bra   $L__BB17_11;\n"
    "$L__BB17_12:\n"
    "  mov.b32 %r28, %f131;\n"
    "  mov.u32   %r38, 16;\n"
    "  mov.u32   %r95, 31;\n"
    "  mov.u32   %r96, -1;\n"
    "  shfl.sync.bfly.b32 %r29, %r28, %r38, %r95, %r96;\n"
    "  mov.b32 %f54, %r29;\n"
    "  add.f32   %f57, %f131, %f54;\n"
    "  mov.b32 %r35, %f132;\n"
    "  shfl.sync.bfly.b32 %r36, %r35, %r38, %r95, %r96;\n"
    "  mov.b32 %f56, %r36;\n"
    "  add.f32   %f59, %f132, %f56;\n"
    "  mov.b32 %r42, %f57;\n"
    "  mov.u32   %r52, 8;\n"
    "  shfl.sync.bfly.b32 %r43, %r42, %r52, %r95, %r96;\n"
    "  mov.b32 %f58, %r43;\n"
    "  add.f32   %f61, %f57, %f58;\n"
    "  mov.b32 %r49, %f59;\n"
    "  shfl.sync.bfly.b32 %r50, %r49, %r52, %r95, %r96;\n"
    "  mov.b32 %f60, %r50;\n"
    "  add.f32   %f63, %f59, %f60;\n"
    "  mov.b32 %r56, %f61;\n"
    "  mov.u32   %r66, 4;\n"
    "  shfl.sync.bfly.b32 %r57, %r56, %r66, %r95, %r96;\n"
    "  mov.b32 %f62, %r57;\n"
    "  add.f32   %f65, %f61, %f62;\n"
    "  mov.b32 %r63, %f63;\n"
    "  shfl.sync.bfly.b32 %r64, %r63, %r66, %r95, %r96;\n"
    "  mov.b32 %f64, %r64;\n"
    "  add.f32   %f67, %f63, %f64;\n"
    "  mov.b32 %r70, %f65;\n"
    "  mov.u32   %r80, 2;\n"
    "  shfl.sync.bfly.b32 %r71, %r70, %r80, %r95, %r96;\n"
    "  mov.b32 %f66, %r71;\n"
    "  add.f32   %f69, %f65, %f66;\n"
    "  mov.b32 %r77, %f67;\n"
    "  shfl.sync.bfly.b32 %r78, %r77, %r80, %r95, %r96;\n"
    "  mov.b32 %f68, %r78;\n"
    "  add.f32   %f71, %f67, %f68;\n"
    "  mov.b32 %r84, %f69;\n"
    "  mov.u32   %r94, 1;\n"
    "  shfl.sync.bfly.b32 %r85, %r84, %r94, %r95, %r96;\n"
    "  mov.b32 %f70, %r85;\n"
    "  add.f32   %f16, %f69, %f70;\n"
    "  mov.b32 %r91, %f71;\n"
    "  shfl.sync.bfly.b32 %r92, %r91, %r94, %r95, %r96;\n"
    "  mov.b32 %f72, %r92;\n"
    "  add.f32   %f17, %f71, %f72;\n"
    "  setp.ne.s32   %p9, %r3, 0;\n"
    "  @%p9 bra   $L__BB17_14;\n"
    "  shr.u32   %r98, %r163, 3;\n"
    "  and.b32    %r99, %r98, 536870908;\n"
    "  mov.u32   %r100, _ZZ20etbe_ln_res_fwd_bf16E5s_sum;\n"
    "  add.s32   %r101, %r100, %r99;\n"
    "  st.shared.f32   [%r101], %f16;\n"
    "  mov.u32   %r102, _ZZ20etbe_ln_res_fwd_bf16E4s_sq;\n"
    "  add.s32   %r103, %r102, %r99;\n"
    "  st.shared.f32   [%r103], %f17;\n"
    "$L__BB17_14:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r104, %r163, 5;\n"
    "  setp.ne.s32   %p10, %r104, 0;\n"
    "  @%p10 bra   $L__BB17_19;\n"
    "  setp.gt.u32   %p11, %r3, 7;\n"
    "  mov.f32   %f133, 0f00000000;\n"
    "  mov.f32   %f134, %f133;\n"
    "  @%p11 bra   $L__BB17_17;\n"
    "  shl.b32   %r105, %r3, 2;\n"
    "  mov.u32   %r106, _ZZ20etbe_ln_res_fwd_bf16E5s_sum;\n"
    "  add.s32   %r107, %r106, %r105;\n"
    "  ld.shared.f32   %f133, [%r107];\n"
    "  mov.u32   %r108, _ZZ20etbe_ln_res_fwd_bf16E4s_sq;\n"
    "  add.s32   %r109, %r108, %r105;\n"
    "  ld.shared.f32   %f134, [%r109];\n"
    "$L__BB17_17:\n"
    "  mov.b32 %r110, %f133;\n"
    "  mov.u32   %r120, 4;\n"
    "  mov.u32   %r149, 31;\n"
    "  mov.u32   %r150, -1;\n"
    "  shfl.sync.bfly.b32 %r111, %r110, %r120, %r149, %r150;\n"
    "  mov.b32 %f76, %r111;\n"
    "  add.f32   %f79, %f133, %f76;\n"
    "  mov.b32 %r117, %f134;\n"
    "  shfl.sync.bfly.b32 %r118, %r117, %r120, %r149, %r150;\n"
    "  mov.b32 %f78, %r118;\n"
    "  add.f32   %f81, %f134, %f78;\n"
    "  mov.b32 %r124, %f79;\n"
    "  mov.u32   %r134, 2;\n"
    "  shfl.sync.bfly.b32 %r125, %r124, %r134, %r149, %r150;\n"
    "  mov.b32 %f80, %r125;\n"
    "  add.f32   %f83, %f79, %f80;\n"
    "  mov.b32 %r131, %f81;\n"
    "  shfl.sync.bfly.b32 %r132, %r131, %r134, %r149, %r150;\n"
    "  mov.b32 %f82, %r132;\n"
    "  add.f32   %f85, %f81, %f82;\n"
    "  mov.b32 %r138, %f83;\n"
    "  mov.u32   %r148, 1;\n"
    "  shfl.sync.bfly.b32 %r139, %r138, %r148, %r149, %r150;\n"
    "  mov.b32 %f84, %r139;\n"
    "  add.f32   %f22, %f83, %f84;\n"
    "  mov.b32 %r145, %f85;\n"
    "  shfl.sync.bfly.b32 %r146, %r145, %r148, %r149, %r150;\n"
    "  mov.b32 %f86, %r146;\n"
    "  add.f32   %f23, %f85, %f86;\n"
    "  @%p9 bra   $L__BB17_19;\n"
    "  cvt.rn.f32.u32   %f92, %r16;\n"
    "  div.rn.f32 %f87, %f22, %f92;\n"
    "  div.rn.f32 %f90, %f23, %f92;\n"
    "  mul.f32   %f98, %f87, %f87;\n"
    "  sub.f32   %f99, %f90, %f98;\n"
    "  setp.lt.f32   %p13, %f99, 0f00000000;\n"
    "  selp.f32   %f100, 0f00000000, %f99, %p13;\n"
    "  add.f32   %f94, %f100, %f26;\n"
    "  sqrt.rn.f32 %f93, %f94;\n"
    "  mov.f32   %f96, 0f3F800000;\n"
    "  div.rn.f32 %f95, %f96, %f93;\n"
    "  st.shared.f32   [_ZZ20etbe_ln_res_fwd_bf16E5s_sum], %f87;\n"
    "  st.shared.f32   [_ZZ20etbe_ln_res_fwd_bf16E4s_sq], %f95;\n"
    "  cvta.to.global.u64   %rd40, %rd21;\n"
    "  shl.b64   %rd41, %rd3, 2;\n"
    "  add.s64   %rd42, %rd40, %rd41;\n"
    "  st.global.f32   [%rd42], %f87;\n"
    "  cvta.to.global.u64   %rd43, %rd22;\n"
    "  add.s64   %rd44, %rd43, %rd41;\n"
    "  st.global.f32   [%rd44], %f95;\n"
    "$L__BB17_19:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f24, [_ZZ20etbe_ln_res_fwd_bf16E5s_sum];\n"
    "  ld.shared.f32   %f25, [_ZZ20etbe_ln_res_fwd_bf16E4s_sq];\n"
    "  @%p2 bra   $L__BB17_28;\n"
    "  setp.eq.s64   %p15, %rd19, 0;\n"
    "  @%p15 bra   $L__BB17_23;\n"
    "  cvta.to.global.u64   %rd6, %rd18;\n"
    "  cvta.to.global.u64   %rd7, %rd20;\n"
    "  cvta.to.global.u64   %rd8, %rd17;\n"
    "$L__BB17_22:\n"
    "  cvt.u64.u32   %rd45, %r163;\n"
    "  add.s64   %rd46, %rd4, %rd45;\n"
    "  shl.b64   %rd47, %rd46, 1;\n"
    "  add.s64   %rd48, %rd2, %rd47;\n"
    "  ld.global.u16   %r153, [%rd48];\n"
    "  shl.b32   %r152, %r153, 16;\n"
    "  mov.b32 %f101, %r152;\n"
    "  sub.f32   %f107, %f101, %f24;\n"
    "  mul.f32   %f103, %f25, %f107;\n"
    "  mul.wide.u32   %rd49, %r163, 4;\n"
    "  add.s64   %rd50, %rd8, %rd49;\n"
    "  ld.global.nc.f32   %f104, [%rd50];\n"
    "  add.s64   %rd51, %rd6, %rd49;\n"
    "  ld.global.nc.f32   %f105, [%rd51];\n"
    "  fma.rn.f32 %f102, %f103, %f104, %f105;\n"
    "  cvt.rn.bf16.f32 %rs7, %f102;\n"
    "  add.s64   %rd52, %rd7, %rd47;\n"
    "  st.global.u16   [%rd52], %rs7;\n"
    "  add.s32   %r163, %r163, 256;\n"
    "  setp.lt.u32   %p16, %r163, %r16;\n"
    "  @%p16 bra   $L__BB17_22;\n"
    "  bra.uni   $L__BB17_28;\n"
    "$L__BB17_23:\n"
    "  setp.eq.s64   %p17, %rd16, 0;\n"
    "  @%p17 bra   $L__BB17_26;\n"
    "  cvta.to.global.u64   %rd9, %rd16;\n"
    "  cvta.to.global.u64   %rd10, %rd18;\n"
    "  cvta.to.global.u64   %rd11, %rd20;\n"
    "  cvta.to.global.u64   %rd12, %rd17;\n"
    "$L__BB17_25:\n"
    "  cvt.u64.u32   %rd53, %r163;\n"
    "  add.s64   %rd54, %rd4, %rd53;\n"
    "  shl.b64   %rd55, %rd54, 1;\n"
    "  add.s64   %rd56, %rd1, %rd55;\n"
    "  ld.global.nc.u16   %rs9, [%rd56];\n"
    "  cvt.u32.u16   %r156, %rs9;\n"
    "  shl.b32   %r154, %r156, 16;\n"
    "  mov.b32 %f108, %r154;\n"
    "  add.s64   %rd57, %rd9, %rd55;\n"
    "  ld.global.nc.u16   %rs10, [%rd57];\n"
    "  cvt.u32.u16   %r157, %rs10;\n"
    "  shl.b32   %r155, %r157, 16;\n"
    "  mov.b32 %f109, %r155;\n"
    "  add.f32   %f115, %f108, %f109;\n"
    "  sub.f32   %f116, %f115, %f24;\n"
    "  mul.f32   %f111, %f25, %f116;\n"
    "  mul.wide.u32   %rd58, %r163, 4;\n"
    "  add.s64   %rd59, %rd12, %rd58;\n"
    "  ld.global.nc.f32   %f112, [%rd59];\n"
    "  add.s64   %rd60, %rd10, %rd58;\n"
    "  ld.global.nc.f32   %f113, [%rd60];\n"
    "  fma.rn.f32 %f110, %f111, %f112, %f113;\n"
    "  cvt.rn.bf16.f32 %rs8, %f110;\n"
    "  add.s64   %rd61, %rd11, %rd55;\n"
    "  st.global.u16   [%rd61], %rs8;\n"
    "  add.s32   %r163, %r163, 256;\n"
    "  setp.lt.u32   %p18, %r163, %r16;\n"
    "  @%p18 bra   $L__BB17_25;\n"
    "  bra.uni   $L__BB17_28;\n"
    "$L__BB17_26:\n"
    "  cvta.to.global.u64   %rd13, %rd18;\n"
    "  cvta.to.global.u64   %rd14, %rd20;\n"
    "  cvta.to.global.u64   %rd15, %rd17;\n"
    "$L__BB17_27:\n"
    "  cvt.u64.u32   %rd62, %r163;\n"
    "  add.s64   %rd63, %rd4, %rd62;\n"
    "  shl.b64   %rd64, %rd63, 1;\n"
    "  add.s64   %rd65, %rd1, %rd64;\n"
    "  ld.global.nc.u16   %rs12, [%rd65];\n"
    "  cvt.u32.u16   %r159, %rs12;\n"
    "  shl.b32   %r158, %r159, 16;\n"
    "  mov.b32 %f117, %r158;\n"
    "  add.f32   %f123, %f117, 0f00000000;\n"
    "  sub.f32   %f124, %f123, %f24;\n"
    "  mul.f32   %f119, %f25, %f124;\n"
    "  mul.wide.u32   %rd66, %r163, 4;\n"
    "  add.s64   %rd67, %rd15, %rd66;\n"
    "  ld.global.nc.f32   %f120, [%rd67];\n"
    "  add.s64   %rd68, %rd13, %rd66;\n"
    "  ld.global.nc.f32   %f121, [%rd68];\n"
    "  fma.rn.f32 %f118, %f119, %f120, %f121;\n"
    "  cvt.rn.bf16.f32 %rs11, %f118;\n"
    "  add.s64   %rd69, %rd14, %rd64;\n"
    "  st.global.u16   [%rd69], %rs11;\n"
    "  add.s32   %r163, %r163, 256;\n"
    "  setp.lt.u32   %p19, %r163, %r16;\n"
    "  @%p19 bra   $L__BB17_27;\n"
    "$L__BB17_28:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_ln_res_fwd_f32(\n"
    "  .param .u64 etbe_ln_res_fwd_f32_param_0,\n"
    "  .param .u64 etbe_ln_res_fwd_f32_param_1,\n"
    "  .param .u64 etbe_ln_res_fwd_f32_param_2,\n"
    "  .param .u64 etbe_ln_res_fwd_f32_param_3,\n"
    "  .param .u64 etbe_ln_res_fwd_f32_param_4,\n"
    "  .param .u64 etbe_ln_res_fwd_f32_param_5,\n"
    "  .param .u64 etbe_ln_res_fwd_f32_param_6,\n"
    "  .param .u64 etbe_ln_res_fwd_f32_param_7,\n"
    "  .param .u32 etbe_ln_res_fwd_f32_param_8,\n"
    "  .param .u32 etbe_ln_res_fwd_f32_param_9,\n"
    "  .param .f32 etbe_ln_res_fwd_f32_param_10\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<20>;\n"
    "  .reg .f32   %f<130>;\n"
    "  .reg .b32   %r<150>;\n"
    "  .reg .b64   %rd<70>;\n"
    "  .shared .align 4 .b8 _ZZ19etbe_ln_res_fwd_f32E5s_sum[32];\n"
    "  .shared .align 4 .b8 _ZZ19etbe_ln_res_fwd_f32E4s_sq[32];\n"
    "  ld.param.u64   %rd23, [etbe_ln_res_fwd_f32_param_0];\n"
    "  ld.param.u64   %rd16, [etbe_ln_res_fwd_f32_param_1];\n"
    "  ld.param.u64   %rd17, [etbe_ln_res_fwd_f32_param_2];\n"
    "  ld.param.u64   %rd18, [etbe_ln_res_fwd_f32_param_3];\n"
    "  ld.param.u64   %rd19, [etbe_ln_res_fwd_f32_param_4];\n"
    "  ld.param.u64   %rd20, [etbe_ln_res_fwd_f32_param_5];\n"
    "  ld.param.u64   %rd21, [etbe_ln_res_fwd_f32_param_6];\n"
    "  ld.param.u64   %rd22, [etbe_ln_res_fwd_f32_param_7];\n"
    "  ld.param.u32   %r18, [etbe_ln_res_fwd_f32_param_8];\n"
    "  ld.param.u32   %r16, [etbe_ln_res_fwd_f32_param_9];\n"
    "  ld.param.f32   %f26, [etbe_ln_res_fwd_f32_param_10];\n"
    "  cvta.to.global.u64   %rd1, %rd23;\n"
    "  cvta.to.global.u64   %rd2, %rd19;\n"
    "  mov.u32 %r17, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r17, %r18;\n"
    "  @%p1 bra   $L__BB18_28;\n"
    "  mov.u32 %r147, %tid.x;\n"
    "  and.b32    %r3, %r147, 31;\n"
    "  cvt.u64.u32   %rd3, %r17;\n"
    "  mul.wide.u32   %rd4, %r17, %r16;\n"
    "  setp.ge.u32   %p2, %r147, %r16;\n"
    "  mov.f32   %f126, 0f00000000;\n"
    "  mov.f32   %f127, %f126;\n"
    "  @%p2 bra   $L__BB18_12;\n"
    "  mov.f32   %f127, 0f00000000;\n"
    "  setp.eq.s64   %p3, %rd16, 0;\n"
    "  @%p3 bra   $L__BB18_7;\n"
    "  cvta.to.global.u64   %rd27, %rd16;\n"
    "  mov.u32   %r144, %r147;\n"
    "  mov.f32   %f126, %f127;\n"
    "$L__BB18_4:\n"
    "  cvt.u64.u32   %rd24, %r144;\n"
    "  add.s64   %rd5, %rd4, %rd24;\n"
    "  shl.b64   %rd25, %rd5, 2;\n"
    "  add.s64   %rd26, %rd1, %rd25;\n"
    "  add.s64   %rd28, %rd27, %rd25;\n"
    "  ld.global.nc.f32   %f31, [%rd28];\n"
    "  ld.global.nc.f32   %f32, [%rd26];\n"
    "  add.f32   %f3, %f32, %f31;\n"
    "  setp.eq.s64   %p4, %rd19, 0;\n"
    "  @%p4 bra   $L__BB18_6;\n"
    "  add.s64   %rd30, %rd2, %rd25;\n"
    "  st.global.f32   [%rd30], %f3;\n"
    "$L__BB18_6:\n"
    "  add.f32   %f126, %f126, %f3;\n"
    "  fma.rn.f32 %f127, %f3, %f3, %f127;\n"
    "  add.s32   %r144, %r144, 256;\n"
    "  setp.lt.u32   %p5, %r144, %r16;\n"
    "  @%p5 bra   $L__BB18_4;\n"
    "  bra.uni   $L__BB18_12;\n"
    "$L__BB18_7:\n"
    "  setp.eq.s64   %p6, %rd19, 0;\n"
    "  @%p6 bra   $L__BB18_10;\n"
    "  mov.u32   %r145, %r147;\n"
    "  mov.f32   %f126, %f127;\n"
    "$L__BB18_9:\n"
    "  cvt.u64.u32   %rd31, %r145;\n"
    "  add.s64   %rd32, %rd4, %rd31;\n"
    "  shl.b64   %rd33, %rd32, 2;\n"
    "  add.s64   %rd34, %rd1, %rd33;\n"
    "  ld.global.nc.f32   %f43, [%rd34];\n"
    "  add.f32   %f41, %f43, 0f00000000;\n"
    "  add.s64   %rd35, %rd2, %rd33;\n"
    "  st.global.f32   [%rd35], %f41;\n"
    "  add.f32   %f126, %f126, %f41;\n"
    "  fma.rn.f32 %f127, %f41, %f41, %f127;\n"
    "  add.s32   %r145, %r145, 256;\n"
    "  setp.lt.u32   %p7, %r145, %r16;\n"
    "  @%p7 bra   $L__BB18_9;\n"
    "  bra.uni   $L__BB18_12;\n"
    "$L__BB18_10:\n"
    "  mov.u32   %r146, %r147;\n"
    "  mov.f32   %f126, %f127;\n"
    "$L__BB18_11:\n"
    "  cvt.u64.u32   %rd36, %r146;\n"
    "  add.s64   %rd37, %rd4, %rd36;\n"
    "  shl.b64   %rd38, %rd37, 2;\n"
    "  add.s64   %rd39, %rd1, %rd38;\n"
    "  ld.global.nc.f32   %f50, [%rd39];\n"
    "  add.f32   %f48, %f50, 0f00000000;\n"
    "  add.f32   %f126, %f126, %f48;\n"
    "  fma.rn.f32 %f127, %f48, %f48, %f127;\n"
    "  add.s32   %r146, %r146, 256;\n"
    "  setp.lt.u32   %p8, %r146, %r16;\n"
    "  @%p8 bra   $L__BB18_11;\n"
    "$L__BB18_12:\n"
    "  mov.b32 %r20, %f126;\n"
    "  mov.u32   %r30, 16;\n"
    "  mov.u32   %r87, 31;\n"
    "  mov.u32   %r88, -1;\n"
    "  shfl.sync.bfly.b32 %r21, %r20, %r30, %r87, %r88;\n"
    "  mov.b32 %f52, %r21;\n"
    "  add.f32   %f55, %f126, %f52;\n"
    "  mov.b32 %r27, %f127;\n"
    "  shfl.sync.bfly.b32 %r28, %r27, %r30, %r87, %r88;\n"
    "  mov.b32 %f54, %r28;\n"
    "  add.f32   %f57, %f127, %f54;\n"
    "  mov.b32 %r34, %f55;\n"
    "  mov.u32   %r44, 8;\n"
    "  shfl.sync.bfly.b32 %r35, %r34, %r44, %r87, %r88;\n"
    "  mov.b32 %f56, %r35;\n"
    "  add.f32   %f59, %f55, %f56;\n"
    "  mov.b32 %r41, %f57;\n"
    "  shfl.sync.bfly.b32 %r42, %r41, %r44, %r87, %r88;\n"
    "  mov.b32 %f58, %r42;\n"
    "  add.f32   %f61, %f57, %f58;\n"
    "  mov.b32 %r48, %f59;\n"
    "  mov.u32   %r58, 4;\n"
    "  shfl.sync.bfly.b32 %r49, %r48, %r58, %r87, %r88;\n"
    "  mov.b32 %f60, %r49;\n"
    "  add.f32   %f63, %f59, %f60;\n"
    "  mov.b32 %r55, %f61;\n"
    "  shfl.sync.bfly.b32 %r56, %r55, %r58, %r87, %r88;\n"
    "  mov.b32 %f62, %r56;\n"
    "  add.f32   %f65, %f61, %f62;\n"
    "  mov.b32 %r62, %f63;\n"
    "  mov.u32   %r72, 2;\n"
    "  shfl.sync.bfly.b32 %r63, %r62, %r72, %r87, %r88;\n"
    "  mov.b32 %f64, %r63;\n"
    "  add.f32   %f67, %f63, %f64;\n"
    "  mov.b32 %r69, %f65;\n"
    "  shfl.sync.bfly.b32 %r70, %r69, %r72, %r87, %r88;\n"
    "  mov.b32 %f66, %r70;\n"
    "  add.f32   %f69, %f65, %f66;\n"
    "  mov.b32 %r76, %f67;\n"
    "  mov.u32   %r86, 1;\n"
    "  shfl.sync.bfly.b32 %r77, %r76, %r86, %r87, %r88;\n"
    "  mov.b32 %f68, %r77;\n"
    "  add.f32   %f16, %f67, %f68;\n"
    "  mov.b32 %r83, %f69;\n"
    "  shfl.sync.bfly.b32 %r84, %r83, %r86, %r87, %r88;\n"
    "  mov.b32 %f70, %r84;\n"
    "  add.f32   %f17, %f69, %f70;\n"
    "  setp.ne.s32   %p9, %r3, 0;\n"
    "  @%p9 bra   $L__BB18_14;\n"
    "  shr.u32   %r90, %r147, 3;\n"
    "  and.b32    %r91, %r90, 536870908;\n"
    "  mov.u32   %r92, _ZZ19etbe_ln_res_fwd_f32E5s_sum;\n"
    "  add.s32   %r93, %r92, %r91;\n"
    "  st.shared.f32   [%r93], %f16;\n"
    "  mov.u32   %r94, _ZZ19etbe_ln_res_fwd_f32E4s_sq;\n"
    "  add.s32   %r95, %r94, %r91;\n"
    "  st.shared.f32   [%r95], %f17;\n"
    "$L__BB18_14:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r96, %r147, 5;\n"
    "  setp.ne.s32   %p10, %r96, 0;\n"
    "  @%p10 bra   $L__BB18_19;\n"
    "  setp.gt.u32   %p11, %r3, 7;\n"
    "  mov.f32   %f128, 0f00000000;\n"
    "  mov.f32   %f129, %f128;\n"
    "  @%p11 bra   $L__BB18_17;\n"
    "  shl.b32   %r97, %r3, 2;\n"
    "  mov.u32   %r98, _ZZ19etbe_ln_res_fwd_f32E5s_sum;\n"
    "  add.s32   %r99, %r98, %r97;\n"
    "  ld.shared.f32   %f128, [%r99];\n"
    "  mov.u32   %r100, _ZZ19etbe_ln_res_fwd_f32E4s_sq;\n"
    "  add.s32   %r101, %r100, %r97;\n"
    "  ld.shared.f32   %f129, [%r101];\n"
    "$L__BB18_17:\n"
    "  mov.b32 %r102, %f128;\n"
    "  mov.u32   %r112, 4;\n"
    "  mov.u32   %r141, 31;\n"
    "  mov.u32   %r142, -1;\n"
    "  shfl.sync.bfly.b32 %r103, %r102, %r112, %r141, %r142;\n"
    "  mov.b32 %f74, %r103;\n"
    "  add.f32   %f77, %f128, %f74;\n"
    "  mov.b32 %r109, %f129;\n"
    "  shfl.sync.bfly.b32 %r110, %r109, %r112, %r141, %r142;\n"
    "  mov.b32 %f76, %r110;\n"
    "  add.f32   %f79, %f129, %f76;\n"
    "  mov.b32 %r116, %f77;\n"
    "  mov.u32   %r126, 2;\n"
    "  shfl.sync.bfly.b32 %r117, %r116, %r126, %r141, %r142;\n"
    "  mov.b32 %f78, %r117;\n"
    "  add.f32   %f81, %f77, %f78;\n"
    "  mov.b32 %r123, %f79;\n"
    "  shfl.sync.bfly.b32 %r124, %r123, %r126, %r141, %r142;\n"
    "  mov.b32 %f80, %r124;\n"
    "  add.f32   %f83, %f79, %f80;\n"
    "  mov.b32 %r130, %f81;\n"
    "  mov.u32   %r140, 1;\n"
    "  shfl.sync.bfly.b32 %r131, %r130, %r140, %r141, %r142;\n"
    "  mov.b32 %f82, %r131;\n"
    "  add.f32   %f22, %f81, %f82;\n"
    "  mov.b32 %r137, %f83;\n"
    "  shfl.sync.bfly.b32 %r138, %r137, %r140, %r141, %r142;\n"
    "  mov.b32 %f84, %r138;\n"
    "  add.f32   %f23, %f83, %f84;\n"
    "  @%p9 bra   $L__BB18_19;\n"
    "  cvt.rn.f32.u32   %f90, %r16;\n"
    "  div.rn.f32 %f85, %f22, %f90;\n"
    "  div.rn.f32 %f88, %f23, %f90;\n"
    "  mul.f32   %f96, %f85, %f85;\n"
    "  sub.f32   %f97, %f88, %f96;\n"
    "  setp.lt.f32   %p13, %f97, 0f00000000;\n"
    "  selp.f32   %f98, 0f00000000, %f97, %p13;\n"
    "  add.f32   %f92, %f98, %f26;\n"
    "  sqrt.rn.f32 %f91, %f92;\n"
    "  mov.f32   %f94, 0f3F800000;\n"
    "  div.rn.f32 %f93, %f94, %f91;\n"
    "  st.shared.f32   [_ZZ19etbe_ln_res_fwd_f32E5s_sum], %f85;\n"
    "  st.shared.f32   [_ZZ19etbe_ln_res_fwd_f32E4s_sq], %f93;\n"
    "  cvta.to.global.u64   %rd40, %rd21;\n"
    "  shl.b64   %rd41, %rd3, 2;\n"
    "  add.s64   %rd42, %rd40, %rd41;\n"
    "  st.global.f32   [%rd42], %f85;\n"
    "  cvta.to.global.u64   %rd43, %rd22;\n"
    "  add.s64   %rd44, %rd43, %rd41;\n"
    "  st.global.f32   [%rd44], %f93;\n"
    "$L__BB18_19:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f24, [_ZZ19etbe_ln_res_fwd_f32E5s_sum];\n"
    "  ld.shared.f32   %f25, [_ZZ19etbe_ln_res_fwd_f32E4s_sq];\n"
    "  @%p2 bra   $L__BB18_28;\n"
    "  setp.eq.s64   %p15, %rd19, 0;\n"
    "  @%p15 bra   $L__BB18_23;\n"
    "  cvta.to.global.u64   %rd6, %rd18;\n"
    "  cvta.to.global.u64   %rd7, %rd20;\n"
    "  cvta.to.global.u64   %rd8, %rd17;\n"
    "$L__BB18_22:\n"
    "  cvt.u64.u32   %rd45, %r147;\n"
    "  add.s64   %rd46, %rd4, %rd45;\n"
    "  shl.b64   %rd47, %rd46, 2;\n"
    "  add.s64   %rd48, %rd2, %rd47;\n"
    "  ld.global.f32   %f103, [%rd48];\n"
    "  sub.f32   %f104, %f103, %f24;\n"
    "  mul.f32   %f100, %f25, %f104;\n"
    "  mul.wide.u32   %rd49, %r147, 4;\n"
    "  add.s64   %rd50, %rd8, %rd49;\n"
    "  ld.global.nc.f32   %f101, [%rd50];\n"
    "  add.s64   %rd51, %rd6, %rd49;\n"
    "  ld.global.nc.f32   %f102, [%rd51];\n"
    "  fma.rn.f32 %f99, %f100, %f101, %f102;\n"
    "  add.s64   %rd52, %rd7, %rd47;\n"
    "  st.global.f32   [%rd52], %f99;\n"
    "  add.s32   %r147, %r147, 256;\n"
    "  setp.lt.u32   %p16, %r147, %r16;\n"
    "  @%p16 bra   $L__BB18_22;\n"
    "  bra.uni   $L__BB18_28;\n"
    "$L__BB18_23:\n"
    "  setp.eq.s64   %p17, %rd16, 0;\n"
    "  @%p17 bra   $L__BB18_26;\n"
    "  cvta.to.global.u64   %rd9, %rd16;\n"
    "  cvta.to.global.u64   %rd10, %rd18;\n"
    "  cvta.to.global.u64   %rd11, %rd20;\n"
    "  cvta.to.global.u64   %rd12, %rd17;\n"
    "$L__BB18_25:\n"
    "  cvt.u64.u32   %rd53, %r147;\n"
    "  add.s64   %rd54, %rd4, %rd53;\n"
    "  shl.b64   %rd55, %rd54, 2;\n"
    "  add.s64   %rd56, %rd1, %rd55;\n"
    "  add.s64   %rd57, %rd9, %rd55;\n"
    "  ld.global.nc.f32   %f109, [%rd57];\n"
    "  ld.global.nc.f32   %f110, [%rd56];\n"
    "  add.f32   %f111, %f110, %f109;\n"
    "  sub.f32   %f112, %f111, %f24;\n"
    "  mul.f32   %f106, %f25, %f112;\n"
    "  mul.wide.u32   %rd58, %r147, 4;\n"
    "  add.s64   %rd59, %rd12, %rd58;\n"
    "  ld.global.nc.f32   %f107, [%rd59];\n"
    "  add.s64   %rd60, %rd10, %rd58;\n"
    "  ld.global.nc.f32   %f108, [%rd60];\n"
    "  fma.rn.f32 %f105, %f106, %f107, %f108;\n"
    "  add.s64   %rd61, %rd11, %rd55;\n"
    "  st.global.f32   [%rd61], %f105;\n"
    "  add.s32   %r147, %r147, 256;\n"
    "  setp.lt.u32   %p18, %r147, %r16;\n"
    "  @%p18 bra   $L__BB18_25;\n"
    "  bra.uni   $L__BB18_28;\n"
    "$L__BB18_26:\n"
    "  cvta.to.global.u64   %rd13, %rd18;\n"
    "  cvta.to.global.u64   %rd14, %rd20;\n"
    "  cvta.to.global.u64   %rd15, %rd17;\n"
    "$L__BB18_27:\n"
    "  cvt.u64.u32   %rd62, %r147;\n"
    "  add.s64   %rd63, %rd4, %rd62;\n"
    "  shl.b64   %rd64, %rd63, 2;\n"
    "  add.s64   %rd65, %rd1, %rd64;\n"
    "  ld.global.nc.f32   %f117, [%rd65];\n"
    "  add.f32   %f118, %f117, 0f00000000;\n"
    "  sub.f32   %f119, %f118, %f24;\n"
    "  mul.f32   %f114, %f25, %f119;\n"
    "  mul.wide.u32   %rd66, %r147, 4;\n"
    "  add.s64   %rd67, %rd15, %rd66;\n"
    "  ld.global.nc.f32   %f115, [%rd67];\n"
    "  add.s64   %rd68, %rd13, %rd66;\n"
    "  ld.global.nc.f32   %f116, [%rd68];\n"
    "  fma.rn.f32 %f113, %f114, %f115, %f116;\n"
    "  add.s64   %rd69, %rd14, %rd64;\n"
    "  st.global.f32   [%rd69], %f113;\n"
    "  add.s32   %r147, %r147, 256;\n"
    "  setp.lt.u32   %p19, %r147, %r16;\n"
    "  @%p19 bra   $L__BB18_27;\n"
    "$L__BB18_28:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_ln_res_bwd_bf16(\n"
    "  .param .u64 etbe_ln_res_bwd_bf16_param_0,\n"
    "  .param .u64 etbe_ln_res_bwd_bf16_param_1,\n"
    "  .param .u64 etbe_ln_res_bwd_bf16_param_2,\n"
    "  .param .u64 etbe_ln_res_bwd_bf16_param_3,\n"
    "  .param .u64 etbe_ln_res_bwd_bf16_param_4,\n"
    "  .param .u64 etbe_ln_res_bwd_bf16_param_5,\n"
    "  .param .u64 etbe_ln_res_bwd_bf16_param_6,\n"
    "  .param .u64 etbe_ln_res_bwd_bf16_param_7,\n"
    "  .param .u32 etbe_ln_res_bwd_bf16_param_8,\n"
    "  .param .u32 etbe_ln_res_bwd_bf16_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<12>;\n"
    "  .reg .b16   %rs<6>;\n"
    "  .reg .f32   %f<91>;\n"
    "  .reg .b32   %r<150>;\n"
    "  .reg .b64   %rd<41>;\n"
    "  .shared .align 4 .b8 _ZZ20etbe_ln_res_bwd_bf16E2s1[32];\n"
    "  .shared .align 4 .b8 _ZZ20etbe_ln_res_bwd_bf16E2s2[32];\n"
    "  ld.param.u64   %rd7, [etbe_ln_res_bwd_bf16_param_0];\n"
    "  ld.param.u64   %rd8, [etbe_ln_res_bwd_bf16_param_1];\n"
    "  ld.param.u64   %rd9, [etbe_ln_res_bwd_bf16_param_2];\n"
    "  ld.param.u64   %rd10, [etbe_ln_res_bwd_bf16_param_3];\n"
    "  ld.param.u64   %rd11, [etbe_ln_res_bwd_bf16_param_4];\n"
    "  ld.param.u64   %rd12, [etbe_ln_res_bwd_bf16_param_5];\n"
    "  ld.param.u64   %rd13, [etbe_ln_res_bwd_bf16_param_6];\n"
    "  ld.param.u64   %rd14, [etbe_ln_res_bwd_bf16_param_7];\n"
    "  ld.param.u32   %r9, [etbe_ln_res_bwd_bf16_param_8];\n"
    "  ld.param.u32   %r7, [etbe_ln_res_bwd_bf16_param_9];\n"
    "  mov.u32 %r8, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r8, %r9;\n"
    "  @%p1 bra   $L__BB19_18;\n"
    "  cvta.to.global.u64   %rd15, %rd10;\n"
    "  mov.u32 %r149, %tid.x;\n"
    "  mul.wide.u32   %rd1, %r8, %r7;\n"
    "  mul.wide.u32   %rd16, %r8, 4;\n"
    "  add.s64   %rd17, %rd15, %rd16;\n"
    "  ld.global.nc.f32   %f1, [%rd17];\n"
    "  cvta.to.global.u64   %rd18, %rd11;\n"
    "  add.s64   %rd19, %rd18, %rd16;\n"
    "  ld.global.nc.f32   %f2, [%rd19];\n"
    "  setp.ge.u32   %p2, %r149, %r7;\n"
    "  mov.f32   %f87, 0f00000000;\n"
    "  mov.f32   %f88, %f87;\n"
    "  @%p2 bra   $L__BB19_8;\n"
    "  mov.f32   %f88, 0f00000000;\n"
    "  cvta.to.global.u64   %rd21, %rd7;\n"
    "  cvta.to.global.u64   %rd24, %rd8;\n"
    "  mov.u32   %r148, %r149;\n"
    "  mov.f32   %f87, %f88;\n"
    "$L__BB19_3:\n"
    "  cvt.u64.u32   %rd2, %r148;\n"
    "  add.s64   %rd20, %rd1, %rd2;\n"
    "  shl.b64   %rd22, %rd20, 1;\n"
    "  add.s64   %rd23, %rd21, %rd22;\n"
    "  ld.global.nc.u16   %rs1, [%rd23];\n"
    "  cvt.u32.u16   %r13, %rs1;\n"
    "  shl.b32   %r11, %r13, 16;\n"
    "  mov.b32 %f25, %r11;\n"
    "  add.s64   %rd25, %rd24, %rd22;\n"
    "  ld.global.nc.u16   %rs2, [%rd25];\n"
    "  cvt.u32.u16   %r14, %rs2;\n"
    "  shl.b32   %r12, %r14, 16;\n"
    "  mov.b32 %f26, %r12;\n"
    "  sub.f32   %f31, %f26, %f1;\n"
    "  mul.f32   %f29, %f2, %f31;\n"
    "  cvta.to.global.u64   %rd26, %rd9;\n"
    "  mul.wide.u32   %rd27, %r148, 4;\n"
    "  add.s64   %rd28, %rd26, %rd27;\n"
    "  ld.global.nc.f32   %f32, [%rd28];\n"
    "  mul.f32   %f28, %f25, %f32;\n"
    "  add.f32   %f87, %f87, %f28;\n"
    "  fma.rn.f32 %f88, %f28, %f29, %f88;\n"
    "  setp.eq.s64   %p3, %rd13, 0;\n"
    "  @%p3 bra   $L__BB19_5;\n"
    "  shl.b64   %rd30, %rd2, 2;\n"
    "  add.s64   %rd29, %rd13, %rd30;\n"
    "  mul.f32   %f33, %f25, %f29;\n"
    "  red.global.add.f32 [%rd29], %f33;\n"
    "$L__BB19_5:\n"
    "  setp.eq.s64   %p4, %rd14, 0;\n"
    "  @%p4 bra   $L__BB19_7;\n"
    "  shl.b64   %rd32, %rd2, 2;\n"
    "  add.s64   %rd31, %rd14, %rd32;\n"
    "  red.global.add.f32 [%rd31], %f25;\n"
    "$L__BB19_7:\n"
    "  cvt.u32.u64   %r15, %rd2;\n"
    "  add.s32   %r148, %r15, 256;\n"
    "  setp.lt.u32   %p5, %r148, %r7;\n"
    "  @%p5 bra   $L__BB19_3;\n"
    "$L__BB19_8:\n"
    "  mov.b32 %r16, %f87;\n"
    "  mov.u32   %r26, 16;\n"
    "  mov.u32   %r83, 31;\n"
    "  mov.u32   %r84, -1;\n"
    "  shfl.sync.bfly.b32 %r17, %r16, %r26, %r83, %r84;\n"
    "  mov.b32 %f36, %r17;\n"
    "  add.f32   %f39, %f87, %f36;\n"
    "  mov.b32 %r23, %f88;\n"
    "  shfl.sync.bfly.b32 %r24, %r23, %r26, %r83, %r84;\n"
    "  mov.b32 %f38, %r24;\n"
    "  add.f32   %f41, %f88, %f38;\n"
    "  mov.b32 %r30, %f39;\n"
    "  mov.u32   %r40, 8;\n"
    "  shfl.sync.bfly.b32 %r31, %r30, %r40, %r83, %r84;\n"
    "  mov.b32 %f40, %r31;\n"
    "  add.f32   %f43, %f39, %f40;\n"
    "  mov.b32 %r37, %f41;\n"
    "  shfl.sync.bfly.b32 %r38, %r37, %r40, %r83, %r84;\n"
    "  mov.b32 %f42, %r38;\n"
    "  add.f32   %f45, %f41, %f42;\n"
    "  mov.b32 %r44, %f43;\n"
    "  mov.u32   %r54, 4;\n"
    "  shfl.sync.bfly.b32 %r45, %r44, %r54, %r83, %r84;\n"
    "  mov.b32 %f44, %r45;\n"
    "  add.f32   %f47, %f43, %f44;\n"
    "  mov.b32 %r51, %f45;\n"
    "  shfl.sync.bfly.b32 %r52, %r51, %r54, %r83, %r84;\n"
    "  mov.b32 %f46, %r52;\n"
    "  add.f32   %f49, %f45, %f46;\n"
    "  mov.b32 %r58, %f47;\n"
    "  mov.u32   %r68, 2;\n"
    "  shfl.sync.bfly.b32 %r59, %r58, %r68, %r83, %r84;\n"
    "  mov.b32 %f48, %r59;\n"
    "  add.f32   %f51, %f47, %f48;\n"
    "  mov.b32 %r65, %f49;\n"
    "  shfl.sync.bfly.b32 %r66, %r65, %r68, %r83, %r84;\n"
    "  mov.b32 %f50, %r66;\n"
    "  add.f32   %f53, %f49, %f50;\n"
    "  mov.b32 %r72, %f51;\n"
    "  mov.u32   %r82, 1;\n"
    "  shfl.sync.bfly.b32 %r73, %r72, %r82, %r83, %r84;\n"
    "  mov.b32 %f52, %r73;\n"
    "  add.f32   %f11, %f51, %f52;\n"
    "  mov.b32 %r79, %f53;\n"
    "  shfl.sync.bfly.b32 %r80, %r79, %r82, %r83, %r84;\n"
    "  mov.b32 %f54, %r80;\n"
    "  add.f32   %f12, %f53, %f54;\n"
    "  and.b32    %r86, %r149, 31;\n"
    "  setp.ne.s32   %p6, %r86, 0;\n"
    "  @%p6 bra   $L__BB19_10;\n"
    "  shr.u32   %r87, %r149, 3;\n"
    "  and.b32    %r88, %r87, 536870908;\n"
    "  mov.u32   %r89, _ZZ20etbe_ln_res_bwd_bf16E2s1;\n"
    "  add.s32   %r90, %r89, %r88;\n"
    "  st.shared.f32   [%r90], %f11;\n"
    "  mov.u32   %r91, _ZZ20etbe_ln_res_bwd_bf16E2s2;\n"
    "  add.s32   %r92, %r91, %r88;\n"
    "  st.shared.f32   [%r92], %f12;\n"
    "$L__BB19_10:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r93, %r149, 5;\n"
    "  setp.ne.s32   %p7, %r93, 0;\n"
    "  @%p7 bra   $L__BB19_15;\n"
    "  setp.gt.u32   %p8, %r86, 7;\n"
    "  mov.f32   %f89, 0f00000000;\n"
    "  mov.f32   %f90, %f89;\n"
    "  @%p8 bra   $L__BB19_13;\n"
    "  shl.b32   %r95, %r149, 2;\n"
    "  and.b32    %r96, %r95, 124;\n"
    "  mov.u32   %r97, _ZZ20etbe_ln_res_bwd_bf16E2s1;\n"
    "  add.s32   %r98, %r97, %r96;\n"
    "  ld.shared.f32   %f89, [%r98];\n"
    "  mov.u32   %r99, _ZZ20etbe_ln_res_bwd_bf16E2s2;\n"
    "  add.s32   %r100, %r99, %r96;\n"
    "  ld.shared.f32   %f90, [%r100];\n"
    "$L__BB19_13:\n"
    "  mov.u32   %r140, 31;\n"
    "  mov.b32 %r101, %f89;\n"
    "  mov.u32   %r111, 4;\n"
    "  mov.u32   %r141, -1;\n"
    "  shfl.sync.bfly.b32 %r102, %r101, %r111, %r140, %r141;\n"
    "  mov.b32 %f58, %r102;\n"
    "  add.f32   %f61, %f89, %f58;\n"
    "  mov.b32 %r108, %f90;\n"
    "  shfl.sync.bfly.b32 %r109, %r108, %r111, %r140, %r141;\n"
    "  mov.b32 %f60, %r109;\n"
    "  add.f32   %f63, %f90, %f60;\n"
    "  mov.b32 %r115, %f61;\n"
    "  mov.u32   %r125, 2;\n"
    "  shfl.sync.bfly.b32 %r116, %r115, %r125, %r140, %r141;\n"
    "  mov.b32 %f62, %r116;\n"
    "  add.f32   %f65, %f61, %f62;\n"
    "  mov.b32 %r122, %f63;\n"
    "  shfl.sync.bfly.b32 %r123, %r122, %r125, %r140, %r141;\n"
    "  mov.b32 %f64, %r123;\n"
    "  add.f32   %f67, %f63, %f64;\n"
    "  mov.b32 %r129, %f65;\n"
    "  mov.u32   %r139, 1;\n"
    "  shfl.sync.bfly.b32 %r130, %r129, %r139, %r140, %r141;\n"
    "  mov.b32 %f66, %r130;\n"
    "  add.f32   %f17, %f65, %f66;\n"
    "  mov.b32 %r136, %f67;\n"
    "  shfl.sync.bfly.b32 %r137, %r136, %r139, %r140, %r141;\n"
    "  mov.b32 %f68, %r137;\n"
    "  add.f32   %f18, %f67, %f68;\n"
    "  @%p6 bra   $L__BB19_15;\n"
    "  cvt.rn.f32.u32   %f74, %r7;\n"
    "  div.rn.f32 %f69, %f17, %f74;\n"
    "  st.shared.f32   [_ZZ20etbe_ln_res_bwd_bf16E2s1], %f69;\n"
    "  div.rn.f32 %f72, %f18, %f74;\n"
    "  st.shared.f32   [_ZZ20etbe_ln_res_bwd_bf16E2s2], %f72;\n"
    "$L__BB19_15:\n"
    "  bar.sync 0;\n"
    "  @%p2 bra   $L__BB19_18;\n"
    "  ld.shared.f32   %f19, [_ZZ20etbe_ln_res_bwd_bf16E2s1];\n"
    "  ld.shared.f32   %f20, [_ZZ20etbe_ln_res_bwd_bf16E2s2];\n"
    "  cvta.to.global.u64   %rd3, %rd12;\n"
    "  cvta.to.global.u64   %rd4, %rd9;\n"
    "  cvta.to.global.u64   %rd5, %rd8;\n"
    "  cvta.to.global.u64   %rd6, %rd7;\n"
    "$L__BB19_17:\n"
    "  cvt.u64.u32   %rd33, %r149;\n"
    "  add.s64   %rd34, %rd1, %rd33;\n"
    "  shl.b64   %rd35, %rd34, 1;\n"
    "  add.s64   %rd36, %rd6, %rd35;\n"
    "  ld.global.nc.u16   %rs4, [%rd36];\n"
    "  cvt.u32.u16   %r146, %rs4;\n"
    "  shl.b32   %r144, %r146, 16;\n"
    "  mov.b32 %f75, %r144;\n"
    "  add.s64   %rd37, %rd5, %rd35;\n"
    "  ld.global.nc.u16   %rs5, [%rd37];\n"
    "  cvt.u32.u16   %r147, %rs5;\n"
    "  shl.b32   %r145, %r147, 16;\n"
    "  mov.b32 %f76, %r145;\n"
    "  sub.f32   %f78, %f76, %f1;\n"
    "  mul.f32   %f79, %f2, %f78;\n"
    "  mul.wide.u32   %rd38, %r149, 4;\n"
    "  add.s64   %rd39, %rd4, %rd38;\n"
    "  ld.global.nc.f32   %f80, [%rd39];\n"
    "  mul.f32   %f81, %f75, %f80;\n"
    "  sub.f32   %f82, %f81, %f19;\n"
    "  mul.f32   %f83, %f20, %f79;\n"
    "  sub.f32   %f84, %f82, %f83;\n"
    "  mul.f32   %f77, %f2, %f84;\n"
    "  cvt.rn.bf16.f32 %rs3, %f77;\n"
    "  add.s64   %rd40, %rd3, %rd35;\n"
    "  st.global.u16   [%rd40], %rs3;\n"
    "  add.s32   %r149, %r149, 256;\n"
    "  setp.lt.u32   %p11, %r149, %r7;\n"
    "  @%p11 bra   $L__BB19_17;\n"
    "$L__BB19_18:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_ln_res_bwd_f32(\n"
    "  .param .u64 etbe_ln_res_bwd_f32_param_0,\n"
    "  .param .u64 etbe_ln_res_bwd_f32_param_1,\n"
    "  .param .u64 etbe_ln_res_bwd_f32_param_2,\n"
    "  .param .u64 etbe_ln_res_bwd_f32_param_3,\n"
    "  .param .u64 etbe_ln_res_bwd_f32_param_4,\n"
    "  .param .u64 etbe_ln_res_bwd_f32_param_5,\n"
    "  .param .u64 etbe_ln_res_bwd_f32_param_6,\n"
    "  .param .u64 etbe_ln_res_bwd_f32_param_7,\n"
    "  .param .u32 etbe_ln_res_bwd_f32_param_8,\n"
    "  .param .u32 etbe_ln_res_bwd_f32_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<12>;\n"
    "  .reg .f32   %f<90>;\n"
    "  .reg .b32   %r<142>;\n"
    "  .reg .b64   %rd<41>;\n"
    "  .shared .align 4 .b8 _ZZ19etbe_ln_res_bwd_f32E2s1[32];\n"
    "  .shared .align 4 .b8 _ZZ19etbe_ln_res_bwd_f32E2s2[32];\n"
    "  ld.param.u64   %rd7, [etbe_ln_res_bwd_f32_param_0];\n"
    "  ld.param.u64   %rd8, [etbe_ln_res_bwd_f32_param_1];\n"
    "  ld.param.u64   %rd9, [etbe_ln_res_bwd_f32_param_2];\n"
    "  ld.param.u64   %rd10, [etbe_ln_res_bwd_f32_param_3];\n"
    "  ld.param.u64   %rd11, [etbe_ln_res_bwd_f32_param_4];\n"
    "  ld.param.u64   %rd12, [etbe_ln_res_bwd_f32_param_5];\n"
    "  ld.param.u64   %rd13, [etbe_ln_res_bwd_f32_param_6];\n"
    "  ld.param.u64   %rd14, [etbe_ln_res_bwd_f32_param_7];\n"
    "  ld.param.u32   %r9, [etbe_ln_res_bwd_f32_param_8];\n"
    "  ld.param.u32   %r7, [etbe_ln_res_bwd_f32_param_9];\n"
    "  mov.u32 %r8, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r8, %r9;\n"
    "  @%p1 bra   $L__BB20_18;\n"
    "  cvta.to.global.u64   %rd15, %rd10;\n"
    "  mov.u32 %r141, %tid.x;\n"
    "  mul.wide.u32   %rd1, %r8, %r7;\n"
    "  mul.wide.u32   %rd16, %r8, 4;\n"
    "  add.s64   %rd17, %rd15, %rd16;\n"
    "  ld.global.nc.f32   %f1, [%rd17];\n"
    "  cvta.to.global.u64   %rd18, %rd11;\n"
    "  add.s64   %rd19, %rd18, %rd16;\n"
    "  ld.global.nc.f32   %f2, [%rd19];\n"
    "  setp.ge.u32   %p2, %r141, %r7;\n"
    "  mov.f32   %f86, 0f00000000;\n"
    "  mov.f32   %f87, %f86;\n"
    "  @%p2 bra   $L__BB20_8;\n"
    "  mov.f32   %f87, 0f00000000;\n"
    "  cvta.to.global.u64   %rd21, %rd7;\n"
    "  cvta.to.global.u64   %rd24, %rd8;\n"
    "  mov.u32   %r140, %r141;\n"
    "  mov.f32   %f86, %f87;\n"
    "$L__BB20_3:\n"
    "  cvt.u64.u32   %rd2, %r140;\n"
    "  add.s64   %rd20, %rd1, %rd2;\n"
    "  shl.b64   %rd22, %rd20, 2;\n"
    "  add.s64   %rd23, %rd21, %rd22;\n"
    "  add.s64   %rd25, %rd24, %rd22;\n"
    "  ld.global.nc.f32   %f29, [%rd25];\n"
    "  sub.f32   %f30, %f29, %f1;\n"
    "  mul.f32   %f27, %f2, %f30;\n"
    "  cvta.to.global.u64   %rd26, %rd9;\n"
    "  mul.wide.u32   %rd27, %r140, 4;\n"
    "  add.s64   %rd28, %rd26, %rd27;\n"
    "  ld.global.nc.f32   %f31, [%rd28];\n"
    "  ld.global.nc.f32   %f6, [%rd23];\n"
    "  mul.f32   %f26, %f6, %f31;\n"
    "  add.f32   %f86, %f86, %f26;\n"
    "  fma.rn.f32 %f87, %f26, %f27, %f87;\n"
    "  setp.eq.s64   %p3, %rd13, 0;\n"
    "  @%p3 bra   $L__BB20_5;\n"
    "  shl.b64   %rd30, %rd2, 2;\n"
    "  add.s64   %rd29, %rd13, %rd30;\n"
    "  mul.f32   %f32, %f6, %f27;\n"
    "  red.global.add.f32 [%rd29], %f32;\n"
    "$L__BB20_5:\n"
    "  setp.eq.s64   %p4, %rd14, 0;\n"
    "  @%p4 bra   $L__BB20_7;\n"
    "  shl.b64   %rd32, %rd2, 2;\n"
    "  add.s64   %rd31, %rd14, %rd32;\n"
    "  red.global.add.f32 [%rd31], %f6;\n"
    "$L__BB20_7:\n"
    "  cvt.u32.u64   %r11, %rd2;\n"
    "  add.s32   %r140, %r11, 256;\n"
    "  setp.lt.u32   %p5, %r140, %r7;\n"
    "  @%p5 bra   $L__BB20_3;\n"
    "$L__BB20_8:\n"
    "  mov.b32 %r12, %f86;\n"
    "  mov.u32   %r22, 16;\n"
    "  mov.u32   %r79, 31;\n"
    "  mov.u32   %r80, -1;\n"
    "  shfl.sync.bfly.b32 %r13, %r12, %r22, %r79, %r80;\n"
    "  mov.b32 %f35, %r13;\n"
    "  add.f32   %f38, %f86, %f35;\n"
    "  mov.b32 %r19, %f87;\n"
    "  shfl.sync.bfly.b32 %r20, %r19, %r22, %r79, %r80;\n"
    "  mov.b32 %f37, %r20;\n"
    "  add.f32   %f40, %f87, %f37;\n"
    "  mov.b32 %r26, %f38;\n"
    "  mov.u32   %r36, 8;\n"
    "  shfl.sync.bfly.b32 %r27, %r26, %r36, %r79, %r80;\n"
    "  mov.b32 %f39, %r27;\n"
    "  add.f32   %f42, %f38, %f39;\n"
    "  mov.b32 %r33, %f40;\n"
    "  shfl.sync.bfly.b32 %r34, %r33, %r36, %r79, %r80;\n"
    "  mov.b32 %f41, %r34;\n"
    "  add.f32   %f44, %f40, %f41;\n"
    "  mov.b32 %r40, %f42;\n"
    "  mov.u32   %r50, 4;\n"
    "  shfl.sync.bfly.b32 %r41, %r40, %r50, %r79, %r80;\n"
    "  mov.b32 %f43, %r41;\n"
    "  add.f32   %f46, %f42, %f43;\n"
    "  mov.b32 %r47, %f44;\n"
    "  shfl.sync.bfly.b32 %r48, %r47, %r50, %r79, %r80;\n"
    "  mov.b32 %f45, %r48;\n"
    "  add.f32   %f48, %f44, %f45;\n"
    "  mov.b32 %r54, %f46;\n"
    "  mov.u32   %r64, 2;\n"
    "  shfl.sync.bfly.b32 %r55, %r54, %r64, %r79, %r80;\n"
    "  mov.b32 %f47, %r55;\n"
    "  add.f32   %f50, %f46, %f47;\n"
    "  mov.b32 %r61, %f48;\n"
    "  shfl.sync.bfly.b32 %r62, %r61, %r64, %r79, %r80;\n"
    "  mov.b32 %f49, %r62;\n"
    "  add.f32   %f52, %f48, %f49;\n"
    "  mov.b32 %r68, %f50;\n"
    "  mov.u32   %r78, 1;\n"
    "  shfl.sync.bfly.b32 %r69, %r68, %r78, %r79, %r80;\n"
    "  mov.b32 %f51, %r69;\n"
    "  add.f32   %f11, %f50, %f51;\n"
    "  mov.b32 %r75, %f52;\n"
    "  shfl.sync.bfly.b32 %r76, %r75, %r78, %r79, %r80;\n"
    "  mov.b32 %f53, %r76;\n"
    "  add.f32   %f12, %f52, %f53;\n"
    "  and.b32    %r82, %r141, 31;\n"
    "  setp.ne.s32   %p6, %r82, 0;\n"
    "  @%p6 bra   $L__BB20_10;\n"
    "  shr.u32   %r83, %r141, 3;\n"
    "  and.b32    %r84, %r83, 536870908;\n"
    "  mov.u32   %r85, _ZZ19etbe_ln_res_bwd_f32E2s1;\n"
    "  add.s32   %r86, %r85, %r84;\n"
    "  st.shared.f32   [%r86], %f11;\n"
    "  mov.u32   %r87, _ZZ19etbe_ln_res_bwd_f32E2s2;\n"
    "  add.s32   %r88, %r87, %r84;\n"
    "  st.shared.f32   [%r88], %f12;\n"
    "$L__BB20_10:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r89, %r141, 5;\n"
    "  setp.ne.s32   %p7, %r89, 0;\n"
    "  @%p7 bra   $L__BB20_15;\n"
    "  setp.gt.u32   %p8, %r82, 7;\n"
    "  mov.f32   %f88, 0f00000000;\n"
    "  mov.f32   %f89, %f88;\n"
    "  @%p8 bra   $L__BB20_13;\n"
    "  shl.b32   %r91, %r141, 2;\n"
    "  and.b32    %r92, %r91, 124;\n"
    "  mov.u32   %r93, _ZZ19etbe_ln_res_bwd_f32E2s1;\n"
    "  add.s32   %r94, %r93, %r92;\n"
    "  ld.shared.f32   %f88, [%r94];\n"
    "  mov.u32   %r95, _ZZ19etbe_ln_res_bwd_f32E2s2;\n"
    "  add.s32   %r96, %r95, %r92;\n"
    "  ld.shared.f32   %f89, [%r96];\n"
    "$L__BB20_13:\n"
    "  mov.u32   %r136, 31;\n"
    "  mov.b32 %r97, %f88;\n"
    "  mov.u32   %r107, 4;\n"
    "  mov.u32   %r137, -1;\n"
    "  shfl.sync.bfly.b32 %r98, %r97, %r107, %r136, %r137;\n"
    "  mov.b32 %f57, %r98;\n"
    "  add.f32   %f60, %f88, %f57;\n"
    "  mov.b32 %r104, %f89;\n"
    "  shfl.sync.bfly.b32 %r105, %r104, %r107, %r136, %r137;\n"
    "  mov.b32 %f59, %r105;\n"
    "  add.f32   %f62, %f89, %f59;\n"
    "  mov.b32 %r111, %f60;\n"
    "  mov.u32   %r121, 2;\n"
    "  shfl.sync.bfly.b32 %r112, %r111, %r121, %r136, %r137;\n"
    "  mov.b32 %f61, %r112;\n"
    "  add.f32   %f64, %f60, %f61;\n"
    "  mov.b32 %r118, %f62;\n"
    "  shfl.sync.bfly.b32 %r119, %r118, %r121, %r136, %r137;\n"
    "  mov.b32 %f63, %r119;\n"
    "  add.f32   %f66, %f62, %f63;\n"
    "  mov.b32 %r125, %f64;\n"
    "  mov.u32   %r135, 1;\n"
    "  shfl.sync.bfly.b32 %r126, %r125, %r135, %r136, %r137;\n"
    "  mov.b32 %f65, %r126;\n"
    "  add.f32   %f17, %f64, %f65;\n"
    "  mov.b32 %r132, %f66;\n"
    "  shfl.sync.bfly.b32 %r133, %r132, %r135, %r136, %r137;\n"
    "  mov.b32 %f67, %r133;\n"
    "  add.f32   %f18, %f66, %f67;\n"
    "  @%p6 bra   $L__BB20_15;\n"
    "  cvt.rn.f32.u32   %f73, %r7;\n"
    "  div.rn.f32 %f68, %f17, %f73;\n"
    "  st.shared.f32   [_ZZ19etbe_ln_res_bwd_f32E2s1], %f68;\n"
    "  div.rn.f32 %f71, %f18, %f73;\n"
    "  st.shared.f32   [_ZZ19etbe_ln_res_bwd_f32E2s2], %f71;\n"
    "$L__BB20_15:\n"
    "  bar.sync 0;\n"
    "  @%p2 bra   $L__BB20_18;\n"
    "  ld.shared.f32   %f19, [_ZZ19etbe_ln_res_bwd_f32E2s1];\n"
    "  ld.shared.f32   %f20, [_ZZ19etbe_ln_res_bwd_f32E2s2];\n"
    "  cvta.to.global.u64   %rd3, %rd12;\n"
    "  cvta.to.global.u64   %rd4, %rd9;\n"
    "  cvta.to.global.u64   %rd5, %rd8;\n"
    "  cvta.to.global.u64   %rd6, %rd7;\n"
    "$L__BB20_17:\n"
    "  cvt.u64.u32   %rd33, %r141;\n"
    "  add.s64   %rd34, %rd1, %rd33;\n"
    "  shl.b64   %rd35, %rd34, 2;\n"
    "  add.s64   %rd36, %rd6, %rd35;\n"
    "  add.s64   %rd37, %rd5, %rd35;\n"
    "  ld.global.nc.f32   %f74, [%rd37];\n"
    "  sub.f32   %f75, %f74, %f1;\n"
    "  mul.f32   %f76, %f2, %f75;\n"
    "  mul.wide.u32   %rd38, %r141, 4;\n"
    "  add.s64   %rd39, %rd4, %rd38;\n"
    "  ld.global.nc.f32   %f77, [%rd39];\n"
    "  ld.global.nc.f32   %f78, [%rd36];\n"
    "  mul.f32   %f79, %f78, %f77;\n"
    "  sub.f32   %f80, %f79, %f19;\n"
    "  mul.f32   %f81, %f20, %f76;\n"
    "  sub.f32   %f82, %f80, %f81;\n"
    "  mul.f32   %f83, %f2, %f82;\n"
    "  add.s64   %rd40, %rd3, %rd35;\n"
    "  st.global.f32   [%rd40], %f83;\n"
    "  add.s32   %r141, %r141, 256;\n"
    "  setp.lt.u32   %p11, %r141, %r7;\n"
    "  @%p11 bra   $L__BB20_17;\n"
    "$L__BB20_18:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_gather_dirty_bf16(\n"
    "  .param .u64 etbe_gather_dirty_bf16_param_0,\n"
    "  .param .u64 etbe_gather_dirty_bf16_param_1,\n"
    "  .param .u64 etbe_gather_dirty_bf16_param_2,\n"
    "  .param .u64 etbe_gather_dirty_bf16_param_3,\n"
    "  .param .u64 etbe_gather_dirty_bf16_param_4,\n"
    "  .param .u64 etbe_gather_dirty_bf16_param_5,\n"
    "  .param .u64 etbe_gather_dirty_bf16_param_6,\n"
    "  .param .u32 etbe_gather_dirty_bf16_param_7,\n"
    "  .param .u32 etbe_gather_dirty_bf16_param_8,\n"
    "  .param .u64 etbe_gather_dirty_bf16_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<9>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<2>;\n"
    "  .reg .b32   %r<18>;\n"
    "  .reg .b64   %rd<38>;\n"
    "  ld.param.u64   %rd9, [etbe_gather_dirty_bf16_param_0];\n"
    "  ld.param.u64   %rd10, [etbe_gather_dirty_bf16_param_1];\n"
    "  ld.param.u64   %rd11, [etbe_gather_dirty_bf16_param_2];\n"
    "  ld.param.u64   %rd16, [etbe_gather_dirty_bf16_param_3];\n"
    "  ld.param.u64   %rd12, [etbe_gather_dirty_bf16_param_4];\n"
    "  ld.param.u64   %rd13, [etbe_gather_dirty_bf16_param_5];\n"
    "  ld.param.u64   %rd14, [etbe_gather_dirty_bf16_param_6];\n"
    "  ld.param.u32   %r10, [etbe_gather_dirty_bf16_param_7];\n"
    "  ld.param.u32   %r8, [etbe_gather_dirty_bf16_param_8];\n"
    "  ld.param.u64   %rd15, [etbe_gather_dirty_bf16_param_9];\n"
    "  cvta.to.global.u64   %rd17, %rd16;\n"
    "  ld.global.nc.u32   %r11, [%rd17];\n"
    "  min.u32   %r12, %r11, %r10;\n"
    "  mov.u32 %r9, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r9, %r12;\n"
    "  @%p1 bra   $L__BB21_12;\n"
    "  cvta.to.global.u64   %rd18, %rd11;\n"
    "  mul.wide.u32   %rd19, %r9, 4;\n"
    "  add.s64   %rd20, %rd18, %rd19;\n"
    "  ld.global.nc.u32   %r2, [%rd20];\n"
    "  mov.u32 %r16, %tid.x;\n"
    "  mul.wide.u32   %rd1, %r9, %r8;\n"
    "  cvt.u64.u32   %rd2, %r2;\n"
    "  setp.lt.u64   %p2, %rd2, %rd15;\n"
    "  cvta.to.global.u64   %rd21, %rd14;\n"
    "  add.s64   %rd3, %rd21, %rd19;\n"
    "  cvta.to.global.u64   %rd22, %rd13;\n"
    "  add.s64   %rd4, %rd22, %rd19;\n"
    "  @%p2 bra   $L__BB21_7;\n"
    "  bra.uni   $L__BB21_2;\n"
    "$L__BB21_7:\n"
    "  setp.ne.s32   %p6, %r16, 0;\n"
    "  @%p6 bra   $L__BB21_9;\n"
    "  st.global.u32   [%rd3], %r2;\n"
    "  cvta.to.global.u64   %rd27, %rd10;\n"
    "  shl.b64   %rd28, %rd2, 2;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  ld.global.nc.f32   %f1, [%rd29];\n"
    "  st.global.f32   [%rd4], %f1;\n"
    "$L__BB21_9:\n"
    "  setp.ge.u32   %p7, %r16, %r8;\n"
    "  @%p7 bra   $L__BB21_12;\n"
    "  cvta.to.global.u64   %rd6, %rd12;\n"
    "  cvta.to.global.u64   %rd7, %rd9;\n"
    "  cvt.u64.u32   %rd30, %r8;\n"
    "  mul.lo.s64   %rd8, %rd2, %rd30;\n"
    "$L__BB21_11:\n"
    "  cvt.u64.u32   %rd31, %r16;\n"
    "  add.s64   %rd32, %rd8, %rd31;\n"
    "  shl.b64   %rd33, %rd32, 1;\n"
    "  add.s64   %rd34, %rd7, %rd33;\n"
    "  ld.global.nc.u16   %rs2, [%rd34];\n"
    "  add.s64   %rd35, %rd1, %rd31;\n"
    "  shl.b64   %rd36, %rd35, 1;\n"
    "  add.s64   %rd37, %rd6, %rd36;\n"
    "  st.global.u16   [%rd37], %rs2;\n"
    "  add.s32   %r16, %r16, 256;\n"
    "  setp.lt.u32   %p8, %r16, %r8;\n"
    "  @%p8 bra   $L__BB21_11;\n"
    "  bra.uni   $L__BB21_12;\n"
    "$L__BB21_2:\n"
    "  setp.ne.s32   %p3, %r16, 0;\n"
    "  @%p3 bra   $L__BB21_4;\n"
    "  mov.u32   %r14, -1;\n"
    "  st.global.u32   [%rd3], %r14;\n"
    "  mov.u32   %r15, 0;\n"
    "  st.global.u32   [%rd4], %r15;\n"
    "$L__BB21_4:\n"
    "  setp.ge.u32   %p4, %r16, %r8;\n"
    "  @%p4 bra   $L__BB21_12;\n"
    "  cvta.to.global.u64   %rd5, %rd12;\n"
    "$L__BB21_6:\n"
    "  cvt.u64.u32   %rd23, %r16;\n"
    "  add.s64   %rd24, %rd1, %rd23;\n"
    "  shl.b64   %rd25, %rd24, 1;\n"
    "  add.s64   %rd26, %rd5, %rd25;\n"
    "  mov.u16   %rs1, 0;\n"
    "  st.global.u16   [%rd26], %rs1;\n"
    "  add.s32   %r16, %r16, 256;\n"
    "  setp.lt.u32   %p5, %r16, %r8;\n"
    "  @%p5 bra   $L__BB21_6;\n"
    "$L__BB21_12:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_gather_dirty_f32(\n"
    "  .param .u64 etbe_gather_dirty_f32_param_0,\n"
    "  .param .u64 etbe_gather_dirty_f32_param_1,\n"
    "  .param .u64 etbe_gather_dirty_f32_param_2,\n"
    "  .param .u64 etbe_gather_dirty_f32_param_3,\n"
    "  .param .u64 etbe_gather_dirty_f32_param_4,\n"
    "  .param .u64 etbe_gather_dirty_f32_param_5,\n"
    "  .param .u64 etbe_gather_dirty_f32_param_6,\n"
    "  .param .u32 etbe_gather_dirty_f32_param_7,\n"
    "  .param .u32 etbe_gather_dirty_f32_param_8,\n"
    "  .param .u64 etbe_gather_dirty_f32_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<9>;\n"
    "  .reg .f32   %f<3>;\n"
    "  .reg .b32   %r<19>;\n"
    "  .reg .b64   %rd<38>;\n"
    "  ld.param.u64   %rd9, [etbe_gather_dirty_f32_param_0];\n"
    "  ld.param.u64   %rd10, [etbe_gather_dirty_f32_param_1];\n"
    "  ld.param.u64   %rd11, [etbe_gather_dirty_f32_param_2];\n"
    "  ld.param.u64   %rd16, [etbe_gather_dirty_f32_param_3];\n"
    "  ld.param.u64   %rd12, [etbe_gather_dirty_f32_param_4];\n"
    "  ld.param.u64   %rd13, [etbe_gather_dirty_f32_param_5];\n"
    "  ld.param.u64   %rd14, [etbe_gather_dirty_f32_param_6];\n"
    "  ld.param.u32   %r10, [etbe_gather_dirty_f32_param_7];\n"
    "  ld.param.u32   %r8, [etbe_gather_dirty_f32_param_8];\n"
    "  ld.param.u64   %rd15, [etbe_gather_dirty_f32_param_9];\n"
    "  cvta.to.global.u64   %rd17, %rd16;\n"
    "  ld.global.nc.u32   %r11, [%rd17];\n"
    "  min.u32   %r12, %r11, %r10;\n"
    "  mov.u32 %r9, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r9, %r12;\n"
    "  @%p1 bra   $L__BB22_12;\n"
    "  cvta.to.global.u64   %rd18, %rd11;\n"
    "  mul.wide.u32   %rd19, %r9, 4;\n"
    "  add.s64   %rd20, %rd18, %rd19;\n"
    "  ld.global.nc.u32   %r2, [%rd20];\n"
    "  mov.u32 %r17, %tid.x;\n"
    "  mul.wide.u32   %rd1, %r9, %r8;\n"
    "  cvt.u64.u32   %rd2, %r2;\n"
    "  setp.lt.u64   %p2, %rd2, %rd15;\n"
    "  cvta.to.global.u64   %rd21, %rd14;\n"
    "  add.s64   %rd3, %rd21, %rd19;\n"
    "  cvta.to.global.u64   %rd22, %rd13;\n"
    "  add.s64   %rd4, %rd22, %rd19;\n"
    "  @%p2 bra   $L__BB22_7;\n"
    "  bra.uni   $L__BB22_2;\n"
    "$L__BB22_7:\n"
    "  setp.ne.s32   %p6, %r17, 0;\n"
    "  @%p6 bra   $L__BB22_9;\n"
    "  st.global.u32   [%rd3], %r2;\n"
    "  cvta.to.global.u64   %rd27, %rd10;\n"
    "  shl.b64   %rd28, %rd2, 2;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  ld.global.nc.f32   %f1, [%rd29];\n"
    "  st.global.f32   [%rd4], %f1;\n"
    "$L__BB22_9:\n"
    "  setp.ge.u32   %p7, %r17, %r8;\n"
    "  @%p7 bra   $L__BB22_12;\n"
    "  cvta.to.global.u64   %rd6, %rd12;\n"
    "  cvta.to.global.u64   %rd7, %rd9;\n"
    "  cvt.u64.u32   %rd30, %r8;\n"
    "  mul.lo.s64   %rd8, %rd2, %rd30;\n"
    "$L__BB22_11:\n"
    "  cvt.u64.u32   %rd31, %r17;\n"
    "  add.s64   %rd32, %rd8, %rd31;\n"
    "  shl.b64   %rd33, %rd32, 2;\n"
    "  add.s64   %rd34, %rd7, %rd33;\n"
    "  ld.global.nc.f32   %f2, [%rd34];\n"
    "  add.s64   %rd35, %rd1, %rd31;\n"
    "  shl.b64   %rd36, %rd35, 2;\n"
    "  add.s64   %rd37, %rd6, %rd36;\n"
    "  st.global.f32   [%rd37], %f2;\n"
    "  add.s32   %r17, %r17, 256;\n"
    "  setp.lt.u32   %p8, %r17, %r8;\n"
    "  @%p8 bra   $L__BB22_11;\n"
    "  bra.uni   $L__BB22_12;\n"
    "$L__BB22_2:\n"
    "  setp.ne.s32   %p3, %r17, 0;\n"
    "  @%p3 bra   $L__BB22_4;\n"
    "  mov.u32   %r14, -1;\n"
    "  st.global.u32   [%rd3], %r14;\n"
    "  mov.u32   %r15, 0;\n"
    "  st.global.u32   [%rd4], %r15;\n"
    "$L__BB22_4:\n"
    "  setp.ge.u32   %p4, %r17, %r8;\n"
    "  @%p4 bra   $L__BB22_12;\n"
    "  cvta.to.global.u64   %rd5, %rd12;\n"
    "$L__BB22_6:\n"
    "  cvt.u64.u32   %rd23, %r17;\n"
    "  add.s64   %rd24, %rd1, %rd23;\n"
    "  shl.b64   %rd25, %rd24, 2;\n"
    "  add.s64   %rd26, %rd5, %rd25;\n"
    "  mov.u32   %r16, 0;\n"
    "  st.global.u32   [%rd26], %r16;\n"
    "  add.s32   %r17, %r17, 256;\n"
    "  setp.lt.u32   %p5, %r17, %r8;\n"
    "  @%p5 bra   $L__BB22_6;\n"
    "$L__BB22_12:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_scatter_dirty_bf16(\n"
    "  .param .u64 etbe_scatter_dirty_bf16_param_0,\n"
    "  .param .u64 etbe_scatter_dirty_bf16_param_1,\n"
    "  .param .u64 etbe_scatter_dirty_bf16_param_2,\n"
    "  .param .u64 etbe_scatter_dirty_bf16_param_3,\n"
    "  .param .u64 etbe_scatter_dirty_bf16_param_4,\n"
    "  .param .u32 etbe_scatter_dirty_bf16_param_5,\n"
    "  .param .u32 etbe_scatter_dirty_bf16_param_6,\n"
    "  .param .u64 etbe_scatter_dirty_bf16_param_7,\n"
    "  .param .u64 etbe_scatter_dirty_bf16_param_8,\n"
    "  .param .u64 etbe_scatter_dirty_bf16_param_9,\n"
    "  .param .u64 etbe_scatter_dirty_bf16_param_10\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<9>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<2>;\n"
    "  .reg .b32   %r<11>;\n"
    "  .reg .b64   %rd<37>;\n"
    "  ld.param.u64   %rd8, [etbe_scatter_dirty_bf16_param_0];\n"
    "  ld.param.u64   %rd9, [etbe_scatter_dirty_bf16_param_1];\n"
    "  ld.param.u64   %rd10, [etbe_scatter_dirty_bf16_param_2];\n"
    "  ld.param.u64   %rd11, [etbe_scatter_dirty_bf16_param_3];\n"
    "  ld.param.u64   %rd12, [etbe_scatter_dirty_bf16_param_4];\n"
    "  ld.param.u32   %r8, [etbe_scatter_dirty_bf16_param_5];\n"
    "  ld.param.u32   %r6, [etbe_scatter_dirty_bf16_param_6];\n"
    "  ld.param.u64   %rd13, [etbe_scatter_dirty_bf16_param_7];\n"
    "  ld.param.u64   %rd14, [etbe_scatter_dirty_bf16_param_8];\n"
    "  ld.param.u64   %rd15, [etbe_scatter_dirty_bf16_param_9];\n"
    "  ld.param.u64   %rd16, [etbe_scatter_dirty_bf16_param_10];\n"
    "  mov.u32 %r7, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r7, %r8;\n"
    "  @%p1 bra   $L__BB23_8;\n"
    "  cvta.to.global.u64   %rd17, %rd10;\n"
    "  cvt.u64.u32   %rd1, %r7;\n"
    "  mul.wide.u32   %rd18, %r7, 4;\n"
    "  add.s64   %rd19, %rd17, %rd18;\n"
    "  ld.global.nc.u32   %r2, [%rd19];\n"
    "  setp.eq.s32   %p2, %r2, -1;\n"
    "  @%p2 bra   $L__BB23_8;\n"
    "  cvt.u64.u32   %rd20, %r2;\n"
    "  add.s64   %rd2, %rd20, %rd13;\n"
    "  setp.lt.u64   %p3, %rd2, %rd14;\n"
    "  add.s64   %rd21, %rd15, %rd14;\n"
    "  setp.ge.u64   %p4, %rd2, %rd21;\n"
    "  or.pred    %p5, %p3, %p4;\n"
    "  @%p5 bra   $L__BB23_8;\n"
    "  sub.s64   %rd22, %rd2, %rd14;\n"
    "  add.s64   %rd3, %rd22, %rd16;\n"
    "  mov.u32 %r10, %tid.x;\n"
    "  setp.ne.s32   %p6, %r10, 0;\n"
    "  @%p6 bra   $L__BB23_5;\n"
    "  cvta.to.global.u64   %rd23, %rd12;\n"
    "  shl.b64   %rd24, %rd1, 2;\n"
    "  add.s64   %rd25, %rd23, %rd24;\n"
    "  ld.global.nc.f32   %f1, [%rd25];\n"
    "  cvta.to.global.u64   %rd26, %rd9;\n"
    "  shl.b64   %rd27, %rd3, 2;\n"
    "  add.s64   %rd28, %rd26, %rd27;\n"
    "  st.global.f32   [%rd28], %f1;\n"
    "$L__BB23_5:\n"
    "  setp.ge.u32   %p7, %r10, %r6;\n"
    "  @%p7 bra   $L__BB23_8;\n"
    "  cvt.u64.u32   %rd29, %r6;\n"
    "  cvta.to.global.u64   %rd4, %rd8;\n"
    "  cvta.to.global.u64   %rd5, %rd11;\n"
    "  mul.lo.s64   %rd6, %rd3, %rd29;\n"
    "  mul.lo.s64   %rd7, %rd1, %rd29;\n"
    "$L__BB23_7:\n"
    "  cvt.u64.u32   %rd30, %r10;\n"
    "  add.s64   %rd31, %rd7, %rd30;\n"
    "  shl.b64   %rd32, %rd31, 1;\n"
    "  add.s64   %rd33, %rd5, %rd32;\n"
    "  ld.global.nc.u16   %rs1, [%rd33];\n"
    "  add.s64   %rd34, %rd6, %rd30;\n"
    "  shl.b64   %rd35, %rd34, 1;\n"
    "  add.s64   %rd36, %rd4, %rd35;\n"
    "  st.global.u16   [%rd36], %rs1;\n"
    "  add.s32   %r10, %r10, 256;\n"
    "  setp.lt.u32   %p8, %r10, %r6;\n"
    "  @%p8 bra   $L__BB23_7;\n"
    "$L__BB23_8:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry etbe_scatter_dirty_f32(\n"
    "  .param .u64 etbe_scatter_dirty_f32_param_0,\n"
    "  .param .u64 etbe_scatter_dirty_f32_param_1,\n"
    "  .param .u64 etbe_scatter_dirty_f32_param_2,\n"
    "  .param .u64 etbe_scatter_dirty_f32_param_3,\n"
    "  .param .u64 etbe_scatter_dirty_f32_param_4,\n"
    "  .param .u32 etbe_scatter_dirty_f32_param_5,\n"
    "  .param .u32 etbe_scatter_dirty_f32_param_6,\n"
    "  .param .u64 etbe_scatter_dirty_f32_param_7,\n"
    "  .param .u64 etbe_scatter_dirty_f32_param_8,\n"
    "  .param .u64 etbe_scatter_dirty_f32_param_9,\n"
    "  .param .u64 etbe_scatter_dirty_f32_param_10\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<9>;\n"
    "  .reg .f32   %f<3>;\n"
    "  .reg .b32   %r<11>;\n"
    "  .reg .b64   %rd<37>;\n"
    "  ld.param.u64   %rd8, [etbe_scatter_dirty_f32_param_0];\n"
    "  ld.param.u64   %rd9, [etbe_scatter_dirty_f32_param_1];\n"
    "  ld.param.u64   %rd10, [etbe_scatter_dirty_f32_param_2];\n"
    "  ld.param.u64   %rd11, [etbe_scatter_dirty_f32_param_3];\n"
    "  ld.param.u64   %rd12, [etbe_scatter_dirty_f32_param_4];\n"
    "  ld.param.u32   %r8, [etbe_scatter_dirty_f32_param_5];\n"
    "  ld.param.u32   %r6, [etbe_scatter_dirty_f32_param_6];\n"
    "  ld.param.u64   %rd13, [etbe_scatter_dirty_f32_param_7];\n"
    "  ld.param.u64   %rd14, [etbe_scatter_dirty_f32_param_8];\n"
    "  ld.param.u64   %rd15, [etbe_scatter_dirty_f32_param_9];\n"
    "  ld.param.u64   %rd16, [etbe_scatter_dirty_f32_param_10];\n"
    "  mov.u32 %r7, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r7, %r8;\n"
    "  @%p1 bra   $L__BB24_8;\n"
    "  cvta.to.global.u64   %rd17, %rd10;\n"
    "  cvt.u64.u32   %rd1, %r7;\n"
    "  mul.wide.u32   %rd18, %r7, 4;\n"
    "  add.s64   %rd19, %rd17, %rd18;\n"
    "  ld.global.nc.u32   %r2, [%rd19];\n"
    "  setp.eq.s32   %p2, %r2, -1;\n"
    "  @%p2 bra   $L__BB24_8;\n"
    "  cvt.u64.u32   %rd20, %r2;\n"
    "  add.s64   %rd2, %rd20, %rd13;\n"
    "  setp.lt.u64   %p3, %rd2, %rd14;\n"
    "  add.s64   %rd21, %rd15, %rd14;\n"
    "  setp.ge.u64   %p4, %rd2, %rd21;\n"
    "  or.pred    %p5, %p3, %p4;\n"
    "  @%p5 bra   $L__BB24_8;\n"
    "  sub.s64   %rd22, %rd2, %rd14;\n"
    "  add.s64   %rd3, %rd22, %rd16;\n"
    "  mov.u32 %r10, %tid.x;\n"
    "  setp.ne.s32   %p6, %r10, 0;\n"
    "  @%p6 bra   $L__BB24_5;\n"
    "  cvta.to.global.u64   %rd23, %rd12;\n"
    "  shl.b64   %rd24, %rd1, 2;\n"
    "  add.s64   %rd25, %rd23, %rd24;\n"
    "  ld.global.nc.f32   %f1, [%rd25];\n"
    "  cvta.to.global.u64   %rd26, %rd9;\n"
    "  shl.b64   %rd27, %rd3, 2;\n"
    "  add.s64   %rd28, %rd26, %rd27;\n"
    "  st.global.f32   [%rd28], %f1;\n"
    "$L__BB24_5:\n"
    "  setp.ge.u32   %p7, %r10, %r6;\n"
    "  @%p7 bra   $L__BB24_8;\n"
    "  cvt.u64.u32   %rd29, %r6;\n"
    "  cvta.to.global.u64   %rd4, %rd8;\n"
    "  cvta.to.global.u64   %rd5, %rd11;\n"
    "  mul.lo.s64   %rd6, %rd3, %rd29;\n"
    "  mul.lo.s64   %rd7, %rd1, %rd29;\n"
    "$L__BB24_7:\n"
    "  cvt.u64.u32   %rd30, %r10;\n"
    "  add.s64   %rd31, %rd7, %rd30;\n"
    "  shl.b64   %rd32, %rd31, 2;\n"
    "  add.s64   %rd33, %rd5, %rd32;\n"
    "  ld.global.nc.f32   %f2, [%rd33];\n"
    "  add.s64   %rd34, %rd6, %rd30;\n"
    "  shl.b64   %rd35, %rd34, 2;\n"
    "  add.s64   %rd36, %rd4, %rd35;\n"
    "  st.global.f32   [%rd36], %f2;\n"
    "  add.s32   %r10, %r10, 256;\n"
    "  setp.lt.u32   %p8, %r10, %r6;\n"
    "  @%p8 bra   $L__BB24_7;\n"
    "$L__BB24_8:\n"
    "  ret;\n"
    "}\n";

typedef struct {
    char magic[8];
    uint32_t version;
    uint32_t dtype;
    uint64_t step;
    uint32_t rank;
    uint32_t world_size;
    uint32_t n_dirty;
    uint32_t D;
    uint64_t src_global_base;
    uint32_t n_dense;
    uint32_t reserved;
    uint64_t dense_total_bytes;
    uint64_t payload_hash;
    uint64_t pad0;
} RtEtbeDeltaHeader;

_Static_assert(sizeof(RtEtbeDeltaHeader) == 80, "RtEtbeDeltaHeader must be 80 bytes");

typedef struct {
    RtPathRef pref;
    RtEtbeDeltaHeader hdr;
    uint64_t dense_sizes[RT_ETBE_MAX_DENSE];
    uint32_t max_dirty;
    uint32_t D;
    size_t elem_bytes;
    uint8_t *pinned_buf;
    size_t pinned_cap;
    bool pinned_is_cu;
    CUevent ev_d2h;
    /* ev_d2h was recorded after D2H copies that read the shared GPU gather buffer: the next gather (or a
     * recovery H2D into the same buffer) must be ordered after it. */
    bool ev_pending;
} RtEtbeDeltaSlot;

/* Per-context Elastic Giant-TBE state. It hangs off its RtState (st->etbe_state), never a process global:
 * each in-process FFI context (and the daemon's single session) owns its own module, persistent scratch,
 * GPU gather buffer and background delta writer, so no context can launch another context's functions,
 * touch its device buffers, or tear down its writer when it closes while other contexts stay live. */
typedef struct RtEtbeState {
    RtState *st;
    bool loaded;
    CUmodule mod;
    CUcontext ctx;
    CUfunction fn_init_bf16;
    CUfunction fn_init_f32;
    CUfunction fn_fwd_bf16;
    CUfunction fn_fwd_f32;
    CUfunction fn_emit_pairs;
    CUfunction fn_rs_hist;
    CUfunction fn_rs_scan;
    CUfunction fn_rs_scatter;
    CUfunction fn_find_runs;
    CUfunction fn_upd_bf16;
    CUfunction fn_upd_f32;
    CUfunction fn_unpack_bf16;
    CUfunction fn_unpack_f32;
    CUfunction fn_pack_bf16;
    CUfunction fn_pack_f32;
    CUfunction fn_scale_f32;
    CUfunction fn_scale_bf16;
    CUfunction fn_ln_fwd_bf16;
    CUfunction fn_ln_fwd_f32;
    CUfunction fn_ln_bwd_bf16;
    CUfunction fn_ln_bwd_f32;
    CUfunction fn_gather_bf16;
    CUfunction fn_gather_f32;
    CUfunction fn_scatter_bf16;
    CUfunction fn_scatter_f32;

    /* Persistent CUDA scratch for graph-capturable sort-based backward */
    CUdeviceptr scratch_ptr;
    size_t scratch_cap;
    /* Persistent GPU staging buffer for dirty-row gather (acc | rows | weights) and recovery H2D */
    CUdeviceptr gather_ptr;
    size_t gather_cap;

    /* Double-buffered non-blocking async delta checkpoint engine */
    bool dckpt_init;
    CUstream copy_stream;
    CUevent ev_compute;
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    RtEtbeDeltaSlot dslots[2];
    int next_slot;
    pthread_t writer_tid;
    pthread_mutex_t mu;
    pthread_cond_t cv_work;
    pthread_cond_t cv_done;
    bool mu_init;
    bool thread_started;
    bool thread_stop;
    int q_slots[2];
    int q_head;
    int q_count;
    bool slot_busy[2];
    char last_err[192];
    uint64_t total_snaps;
    double last_snap_ms;
    double last_disk_ms;
} RtEtbeState;

/* Process-wide delta temp-file sequence: in-process contexts may share one checkpoint directory, so temp
 * names (".etbd_<pid>_<seq>.tmp") must be unique across all contexts of the process. */
static _Atomic unsigned long long g_etbe_tmp_seq = 0;

static inline size_t rt_etbe_up16(size_t x) { return (x + 15u) & ~(size_t)15u; }
static inline size_t rt_etbe_up256(size_t x) { return (x + 255u) & ~(size_t)255u; }

/* True when st drives a live (non-mock) CUDA context, the only state in which driver calls are legal. */
static bool rt_etbe_cu_live(const RtState *st) {
    return st != NULL && st->is_cuda && st->cu.loaded && !st->cu.is_mock;
}

/* Overflow-checked a*b*c; false when the product does not fit 64 bits. */
static bool rt_etbe_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0;
    return !__builtin_mul_overflow(a, b, &t) && !__builtin_mul_overflow(t, c, out);
}

/* Returns st's ETBE state, creating it on first use when create is set (NULL on OOM or when absent). */
static RtEtbeState *rt_etbe_state(RtState *st, bool create) {
    RtEtbeState *E = (RtEtbeState *)st->etbe_state;
    if (E != NULL || !create) return E;
    E = (RtEtbeState *)calloc(1, sizeof(*E));
    if (E == NULL) return NULL;
    E->st = st;
    st->etbe_state = E;
    return E;
}

static double rt_etbe_now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

static uint64_t rt_etbe_hash64(uint64_t h, const void *buf, size_t n) {
    const uint8_t *p = (const uint8_t *)buf;
    size_t i = 0;
    while (i + 8u <= n) {
        uint64_t w = 0;
        memcpy(&w, p + i, 8u);
        h ^= w;
        h *= 0x9e3779b185ebca87ULL;
        h ^= (h >> 33);
        i += 8u;
    }
    while (i < n) {
        h ^= (uint64_t)p[i++];
        h *= 1099511628211ULL;
    }
    return h;
}

static bool rt_etbe_write_all_fd(int fd, const uint8_t *buf, size_t n) {
    size_t off = 0;
    while (off < n) {
        ssize_t w = write(fd, buf + off, n - off);
        if (w < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (w == 0) return false;
        off += (size_t)w;
    }
    return true;
}

static bool rt_etbe_pread_all_fd(int fd, uint8_t *buf, size_t n, off_t off) {
    size_t done = 0;
    while (done < n) {
        ssize_t r = pread(fd, buf + done, n - done, off + (off_t)done);
        if (r < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (r == 0) return false;
        done += (size_t)r;
    }
    return true;
}

/* Loads the ETBE module into st's own context (once) and returns st's state, or NULL with an error set. */
static RtEtbeState *rt_etbe_ensure_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_etbe_cu_live(st)) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "ETBE requires live CUDA runtime");
        return NULL;
    }
    RtEtbeState *E = rt_etbe_state(st, true);
    if (E == NULL) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ETBE state allocation failed");
        return NULL;
    }
    if (E->loaded && E->mod) {
        if (E->ctx == st->cu.ctx) return E;
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "ETBE state is bound to a different CUDA context");
        return NULL;
    }
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE module must be loaded before CUDA Graph capture (call ETBE_PREPARE)");
        return NULL;
    }
    CUmodule mod = NULL;
    CUresult cr = st->cu.cuModuleLoadDataEx(&mod, RT_ETBE_PTX, 0, NULL, NULL);
    if (cr != CUDA_SUCCESS || !mod) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "ETBE cuModuleLoadData failed (%d)", (int)cr);
        return NULL;
    }
    struct { const char *name; CUfunction *dst; } syms[] = {
        { "etbe_init_tables_bf16", &E->fn_init_bf16 },
        { "etbe_init_tables_f32", &E->fn_init_f32 },
        { "etbe_fwd_bf16_warp", &E->fn_fwd_bf16 },
        { "etbe_fwd_f32_warp", &E->fn_fwd_f32 },
        { "etbe_bwd_emit_pairs", &E->fn_emit_pairs },
        { "etbe_rs_hist", &E->fn_rs_hist },
        { "etbe_rs_scan", &E->fn_rs_scan },
        { "etbe_rs_scatter", &E->fn_rs_scatter },
        { "etbe_bwd_find_runs", &E->fn_find_runs },
        { "etbe_bwd_update_bf16_warp", &E->fn_upd_bf16 },
        { "etbe_bwd_update_f32_warp", &E->fn_upd_f32 },
        { "etbe_unpack_var_bf16", &E->fn_unpack_bf16 },
        { "etbe_unpack_var_f32", &E->fn_unpack_f32 },
        { "etbe_pack_var_bf16", &E->fn_pack_bf16 },
        { "etbe_pack_var_f32", &E->fn_pack_f32 },
        { "etbe_scale_inplace_f32", &E->fn_scale_f32 },
        { "etbe_scale_inplace_bf16", &E->fn_scale_bf16 },
        { "etbe_ln_res_fwd_bf16", &E->fn_ln_fwd_bf16 },
        { "etbe_ln_res_fwd_f32", &E->fn_ln_fwd_f32 },
        { "etbe_ln_res_bwd_bf16", &E->fn_ln_bwd_bf16 },
        { "etbe_ln_res_bwd_f32", &E->fn_ln_bwd_f32 },
        { "etbe_gather_dirty_bf16", &E->fn_gather_bf16 },
        { "etbe_gather_dirty_f32", &E->fn_gather_f32 },
        { "etbe_scatter_dirty_bf16", &E->fn_scatter_bf16 },
        { "etbe_scatter_dirty_f32", &E->fn_scatter_f32 },
    };
    for (size_t i = 0; i < sizeof(syms) / sizeof(syms[0]); ++i) {
        cr = st->cu.cuModuleGetFunction(syms[i].dst, mod, syms[i].name);
        if (cr != CUDA_SUCCESS || !*syms[i].dst) {
            st->cu.cuModuleUnload(mod);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "ETBE missing kernel %s (%d)", syms[i].name, (int)cr);
            return NULL;
        }
    }
    E->mod = mod;
    E->ctx = st->cu.ctx;
    E->loaded = true;
    return E;
}

static bool rt_etbe_ensure_scratch(RtState *st, RtEtbeState *E, size_t need, char *errcode, char *errbuf,
                                   size_t errsz) {
    if (need <= E->scratch_cap && E->scratch_ptr) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE scratch too small during capture (need=%zu cap=%zu; pre-size via ETBE_PREPARE)",
                 need, E->scratch_cap);
        return false;
    }
    if (E->scratch_ptr) {
        (void)rt_cuda_sync(st);
        st->cu.cuMemFree_v2(E->scratch_ptr);
        E->scratch_ptr = 0;
        E->scratch_cap = 0;
    }
    size_t alloc_sz = rt_etbe_up256(need);
    if (st->cu.cuMemAlloc_v2(&E->scratch_ptr, alloc_sz) != CUDA_SUCCESS) {
        E->scratch_ptr = 0;
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ETBE scratch alloc failed (%zu bytes)", alloc_sz);
        return false;
    }
    E->scratch_cap = alloc_sz;
    return true;
}

/* Drains every reader of the GPU gather buffer: queued background writes (their D2H events), the copy
 * stream, and the compute stream. Required before the buffer is freed or overwritten by a synchronous H2D. */
static void rt_etbe_quiesce(RtState *st, RtEtbeState *E) {
    if (E->mu_init) {
        pthread_mutex_lock(&E->mu);
        while (E->thread_started && (E->slot_busy[0] || E->slot_busy[1] || E->q_count > 0)) {
            pthread_cond_wait(&E->cv_done, &E->mu);
        }
        pthread_mutex_unlock(&E->mu);
    }
    if (E->copy_stream && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(E->copy_stream);
    (void)rt_cuda_sync(st);
    E->dslots[0].ev_pending = false;
    E->dslots[1].ev_pending = false;
}

static bool rt_etbe_ensure_gather(RtState *st, RtEtbeState *E, size_t need, char *errcode, char *errbuf,
                                  size_t errsz) {
    if (need <= E->gather_cap && E->gather_ptr) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE gather buffer cannot grow during CUDA Graph capture");
        return false;
    }
    if (E->gather_ptr) {
        rt_etbe_quiesce(st, E);
        st->cu.cuMemFree_v2(E->gather_ptr);
        E->gather_ptr = 0;
        E->gather_cap = 0;
    }
    size_t alloc_sz = rt_etbe_up256(need);
    if (st->cu.cuMemAlloc_v2(&E->gather_ptr, alloc_sz) != CUDA_SUCCESS) {
        E->gather_ptr = 0;
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ETBE gather alloc failed (%zu bytes)", alloc_sz);
        return false;
    }
    E->gather_cap = alloc_sz;
    return true;
}

static bool rt_etbe_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz,
                           unsigned bx, void **params, const char *tag,
                           char *errcode, char *errbuf, size_t errsz) {
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "ETBE %s launch failed (%d)", tag, (int)cr);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static int rt_etbe_parse_u32_csv(const char *csv, int expect_n, uint32_t *out) {
    char buf[512];
    size_t slen = strlen(csv);
    if (slen == 0 || slen >= sizeof(buf)) return -1;
    memcpy(buf, csv, slen + 1u);
    int n = 0;
    char *p = buf;
    while (p && *p) {
        if (n >= expect_n) return -1;
        char *comma = strchr(p, ',');
        if (comma) *comma = '\0';
        uint64_t v = 0;
        if (!rt_parse_u64(p, &v) || v > UINT32_MAX) return -1;
        out[n++] = (uint32_t)v;
        p = comma ? (comma + 1) : NULL;
    }
    return (n == expect_n) ? n : -1;
}

static int rt_etbe_parse_u64_csv(const char *csv, int expect_n, uint64_t *out) {
    char buf[512];
    size_t slen = strlen(csv);
    if (slen == 0 || slen >= sizeof(buf)) return -1;
    memcpy(buf, csv, slen + 1u);
    int n = 0;
    char *p = buf;
    while (p && *p) {
        if (n >= expect_n) return -1;
        char *comma = strchr(p, ',');
        if (comma) *comma = '\0';
        uint64_t v = 0;
        if (!rt_parse_u64(p, &v)) return -1;
        out[n++] = v;
        p = comma ? (comma + 1) : NULL;
    }
    return (n == expect_n) ? n : -1;
}

/* Writes one completed snapshot slot to disk (temp file + atomic rename inside the guarded directory). */
static bool rt_etbe_write_slot(RtEtbeDeltaSlot *ds, char *err, size_t errsz) {
    uint32_t actual_dirty = 0;
    memcpy(&actual_dirty, ds->pinned_buf, sizeof(uint32_t));
    if (actual_dirty > ds->max_dirty) actual_dirty = ds->max_dirty;
    ds->hdr.n_dirty = actual_dirty;

    size_t off_rows = 16u;
    size_t off_acc = off_rows + rt_etbe_up16((size_t)ds->max_dirty * 4u);
    size_t off_w = off_acc + rt_etbe_up16((size_t)ds->max_dirty * 4u);
    size_t off_dense = off_w + rt_etbe_up16((size_t)ds->max_dirty * (size_t)ds->D * ds->elem_bytes);

    size_t rows_bytes = (size_t)actual_dirty * 4u;
    size_t acc_bytes = (size_t)actual_dirty * 4u;
    size_t w_bytes = (size_t)actual_dirty * (size_t)ds->D * ds->elem_bytes;
    size_t dsz_bytes = (size_t)ds->hdr.n_dense * sizeof(uint64_t);

    uint64_t h = 14695981039346656037ULL;
    h = rt_etbe_hash64(h, ds->dense_sizes, dsz_bytes);
    h = rt_etbe_hash64(h, ds->pinned_buf + off_rows, rows_bytes);
    h = rt_etbe_hash64(h, ds->pinned_buf + off_acc, acc_bytes);
    h = rt_etbe_hash64(h, ds->pinned_buf + off_w, w_bytes);
    h = rt_etbe_hash64(h, ds->pinned_buf + off_dense, (size_t)ds->hdr.dense_total_bytes);
    ds->hdr.payload_hash = h;

    char tmp_name[NAME_MAX + 1];
    unsigned long long tag = atomic_fetch_add_explicit(&g_etbe_tmp_seq, 1ULL, memory_order_relaxed);
    int fd = rt_pg_create_tmp(&ds->pref, tag, tmp_name, sizeof(tmp_name));
    if (fd < 0) {
        snprintf(err, errsz, "openat tmp failed (errno=%d)", errno);
        return false;
    }
    bool ok = true;
    if (!rt_etbe_write_all_fd(fd, (const uint8_t *)&ds->hdr, sizeof(ds->hdr)) ||
        (dsz_bytes > 0 && !rt_etbe_write_all_fd(fd, (const uint8_t *)ds->dense_sizes, dsz_bytes)) ||
        (rows_bytes > 0 && !rt_etbe_write_all_fd(fd, ds->pinned_buf + off_rows, rows_bytes)) ||
        (acc_bytes > 0 && !rt_etbe_write_all_fd(fd, ds->pinned_buf + off_acc, acc_bytes)) ||
        (w_bytes > 0 && !rt_etbe_write_all_fd(fd, ds->pinned_buf + off_w, w_bytes)) ||
        (ds->hdr.dense_total_bytes > 0 &&
         !rt_etbe_write_all_fd(fd, ds->pinned_buf + off_dense, (size_t)ds->hdr.dense_total_bytes))) {
        ok = false;
        snprintf(err, errsz, "write delta payload failed (errno=%d)", errno);
    }
    if (ok && fsync(fd) != 0) {
        ok = false;
        snprintf(err, errsz, "fsync tmp failed (errno=%d)", errno);
    }
    if (close(fd) != 0 && ok) {
        ok = false;
        snprintf(err, errsz, "close tmp failed (errno=%d)", errno);
    }
    if (!ok) {
        unlinkat(ds->pref.dirfd, tmp_name, 0);
        return false;
    }
    const char *cmsg = NULL;
    if (!rt_pg_commit_tmp(&ds->pref, tmp_name, &cmsg)) {
        snprintf(err, errsz, "%s", cmsg ? cmsg : RT_PG_MSG_REPLACE);
        return false;
    }
    return true;
}

/* Background writer of one context: waits for each queued slot's D2H event, then writes it to disk. */
static void *rt_etbe_delta_writer_main(void *arg) {
    RtEtbeState *E = (RtEtbeState *)arg;
    RtState *st = E->st;
    bool live = rt_etbe_cu_live(st);
    if (live && st->cu.ctx && st->cu.cuCtxSetCurrent) (void)st->cu.cuCtxSetCurrent(st->cu.ctx);
    for (;;) {
        pthread_mutex_lock(&E->mu);
        while (!E->thread_stop && E->q_count == 0) {
            pthread_cond_wait(&E->cv_work, &E->mu);
        }
        if (E->thread_stop && E->q_count == 0) {
            pthread_mutex_unlock(&E->mu);
            break;
        }
        int sidx = E->q_slots[E->q_head];
        E->q_head = (E->q_head + 1) & 1;
        E->q_count--;
        pthread_mutex_unlock(&E->mu);

        RtEtbeDeltaSlot *ds = &E->dslots[sidx];
        double t0 = rt_etbe_now_ms();
        bool ok = true;
        char err[192];
        err[0] = '\0';
        /* Wait for the async D2H event off the main training thread. */
        if (live && ds->ev_d2h && st->cu.cuEventSynchronize) {
            CUresult cr = st->cu.cuEventSynchronize(ds->ev_d2h);
            if (cr != CUDA_SUCCESS) {
                ok = false;
                snprintf(err, sizeof(err), "delta D2H event sync failed (%d)", (int)cr);
            }
        } else {
            ok = false;
            snprintf(err, sizeof(err), "delta D2H completion event unavailable");
        }
        if (ok) ok = rt_etbe_write_slot(ds, err, sizeof(err));
        double disk_ms = rt_etbe_now_ms() - t0;
        rt_pg_release(&ds->pref);

        pthread_mutex_lock(&E->mu);
        E->slot_busy[sidx] = false;
        E->last_disk_ms = disk_ms;
        if (!ok) snprintf(E->last_err, sizeof(E->last_err), "%s", err);
        pthread_cond_broadcast(&E->cv_done);
        pthread_mutex_unlock(&E->mu);
    }
    return NULL;
}

/* Destroys the delta engine's CUDA objects (copy stream, events) while st's context is still live. */
static void rt_etbe_dckpt_release_cuda(RtState *st, RtEtbeState *E) {
    bool cu_ok = rt_etbe_cu_live(st) && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck;
    for (int s = 0; s < 2; ++s) {
        if (E->dslots[s].ev_d2h && cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(E->dslots[s].ev_d2h);
        E->dslots[s].ev_d2h = NULL;
        E->dslots[s].ev_pending = false;
    }
    if (E->ev_compute && cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(E->ev_compute);
    E->ev_compute = NULL;
    if (E->copy_stream && cu_ok && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(E->copy_stream);
    E->copy_stream = NULL;
}

/* Creates the copy stream and the completion events of a live CUDA context (all or nothing). */
static bool rt_etbe_dckpt_init_cuda(RtState *st, RtEtbeState *E, char *errcode, char *errbuf, size_t errsz) {
    if (!st->cu.dl_handle || !st->cu.cuStreamCreate || !st->cu.cuEventCreate || !st->cu.cuEventRecord ||
        !st->cu.cuStreamWaitEvent || !st->cu.cuEventSynchronize) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: CUDA stream/event entry points unavailable");
        return false;
    }
    void *sym_a = dlsym(st->cu.dl_handle, "cuMemHostAlloc");
    void *sym_f = dlsym(st->cu.dl_handle, "cuMemFreeHost");
    memcpy(&E->cuMemHostAlloc, &sym_a, sizeof(sym_a));
    memcpy(&E->cuMemFreeHost, &sym_f, sizeof(sym_f));
    if (st->cu.cuStreamCreate(&E->copy_stream, 1u) != CUDA_SUCCESS || /* CU_STREAM_NON_BLOCKING */
        st->cu.cuEventCreate(&E->ev_compute, 2u) != CUDA_SUCCESS ||   /* CU_EVENT_DISABLE_TIMING */
        /* CU_EVENT_BLOCKING_SYNC | CU_EVENT_DISABLE_TIMING: the background writer sleeps in cuEventSynchronize
         * instead of spin-polling the driver next to the training thread's launches. */
        st->cu.cuEventCreate(&E->dslots[0].ev_d2h, 3u) != CUDA_SUCCESS ||
        st->cu.cuEventCreate(&E->dslots[1].ev_d2h, 3u) != CUDA_SUCCESS) {
        rt_etbe_dckpt_release_cuda(st, E);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: copy stream/event creation failed");
        return false;
    }
    return true;
}

/* Frees one slot's pinned staging buffer (a CUDA-pinned buffer only while its context is still live). */
static void rt_etbe_free_pinned(RtState *st, RtEtbeState *E, RtEtbeDeltaSlot *ds) {
    if (ds->pinned_buf) {
        bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
        if (!ds->pinned_is_cu) free(ds->pinned_buf);
        else if (rt_etbe_cu_live(st) && !st->poisoned && !cap_blocked && E->cuMemFreeHost)
            (void)E->cuMemFreeHost(ds->pinned_buf);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(ds->pinned_buf);
    }
    ds->pinned_buf = NULL;
    ds->pinned_cap = 0;
    ds->pinned_is_cu = false;
}

static bool rt_etbe_dckpt_ensure(RtState *st, size_t pinned_bytes, char *errcode, char *errbuf, size_t errsz) {
    if (pinned_bytes == 0 || pinned_bytes > RT_ETBE_MAX_PINNED) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: invalid pinned_bytes (%zu)", pinned_bytes);
        return false;
    }
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT is not allowed during CUDA Graph capture");
        return false;
    }
    RtEtbeState *E = rt_etbe_state(st, true);
    if (E == NULL) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ETBE state allocation failed");
        return false;
    }
    if (!E->mu_init) {
        pthread_mutex_init(&E->mu, NULL);
        pthread_cond_init(&E->cv_work, NULL);
        pthread_cond_init(&E->cv_done, NULL);
        E->q_head = 0;
        E->q_count = 0;
        E->mu_init = true;
    }
    if (!E->dckpt_init) {
        if (rt_etbe_cu_live(st) && !rt_etbe_dckpt_init_cuda(st, E, errcode, errbuf, errsz)) return false;
        E->dckpt_init = true;
    }
    /* Wait for in-flight writers before resizing pinned buffers */
    pthread_mutex_lock(&E->mu);
    while (E->slot_busy[0] || E->slot_busy[1]) {
        pthread_cond_wait(&E->cv_done, &E->mu);
    }
    pthread_mutex_unlock(&E->mu);

    for (int s = 0; s < 2; ++s) {
        RtEtbeDeltaSlot *ds = &E->dslots[s];
        if (ds->pinned_buf && ds->pinned_cap >= pinned_bytes) continue;
        rt_etbe_free_pinned(st, E, ds);
        void *p = NULL;
        bool is_cu = false;
        if (E->cuMemHostAlloc && rt_etbe_cu_live(st) && E->cuMemHostAlloc(&p, pinned_bytes, 0u) == CUDA_SUCCESS && p) {
            is_cu = true;
        } else {
            p = malloc(pinned_bytes);
        }
        if (!p) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: failed allocating %zu bytes", pinned_bytes);
            return false;
        }
        ds->pinned_buf = (uint8_t *)p;
        ds->pinned_cap = pinned_bytes;
        ds->pinned_is_cu = is_cu;
    }

    if (!E->thread_started) {
        E->thread_stop = false;
        if (pthread_create(&E->writer_tid, NULL, rt_etbe_delta_writer_main, E) != 0) {
            strcpy(errcode, "ERR_IO");
            snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: failed spawning writer thread");
            return false;
        }
        E->thread_started = true;
    }
    return true;
}

/* Smallest pinned capacity of the two snapshot slots (a failed resize can leave them uneven). */
static size_t rt_etbe_pinned_cap(const RtEtbeState *E) {
    size_t a = E->dslots[0].pinned_buf ? E->dslots[0].pinned_cap : 0u;
    size_t b = E->dslots[1].pinned_buf ? E->dslots[1].pinned_cap : 0u;
    return a < b ? a : b;
}

/* Tears down only st's own ETBE state: joins its writer after draining queued snapshots, then frees its
 * pinned buffers, events, stream, scratch, gather buffer and module. Other in-process contexts keep theirs. */
static void rt_etbe_shutdown(RtState *st) {
    RtEtbeState *E = st ? (RtEtbeState *)st->etbe_state : NULL;
    if (E == NULL) return;
    if (E->thread_started) {
        pthread_mutex_lock(&E->mu);
        while (E->slot_busy[0] || E->slot_busy[1] || E->q_count > 0) {
            pthread_cond_wait(&E->cv_done, &E->mu);
        }
        E->thread_stop = true;
        pthread_cond_broadcast(&E->cv_work);
        pthread_mutex_unlock(&E->mu);
        pthread_join(E->writer_tid, NULL);
        E->thread_started = false;
    }
    for (int s = 0; s < 2; ++s) rt_etbe_free_pinned(st, E, &E->dslots[s]);
    rt_etbe_dckpt_release_cuda(st, E);
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (rt_etbe_cu_live(st) && !st->poisoned && !cap_blocked) {
        if (E->scratch_ptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(E->scratch_ptr);
        if (E->gather_ptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(E->gather_ptr);
        if (E->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(E->mod);
    } else if (cap_blocked && E->mod) {
        (void)rt_cublas_defer_stuck_handle((void *)E->mod);
    }
    if (E->mu_init) {
        pthread_cond_destroy(&E->cv_work);
        pthread_cond_destroy(&E->cv_done);
        pthread_mutex_destroy(&E->mu);
    }
    st->etbe_state = NULL;
    free(E);
}

/* Helper: log2 of power-of-two warp group size (returns -1 if unsupported). */
static int rt_etbe_warp_lg(RtDtype dt, uint32_t D) {
    if (dt == DT_BF16) {
        if (D == 32u) return 2;
        if (D == 64u) return 3;
        if (D == 128u) return 4;
        if (D == 256u) return 5;
        return -1;
    }
    if (dt == DT_F32) {
        if (D == 16u) return 2;
        if (D == 32u) return 3;
        if (D == 64u) return 4;
        if (D == 128u) return 5;
        return -1;
    }
    return -1;
}

/* -------------------------------------------------------------------------
 * RPC handlers: 1 = handled OK, -1 = handled ERROR (errcode/errbuf set)
 * ------------------------------------------------------------------------- */
#define RT_ETBE_FAIL(code, ...)                    \
    do {                                           \
        strcpy(errcode, (code));                   \
        snprintf(errbuf, errsz, __VA_ARGS__);      \
        return -1;                                 \
    } while (0)
#define RT_ETBE_ARGS RtState *st, char **toks, int ntoks, char *payload, size_t payload_sz, \
                     char *errcode, char *errbuf, size_t errsz

/* Parses a finite double token (strtod with full consumption). */
static bool rt_etbe_parse_f64(const char *tok, double *out) {
    char *ep = NULL;
    double v = strtod(tok, &ep);
    if (!ep || ep == tok || *ep != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* ETBE_PREPARE [scratch_bytes] */
static int rt_etbe_h_prepare(RT_ETBE_ARGS) {
    uint64_t sb = 0;
    if (ntoks > 4 || (ntoks == 4 && !rt_parse_u64(toks[3], &sb)))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_PREPARE expects optional [scratch_bytes]");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (sb > (uint64_t)SIZE_MAX / 2u) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_PREPARE: scratch_bytes too large");
    if (sb > 0 && !rt_etbe_ensure_scratch(st, E, (size_t)sb, errcode, errbuf, errsz)) return -1;
    snprintf(payload, payload_sz, "%zu", E->scratch_cap);
    return 1;
}

/* ETBE_INIT_TABLES <tables_h> <global_row_off> <n_rows> <D> <seed> <scale> */
static int rt_etbe_h_init_tables(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t th = 0, grow_off = 0, n_rows = 0, seed = 0;
    int D = 0;
    double scale_d = 0.0;
    if (ntoks != 9 || !rt_parse_u64(toks[3], &th) || !rt_parse_u64(toks[4], &grow_off) ||
        !rt_parse_u64(toks[5], &n_rows) || !rt_parse_int(toks[6], &D) || D <= 0 ||
        !rt_parse_u64(toks[7], &seed))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_INIT_TABLES expects <tables_h> <row_off> <n_rows> <D> <seed> <scale>");
    if (!rt_etbe_parse_f64(toks[8], &scale_d)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_INIT_TABLES: bad scale");
    RtSlot *tw = rt_lookup_handle(st, th);
    if (!tw || !tw->is_cuda || (tw->dtype != DT_BF16 && tw->dtype != DT_F32))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_INIT_TABLES: tables_h must be CUDA BF16 or F32");
    uint64_t need = 0;
    if (__builtin_mul_overflow(n_rows, (uint64_t)D, &need) || need > (uint64_t)tw->numel)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_INIT_TABLES: n_rows*D exceeds slot");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (need == 0) return 1;
    uint32_t Du = (uint32_t)D;
    float scf = (float)scale_d;
    CUdeviceptr pt = tw->dev_ptr;
    void *params[6] = { &pt, &grow_off, &n_rows, &Du, &seed, &scf };
    uint64_t blks = (need + 255ULL) / 256ULL;
    if (blks > 65535ULL) blks = 65535ULL;
    CUfunction fn = (tw->dtype == DT_BF16) ? E->fn_init_bf16 : E->fn_init_f32;
    return rt_etbe_launch(st, fn, (unsigned)blks, 1u, 1u, 256u, params, "INIT_TABLES", errcode, errbuf, errsz) ? 1 : -1;
}

/* Shared TBE bag geometry check (FWD and BWD_UPDATE): every derived size is overflow-checked, the bag count
 * fits the kernels' 32-bit warp index and B*out_F fits the backward's packed 32-bit output-row field. */
static bool rt_etbe_bag_geom(int B, int T, int D, int outF, int outFoff, uint64_t *n_bags, uint64_t *out_need) {
    if (B <= 0 || T <= 0 || D <= 0 || outF <= 0 || outFoff < 0 || (int64_t)outFoff + (int64_t)T > (int64_t)outF)
        return false;
    *n_bags = (uint64_t)B * (uint64_t)T;
    if (*n_bags >= (uint64_t)INT32_MAX || (uint64_t)B * (uint64_t)outF > (uint64_t)UINT32_MAX) return false;
    return rt_etbe_mul3((uint64_t)B, (uint64_t)outF, (uint64_t)D, out_need);
}

/* ETBE_FWD <tables> <row_offs> <indices> <offsets> <psw_or_0> <out> <B> <T> <D> <out_F> <out_f_off> <mean> */
static int rt_etbe_h_fwd(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t th = 0, roh = 0, ih = 0, oh = 0, pswh = 0, outh = 0, n_bags = 0, out_need = 0;
    int B = 0, T = 0, D = 0, outF = 0, outFoff = 0, mean = 0;
    if (ntoks != 15 || !rt_parse_u64(toks[3], &th) || !rt_parse_u64(toks[4], &roh) ||
        !rt_parse_u64(toks[5], &ih) || !rt_parse_u64(toks[6], &oh) ||
        !rt_parse_u64(toks[7], &pswh) || !rt_parse_u64(toks[8], &outh) ||
        !rt_parse_int(toks[9], &B) || !rt_parse_int(toks[10], &T) || !rt_parse_int(toks[11], &D) ||
        !rt_parse_int(toks[12], &outF) || !rt_parse_int(toks[13], &outFoff) || !rt_parse_int(toks[14], &mean) ||
        (mean != 0 && mean != 1) || !rt_etbe_bag_geom(B, T, D, outF, outFoff, &n_bags, &out_need))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_FWD bad args");
    RtSlot *tw = rt_lookup_handle(st, th);
    RtSlot *ro = rt_lookup_handle(st, roh);
    RtSlot *ix = rt_lookup_handle(st, ih);
    RtSlot *bo = rt_lookup_handle(st, oh);
    RtSlot *out = rt_lookup_handle(st, outh);
    RtSlot *psw = (pswh != 0) ? rt_lookup_handle(st, pswh) : NULL;
    if (!tw || !ro || !ix || !bo || !out || (pswh != 0 && !psw) ||
        !tw->is_cuda || !ro->is_cuda || !ix->is_cuda || !bo->is_cuda || !out->is_cuda ||
        (psw && (!psw->is_cuda || psw->dtype != DT_F32 || psw->numel < ix->numel)) ||
        tw->dtype != out->dtype || (tw->dtype != DT_BF16 && tw->dtype != DT_F32) ||
        ro->dtype != DT_I64 || ix->dtype != DT_I32 || bo->dtype != DT_I32)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_FWD slot/dtype mismatch");
    int lg = rt_etbe_warp_lg(tw->dtype, (uint32_t)D);
    if (lg < 0 || (tw->dev_ptr & 15u) != 0 || (out->dev_ptr & 15u) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_FWD requires warp-aligned D (BF16: 32/64/128/256; F32: 16/32/64/128)");
    uint64_t total_rows = (uint64_t)tw->numel / (uint64_t)D;
    if ((uint64_t)ro->numel < (uint64_t)T || (uint64_t)bo->numel < n_bags + 1ULL ||
        (uint64_t)out->numel < out_need || total_rows >= (uint64_t)INT32_MAX ||
        (uint64_t)ix->numel > (uint64_t)INT32_MAX)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_FWD buffer bounds error");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    CUdeviceptr pt = tw->dev_ptr, pro = ro->dev_ptr, pix = ix->dev_ptr, pbo = bo->dev_ptr,
                ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0, pout = out->dev_ptr;
    uint32_t Bu = (uint32_t)B, Tu = (uint32_t)T, Du = (uint32_t)D, oFu = (uint32_t)outF,
             oFoffu = (uint32_t)outFoff, mu = (uint32_t)mean, nnzu = (uint32_t)ix->numel, lgu = (uint32_t)lg;
    void *params[15] = { &pt, &pro, &pix, &pbo, &ppsw, &pout, &Bu, &Tu, &Du, &oFu, &oFoffu,
                         &mu, &total_rows, &nnzu, &lgu };
    uint64_t gpb = 256ULL >> lg;
    uint64_t gx = (n_bags + gpb - 1ULL) / gpb;
    CUfunction fn = (tw->dtype == DT_BF16) ? E->fn_fwd_bf16 : E->fn_fwd_f32;
    return rt_etbe_launch(st, fn, (unsigned)gx, 1u, 1u, 256u, params, "FWD", errcode, errbuf, errsz) ? 1 : -1;
}

/* Runs the sort-grouped backward pipeline (pair emission, LSD radix sort, run detection, fused update). */
static int rt_etbe_bwd_launch(RtState *st, RtEtbeState *E, RtSlot *tw, RtSlot *acc, RtSlot *ro, RtSlot *ix,
                              RtSlot *bo, RtSlot *psw, RtSlot *dout, RtSlot *drows, RtSlot *dcnt,
                              const uint32_t geo[7], uint64_t total_rows, const float hyp[3],
                              char *errcode, char *errbuf, size_t errsz) {
    uint64_t nnz = (uint64_t)ix->numel;
    uint64_t n_bags = (uint64_t)geo[0] * (uint64_t)geo[1];
    uint32_t bits = 0;
    while (bits < 31u && ((uint64_t)1ULL << bits) <= total_rows) bits++;
    uint32_t passes = (bits + 7u) / 8u;
    if (passes == 0) passes = 1u;
    uint32_t ntiles = (uint32_t)((nnz + 2047ULL) / 2048ULL);
    size_t off_kb = rt_etbe_up256((size_t)nnz * 4u);
    size_t off_va = off_kb + rt_etbe_up256((size_t)nnz * 4u);
    size_t off_vb = off_va + rt_etbe_up256((size_t)nnz * 8u);
    size_t off_rs = off_vb + rt_etbe_up256((size_t)nnz * 8u);
    size_t off_hi = off_rs + rt_etbe_up256((size_t)nnz * 4u);
    size_t off_cn = off_hi + rt_etbe_up256((size_t)ntiles * 256u * 4u);
    if (!rt_etbe_ensure_scratch(st, E, off_cn + 256u, errcode, errbuf, errsz)) return -1;
    CUdeviceptr base = E->scratch_ptr;
    CUdeviceptr kin = base, kout = base + off_kb, vin = base + off_va, vout = base + off_vb;
    CUdeviceptr rstarts = base + off_rs, hist = base + off_hi;
    CUdeviceptr p_nruns = dcnt ? dcnt->dev_ptr : (base + off_cn);
    CUdeviceptr p_drows = drows ? drows->dev_ptr : (CUdeviceptr)0;
    /* Fill kin with the 0xFFFFFFFF skip sentinel (invalid slots sort last), zero vin, and zero n_runs */
    if (st->cu.cuMemsetD32Async(kin, 0xFFFFFFFFu, (size_t)nnz, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(vin, 0u, (size_t)nnz * 2u, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(p_nruns, 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_BWD_UPDATE memset failed");
    CUdeviceptr pro = ro->dev_ptr, pix = ix->dev_ptr, pbo = bo->dev_ptr, ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0;
    uint32_t Bu = geo[0], Tu = geo[1], oFu = geo[3], oFoffu = geo[4], mu = geo[5], nnzu = (uint32_t)nnz;
    void *pe[13] = { &pro, &pix, &pbo, &ppsw, &kin, &vin, &Bu, &Tu, &oFu, &oFoffu, &mu, &total_rows, &nnzu };
    unsigned gb = (unsigned)((n_bags + 7ULL) / 8ULL);
    if (!rt_etbe_launch(st, E->fn_emit_pairs, gb, 1u, 1u, 256u, pe, "emit_pairs", errcode, errbuf, errsz)) return -1;
    for (uint32_t p = 0; p < passes; ++p) {
        uint32_t shift = p * 8u;
        void *ph[4] = { &kin, &hist, &nnzu, &shift };
        void *ps[2] = { &hist, &ntiles };
        void *pc[7] = { &kin, &vin, &kout, &vout, &hist, &nnzu, &shift };
        if (!rt_etbe_launch(st, E->fn_rs_hist, ntiles, 1u, 1u, 256u, ph, "rs_hist", errcode, errbuf, errsz) ||
            !rt_etbe_launch(st, E->fn_rs_scan, 1u, 1u, 1u, 256u, ps, "rs_scan", errcode, errbuf, errsz) ||
            !rt_etbe_launch(st, E->fn_rs_scatter, ntiles, 1u, 1u, 256u, pc, "rs_scatter", errcode, errbuf, errsz))
            return -1;
        CUdeviceptr tk = kin, tv = vin;
        kin = kout; vin = vout; kout = tk; vout = tv;
    }
    uint32_t tr32 = (uint32_t)total_rows;
    void *pf[6] = { &kin, &rstarts, &p_drows, &p_nruns, &nnzu, &tr32 };
    unsigned gfr = (unsigned)((nnz + 255ULL) / 256ULL);
    if (!rt_etbe_launch(st, E->fn_find_runs, gfr, 1u, 1u, 256u, pf, "find_runs", errcode, errbuf, errsz)) return -1;
    CUdeviceptr pt = tw->dev_ptr, pacc = acc->dev_ptr, pdout = dout->dev_ptr;
    uint32_t Du = geo[2], optu = geo[6], lgu = (uint32_t)rt_etbe_warp_lg(tw->dtype, geo[2]);
    float lrf = hyp[0], epsf = hyp[1], wdf = hyp[2];
    void *pu[14] = { &pt, &pacc, &kin, &vin, &rstarts, &p_nruns, &pdout, &nnzu, &Du, &optu, &lrf, &epsf, &wdf, &lgu };
    uint64_t max_runs = (nnz < total_rows) ? nnz : total_rows;
    uint64_t gpb = 128ULL >> lgu;
    uint64_t ctas = (max_runs + gpb - 1ULL) / gpb;
    if (ctas > 8192ULL) ctas = 8192ULL;
    if (ctas == 0) ctas = 1ULL;
    CUfunction fnu = (tw->dtype == DT_BF16) ? E->fn_upd_bf16 : E->fn_upd_f32;
    return rt_etbe_launch(st, fnu, (unsigned)ctas, 1u, 1u, 128u, pu, "bwd_update", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_BWD_UPDATE <tables> <row_acc> <row_offs> <indices> <offsets> <psw_or_0> <dout>
 *                 <dirty_rows_or_0> <dirty_cnt_or_0> <B> <T> <D> <out_F> <out_f_off>
 *                 <mean> <opt_mode> <lr> <eps> <wd> */
static int rt_etbe_h_bwd_update(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t th = 0, acch = 0, roh = 0, ih = 0, oh = 0, pswh = 0, dh = 0, drh = 0, dch = 0, n_bags = 0, out_need = 0;
    int B = 0, T = 0, D = 0, outF = 0, outFoff = 0, mean = 0, opt_mode = 0;
    double lr_d = 0.0, eps_d = 0.0, wd_d = 0.0;
    if (ntoks != 22 || !rt_parse_u64(toks[3], &th) || !rt_parse_u64(toks[4], &acch) ||
        !rt_parse_u64(toks[5], &roh) || !rt_parse_u64(toks[6], &ih) || !rt_parse_u64(toks[7], &oh) ||
        !rt_parse_u64(toks[8], &pswh) || !rt_parse_u64(toks[9], &dh) ||
        !rt_parse_u64(toks[10], &drh) || !rt_parse_u64(toks[11], &dch) ||
        !rt_parse_int(toks[12], &B) || !rt_parse_int(toks[13], &T) || !rt_parse_int(toks[14], &D) ||
        !rt_parse_int(toks[15], &outF) || !rt_parse_int(toks[16], &outFoff) ||
        !rt_parse_int(toks[17], &mean) || !rt_parse_int(toks[18], &opt_mode) ||
        (mean != 0 && mean != 1) || (opt_mode != 0 && opt_mode != 1) ||
        !rt_etbe_bag_geom(B, T, D, outF, outFoff, &n_bags, &out_need))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_BWD_UPDATE bad args");
    if (!rt_etbe_parse_f64(toks[19], &lr_d) || !rt_etbe_parse_f64(toks[20], &eps_d) ||
        !rt_etbe_parse_f64(toks[21], &wd_d) || lr_d < 0.0 || eps_d < 0.0)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_BWD_UPDATE bad lr/eps/wd");
    RtSlot *tw = rt_lookup_handle(st, th);
    RtSlot *acc = rt_lookup_handle(st, acch);
    RtSlot *ro = rt_lookup_handle(st, roh);
    RtSlot *ix = rt_lookup_handle(st, ih);
    RtSlot *bo = rt_lookup_handle(st, oh);
    RtSlot *dout = rt_lookup_handle(st, dh);
    RtSlot *psw = (pswh != 0) ? rt_lookup_handle(st, pswh) : NULL;
    RtSlot *drows = (drh != 0) ? rt_lookup_handle(st, drh) : NULL;
    RtSlot *dcnt = (dch != 0) ? rt_lookup_handle(st, dch) : NULL;
    if (!tw || !acc || !ro || !ix || !bo || !dout ||
        (pswh != 0 && !psw) || (drh != 0 && !drows) || (dch != 0 && !dcnt) ||
        !tw->is_cuda || !acc->is_cuda || !ro->is_cuda || !ix->is_cuda || !bo->is_cuda || !dout->is_cuda ||
        (psw && (!psw->is_cuda || psw->dtype != DT_F32 || psw->numel < ix->numel)) ||
        (drows && (!drows->is_cuda || drows->dtype != DT_I32)) ||
        (dcnt && (!dcnt->is_cuda || dcnt->dtype != DT_I32 || dcnt->numel < 1)) ||
        tw->dtype != dout->dtype || (tw->dtype != DT_BF16 && tw->dtype != DT_F32) ||
        acc->dtype != DT_F32 || ro->dtype != DT_I64 || ix->dtype != DT_I32 || bo->dtype != DT_I32)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_BWD_UPDATE slot/dtype mismatch");
    int lg = rt_etbe_warp_lg(tw->dtype, (uint32_t)D);
    if (lg < 0 || (tw->dev_ptr & 15u) != 0 || (dout->dev_ptr & 15u) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_BWD_UPDATE requires warp-aligned D");
    uint64_t total_rows = (uint64_t)tw->numel / (uint64_t)D;
    uint64_t nnz = (uint64_t)ix->numel;
    if ((uint64_t)acc->numel < total_rows || (uint64_t)ro->numel < (uint64_t)T ||
        (uint64_t)bo->numel < n_bags + 1ULL || (uint64_t)dout->numel < out_need ||
        total_rows >= (uint64_t)INT32_MAX || nnz > (uint64_t)INT32_MAX ||
        (drows && (uint64_t)drows->numel < nnz))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_BWD_UPDATE buffer bounds error");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (nnz == 0) {
        if (dcnt && st->cu.cuMemsetD32Async(dcnt->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
            RT_ETBE_FAIL("ERR_CUDA", "ETBE_BWD_UPDATE memset failed");
        return 1;
    }
    const uint32_t geo[7] = { (uint32_t)B, (uint32_t)T, (uint32_t)D, (uint32_t)outF, (uint32_t)outFoff,
                              (uint32_t)mean, (uint32_t)opt_mode };
    const float hyp[3] = { (float)lr_d, (float)eps_d, (float)wd_d };
    return rt_etbe_bwd_launch(st, E, tw, acc, ro, ix, bo, psw, dout, drows, dcnt, geo, total_rows, hyp,
                              errcode, errbuf, errsz);
}

/* ETBE_ALLTOALLV <pg_id> <send_h> <recv_h> <wait_eid> <done_eid> <W>
 *                <send_cnts_csv> <send_offs_csv> <recv_cnts_csv> <recv_offs_csv> */
static int rt_etbe_h_alltoallv(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    int pg_id = -1, wait_eid = 0, done_eid = 0, W = 0;
    uint64_t send_h = 0, recv_h = 0;
    if (ntoks != 13 || !rt_parse_int(toks[3], &pg_id) ||
        !rt_parse_u64(toks[4], &send_h) || !rt_parse_u64(toks[5], &recv_h) ||
        !rt_parse_int(toks[6], &wait_eid) || !rt_parse_int(toks[7], &done_eid) ||
        !rt_parse_int(toks[8], &W) || W < 1 || W > RT_ETBE_MAX_WORLD)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad args");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV is not allowed during CUDA Graph capture");
    uint64_t scnt[RT_ETBE_MAX_WORLD], soff[RT_ETBE_MAX_WORLD], rcnt[RT_ETBE_MAX_WORLD], roff[RT_ETBE_MAX_WORLD];
    if (rt_etbe_parse_u64_csv(toks[9], W, scnt) < 0 || rt_etbe_parse_u64_csv(toks[10], W, soff) < 0 ||
        rt_etbe_parse_u64_csv(toks[11], W, rcnt) < 0 || rt_etbe_parse_u64_csv(toks[12], W, roff) < 0)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad count/offset CSV");
    if (!rt_etbe_cu_live(st)) RT_ETBE_FAIL("ERR_UNSUPPORTED", "ETBE requires live CUDA runtime");
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return -1;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz); /* owner-checked (g_rt_reg_owner) */
    if (!pg) return -1;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded || pg->world_size != W)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV requires active nccl pg matching W");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv)
        RT_ETBE_FAIL("ERR_UNSUPPORTED", "ETBE_ALLTOALLV requires NCCL P2P symbols");
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return -1;
    RtSlot *in = rt_lookup_handle(st, send_h);
    RtSlot *out = rt_lookup_handle(st, recv_h);
    if (!in || !out || !in->is_cuda || !out->is_cuda || in == out || in->dtype != out->dtype)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV requires distinct matching CUDA slots");
    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl(in->dtype, &ndt)) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV unsupported dtype");
    size_t esz = rt_dtype_size(in->dtype);
    for (int p = 0; p < W; ++p) {
        uint64_t se = 0, re = 0;
        if (__builtin_add_overflow(soff[p], scnt[p], &se) || se > (uint64_t)in->numel ||
            __builtin_add_overflow(roff[p], rcnt[p], &re) || re > (uint64_t)out->numel)
            RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV slice out of bounds at peer %d", p);
    }
    int r = pg->rank;
    /* Validate the self slice before any lane state changes: a mismatch must not leave the lane marked. */
    if (r < 0 || r >= W || scnt[r] != rcnt[r])
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV self send/recv count mismatch");
    if (!rt_fx_audit_prepare(st, pg, errcode, errbuf, errsz)) return -1;
    if (!rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz)) return -1;
    RtCommLane *L = &ss->lanes[pg_id];
    if (!rt_streams_wait_event_on(st, ss, L->stream, wait_eid, errcode, errbuf, errsz)) return -1;
    ss->comm_seq++;
    L->seq++;
    rt_streams_lane_mark(st, ss, pg_id);
    CUstream cstream = L->stream;
    if (scnt[r] > 0) {
        CUdeviceptr d = out->dev_ptr + (CUdeviceptr)(roff[r] * (uint64_t)esz);
        CUdeviceptr s = in->dev_ptr + (CUdeviceptr)(soff[r] * (uint64_t)esz);
        if (st->cu.cuMemcpyDtoDAsync_v2(d, s, (size_t)scnt[r] * esz, cstream) != CUDA_SUCCESS)
            RT_ETBE_FAIL("ERR_CUDA", "ETBE_ALLTOALLV self copy failed");
    }
    if (W > 1) {
        const uint8_t *sb = (const uint8_t *)(uintptr_t)in->dev_ptr;
        uint8_t *rb = (uint8_t *)(uintptr_t)out->dev_ptr;
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        if (ok) {
            for (int k = 1; k < W; ++k) {
                int to = (r + k) % W;
                int from = (r - k + W) % W;
                if (scnt[to] > 0 && g_nccl_p2p.ncclSend((const void *)(sb + soff[to] * (uint64_t)esz), (size_t)scnt[to],
                                                        ndt, to, pg->nccl_comm, cstream) != ncclSuccess)
                    ok = false;
                if (rcnt[from] > 0 && g_nccl_p2p.ncclRecv((void *)(rb + roff[from] * (uint64_t)esz), (size_t)rcnt[from],
                                                          ndt, from, pg->nccl_comm, cstream) != ncclSuccess)
                    ok = false;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
        if (!ok) {
            rt_nccl_abort_comm(pg);
            RT_ETBE_FAIL(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL",
                         "ETBE_ALLTOALLV grouped ncclSend/ncclRecv failed");
        }
    }
    rt_streams_note_group_op(st, ss, pg_id);
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz) ? 1 : -1;
}

/* Host mirror of the device EtbeVarMap kernel parameter (passed by value, so every launch and every
 * captured graph node carries exactly the metadata its bounds were validated against). */
typedef struct {
    uint32_t t_cnts[RT_ETBE_MAX_WORLD];
    uint32_t t_offs[RT_ETBE_MAX_WORLD];
    uint64_t peer_offs[RT_ETBE_MAX_WORLD];
} RtEtbeVarMap;
_Static_assert(sizeof(RtEtbeVarMap) == 256, "RtEtbeVarMap must match the 256-byte device EtbeVarMap");

/* Validates every peer slice of a variable shard map against both buffers (overflow-checked). */
static bool rt_etbe_varmap_ok(const RtEtbeVarMap *vm, int W, uint64_t Bloc, uint64_t D, uint64_t Ftot,
                              uint64_t foff, uint64_t peer_cap, bool vec_bf16, uint32_t *max_tp) {
    *max_tp = 0;
    for (int p = 0; p < W; ++p) {
        uint64_t per = 0, pe = 0;
        if (vm->t_cnts[p] > *max_tp) *max_tp = vm->t_cnts[p];
        if (foff + (uint64_t)vm->t_offs[p] + (uint64_t)vm->t_cnts[p] > Ftot) return false;
        if (!rt_etbe_mul3(Bloc, (uint64_t)vm->t_cnts[p], D, &per) ||
            __builtin_add_overflow(vm->peer_offs[p], per, &pe) || pe > peer_cap)
            return false;
        /* The 128-bit BF16 path loads/stores 8 elements at peer_off + b*n_elem + 8k: keep it 16-byte aligned. */
        if (vec_bf16 && (vm->peer_offs[p] & 7u) != 0) return false;
    }
    return true;
}

/* ETBE_SHARD_UNPACK_VAR <recv_h> <all_f_h> <B_loc> <D> <F_tot> <f_off> <W> <tcnt_csv> <toff_csv> <poff_csv>
 * ETBE_SHARD_PACK_VAR   <all_f_h> <send_h> <B_loc> <D> <F_tot> <f_off> <W> <tcnt_csv> <toff_csv> <poff_csv> <scale> */
static int rt_etbe_h_shard_var(RT_ETBE_ARGS, bool is_pack) {
    (void)payload;
    (void)payload_sz;
    const char *verb = is_pack ? "ETBE_SHARD_PACK_VAR" : "ETBE_SHARD_UNPACK_VAR";
    uint64_t src_h = 0, dst_h = 0, full_need = 0;
    int Bloc = 0, D = 0, Ftot = 0, foff = 0, W = 0;
    if (ntoks != (is_pack ? 14 : 13) || !rt_parse_u64(toks[3], &src_h) || !rt_parse_u64(toks[4], &dst_h) ||
        !rt_parse_int(toks[5], &Bloc) || !rt_parse_int(toks[6], &D) ||
        !rt_parse_int(toks[7], &Ftot) || !rt_parse_int(toks[8], &foff) ||
        !rt_parse_int(toks[9], &W) || Bloc <= 0 || Bloc > 65535 || D <= 0 || Ftot <= 0 || foff < 0 ||
        W < 1 || W > RT_ETBE_MAX_WORLD)
        RT_ETBE_FAIL("ERR_PARSE", "%s bad args", verb);
    double sd = 1.0;
    if (is_pack && !rt_etbe_parse_f64(toks[13], &sd)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_SHARD_PACK_VAR bad scale");
    float scale = (float)sd;
    RtEtbeVarMap vm;
    memset(&vm, 0, sizeof(vm));
    if (rt_etbe_parse_u32_csv(toks[10], W, vm.t_cnts) < 0 || rt_etbe_parse_u32_csv(toks[11], W, vm.t_offs) < 0 ||
        rt_etbe_parse_u64_csv(toks[12], W, vm.peer_offs) < 0)
        RT_ETBE_FAIL("ERR_PARSE", "%s bad CSV metadata", verb);
    RtSlot *src = rt_lookup_handle(st, src_h);
    RtSlot *dst = rt_lookup_handle(st, dst_h);
    if (!src || !dst || !src->is_cuda || !dst->is_cuda || src == dst ||
        src->dtype != dst->dtype || (src->dtype != DT_BF16 && src->dtype != DT_F32))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s requires distinct matching CUDA BF16/F32 slots", verb);
    bool is_bf = (src->dtype == DT_BF16);
    bool vec_bf16 = is_bf && (D & 7) == 0;
    if (vec_bf16 && ((src->dev_ptr & 15u) != 0 || (dst->dev_ptr & 15u) != 0))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s requires 16-byte aligned buffers for D %% 8 == 0 BF16", verb);
    RtSlot *peer = is_pack ? dst : src;
    RtSlot *full = is_pack ? src : dst;
    uint32_t max_tp = 0;
    if (!rt_etbe_mul3((uint64_t)Bloc, (uint64_t)Ftot, (uint64_t)D, &full_need) || (uint64_t)full->numel < full_need)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s full buffer too small", verb);
    if (!rt_etbe_varmap_ok(&vm, W, (uint64_t)Bloc, (uint64_t)D, (uint64_t)Ftot, (uint64_t)foff,
                           (uint64_t)peer->numel, vec_bf16, &max_tp))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s peer/feature bounds exceeded or misaligned", verb);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (max_tp == 0) return 1;
    uint64_t work = (uint64_t)max_tp * (uint64_t)D;
    if (vec_bf16) work >>= 3;
    uint64_t gx64 = (work + 255ULL) / 256ULL;
    if (gx64 == 0) gx64 = 1;
    if (gx64 > (uint64_t)INT32_MAX) RT_ETBE_FAIL("ERR_INVALID_ARG", "%s grid too large", verb);
    CUdeviceptr psrc = src->dev_ptr, pdst = dst->dev_ptr;
    uint32_t Bu = (uint32_t)Bloc, Du = (uint32_t)D, Fu = (uint32_t)Ftot, fou = (uint32_t)foff;
    void *params[8] = { &psrc, &pdst, &vm, &Bu, &Du, &Fu, &fou, &scale };
    CUfunction fn = is_pack ? (is_bf ? E->fn_pack_bf16 : E->fn_pack_f32) : (is_bf ? E->fn_unpack_bf16 : E->fn_unpack_f32);
    return rt_etbe_launch(st, fn, (unsigned)gx64, (unsigned)Bloc, (unsigned)W, 256u, params,
                          is_pack ? "PACK_VAR" : "UNPACK_VAR", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_SCALE_INPLACE <buf_h> <scale> */
static int rt_etbe_h_scale(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t bh = 0;
    double sd = 0.0;
    if (ntoks != 5 || !rt_parse_u64(toks[3], &bh)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_SCALE_INPLACE expects <buf_h> <scale>");
    if (!rt_etbe_parse_f64(toks[4], &sd)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_SCALE_INPLACE bad scale");
    RtSlot *s = rt_lookup_handle(st, bh);
    if (!s || !s->is_cuda || (s->dtype != DT_F32 && s->dtype != DT_BF16))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_SCALE_INPLACE requires CUDA F32 or BF16 slot");
    if (s->dtype == DT_BF16 && (s->dev_ptr & 15u) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_SCALE_INPLACE BF16 requires a 16-byte aligned buffer");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (s->numel <= 0) return 1;
    CUdeviceptr pb = s->dev_ptr;
    uint64_t n = (uint64_t)s->numel;
    float scf = (float)sd;
    void *params[3] = { &pb, &n, &scf };
    uint64_t gx = (n + 255ULL) / 256ULL;
    if (gx > 65535ULL) gx = 65535ULL;
    CUfunction fn = (s->dtype == DT_BF16) ? E->fn_scale_bf16 : E->fn_scale_f32;
    return rt_etbe_launch(st, fn, (unsigned)gx, 1u, 1u, 256u, params, "SCALE_INPLACE", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_LN_RES_FWD <x> <res_or_0> <gamma> <beta> <x_sum_or_0> <y_out> <mean> <rstd> <rows> <D> <eps> */
static int rt_etbe_h_ln_fwd(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t xh = 0, rh = 0, gh = 0, bh = 0, xsh = 0, yh = 0, mh = 0, rsh = 0;
    int rows = 0, D = 0;
    double eps_d = 0.0;
    if (ntoks != 14 || !rt_parse_u64(toks[3], &xh) || !rt_parse_u64(toks[4], &rh) ||
        !rt_parse_u64(toks[5], &gh) || !rt_parse_u64(toks[6], &bh) ||
        !rt_parse_u64(toks[7], &xsh) || !rt_parse_u64(toks[8], &yh) ||
        !rt_parse_u64(toks[9], &mh) || !rt_parse_u64(toks[10], &rsh) ||
        !rt_parse_int(toks[11], &rows) || !rt_parse_int(toks[12], &D) || rows <= 0 || D <= 0)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_LN_RES_FWD bad args");
    if (!rt_etbe_parse_f64(toks[13], &eps_d) || eps_d <= 0.0) RT_ETBE_FAIL("ERR_PARSE", "ETBE_LN_RES_FWD bad eps");
    RtSlot *xs = rt_lookup_handle(st, xh);
    RtSlot *rs = rh ? rt_lookup_handle(st, rh) : NULL;
    RtSlot *gs = rt_lookup_handle(st, gh);
    RtSlot *bs = rt_lookup_handle(st, bh);
    RtSlot *xss = xsh ? rt_lookup_handle(st, xsh) : NULL;
    RtSlot *ys = rt_lookup_handle(st, yh);
    RtSlot *ms = rt_lookup_handle(st, mh);
    RtSlot *rss = rt_lookup_handle(st, rsh);
    uint64_t ne = (uint64_t)rows * (uint64_t)D;
    if (!xs || !gs || !bs || !ys || !ms || !rss || (rh && !rs) || (xsh && !xss) ||
        !xs->is_cuda || !gs->is_cuda || !bs->is_cuda || !ys->is_cuda || !ms->is_cuda || !rss->is_cuda ||
        (rs && (!rs->is_cuda || rs->dtype != xs->dtype || (uint64_t)rs->numel < ne)) ||
        (xss && (!xss->is_cuda || xss->dtype != xs->dtype || (uint64_t)xss->numel < ne)) ||
        xs->dtype != ys->dtype || (xs->dtype != DT_BF16 && xs->dtype != DT_F32) ||
        gs->dtype != DT_F32 || bs->dtype != DT_F32 || ms->dtype != DT_F32 || rss->dtype != DT_F32 ||
        (uint64_t)xs->numel < ne || (uint64_t)ys->numel < ne ||
        gs->numel < D || bs->numel < D || ms->numel < rows || rss->numel < rows)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_LN_RES_FWD slot/bounds mismatch");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    CUdeviceptr px = xs->dev_ptr, pr = rs ? rs->dev_ptr : 0, pg = gs->dev_ptr, pb = bs->dev_ptr,
                pxs = xss ? xss->dev_ptr : 0, py = ys->dev_ptr, pm = ms->dev_ptr, prs = rss->dev_ptr;
    uint32_t ru = (uint32_t)rows, Du = (uint32_t)D;
    float epsf = (float)eps_d;
    void *params[11] = { &px, &pr, &pg, &pb, &pxs, &py, &pm, &prs, &ru, &Du, &epsf };
    CUfunction fn = (xs->dtype == DT_BF16) ? E->fn_ln_fwd_bf16 : E->fn_ln_fwd_f32;
    return rt_etbe_launch(st, fn, (unsigned)rows, 1u, 1u, 256u, params, "LN_RES_FWD", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_LN_RES_BWD <dy> <x_sum> <gamma> <mean> <rstd> <dx_out> <dgamma_or_0> <dbeta_or_0> <rows> <D> */
static int rt_etbe_h_ln_bwd(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t dyh = 0, xsh = 0, gh = 0, mh = 0, rsh = 0, dxh = 0, dgh = 0, dbh = 0;
    int rows = 0, D = 0;
    if (ntoks != 13 || !rt_parse_u64(toks[3], &dyh) || !rt_parse_u64(toks[4], &xsh) ||
        !rt_parse_u64(toks[5], &gh) || !rt_parse_u64(toks[6], &mh) || !rt_parse_u64(toks[7], &rsh) ||
        !rt_parse_u64(toks[8], &dxh) || !rt_parse_u64(toks[9], &dgh) || !rt_parse_u64(toks[10], &dbh) ||
        !rt_parse_int(toks[11], &rows) || !rt_parse_int(toks[12], &D) || rows <= 0 || D <= 0)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_LN_RES_BWD bad args");
    RtSlot *dys = rt_lookup_handle(st, dyh);
    RtSlot *xss = rt_lookup_handle(st, xsh);
    RtSlot *gs = rt_lookup_handle(st, gh);
    RtSlot *ms = rt_lookup_handle(st, mh);
    RtSlot *rss = rt_lookup_handle(st, rsh);
    RtSlot *dxs = rt_lookup_handle(st, dxh);
    RtSlot *dgs = dgh ? rt_lookup_handle(st, dgh) : NULL;
    RtSlot *dbs = dbh ? rt_lookup_handle(st, dbh) : NULL;
    uint64_t ne = (uint64_t)rows * (uint64_t)D;
    if (!dys || !xss || !gs || !ms || !rss || !dxs || (dgh && !dgs) || (dbh && !dbs) ||
        !dys->is_cuda || !xss->is_cuda || !gs->is_cuda || !ms->is_cuda || !rss->is_cuda || !dxs->is_cuda ||
        (dgs && (!dgs->is_cuda || dgs->dtype != DT_F32 || dgs->numel < D)) ||
        (dbs && (!dbs->is_cuda || dbs->dtype != DT_F32 || dbs->numel < D)) ||
        dys->dtype != xss->dtype || dys->dtype != dxs->dtype ||
        (dys->dtype != DT_BF16 && dys->dtype != DT_F32) ||
        gs->dtype != DT_F32 || ms->dtype != DT_F32 || rss->dtype != DT_F32 ||
        (uint64_t)dys->numel < ne || (uint64_t)xss->numel < ne || (uint64_t)dxs->numel < ne ||
        gs->numel < D || ms->numel < rows || rss->numel < rows)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_LN_RES_BWD slot/bounds mismatch");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if ((dgs && st->cu.cuMemsetD32Async(dgs->dev_ptr, 0u, (size_t)D, st->cu.stream) != CUDA_SUCCESS) ||
        (dbs && st->cu.cuMemsetD32Async(dbs->dev_ptr, 0u, (size_t)D, st->cu.stream) != CUDA_SUCCESS))
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_LN_RES_BWD memset failed");
    CUdeviceptr pdy = dys->dev_ptr, pxs = xss->dev_ptr, pg = gs->dev_ptr, pm = ms->dev_ptr,
                prs = rss->dev_ptr, pdx = dxs->dev_ptr, pdg = dgs ? dgs->dev_ptr : 0, pdb = dbs ? dbs->dev_ptr : 0;
    uint32_t ru = (uint32_t)rows, Du = (uint32_t)D;
    void *params[10] = { &pdy, &pxs, &pg, &pm, &prs, &pdx, &pdg, &pdb, &ru, &Du };
    CUfunction fn = (dys->dtype == DT_BF16) ? E->fn_ln_bwd_bf16 : E->fn_ln_bwd_f32;
    return rt_etbe_launch(st, fn, (unsigned)rows, 1u, 1u, 256u, params, "LN_RES_BWD", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_DELTA_CKPT_INIT <pinned_bytes> */
static int rt_etbe_h_dckpt_init(RT_ETBE_ARGS) {
    uint64_t pb = 0;
    if (ntoks != 4 || !rt_parse_u64(toks[3], &pb)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_INIT expects <pinned_bytes>");
    if (pb > RT_ETBE_MAX_PINNED) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_INIT: invalid pinned_bytes (%" PRIu64 ")", pb);
    if (!rt_etbe_dckpt_ensure(st, (size_t)pb, errcode, errbuf, errsz)) return -1;
    RtEtbeState *E = rt_etbe_state(st, false);
    if (rt_etbe_cu_live(st) && !rt_etbe_ensure_gather(st, E, (size_t)pb, errcode, errbuf, errsz)) return -1;
    snprintf(payload, payload_sz, "%zu %d", rt_etbe_pinned_cap(E), E->dslots[0].pinned_is_cu ? 1 : 0);
    return 1;
}

/* Snapshot geometry shared by the gather launch, the D2H copies and the pinned/gather sizing. */
typedef struct {
    size_t esz, off_rows, off_acc, off_w, off_dense, need_pin;
    size_t g_acc_sz, g_rows_sz, g_w_sz, w_bytes;
} RtEtbeSnapGeom;

/* Computes the snapshot layout with every product and sum overflow-checked (false on overflow). */
static bool rt_etbe_snap_geom(int max_dirty, int D, RtDtype dt, uint64_t dense_total, RtEtbeSnapGeom *g) {
    uint64_t wb = 0;
    g->esz = rt_dtype_size(dt);
    if (!rt_etbe_mul3((uint64_t)max_dirty, (uint64_t)D, (uint64_t)g->esz, &wb) || wb > RT_ETBE_MAX_PINNED) return false;
    g->w_bytes = (size_t)wb;
    g->off_rows = 16u;
    g->off_acc = g->off_rows + rt_etbe_up16((size_t)max_dirty * 4u);
    g->off_w = g->off_acc + rt_etbe_up16((size_t)max_dirty * 4u);
    g->off_dense = g->off_w + rt_etbe_up16(g->w_bytes);
    if (dense_total > RT_ETBE_MAX_PINNED) return false;
    g->need_pin = g->off_dense + (size_t)dense_total;
    g->g_acc_sz = rt_etbe_up256((size_t)max_dirty * 4u);
    g->g_rows_sz = rt_etbe_up256((size_t)max_dirty * 4u);
    g->g_w_sz = rt_etbe_up256(g->w_bytes);
    return g->need_pin <= RT_ETBE_MAX_PINNED;
}

/* Enqueues the D2H copies of one snapshot on the copy stream (ordered after compute) and records ev_d2h. */
static bool rt_etbe_snap_d2h(RtState *st, RtEtbeState *E, RtEtbeDeltaSlot *ds, const RtEtbeSnapGeom *g,
                             RtSlot *dcnt, int max_dirty, RtSlot **dense, int n_dense) {
    CUstream cs = E->copy_stream;
    if (st->cu.cuEventRecord(E->ev_compute, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamWaitEvent(cs, E->ev_compute, 0u) != CUDA_SUCCESS)
        return false;
    if (st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf, dcnt->dev_ptr, 4u, cs) != CUDA_SUCCESS) return false;
    if (max_dirty > 0) {
        CUdeviceptr gb = E->gather_ptr;
        if (st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + g->off_rows, gb + g->g_acc_sz, (size_t)max_dirty * 4u, cs) != CUDA_SUCCESS ||
            st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + g->off_acc, gb, (size_t)max_dirty * 4u, cs) != CUDA_SUCCESS ||
            st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + g->off_w, gb + g->g_acc_sz + g->g_rows_sz, g->w_bytes, cs) != CUDA_SUCCESS)
            return false;
    }
    size_t doff = g->off_dense;
    for (int i = 0; i < n_dense; ++i) {
        if (dense[i]->nbytes == 0) continue;
        if (st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + doff, dense[i]->dev_ptr, dense[i]->nbytes, cs) != CUDA_SUCCESS)
            return false;
        doff += dense[i]->nbytes;
    }
    if (st->cu.cuEventRecord(ds->ev_d2h, cs) != CUDA_SUCCESS) return false;
    ds->ev_pending = max_dirty > 0;
    return true;
}

/* Launches the bounds-checked dirty-row gather into the shared GPU gather buffer, first ordering the compute
 * stream after every earlier snapshot's D2H that still reads that buffer (no write-after-read race). */
static bool rt_etbe_snap_gather(RtState *st, RtEtbeState *E, const RtEtbeSnapGeom *g, RtSlot *tw, RtSlot *acc,
                                RtSlot *drows, RtSlot *dcnt, int max_dirty, int D, char *errcode, char *errbuf,
                                size_t errsz) {
    for (int s = 0; s < 2; ++s) {
        if (!E->dslots[s].ev_pending) continue;
        if (st->cu.cuStreamWaitEvent(st->cu.stream, E->dslots[s].ev_d2h, 0u) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_SNAP gather ordering failed");
            return false;
        }
        E->dslots[s].ev_pending = false;
    }
    uint64_t rows_bound = (uint64_t)tw->numel / (uint64_t)D;
    if ((uint64_t)acc->numel < rows_bound) rows_bound = (uint64_t)acc->numel;
    CUdeviceptr pt = tw->dev_ptr, pacc = acc->dev_ptr, pdr = drows->dev_ptr, pdc = dcnt->dev_ptr;
    CUdeviceptr pacc_pack = E->gather_ptr, prow_pack = E->gather_ptr + g->g_acc_sz;
    CUdeviceptr pw_pack = E->gather_ptr + g->g_acc_sz + g->g_rows_sz;
    uint32_t mdu = (uint32_t)max_dirty, Du = (uint32_t)D;
    void *args[10] = { &pt, &pacc, &pdr, &pdc, &pw_pack, &pacc_pack, &prow_pack, &mdu, &Du, &rows_bound };
    CUfunction fg = (tw->dtype == DT_BF16) ? E->fn_gather_bf16 : E->fn_gather_f32;
    return rt_etbe_launch(st, fg, (unsigned)max_dirty, 1u, 1u, 256u, args, "gather_dirty", errcode, errbuf, errsz);
}

/* Reserves a snapshot slot, fills its header and enqueues it for the background writer. */
static int rt_etbe_snap_enqueue(RtState *st, RtEtbeState *E, RtPathRef *pref, const RtEtbeSnapGeom *g,
                                const uint64_t hdrv[4], RtSlot *tw, RtSlot *dcnt, int max_dirty, int D,
                                RtSlot **dense, int n_dense, uint64_t dense_total, double t0,
                                char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int sidx = E->next_slot & 1;
    E->next_slot = 1 - sidx;
    pthread_mutex_lock(&E->mu);
    while (E->slot_busy[sidx]) pthread_cond_wait(&E->cv_done, &E->mu);
    E->slot_busy[sidx] = true;
    pthread_mutex_unlock(&E->mu);
    RtEtbeDeltaSlot *ds = &E->dslots[sidx];
    ds->pref = *pref;
    memset(&ds->hdr, 0, sizeof(ds->hdr));
    memcpy(ds->hdr.magic, RT_ETBE_DELTA_MAGIC, 8u);
    ds->hdr.version = RT_ETBE_DELTA_VER;
    ds->hdr.dtype = (uint32_t)tw->dtype;
    ds->hdr.step = hdrv[0];
    ds->hdr.rank = (uint32_t)hdrv[1];
    ds->hdr.world_size = (uint32_t)hdrv[2];
    ds->hdr.D = (uint32_t)D;
    ds->hdr.src_global_base = hdrv[3];
    ds->hdr.n_dense = (uint32_t)n_dense;
    ds->hdr.dense_total_bytes = dense_total;
    ds->max_dirty = (uint32_t)max_dirty;
    ds->D = (uint32_t)D;
    ds->elem_bytes = g->esz;
    for (int i = 0; i < n_dense; ++i) ds->dense_sizes[i] = (uint64_t)dense[i]->nbytes;
    if (!rt_etbe_snap_d2h(st, E, ds, g, dcnt, max_dirty, dense, n_dense)) {
        rt_pg_release(&ds->pref);
        ds->ev_pending = false;
        pthread_mutex_lock(&E->mu);
        E->slot_busy[sidx] = false;
        pthread_cond_broadcast(&E->cv_done);
        pthread_mutex_unlock(&E->mu);
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_SNAP async D2H enqueue failed");
    }
    double snap_ms = rt_etbe_now_ms() - t0;
    pthread_mutex_lock(&E->mu);
    E->q_slots[(E->q_head + E->q_count) & 1] = sidx;
    E->q_count++;
    E->total_snaps++;
    E->last_snap_ms = snap_ms;
    pthread_cond_signal(&E->cv_work);
    pthread_mutex_unlock(&E->mu);
    snprintf(payload, payload_sz, "%d %.3f", sidx, snap_ms);
    return 1;
}

/* ETBE_DELTA_CKPT_SNAP <path> <step> <rank> <world> <src_global_base> <tables_h> <row_acc_h> <dirty_rows_h>
 *                      <dirty_cnt_h> <max_dirty> <D> <n_dense> [<dense_h0> ...] */
static int rt_etbe_h_dckpt_snap(RT_ETBE_ARGS) {
    uint64_t step = 0, src_base = 0, th = 0, acch = 0, drh = 0, dch = 0;
    int rank = 0, world = 1, max_dirty = 0, D = 0, n_dense = 0;
    if (ntoks < 15 || !rt_parse_u64(toks[4], &step) || !rt_parse_int(toks[5], &rank) ||
        !rt_parse_int(toks[6], &world) || !rt_parse_u64(toks[7], &src_base) ||
        !rt_parse_u64(toks[8], &th) || !rt_parse_u64(toks[9], &acch) ||
        !rt_parse_u64(toks[10], &drh) || !rt_parse_u64(toks[11], &dch) ||
        !rt_parse_int(toks[12], &max_dirty) || !rt_parse_int(toks[13], &D) || !rt_parse_int(toks[14], &n_dense) ||
        rank < 0 || world < 1 || rank >= world || max_dirty < 0 || D <= 0 || n_dense < 0 ||
        n_dense > RT_ETBE_MAX_DENSE || ntoks != 15 + n_dense)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_SNAP bad args");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP not allowed during capture");
    RtSlot *tw = rt_lookup_handle(st, th);
    RtSlot *acc = rt_lookup_handle(st, acch);
    RtSlot *drows = rt_lookup_handle(st, drh);
    RtSlot *dcnt = rt_lookup_handle(st, dch);
    if (!tw || !acc || !drows || !dcnt || !tw->is_cuda || !acc->is_cuda || !drows->is_cuda || !dcnt->is_cuda ||
        (tw->dtype != DT_BF16 && tw->dtype != DT_F32) || acc->dtype != DT_F32 ||
        drows->dtype != DT_I32 || dcnt->dtype != DT_I32 || drows->numel < max_dirty || dcnt->numel < 1 ||
        tw->numel < D)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP invalid tensor handles");
    RtSlot *dense[RT_ETBE_MAX_DENSE];
    uint64_t dense_total = 0;
    for (int i = 0; i < n_dense; ++i) {
        uint64_t dh = 0;
        if (!rt_parse_u64(toks[15 + i], &dh)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_SNAP bad dense handle %d", i);
        dense[i] = rt_lookup_handle(st, dh);
        if (!dense[i] || !dense[i]->is_cuda) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP dense handle %d not CUDA", i);
        if (__builtin_add_overflow(dense_total, (uint64_t)dense[i]->nbytes, &dense_total))
            RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP dense byte overflow");
    }
    RtEtbeSnapGeom g;
    if (!rt_etbe_snap_geom(max_dirty, D, tw->dtype, dense_total, &g))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP snapshot exceeds %llu-byte pinned limit",
                     (unsigned long long)RT_ETBE_MAX_PINNED);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (!E->dckpt_init || !E->thread_started || !E->copy_stream || rt_etbe_pinned_cap(E) < g.need_pin) {
        size_t want = g.need_pin < (size_t)(4u * 1024u * 1024u) ? (size_t)(4u * 1024u * 1024u) : g.need_pin;
        if (!rt_etbe_dckpt_ensure(st, want, errcode, errbuf, errsz)) return -1;
    }
    if (max_dirty > 0 && !rt_etbe_ensure_gather(st, E, g.g_acc_sz + g.g_rows_sz + g.g_w_sz, errcode, errbuf, errsz))
        return -1;
    RtPathRef pref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, toks[3], true, &pref, &pcode, &pmsg))
        RT_ETBE_FAIL(pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
    double t0 = rt_etbe_now_ms();
    if (max_dirty > 0 && !rt_etbe_snap_gather(st, E, &g, tw, acc, drows, dcnt, max_dirty, D, errcode, errbuf, errsz)) {
        rt_pg_release(&pref);
        return -1;
    }
    const uint64_t hdrv[4] = { step, (uint64_t)rank, (uint64_t)world, src_base };
    return rt_etbe_snap_enqueue(st, E, &pref, &g, hdrv, tw, dcnt, max_dirty, D, dense, n_dense, dense_total, t0,
                                payload, payload_sz, errcode, errbuf, errsz);
}

/* ETBE_DELTA_CKPT_WAIT: blocks until every queued snapshot of this context is on disk. */
static int rt_etbe_h_dckpt_wait(RT_ETBE_ARGS) {
    (void)toks;
    (void)ntoks;
    RtEtbeState *E = rt_etbe_state(st, false);
    if (E == NULL || !E->mu_init) {
        snprintf(payload, payload_sz, "done 0.000 0.000");
        return 1;
    }
    pthread_mutex_lock(&E->mu);
    while (E->thread_started && (E->slot_busy[0] || E->slot_busy[1] || E->q_count > 0)) {
        pthread_cond_wait(&E->cv_done, &E->mu);
    }
    char ecopy[192];
    memcpy(ecopy, E->last_err, sizeof(ecopy));
    E->last_err[0] = '\0';
    double sm = E->last_snap_ms, dm = E->last_disk_ms;
    pthread_mutex_unlock(&E->mu);
    if (ecopy[0] != '\0') RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_WAIT: %s", ecopy);
    snprintf(payload, payload_sz, "done %.3f %.3f", sm, dm);
    return 1;
}

/* Reads and authenticates a delta file: the header must match, the file size must equal header + body
 * exactly (all sizes overflow-checked), the checksum must match and the dense sizes must sum to the header
 * total. On success *bufp holds the body (caller frees). */
static int rt_etbe_apply_read(RtState *st, const char *path, RtDtype dt, int D, RtEtbeDeltaHeader *hdr,
                              uint8_t **bufp, size_t *body_len, char *errcode, char *errbuf, size_t errsz) {
    *bufp = NULL;
    RtPathRef pref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &pref, &pcode, &pmsg))
        RT_ETBE_FAIL(pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
    int fd = rt_pg_open_read(&pref);
    rt_pg_release(&pref);
    if (fd < 0) RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY open failed");
    struct stat sb;
    uint64_t w_bytes = 0, body = 0;
    bool ok = fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_size >= 0 &&
              (uint64_t)sb.st_size >= sizeof(*hdr) &&
              rt_etbe_pread_all_fd(fd, (uint8_t *)hdr, sizeof(*hdr), 0) &&
              memcmp(hdr->magic, RT_ETBE_DELTA_MAGIC, 8u) == 0 && hdr->version == RT_ETBE_DELTA_VER &&
              hdr->dtype == (uint32_t)dt && hdr->D == (uint32_t)D && hdr->n_dense <= RT_ETBE_MAX_DENSE &&
              hdr->n_dirty <= (uint32_t)INT32_MAX &&
              rt_etbe_mul3((uint64_t)hdr->n_dirty, (uint64_t)D, (uint64_t)rt_dtype_size(dt), &w_bytes) &&
              !__builtin_add_overflow((uint64_t)hdr->n_dense * 8u + (uint64_t)hdr->n_dirty * 8u, w_bytes, &body) &&
              !__builtin_add_overflow(body, hdr->dense_total_bytes, &body) &&
              body == (uint64_t)sb.st_size - sizeof(*hdr) && body <= (uint64_t)SIZE_MAX / 2u;
    if (!ok) {
        close(fd);
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY header mismatch, size mismatch or corrupt");
    }
    uint8_t *buf = body ? (uint8_t *)malloc((size_t)body) : NULL;
    if (body && !buf) {
        close(fd);
        RT_ETBE_FAIL("ERR_OOM", "ETBE_DELTA_CKPT_APPLY OOM");
    }
    if (body && !rt_etbe_pread_all_fd(fd, buf, (size_t)body, (off_t)sizeof(*hdr))) {
        free(buf);
        close(fd);
        RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY truncated file");
    }
    close(fd);
    uint64_t dsum = 0;
    bool dsum_ovf = false;
    for (uint32_t i = 0; i < hdr->n_dense; ++i) {
        uint64_t v = 0;
        memcpy(&v, buf + (size_t)i * 8u, 8u);
        if (__builtin_add_overflow(dsum, v, &dsum)) dsum_ovf = true;
    }
    if (dsum_ovf || rt_etbe_hash64(14695981039346656037ULL, buf, (size_t)body) != hdr->payload_hash ||
        dsum != hdr->dense_total_bytes) {
        free(buf);
        RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY checksum mismatch");
    }
    *bufp = buf;
    *body_len = (size_t)body;
    return 1;
}

/* Uploads the authenticated dirty rows into the gather buffer and launches the range-filtered scatter. */
static int rt_etbe_apply_rows(RtState *st, RtEtbeState *E, const RtEtbeDeltaHeader *hdr, const uint8_t *buf,
                              RtSlot *tw, RtSlot *acc, int D, const uint64_t dst[3], char *errcode, char *errbuf,
                              size_t errsz) {
    size_t dsz_bytes = (size_t)hdr->n_dense * 8u;
    size_t rows_bytes = (size_t)hdr->n_dirty * 4u;
    size_t w_bytes = (size_t)hdr->n_dirty * (size_t)D * rt_dtype_size(tw->dtype);
    size_t r_al = rt_etbe_up256(rows_bytes), a_al = rt_etbe_up256(rows_bytes), w_al = rt_etbe_up256(w_bytes);
    if (!rt_etbe_ensure_gather(st, E, r_al + a_al + w_al, errcode, errbuf, errsz)) return -1;
    rt_etbe_quiesce(st, E); /* no earlier snapshot D2H or scatter may still read the gather buffer */
    CUdeviceptr p_dr = E->gather_ptr, p_ac = p_dr + r_al, p_pw = p_ac + a_al;
    if (st->cu.cuMemcpyHtoD_v2(p_dr, buf + dsz_bytes, rows_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(p_ac, buf + dsz_bytes + rows_bytes, rows_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(p_pw, buf + dsz_bytes + 2u * rows_bytes, w_bytes) != CUDA_SUCCESS)
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_APPLY H2D failed");
    CUdeviceptr pt = tw->dev_ptr, pacc = acc->dev_ptr;
    uint32_t ndu = hdr->n_dirty, Du = (uint32_t)D;
    uint64_t sbase = hdr->src_global_base, dbase = dst[0], dcnt = dst[1], dloff = dst[2];
    void *args[11] = { &pt, &pacc, &p_dr, &p_pw, &p_ac, &ndu, &Du, &sbase, &dbase, &dcnt, &dloff };
    CUfunction fs = (tw->dtype == DT_BF16) ? E->fn_scatter_bf16 : E->fn_scatter_f32;
    return rt_etbe_launch(st, fs, hdr->n_dirty, 1u, 1u, 256u, args, "scatter_dirty", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_DELTA_CKPT_APPLY <path> <tables_h> <row_acc_h> <dst_global_base> <dst_row_cnt> <dst_local_off>
 *                       <D> <apply_dense_0_1> <n_dense> [<dense_h0> ...] */
static int rt_etbe_h_dckpt_apply(RT_ETBE_ARGS) {
    uint64_t th = 0, acch = 0, dst_base = 0, dst_cnt = 0, dst_loff = 0, dst_end = 0;
    int D = 0, apply_dense = 0, n_dense = 0;
    if (ntoks < 12 || !rt_parse_u64(toks[4], &th) || !rt_parse_u64(toks[5], &acch) ||
        !rt_parse_u64(toks[6], &dst_base) || !rt_parse_u64(toks[7], &dst_cnt) ||
        !rt_parse_u64(toks[8], &dst_loff) || !rt_parse_int(toks[9], &D) || D <= 0 ||
        !rt_parse_int(toks[10], &apply_dense) || (apply_dense != 0 && apply_dense != 1) ||
        !rt_parse_int(toks[11], &n_dense) || n_dense < 0 || n_dense > RT_ETBE_MAX_DENSE || ntoks != 12 + n_dense)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_APPLY bad args");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY not allowed during capture");
    RtSlot *tw = rt_lookup_handle(st, th);
    RtSlot *acc = rt_lookup_handle(st, acch);
    if (!tw || !acc || !tw->is_cuda || !acc->is_cuda || (tw->dtype != DT_BF16 && tw->dtype != DT_F32) ||
        acc->dtype != DT_F32)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY invalid table/acc slots");
    /* The destination row window must lie inside both the table and the accumulator of this shard. */
    uint64_t local_rows = (uint64_t)tw->numel / (uint64_t)D;
    if ((uint64_t)acc->numel < local_rows) local_rows = (uint64_t)acc->numel;
    if (__builtin_add_overflow(dst_base, dst_cnt, &dst_end) || __builtin_add_overflow(dst_loff, dst_cnt, &dst_end) ||
        dst_end > local_rows)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY destination rows exceed the local shard");
    RtSlot *dense[RT_ETBE_MAX_DENSE];
    for (int i = 0; i < n_dense; ++i) {
        uint64_t dh = 0;
        if (!rt_parse_u64(toks[12 + i], &dh)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_APPLY bad dense handle");
        dense[i] = rt_lookup_handle(st, dh);
        if (!dense[i] || !dense[i]->is_cuda) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense handle not CUDA");
    }
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    RtEtbeDeltaHeader hdr;
    uint8_t *buf = NULL;
    size_t blen = 0;
    if (rt_etbe_apply_read(st, toks[3], tw->dtype, D, &hdr, &buf, &blen, errcode, errbuf, errsz) < 0) return -1;
    if (apply_dense && n_dense > 0) {
        if ((uint32_t)n_dense != hdr.n_dense) {
            free(buf);
            RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense count mismatch");
        }
        for (int i = 0; i < n_dense; ++i) {
            uint64_t v = 0;
            memcpy(&v, buf + (size_t)i * 8u, 8u);
            if (v != (uint64_t)dense[i]->nbytes) {
                free(buf);
                RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense size mismatch at %d", i);
            }
        }
    }
    if (hdr.n_dirty > 0 && dst_cnt > 0) {
        const uint64_t dst[3] = { dst_base, dst_cnt, dst_loff };
        if (rt_etbe_apply_rows(st, E, &hdr, buf, tw, acc, D, dst, errcode, errbuf, errsz) < 0) {
            free(buf);
            return -1;
        }
    }
    if (apply_dense && n_dense > 0) {
        size_t esz = rt_dtype_size(tw->dtype);
        const uint8_t *dp = buf + (size_t)hdr.n_dense * 8u + (size_t)hdr.n_dirty * 8u + (size_t)hdr.n_dirty * (size_t)D * esz;
        (void)rt_cuda_sync(st); /* dense slots may still be read/written by queued compute work */
        for (int i = 0; i < n_dense; ++i) {
            if (dense[i]->nbytes > 0 && st->cu.cuMemcpyHtoD_v2(dense[i]->dev_ptr, dp, dense[i]->nbytes) != CUDA_SUCCESS) {
                free(buf);
                RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_APPLY dense H2D failed");
            }
            dp += dense[i]->nbytes;
        }
    }
    (void)blen;
    (void)rt_cuda_sync(st);
    free(buf);
    snprintf(payload, payload_sz, "%u %" PRIu64, hdr.n_dirty, hdr.step);
    return 1;
}

/* ETBE_TABLE_MIGRATE_P2P <pg_id> <n_ops> (<src_r> <dst_r> <buf_h> <elem_off> <elem_cnt>)...
 * Every op is validated before ncclGroupStart, so a malformed request fails cleanly instead of aborting the
 * communicator mid-group. */
static int rt_etbe_h_migrate(RT_ETBE_ARGS) {
    int pg_id = -1, n_ops = 0;
    if (ntoks < 5 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &n_ops) ||
        n_ops < 1 || n_ops > 64 || ntoks != 5 + 5 * n_ops)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P expects <pg_id> <n_ops> (<src_r> <dst_r> <h> <eoff> <ecnt>)...");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_TABLE_MIGRATE_P2P is not allowed during capture");
    if (!rt_etbe_cu_live(st)) RT_ETBE_FAIL("ERR_UNSUPPORTED", "ETBE requires live CUDA runtime");
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz); /* owner-checked (g_rt_reg_owner) */
    if (!pg) return -1;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_TABLE_MIGRATE_P2P requires active nccl pg");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv)
        RT_ETBE_FAIL("ERR_UNSUPPORTED", "ETBE_TABLE_MIGRATE_P2P requires NCCL P2P");
    struct { int peer; bool send; uintptr_t ptr; size_t cnt; ncclDataType_t ndt; } ops[64];
    int nmine = 0;
    uint64_t tot_bytes = 0;
    for (int i = 0; i < n_ops; ++i) {
        int sr = -1, dr = -1;
        uint64_t bh = 0, eoff = 0, ecnt = 0, end = 0;
        if (!rt_parse_int(toks[5 + 5 * i], &sr) || !rt_parse_int(toks[6 + 5 * i], &dr) ||
            !rt_parse_u64(toks[7 + 5 * i], &bh) || !rt_parse_u64(toks[8 + 5 * i], &eoff) ||
            !rt_parse_u64(toks[9 + 5 * i], &ecnt) ||
            sr < 0 || sr >= pg->world_size || dr < 0 || dr >= pg->world_size || sr == dr)
            RT_ETBE_FAIL("ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P bad op %d", i);
        if (pg->rank != sr && pg->rank != dr) continue;
        RtSlot *s = rt_lookup_handle(st, bh);
        ncclDataType_t ndt = ncclFloat32;
        if (!s || !s->is_cuda || !rt_dtype_to_nccl(s->dtype, &ndt) ||
            __builtin_add_overflow(eoff, ecnt, &end) || end > (uint64_t)s->numel)
            RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_TABLE_MIGRATE_P2P op %d: invalid buffer or slice", i);
        if (ecnt == 0) continue;
        size_t esz = rt_dtype_size(s->dtype);
        ops[nmine].peer = (pg->rank == sr) ? dr : sr;
        ops[nmine].send = (pg->rank == sr);
        ops[nmine].ptr = (uintptr_t)s->dev_ptr + (uintptr_t)(eoff * (uint64_t)esz);
        ops[nmine].cnt = (size_t)ecnt;
        ops[nmine].ndt = ndt;
        nmine++;
        tot_bytes += ecnt * (uint64_t)esz;
    }
    double t0 = rt_etbe_now_ms();
    rt_nccl_mark_launch(st);
    bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
    for (int i = 0; ok && i < nmine; ++i) {
        ncclResult_t nr = ops[i].send
            ? g_nccl_p2p.ncclSend((const void *)ops[i].ptr, ops[i].cnt, ops[i].ndt, ops[i].peer, pg->nccl_comm, st->cu.stream)
            : g_nccl_p2p.ncclRecv((void *)ops[i].ptr, ops[i].cnt, ops[i].ndt, ops[i].peer, pg->nccl_comm, st->cu.stream);
        if (nr != ncclSuccess) ok = false;
    }
    if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        RT_ETBE_FAIL("ERR_DIST_NCCL", "ETBE_TABLE_MIGRATE_P2P failed");
    }
    if (!rt_nccl_wait(st, pg, "ETBE_TABLE_MIGRATE_P2P", errcode, errbuf, errsz)) return -1;
    snprintf(payload, payload_sz, "%" PRIu64 " %.3f", tot_bytes, rt_etbe_now_ms() - t0);
    return 1;
}

/* -------------------------------------------------------------------------
 * RPC Dispatcher (wired into rt_try_ext_dispatch, so daemon lines, in-process FFI calls and EXT_MULTI batches
 * share it): 1 = handled OK, -1 = handled ERROR, 0 = pass through
 * ------------------------------------------------------------------------- */
static int rt_cuda_etbe_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t payload_sz,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "ETBE_", 5) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int (*fn)(RT_ETBE_ARGS); } tbl[] = {
        { "ETBE_PREPARE", rt_etbe_h_prepare },
        { "ETBE_INIT_TABLES", rt_etbe_h_init_tables },
        { "ETBE_FWD", rt_etbe_h_fwd },
        { "ETBE_BWD_UPDATE", rt_etbe_h_bwd_update },
        { "ETBE_ALLTOALLV", rt_etbe_h_alltoallv },
        { "ETBE_SCALE_INPLACE", rt_etbe_h_scale },
        { "ETBE_LN_RES_FWD", rt_etbe_h_ln_fwd },
        { "ETBE_LN_RES_BWD", rt_etbe_h_ln_bwd },
        { "ETBE_DELTA_CKPT_INIT", rt_etbe_h_dckpt_init },
        { "ETBE_DELTA_CKPT_SNAP", rt_etbe_h_dckpt_snap },
        { "ETBE_DELTA_CKPT_WAIT", rt_etbe_h_dckpt_wait },
        { "ETBE_DELTA_CKPT_APPLY", rt_etbe_h_dckpt_apply },
        { "ETBE_TABLE_MIGRATE_P2P", rt_etbe_h_migrate },
    };
    for (size_t i = 0; i < sizeof(tbl) / sizeof(tbl[0]); ++i) {
        if (strcmp(verb, tbl[i].name) == 0) {
            /* Pin handle arguments during CUDA graph capture. */
            if (st->cu.is_capturing) {
                uint64_t handles[32]; int nh = 0;
                for (int t = 3; t < ntoks && nh < 32; ++t) {
                    uint64_t h = 0;
                    if (rt_parse_u64(toks[t], &h) && h > 0 && rt_lookup_handle(st, h) != NULL)
                        handles[nh++] = h;
                }
                if (nh > 0 && !rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz))
                    return -1;
            }
            return tbl[i].fn(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
        }
    }
    if (strcmp(verb, "ETBE_SHARD_PACK_VAR") == 0 || strcmp(verb, "ETBE_SHARD_UNPACK_VAR") == 0) {
        return rt_etbe_h_shard_var(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz,
                                   strcmp(verb, "ETBE_SHARD_PACK_VAR") == 0);
    }
    return 0;
}

#undef RT_ETBE_ARGS
#undef RT_ETBE_FAIL

#endif /* ALIEN_ML_RT_CUDA_ELASTIC_TBE_H */
