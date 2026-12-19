#ifndef ALIEN_TRAIN_FLASH_ATTN_CUH
#define ALIEN_TRAIN_FLASH_ATTN_CUH

#include <cuda_runtime.h>
#include <cuda_bf16.h>
#include <stdint.h>
#include <math.h>

namespace at_fa {

using u16 = unsigned short;
using u32 = unsigned int;
using u64 = unsigned long long;

struct __align__(8) f2 { float x, y; };
struct frag_a { u32 r[4]; };
struct frag_b { u32 r[2]; };
struct frag_c { float x[4]; };

static __device__ __forceinline__ u32 smem_u32(const void *p) {
    u32 r;
    asm("{ .reg .u64 t; cvta.to.shared.u64 t, %1; cvt.u32.u64 %0, t; }" : "=r"(r) : "l"(p));
    return r;
}

static __device__ __forceinline__ int imin_d(int a, int b) { return a < b ? a : b; }

static __device__ __forceinline__ float ex2_approx(float x) {
    float r;
    asm("ex2.approx.ftz.f32 %0, %1;" : "=f"(r) : "f"(x));
    return r;
}

static __device__ __forceinline__ float exp_shifted(float x) {
    return ex2_approx(x * 1.4426950408889634f);
}

static __device__ __forceinline__ u32 pack_bf16x2(float a, float b) {
    u32 r;
    asm("cvt.rn.bf16x2.f32 %0, %2, %1;" : "=r"(r) : "f"(a), "f"(b));
    return r;
}

static __device__ __forceinline__ void red_add_f32(float *p, float v) {
    asm volatile("red.relaxed.gpu.global.add.f32 [%0], %1;" :: "l"(p), "f"(v) : "memory");
}

static __device__ __forceinline__ frag_a ld_a(u32 addr) {
    frag_a a;
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0,%1,%2,%3}, [%4];"
                 : "=r"(a.r[0]), "=r"(a.r[1]), "=r"(a.r[2]), "=r"(a.r[3]) : "r"(addr));
    return a;
}

static __device__ __forceinline__ frag_a ld_a_trans(u32 addr) {
    frag_a a;
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.trans.shared.b16 {%0,%1,%2,%3}, [%4];"
                 : "=r"(a.r[0]), "=r"(a.r[1]), "=r"(a.r[2]), "=r"(a.r[3]) : "r"(addr));
    return a;
}

static __device__ __forceinline__ void ld_b2(u32 addr, frag_b &b0, frag_b &b1) {
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0,%1,%2,%3}, [%4];"
                 : "=r"(b0.r[0]), "=r"(b0.r[1]), "=r"(b1.r[0]), "=r"(b1.r[1]) : "r"(addr));
}

static __device__ __forceinline__ void ld_b2_trans(u32 addr, frag_b &b0, frag_b &b1) {
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.trans.shared.b16 {%0,%1,%2,%3}, [%4];"
                 : "=r"(b0.r[0]), "=r"(b0.r[1]), "=r"(b1.r[0]), "=r"(b1.r[1]) : "r"(addr));
}

static __device__ __forceinline__ void mma_m16n8k16(frag_c &c, const frag_a &a, const frag_b &b) {
    asm volatile("mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
                 "{%0,%1,%2,%3}, {%4,%5,%6,%7}, {%8,%9}, {%0,%1,%2,%3};"
                 : "+f"(c.x[0]), "+f"(c.x[1]), "+f"(c.x[2]), "+f"(c.x[3])
                 : "r"(a.r[0]), "r"(a.r[1]), "r"(a.r[2]), "r"(a.r[3]), "r"(b.r[0]), "r"(b.r[1]));
}

template <int D>
static __device__ __forceinline__ u32 swizzle_b(int r, int c) {
    return (u32)(((r * D + c) ^ ((r & 7) << 3)) * 2);
}

static __device__ __forceinline__ u32 swizzle_64(int r, int c) {
    return (u32)(((r * 64 + c) ^ ((r & 7) << 3)) * 2);
}

template <int D, int ROWS, int THREADS>
static __device__ __forceinline__ void stage_tile_bf16(u32 dst, const u16 *src, int valid, int ld, int tid) {
    constexpr int VEC_PER_ROW = D / 8; /* 8 for D=64, 16 for D=128 */
    constexpr int ROWS_PER_IT = THREADS / VEC_PER_ROW;
    constexpr int ITERS = ROWS / ROWS_PER_IT;
    const int r0 = tid / VEC_PER_ROW;
    const int c = (tid % VEC_PER_ROW) * 8;
    const u32 sa = dst + swizzle_b<D>(r0, c);
    if (valid >= ROWS) {
#pragma unroll
        for (int i = 0; i < ITERS; ++i) {
            const u16 *gp = src + (u64)(r0 + i * ROWS_PER_IT) * (u64)ld + c;
            asm volatile("cp.async.cg.shared.global [%0], [%1], 16;"
                         :: "r"(sa + (u32)(i * ROWS_PER_IT * D * 2)), "l"(gp) : "memory");
        }
    } else {
#pragma unroll
        for (int i = 0; i < ITERS; ++i) {
            const int r = r0 + i * ROWS_PER_IT;
            const u16 *gp = (r < valid) ? (src + (u64)r * (u64)ld + c) : src;
            asm volatile("cp.async.cg.shared.global [%0], [%1], 16, %2;"
                         :: "r"(sa + (u32)(i * ROWS_PER_IT * D * 2)), "l"(gp), "r"(r < valid ? 16 : 0) : "memory");
        }
    }
}

/* ============================================================================
 * 1. FlashAttention-2 Forward (Causal, GQA, BF16 TC, Shifted (fa_m, fa_logl))
 *    D=64:  BM=128, BN=128, 256 threads (8 warps), 81,920 B SMEM.
 *    D=128: BM=64,  BN=64,  128 threads (4 warps), 81,920 B SMEM.
 *    Uses LPT reverse blockIdx.y scheduling (longest causal rows first).
 * ============================================================================ */
template <int D, int BM, int BN, int THREADS>
static __device__ __forceinline__ void fa2_fwd_impl(
    const u16 *__restrict__ qkv,
    u16 *__restrict__ out_o,
    float *__restrict__ fa_m,
    float *__restrict__ fa_logl,
    int T, int n_h, int n_kv, float scale
) {
    constexpr int NT = BN / 8;
    constexpr int NP = BN / 16;
    constexpr int Q_BYTES = BM * D * 2;
    constexpr int KV_BYTES = BN * D * 2;
    constexpr int SMEM = Q_BYTES + 4 * KV_BYTES; /* Q + 2*(K, V) */
    extern __shared__ __align__(128) u16 smem[];
    asm volatile("{ .reg .u32 t; .reg .pred p; mov.u32 t, %%dynamic_smem_size;\n\t"
                 "setp.lt.u32 p, t, %0; @p trap; }" :: "n"(SMEM));

    const int tid = (int)threadIdx.x;
    const int warp = tid >> 5;
    const int lane = tid & 31;
    const int g = lane >> 2;    /* 0..7 */
    const int qq = lane & 3;    /* 0..3 */

    const int bh = (int)blockIdx.x;
    const int b = bh / n_h;
    const int h = bh % n_h;
    const int groups = n_h / n_kv;
    const int kv_h = h / groups;
    /* LPT reverse scheduling: heaviest causal Q-tiles launch first */
    const int q0 = ((int)gridDim.y - 1 - (int)blockIdx.y) * BM;
    const int nq = imin_d(BM, T - q0);
    if (nq <= 0) return;

    const int q_dim = n_h * D;
    const int kv_dim = n_kv * D;
    const int qkv_dim = q_dim + 2 * kv_dim;

    const u16 *q_base = qkv + (u64)b * (u64)T * (u64)qkv_dim + (u64)h * D;
    const u16 *k_base = qkv + (u64)b * (u64)T * (u64)qkv_dim + (u64)q_dim + (u64)kv_h * D;
    const u16 *v_base = qkv + (u64)b * (u64)T * (u64)qkv_dim + (u64)(q_dim + kv_dim) + (u64)kv_h * D;
    u16 *o_base = out_o + (u64)b * (u64)T * (u64)q_dim + (u64)h * D;

    const u32 s_q = smem_u32(smem);
    const u32 s_k0 = s_q + Q_BYTES;
    const u32 s_v0 = s_k0 + KV_BYTES;
    const u32 s_k1 = s_v0 + KV_BYTES;
    const u32 s_v1 = s_k1 + KV_BYTES;

    /* Stage Q tile + first K/V tile */
    stage_tile_bf16<D, BM, THREADS>(s_q, q_base + (u64)q0 * (u64)qkv_dim, nq, qkv_dim, tid);
    const int max_k = imin_d(T, q0 + nq);
    const int nk_tiles = (max_k + BN - 1) / BN;

    if (nk_tiles > 0) {
        const int nk0 = imin_d(BN, T);
        stage_tile_bf16<D, BN, THREADS>(s_k0, k_base, nk0, qkv_dim, tid);
        stage_tile_bf16<D, BN, THREADS>(s_v0, v_base, nk0, qkv_dim, tid);
    }
    asm volatile("cp.async.commit_group;" ::: "memory");
    asm volatile("cp.async.wait_group 0;" ::: "memory");
    __syncthreads();

    /* Online softmax state per warp's 16 rows (2 rows per lane: g and g+8) */
    float m_lo = -INFINITY, m_hi = -INFINITY;
    float l_lo = 0.0f, l_hi = 0.0f;
    frag_c acc[D / 8];
#pragma unroll
    for (int n = 0; n < D / 8; ++n) {
        acc[n].x[0] = acc[n].x[1] = acc[n].x[2] = acc[n].x[3] = 0.0f;
    }

    const int qr0 = warp * 16;
    const int ra = lane & 15, ca = (lane >> 4) * 8;
    const int rb = (lane & 7) + ((lane >> 4) << 3), cb = ((lane >> 3) & 1) * 8;

    int stage = 0;
    for (int kt = 0; kt < nk_tiles; ++kt, stage ^= 1) {
        const int k0 = kt * BN;
        const int nk = imin_d(BN, T - k0);
        const u32 s_k = (stage == 0) ? s_k0 : s_k1;
        const u32 s_v = (stage == 0) ? s_v0 : s_v1;

        /* Prefetch next K/V tile */
        if (kt + 1 < nk_tiles) {
            const int k_next = (kt + 1) * BN;
            const int nk_next = imin_d(BN, T - k_next);
            const u32 s_kn = (stage == 0) ? s_k1 : s_k0;
            const u32 s_vn = (stage == 0) ? s_v1 : s_v0;
            stage_tile_bf16<D, BN, THREADS>(s_kn, k_base + (u64)k_next * (u64)qkv_dim, nk_next, qkv_dim, tid);
            stage_tile_bf16<D, BN, THREADS>(s_vn, v_base + (u64)k_next * (u64)qkv_dim, nk_next, qkv_dim, tid);
            asm volatile("cp.async.commit_group;" ::: "memory");
        }

        /* Skip entirely masked tiles for this warp (all keys > max query row of this warp) */
        const int warp_max_q = q0 + imin_d(qr0 + 15, nq - 1);
        if (k0 <= warp_max_q && qr0 < nq) {
            frag_c sc[NT];
#pragma unroll
            for (int t = 0; t < NT; ++t) sc[t].x[0] = sc[t].x[1] = sc[t].x[2] = sc[t].x[3] = 0.0f;

#pragma unroll 1
            for (int kk = 0; kk < D; kk += 16) {
                const frag_a qa = ld_a(s_q + swizzle_b<D>(qr0 + ra, kk + ca));
                const u32 ob = swizzle_b<D>(rb, kk + cb);
#pragma unroll
                for (int t = 0; t < NT; t += 2) {
                    frag_b k0f, k1f;
                    ld_b2(s_k + ob + (u32)(t * 8 * D * 2), k0f, k1f);
                    mma_m16n8k16(sc[t], qa, k0f);
                    mma_m16n8k16(sc[t + 1], qa, k1f);
                }
            }

            /* Apply causal + bounds mask and find tile row maxima */
            const int q_row_lo = q0 + qr0 + g;
            const int q_row_hi = q_row_lo + 8;
            const bool full_valid = (k0 + BN - 1 <= q_row_lo) && (q_row_hi < T) && (nk == BN);

            float tile_m_lo = -INFINITY, tile_m_hi = -INFINITY;
#pragma unroll
            for (int t = 0; t < NT; ++t) {
                const int k_col0 = k0 + t * 8 + 2 * qq;
                const int k_col1 = k_col0 + 1;
                if (full_valid) {
                    sc[t].x[0] *= scale;
                    sc[t].x[1] *= scale;
                    sc[t].x[2] *= scale;
                    sc[t].x[3] *= scale;
                } else {
                    sc[t].x[0] = (q_row_lo < T && k_col0 < T && k_col0 <= q_row_lo) ? (sc[t].x[0] * scale) : -INFINITY;
                    sc[t].x[1] = (q_row_lo < T && k_col1 < T && k_col1 <= q_row_lo) ? (sc[t].x[1] * scale) : -INFINITY;
                    sc[t].x[2] = (q_row_hi < T && k_col0 < T && k_col0 <= q_row_hi) ? (sc[t].x[2] * scale) : -INFINITY;
                    sc[t].x[3] = (q_row_hi < T && k_col1 < T && k_col1 <= q_row_hi) ? (sc[t].x[3] * scale) : -INFINITY;
                }
                tile_m_lo = fmaxf(tile_m_lo, fmaxf(sc[t].x[0], sc[t].x[1]));
                tile_m_hi = fmaxf(tile_m_hi, fmaxf(sc[t].x[2], sc[t].x[3]));
            }
            /* Reduce max across 4 lanes sharing the same row */
            tile_m_lo = fmaxf(tile_m_lo, __shfl_xor_sync(0xffffffffu, tile_m_lo, 1));
            tile_m_lo = fmaxf(tile_m_lo, __shfl_xor_sync(0xffffffffu, tile_m_lo, 2));
            tile_m_hi = fmaxf(tile_m_hi, __shfl_xor_sync(0xffffffffu, tile_m_hi, 1));
            tile_m_hi = fmaxf(tile_m_hi, __shfl_xor_sync(0xffffffffu, tile_m_hi, 2));

            /* Empty tile makes zero state advance */
            const bool has_lo = isfinite(tile_m_lo);
            const bool has_hi = isfinite(tile_m_hi);
            const float new_m_lo = has_lo ? fmaxf(m_lo, tile_m_lo) : m_lo;
            const float new_m_hi = has_hi ? fmaxf(m_hi, tile_m_hi) : m_hi;

            const float alpha_lo = (has_lo && isfinite(m_lo)) ? exp_shifted(m_lo - new_m_lo) : (has_lo ? 0.0f : 1.0f);
            const float alpha_hi = (has_hi && isfinite(m_hi)) ? exp_shifted(m_hi - new_m_hi) : (has_hi ? 0.0f : 1.0f);

            l_lo *= alpha_lo;
            l_hi *= alpha_hi;
            m_lo = new_m_lo;
            m_hi = new_m_hi;
#pragma unroll
            for (int n = 0; n < D / 8; ++n) {
                acc[n].x[0] *= alpha_lo;
                acc[n].x[1] *= alpha_lo;
                acc[n].x[2] *= alpha_hi;
                acc[n].x[3] *= alpha_hi;
            }

            float p_sum_lo = 0.0f, p_sum_hi = 0.0f;
            frag_a pa[NP];
#pragma unroll
            for (int j = 0; j < NP; ++j) {
                const float p00 = (has_lo && isfinite(sc[2 * j].x[0])) ? exp_shifted(sc[2 * j].x[0] - m_lo) : 0.0f;
                const float p01 = (has_lo && isfinite(sc[2 * j].x[1])) ? exp_shifted(sc[2 * j].x[1] - m_lo) : 0.0f;
                const float p02 = (has_hi && isfinite(sc[2 * j].x[2])) ? exp_shifted(sc[2 * j].x[2] - m_hi) : 0.0f;
                const float p03 = (has_hi && isfinite(sc[2 * j].x[3])) ? exp_shifted(sc[2 * j].x[3] - m_hi) : 0.0f;

                const float p10 = (has_lo && isfinite(sc[2 * j + 1].x[0])) ? exp_shifted(sc[2 * j + 1].x[0] - m_lo) : 0.0f;
                const float p11 = (has_lo && isfinite(sc[2 * j + 1].x[1])) ? exp_shifted(sc[2 * j + 1].x[1] - m_lo) : 0.0f;
                const float p12 = (has_hi && isfinite(sc[2 * j + 1].x[2])) ? exp_shifted(sc[2 * j + 1].x[2] - m_hi) : 0.0f;
                const float p13 = (has_hi && isfinite(sc[2 * j + 1].x[3])) ? exp_shifted(sc[2 * j + 1].x[3] - m_hi) : 0.0f;

                p_sum_lo += p00 + p01 + p10 + p11;
                p_sum_hi += p02 + p03 + p12 + p13;

                pa[j].r[0] = pack_bf16x2(p00, p01);
                pa[j].r[1] = pack_bf16x2(p02, p03);
                pa[j].r[2] = pack_bf16x2(p10, p11);
                pa[j].r[3] = pack_bf16x2(p12, p13);
            }
            p_sum_lo += __shfl_xor_sync(0xffffffffu, p_sum_lo, 1);
            p_sum_lo += __shfl_xor_sync(0xffffffffu, p_sum_lo, 2);
            p_sum_hi += __shfl_xor_sync(0xffffffffu, p_sum_hi, 1);
            p_sum_hi += __shfl_xor_sync(0xffffffffu, p_sum_hi, 2);
            l_lo += p_sum_lo;
            l_hi += p_sum_hi;

            /* P @ V accumulation */
#pragma unroll
            for (int j = 0; j < NP; ++j) {
                const u32 joff = (u32)(j * 16 * D * 2);
#pragma unroll
                for (int n = 0; n < D / 8; n += 2) {
                    frag_b v0f, v1f;
                    ld_b2_trans(s_v + swizzle_b<D>(ra, n * 8 + ca) + joff, v0f, v1f);
                    mma_m16n8k16(acc[n], pa[j], v0f);
                    mma_m16n8k16(acc[n + 1], pa[j], v1f);
                }
            }
        }

        if (kt + 1 < nk_tiles) {
            asm volatile("cp.async.wait_group 0;" ::: "memory");
            __syncthreads();
        }
    }

    /* Normalize and store O (BF16) and shifted (fa_m, fa_logl) strictly predicated on q < T */
    const float inv_l_lo = (l_lo > 0.0f) ? (1.0f / l_lo) : 0.0f;
    const float inv_l_hi = (l_hi > 0.0f) ? (1.0f / l_hi) : 0.0f;
    const int row_lo = q0 + qr0 + g;
    const int row_hi = row_lo + 8;

    if (qq == 0) {
        if (row_lo < T) {
            fa_m[(u64)bh * T + row_lo] = m_lo;
            fa_logl[(u64)bh * T + row_lo] = (l_lo > 0.0f) ? logf(l_lo) : 0.0f;
        }
        if (row_hi < T) {
            fa_m[(u64)bh * T + row_hi] = m_hi;
            fa_logl[(u64)bh * T + row_hi] = (l_hi > 0.0f) ? logf(l_hi) : 0.0f;
        }
    }

#pragma unroll
    for (int n = 0; n < D / 8; ++n) {
        const int col = n * 8 + 2 * qq;
        if (row_lo < T) {
            *reinterpret_cast<u32 *>(o_base + (u64)row_lo * q_dim + col) =
                pack_bf16x2(acc[n].x[0] * inv_l_lo, acc[n].x[1] * inv_l_lo);
        }
        if (row_hi < T) {
            *reinterpret_cast<u32 *>(o_base + (u64)row_hi * q_dim + col) =
                pack_bf16x2(acc[n].x[2] * inv_l_hi, acc[n].x[3] * inv_l_hi);
        }
    }
}

extern "C" __global__ void __launch_bounds__(256, 2)
k_fa2_fwd_d64(const u16 *qkv, u16 *out_o, float *fa_m, float *fa_logl,
              int T, int n_h, int n_kv, float scale) {
    fa2_fwd_impl<64, 128, 64, 256>(qkv, out_o, fa_m, fa_logl, T, n_h, n_kv, scale);
}

extern "C" __global__ void __launch_bounds__(128, 1)
k_fa2_fwd_d128(const u16 *qkv, u16 *out_o, float *fa_m, float *fa_logl,
               int T, int n_h, int n_kv, float scale) {
    fa2_fwd_impl<128, 64, 64, 128>(qkv, out_o, fa_m, fa_logl, T, n_h, n_kv, scale);
}

/* ============================================================================
 * 1b. Hopper (sm_90a) FlashAttention-3 Forward using native WGMMA (HGMMA)
 *     BM=128, BN=64, 256 threads (2 warpgroups x 128 threads), double-buffered
 *     128B-swizzled K/V stages (48 KiB D=64 __launch_bounds__(256, 2);
 *     96 KiB D=128 __launch_bounds__(256, 1)).
 *     SS mode for S = Q @ K^T (zero Q/K register traffic), RS mode (.tnspB)
 *     for O += P_reg @ V_smem (zero P SMEM writeback, zero ldmatrix for V).
 * ============================================================================ */
static constexpr int AT_FA3_FWD_D64_SMEM      = (128 + 4 * 64) * 64 * 2;          /*  49,152 B (BM=128, BN=64, 2 CTA/SM) */
static constexpr int AT_FA3_FWD_D128_SMEM     = (128 + 4 * 64) * 128 * 2;         /*  98,304 B (BM=128, BN=64)  */
static constexpr int AT_FA3_BWD_DQ_D64_SMEM   = 2 * 16384 + 4 * 8192 + 2 * 8192 + 2 * 768;  /*  83,456 B */
static constexpr int AT_FA3_BWD_DQ_D128_SMEM  = 2 * 32768 + 4 * 16384 + 2 * 8192 + 2 * 768; /* 148,992 B */
static constexpr int AT_FA3_BWD_DKV_D64_SMEM  = 2 * 16384 + 4 * 8192 + 2 * 768;             /*  67,072 B */
static constexpr int AT_FA3_BWD_DKV_D128_SMEM = 2 * 32768 + 4 * 16384 + 2 * 768;            /* 132,608 B */

#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)

static __device__ __forceinline__ u64 make_wgmma_desc_128b_lbo(u32 smem_addr, u32 lbo_bytes, u32 sbo_bytes) {
    u64 d = 0ULL;
    d |= (u64)((smem_addr & 0x3FFFFu) >> 4);
    d |= ((u64)((lbo_bytes & 0x3FFFFu) >> 4) << 16);
    d |= ((u64)((sbo_bytes & 0x3FFFFu) >> 4) << 32);
    /* base_offset bits [51:49] = 0 for 1024B-aligned SWIZZLE_128B tiles */
    d |= (1ULL << 62); /* layout_type = 1 (SWIZZLE_128B) */
    return d;
}

static __device__ __forceinline__ u64 make_wgmma_desc_128b(u32 smem_addr, u32 sbo_bytes) {
    return make_wgmma_desc_128b_lbo(smem_addr, 16u, sbo_bytes);
}

static __device__ __forceinline__ void fence_proxy_async_shared_cta(void) {
    asm volatile("fence.proxy.async.shared::cta;" ::: "memory");
}

static __device__ __forceinline__ void wgmma_fence(void) {
    asm volatile("wgmma.fence.sync.aligned;" ::: "memory");
}

static __device__ __forceinline__ void wgmma_commit(void) {
    asm volatile("wgmma.commit_group.sync.aligned;" ::: "memory");
}

static __device__ __forceinline__ void wgmma_wait_0(void) {
    asm volatile("wgmma.wait_group.sync.aligned 0;" ::: "memory");
}

static __device__ __forceinline__ void red_add_f32x2_sm90(float *p, float v0, float v1) {
    asm volatile("red.relaxed.gpu.global.add.v2.f32 [%0], {%1, %2};" :: "l"(p), "f"(v0), "f"(v1) : "memory");
}

template <int SCALE_D>
static __device__ __forceinline__ void wgmma_ss_m64n64k16(float d[32], u64 desc_a, u64 desc_b) {
    asm volatile(
        "{ .reg .pred p; setp.ne.u32 p, %34, 0;\n\t"
        "wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31}, "
        "%32, %33, p, 1, 1, 0, 0; }"
        : "+f"(d[0]),  "+f"(d[1]),  "+f"(d[2]),  "+f"(d[3]),
          "+f"(d[4]),  "+f"(d[5]),  "+f"(d[6]),  "+f"(d[7]),
          "+f"(d[8]),  "+f"(d[9]),  "+f"(d[10]), "+f"(d[11]),
          "+f"(d[12]), "+f"(d[13]), "+f"(d[14]), "+f"(d[15]),
          "+f"(d[16]), "+f"(d[17]), "+f"(d[18]), "+f"(d[19]),
          "+f"(d[20]), "+f"(d[21]), "+f"(d[22]), "+f"(d[23]),
          "+f"(d[24]), "+f"(d[25]), "+f"(d[26]), "+f"(d[27]),
          "+f"(d[28]), "+f"(d[29]), "+f"(d[30]), "+f"(d[31])
        : "l"(desc_a), "l"(desc_b), "n"(SCALE_D)
    );
}

template <int SCALE_D>
static __device__ __forceinline__ void wgmma_ss_m64n64k16_tnspab(float d[32], u64 desc_a, u64 desc_b) {
    asm volatile(
        "{ .reg .pred p; setp.ne.u32 p, %34, 0;\n\t"
        "wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31}, "
        "%32, %33, p, 1, 1, 1, 1; }"
        : "+f"(d[0]),  "+f"(d[1]),  "+f"(d[2]),  "+f"(d[3]),
          "+f"(d[4]),  "+f"(d[5]),  "+f"(d[6]),  "+f"(d[7]),
          "+f"(d[8]),  "+f"(d[9]),  "+f"(d[10]), "+f"(d[11]),
          "+f"(d[12]), "+f"(d[13]), "+f"(d[14]), "+f"(d[15]),
          "+f"(d[16]), "+f"(d[17]), "+f"(d[18]), "+f"(d[19]),
          "+f"(d[20]), "+f"(d[21]), "+f"(d[22]), "+f"(d[23]),
          "+f"(d[24]), "+f"(d[25]), "+f"(d[26]), "+f"(d[27]),
          "+f"(d[28]), "+f"(d[29]), "+f"(d[30]), "+f"(d[31])
        : "l"(desc_a), "l"(desc_b), "n"(SCALE_D)
    );
}

template <int SCALE_D>
static __device__ __forceinline__ void wgmma_rs_m64n64k16_tnspb(float d[32], const frag_a &a, u64 desc_b) {
    asm volatile(
        "{ .reg .pred p; setp.ne.u32 p, %37, 0;\n\t"
        "wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31}, "
        "{%32,%33,%34,%35}, %36, p, 1, 1, 1; }"
        : "+f"(d[0]),  "+f"(d[1]),  "+f"(d[2]),  "+f"(d[3]),
          "+f"(d[4]),  "+f"(d[5]),  "+f"(d[6]),  "+f"(d[7]),
          "+f"(d[8]),  "+f"(d[9]),  "+f"(d[10]), "+f"(d[11]),
          "+f"(d[12]), "+f"(d[13]), "+f"(d[14]), "+f"(d[15]),
          "+f"(d[16]), "+f"(d[17]), "+f"(d[18]), "+f"(d[19]),
          "+f"(d[20]), "+f"(d[21]), "+f"(d[22]), "+f"(d[23]),
          "+f"(d[24]), "+f"(d[25]), "+f"(d[26]), "+f"(d[27]),
          "+f"(d[28]), "+f"(d[29]), "+f"(d[30]), "+f"(d[31])
        : "r"(a.r[0]), "r"(a.r[1]), "r"(a.r[2]), "r"(a.r[3]), "l"(desc_b), "n"(SCALE_D)
    );
}

template <int SCALE_D>
static __device__ __forceinline__ void wgmma_rs_m64n128k16_tnspb(float d[64], const frag_a &a, u64 desc_b) {
    asm volatile(
        "{ .reg .pred p; setp.ne.u32 p, %69, 0;\n\t"
        "wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31,"
        "%32,%33,%34,%35,%36,%37,%38,%39,%40,%41,%42,%43,%44,%45,%46,%47,"
        "%48,%49,%50,%51,%52,%53,%54,%55,%56,%57,%58,%59,%60,%61,%62,%63}, "
        "{%64,%65,%66,%67}, %68, p, 1, 1, 1; }"
        : "+f"(d[0]),  "+f"(d[1]),  "+f"(d[2]),  "+f"(d[3]),
          "+f"(d[4]),  "+f"(d[5]),  "+f"(d[6]),  "+f"(d[7]),
          "+f"(d[8]),  "+f"(d[9]),  "+f"(d[10]), "+f"(d[11]),
          "+f"(d[12]), "+f"(d[13]), "+f"(d[14]), "+f"(d[15]),
          "+f"(d[16]), "+f"(d[17]), "+f"(d[18]), "+f"(d[19]),
          "+f"(d[20]), "+f"(d[21]), "+f"(d[22]), "+f"(d[23]),
          "+f"(d[24]), "+f"(d[25]), "+f"(d[26]), "+f"(d[27]),
          "+f"(d[28]), "+f"(d[29]), "+f"(d[30]), "+f"(d[31]),
          "+f"(d[32]), "+f"(d[33]), "+f"(d[34]), "+f"(d[35]),
          "+f"(d[36]), "+f"(d[37]), "+f"(d[38]), "+f"(d[39]),
          "+f"(d[40]), "+f"(d[41]), "+f"(d[42]), "+f"(d[43]),
          "+f"(d[44]), "+f"(d[45]), "+f"(d[46]), "+f"(d[47]),
          "+f"(d[48]), "+f"(d[49]), "+f"(d[50]), "+f"(d[51]),
          "+f"(d[52]), "+f"(d[53]), "+f"(d[54]), "+f"(d[55]),
          "+f"(d[56]), "+f"(d[57]), "+f"(d[58]), "+f"(d[59]),
          "+f"(d[60]), "+f"(d[61]), "+f"(d[62]), "+f"(d[63])
        : "r"(a.r[0]), "r"(a.r[1]), "r"(a.r[2]), "r"(a.r[3]), "l"(desc_b), "n"(SCALE_D)
    );
}

/* Stage [ROWS, D] BF16 into (D/64) contiguous [ROWS, 64] SWIZZLE_128B halves.
 * For THREADS=256 and D=64/128, ROWS_PER_IT is 32/16 (both multiples of 8),
 * so swizzle_64(r0 + i*ROWS_PER_IT, c64) == swizzle_64(r0, c64) + i*ROWS_PER_IT*128. */
template <int D, int ROWS, int THREADS>
static __device__ __forceinline__ void stage_tile_wgmma_128b(
    u32 dst, const u16 *src, int valid, int ld, int tid
) {
    constexpr int VEC_PER_ROW = D / 8;
    constexpr int ROWS_PER_IT = THREADS / VEC_PER_ROW;
    constexpr int ITERS = ROWS / ROWS_PER_IT;
    constexpr u32 HALF_BYTES = (u32)(ROWS * 64 * 2);
    const int r0 = tid / VEC_PER_ROW;
    const int c_full = (tid % VEC_PER_ROW) * 8;
    const int half = c_full >> 6;
    const int c64 = c_full & 63;
    const u32 sa = dst + (u32)half * HALF_BYTES + swizzle_64(r0, c64);
    if (valid >= ROWS) {
#pragma unroll
        for (int i = 0; i < ITERS; ++i) {
            const u16 *gp = src + (u64)(r0 + i * ROWS_PER_IT) * (u64)ld + c_full;
            asm volatile("cp.async.cg.shared.global [%0], [%1], 16;"
                         :: "r"(sa + (u32)(i * ROWS_PER_IT * 128)), "l"(gp) : "memory");
        }
    } else {
#pragma unroll
        for (int i = 0; i < ITERS; ++i) {
            const int r = r0 + i * ROWS_PER_IT;
            const u16 *gp = (r < valid) ? (src + (u64)r * (u64)ld + c_full) : src;
            asm volatile("cp.async.cg.shared.global [%0], [%1], 16, %2;"
                         :: "r"(sa + (u32)(i * ROWS_PER_IT * 128)), "l"(gp), "r"(r < valid ? 16 : 0) : "memory");
        }
    }
}

template <int D>
static __device__ __forceinline__ void fa3_fwd_sm90_impl(
    const u16 *__restrict__ qkv,
    u16 *__restrict__ out_o,
    float *__restrict__ fa_m,
    float *__restrict__ fa_logl,
    int T, int n_h, int n_kv, float scale
) {
    constexpr int BM = 128;
    constexpr int BN = 64;
    constexpr int THREADS = 256;
    constexpr int HALVES = D / 64; /* 1 for D=64, 2 for D=128 */
    constexpr int NT = BN / 8;     /* 8 */
    constexpr int NP = BN / 16;    /* 4 */
    constexpr u32 Q_HALF_BYTES = (u32)(BM * 64 * 2);  /* 16,384 B (1024B aligned) */
    constexpr u32 KV_HALF_BYTES = (u32)(BN * 64 * 2); /*  8,192 B (1024B aligned) */
    constexpr u32 Q_BYTES = (u32)(HALVES * Q_HALF_BYTES);
    constexpr u32 KV_BYTES = (u32)(HALVES * KV_HALF_BYTES);
    constexpr u32 SMEM = Q_BYTES + 4u * KV_BYTES;
    extern __shared__ __align__(1024) u16 smem[];
    asm volatile("{ .reg .u32 t; .reg .pred p; mov.u32 t, %%dynamic_smem_size;\n\t"
                 "setp.lt.u32 p, t, %0; @p trap; }" :: "n"(SMEM));
    const u32 s_q = smem_u32(smem);
    if ((s_q & 1023u) != 0u) { asm volatile("trap;"); }

    const int tid = (int)threadIdx.x;
    const int wg = tid >> 7;          /* 0 or 1 (warpgroup id) */
    const int warp_in_wg = (tid >> 5) & 3;
    const int lane = tid & 31;
    const int g = lane >> 2;          /* 0..7 */
    const int qq = lane & 3;          /* 0..3 */

    const int bh = (int)blockIdx.x;
    const int b = bh / n_h;
    const int h = bh % n_h;
    const int groups = n_h / n_kv;
    const int kv_h = h / groups;
    /* LPT reverse scheduling: heaviest causal Q-tiles launch first */
    const int q0 = ((int)gridDim.y - 1 - (int)blockIdx.y) * BM;
    const int nq = imin_d(BM, T - q0);
    if (nq <= 0) return;

    const int q_dim = n_h * D;
    const int kv_dim = n_kv * D;
    const int qkv_dim = q_dim + 2 * kv_dim;

    const u16 *q_base = qkv + (u64)b * (u64)T * (u64)qkv_dim + (u64)h * D;
    const u16 *k_base = qkv + (u64)b * (u64)T * (u64)qkv_dim + (u64)q_dim + (u64)kv_h * D;
    const u16 *v_base = qkv + (u64)b * (u64)T * (u64)qkv_dim + (u64)(q_dim + kv_dim) + (u64)kv_h * D;
    u16 *o_base = out_o + (u64)b * (u64)T * (u64)q_dim + (u64)h * D;

    const u32 s_k0 = s_q + Q_BYTES;
    const u32 s_v0 = s_k0 + KV_BYTES;
    const u32 s_k1 = s_v0 + KV_BYTES;
    const u32 s_v1 = s_k1 + KV_BYTES;

    stage_tile_wgmma_128b<D, BM, THREADS>(s_q, q_base + (u64)q0 * (u64)qkv_dim, nq, qkv_dim, tid);
    const int max_k = imin_d(T, q0 + nq);
    const int nk_tiles = (max_k + BN - 1) / BN;

    if (nk_tiles > 0) {
        const int nk0 = imin_d(BN, T);
        stage_tile_wgmma_128b<D, BN, THREADS>(s_k0, k_base, nk0, qkv_dim, tid);
        stage_tile_wgmma_128b<D, BN, THREADS>(s_v0, v_base, nk0, qkv_dim, tid);
    }
    asm volatile("cp.async.commit_group;" ::: "memory");
    asm volatile("cp.async.wait_group 0;" ::: "memory");
    fence_proxy_async_shared_cta();
    __syncthreads();

    float m_lo = -INFINITY, m_hi = -INFINITY;
    float l_lo = 0.0f, l_hi = 0.0f;
    float acc[HALVES * 32];
#pragma unroll
    for (int i = 0; i < HALVES * 32; ++i) acc[i] = 0.0f;

    const int wg_row0 = wg * 64;
    const int qr0 = wg_row0 + warp_in_wg * 16;
    const int wg_q_start = q0 + wg_row0;
    const int wg_max_q = q0 + imin_d(wg_row0 + 63, nq - 1);
    const u32 q_wg_off = (u32)(wg_row0 * 128); /* 64 rows * 128 B/row = 8,192 B (1024B aligned) */

    int stage = 0;
    for (int kt = 0; kt < nk_tiles; ++kt, stage ^= 1) {
        const int k0 = kt * BN;
        const int nk = imin_d(BN, T - k0);
        const u32 s_k = (stage == 0) ? s_k0 : s_k1;
        const u32 s_v = (stage == 0) ? s_v0 : s_v1;

        if (kt + 1 < nk_tiles) {
            const int k_next = (kt + 1) * BN;
            const int nk_next = imin_d(BN, T - k_next);
            const u32 s_kn = (stage == 0) ? s_k1 : s_k0;
            const u32 s_vn = (stage == 0) ? s_v1 : s_v0;
            stage_tile_wgmma_128b<D, BN, THREADS>(s_kn, k_base + (u64)k_next * (u64)qkv_dim, nk_next, qkv_dim, tid);
            stage_tile_wgmma_128b<D, BN, THREADS>(s_vn, v_base + (u64)k_next * (u64)qkv_dim, nk_next, qkv_dim, tid);
            asm volatile("cp.async.commit_group;" ::: "memory");
        }

        /* Warpgroup-uniform causal tile predicate (all 128 threads in wg take the same branch) */
        if (wg_q_start < T && k0 <= wg_max_q) {
            float sc[NT * 4];
            wgmma_fence();
#pragma unroll
            for (int hh = 0; hh < HALVES; ++hh) {
                const u64 dq0 = make_wgmma_desc_128b(s_q + (u32)hh * Q_HALF_BYTES + q_wg_off, 1024u);
                const u64 dk0 = make_wgmma_desc_128b(s_k + (u32)hh * KV_HALF_BYTES, 1024u);
                if (hh == 0) {
                    wgmma_ss_m64n64k16<0>(sc, dq0 + 0ULL, dk0 + 0ULL);
                } else {
                    wgmma_ss_m64n64k16<1>(sc, dq0 + 0ULL, dk0 + 0ULL);
                }
                wgmma_ss_m64n64k16<1>(sc, dq0 + 2ULL, dk0 + 2ULL);
                wgmma_ss_m64n64k16<1>(sc, dq0 + 4ULL, dk0 + 4ULL);
                wgmma_ss_m64n64k16<1>(sc, dq0 + 6ULL, dk0 + 6ULL);
            }
            wgmma_commit();
            wgmma_wait_0();

            const int q_row_lo = q0 + qr0 + g;
            const int q_row_hi = q_row_lo + 8;
            const bool full_valid = (k0 + BN - 1 <= q_row_lo) && (q_row_hi < T) && (nk == BN);

            float tile_m_lo = -INFINITY, tile_m_hi = -INFINITY;
#pragma unroll
            for (int t = 0; t < NT; ++t) {
                const int k_col0 = k0 + t * 8 + 2 * qq;
                const int k_col1 = k_col0 + 1;
                if (full_valid) {
                    sc[4 * t + 0] = __fmul_rn(sc[4 * t + 0], scale);
                    sc[4 * t + 1] = __fmul_rn(sc[4 * t + 1], scale);
                    sc[4 * t + 2] = __fmul_rn(sc[4 * t + 2], scale);
                    sc[4 * t + 3] = __fmul_rn(sc[4 * t + 3], scale);
                } else {
                    sc[4 * t + 0] = (q_row_lo < T && k_col0 < T && k_col0 <= q_row_lo) ? __fmul_rn(sc[4 * t + 0], scale) : -INFINITY;
                    sc[4 * t + 1] = (q_row_lo < T && k_col1 < T && k_col1 <= q_row_lo) ? __fmul_rn(sc[4 * t + 1], scale) : -INFINITY;
                    sc[4 * t + 2] = (q_row_hi < T && k_col0 < T && k_col0 <= q_row_hi) ? __fmul_rn(sc[4 * t + 2], scale) : -INFINITY;
                    sc[4 * t + 3] = (q_row_hi < T && k_col1 < T && k_col1 <= q_row_hi) ? __fmul_rn(sc[4 * t + 3], scale) : -INFINITY;
                }
                tile_m_lo = fmaxf(tile_m_lo, fmaxf(sc[4 * t + 0], sc[4 * t + 1]));
                tile_m_hi = fmaxf(tile_m_hi, fmaxf(sc[4 * t + 2], sc[4 * t + 3]));
            }
            tile_m_lo = fmaxf(tile_m_lo, __shfl_xor_sync(0xffffffffu, tile_m_lo, 1));
            tile_m_lo = fmaxf(tile_m_lo, __shfl_xor_sync(0xffffffffu, tile_m_lo, 2));
            tile_m_hi = fmaxf(tile_m_hi, __shfl_xor_sync(0xffffffffu, tile_m_hi, 1));
            tile_m_hi = fmaxf(tile_m_hi, __shfl_xor_sync(0xffffffffu, tile_m_hi, 2));

            const bool has_lo = isfinite(tile_m_lo);
            const bool has_hi = isfinite(tile_m_hi);
            const float new_m_lo = has_lo ? fmaxf(m_lo, tile_m_lo) : m_lo;
            const float new_m_hi = has_hi ? fmaxf(m_hi, tile_m_hi) : m_hi;

            const float alpha_lo = (has_lo && isfinite(m_lo)) ? exp_shifted(m_lo - new_m_lo) : (has_lo ? 0.0f : 1.0f);
            const float alpha_hi = (has_hi && isfinite(m_hi)) ? exp_shifted(m_hi - new_m_hi) : (has_hi ? 0.0f : 1.0f);

            l_lo *= alpha_lo;
            l_hi *= alpha_hi;
            m_lo = new_m_lo;
            m_hi = new_m_hi;

#pragma unroll
            for (int t = 0; t < HALVES * 8; ++t) {
                acc[4 * t + 0] *= alpha_lo;
                acc[4 * t + 1] *= alpha_lo;
                acc[4 * t + 2] *= alpha_hi;
                acc[4 * t + 3] *= alpha_hi;
            }

            float p_sum_lo = 0.0f, p_sum_hi = 0.0f;
            frag_a pa[NP];
#pragma unroll
            for (int j = 0; j < NP; ++j) {
                const float p00 = (has_lo && isfinite(sc[8 * j + 0])) ? exp_shifted(sc[8 * j + 0] - m_lo) : 0.0f;
                const float p01 = (has_lo && isfinite(sc[8 * j + 1])) ? exp_shifted(sc[8 * j + 1] - m_lo) : 0.0f;
                const float p02 = (has_hi && isfinite(sc[8 * j + 2])) ? exp_shifted(sc[8 * j + 2] - m_hi) : 0.0f;
                const float p03 = (has_hi && isfinite(sc[8 * j + 3])) ? exp_shifted(sc[8 * j + 3] - m_hi) : 0.0f;

                const float p10 = (has_lo && isfinite(sc[8 * j + 4])) ? exp_shifted(sc[8 * j + 4] - m_lo) : 0.0f;
                const float p11 = (has_lo && isfinite(sc[8 * j + 5])) ? exp_shifted(sc[8 * j + 5] - m_lo) : 0.0f;
                const float p12 = (has_hi && isfinite(sc[8 * j + 6])) ? exp_shifted(sc[8 * j + 6] - m_hi) : 0.0f;
                const float p13 = (has_hi && isfinite(sc[8 * j + 7])) ? exp_shifted(sc[8 * j + 7] - m_hi) : 0.0f;

                p_sum_lo += p00 + p01 + p10 + p11;
                p_sum_hi += p02 + p03 + p12 + p13;

                pa[j].r[0] = pack_bf16x2(p00, p01);
                pa[j].r[1] = pack_bf16x2(p02, p03);
                pa[j].r[2] = pack_bf16x2(p10, p11);
                pa[j].r[3] = pack_bf16x2(p12, p13);
            }
            p_sum_lo += __shfl_xor_sync(0xffffffffu, p_sum_lo, 1);
            p_sum_lo += __shfl_xor_sync(0xffffffffu, p_sum_lo, 2);
            p_sum_hi += __shfl_xor_sync(0xffffffffu, p_sum_hi, 1);
            p_sum_hi += __shfl_xor_sync(0xffffffffu, p_sum_hi, 2);
            l_lo += p_sum_lo;
            l_hi += p_sum_hi;

            wgmma_fence();
            if constexpr (D == 128) {
                /* Full 128-wide HGMMA.64x128x16: V_left & V_right separated by LBO = KV_HALF_BYTES */
                const u64 dv0 = make_wgmma_desc_128b_lbo(s_v, KV_HALF_BYTES, 1024u);
#pragma unroll
                for (int j = 0; j < NP; ++j) {
                    wgmma_rs_m64n128k16_tnspb<1>(acc, pa[j], dv0 + (u64)j * 128ULL);
                }
            } else {
                const u64 dv0 = make_wgmma_desc_128b(s_v, 1024u);
#pragma unroll
                for (int j = 0; j < NP; ++j) {
                    wgmma_rs_m64n64k16_tnspb<1>(acc, pa[j], dv0 + (u64)j * 128ULL);
                }
            }
            wgmma_commit();
            wgmma_wait_0();
        }

        if (kt + 1 < nk_tiles) {
            asm volatile("cp.async.wait_group 0;" ::: "memory");
            fence_proxy_async_shared_cta();
            __syncthreads();
        }
    }

    const float inv_l_lo = (l_lo > 0.0f) ? (1.0f / l_lo) : 0.0f;
    const float inv_l_hi = (l_hi > 0.0f) ? (1.0f / l_hi) : 0.0f;
    const int row_lo = q0 + qr0 + g;
    const int row_hi = row_lo + 8;

    if (qq == 0) {
        if (row_lo < T) {
            fa_m[(u64)bh * T + row_lo] = m_lo;
            fa_logl[(u64)bh * T + row_lo] = (l_lo > 0.0f) ? logf(l_lo) : 0.0f;
        }
        if (row_hi < T) {
            fa_m[(u64)bh * T + row_hi] = m_hi;
            fa_logl[(u64)bh * T + row_hi] = (l_hi > 0.0f) ? logf(l_hi) : 0.0f;
        }
    }

#pragma unroll
    for (int t = 0; t < HALVES * 8; ++t) {
        const int col = t * 8 + 2 * qq;
        if (row_lo < T) {
            *reinterpret_cast<u32 *>(o_base + (u64)row_lo * q_dim + col) =
                pack_bf16x2(acc[4 * t + 0] * inv_l_lo, acc[4 * t + 1] * inv_l_lo);
        }
        if (row_hi < T) {
            *reinterpret_cast<u32 *>(o_base + (u64)row_hi * q_dim + col) =
                pack_bf16x2(acc[4 * t + 2] * inv_l_hi, acc[4 * t + 3] * inv_l_hi);
        }
    }
}

#endif /* __CUDA_ARCH__ == 900 && __CUDA_ARCH_FEAT_SM90_ALL */

extern "C" __global__ void __launch_bounds__(256, 2)
k_fa3_fwd_d64_sm90(const u16 *qkv, u16 *out_o, float *fa_m, float *fa_logl,
                   int T, int n_h, int n_kv, float scale) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    fa3_fwd_sm90_impl<64>(qkv, out_o, fa_m, fa_logl, T, n_h, n_kv, scale);
#else
    (void)qkv; (void)out_o; (void)fa_m; (void)fa_logl; (void)T; (void)n_h; (void)n_kv; (void)scale;
    asm volatile("trap;");
#endif
}

extern "C" __global__ void __launch_bounds__(256, 1)
k_fa3_fwd_d128_sm90(const u16 *qkv, u16 *out_o, float *fa_m, float *fa_logl,
                    int T, int n_h, int n_kv, float scale) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    fa3_fwd_sm90_impl<128>(qkv, out_o, fa_m, fa_logl, T, n_h, n_kv, scale);
#else
    (void)qkv; (void)out_o; (void)fa_m; (void)fa_logl; (void)T; (void)n_h; (void)n_kv; (void)scale;
    asm volatile("trap;");
#endif
}

/* ============================================================================
 * 1c. Hopper (sm_90a) FlashAttention-3 Backward using native WGMMA (HGMMA)
 *     BN=128 (2 warpgroups x 64 K/V rows), BM=64 (Q/dO tiles), 256 threads.
 *     All 5 backward GEMMs execute on Hopper HGMMA.64x64x16.F32.BF16:
 *       1) S^T = K_wg @ Q^T            (SS, trans_a=0, trans_b=0)
 *       2) dP^T = V_wg @ dO^T          (SS, trans_a=0, trans_b=0)
 *       3) dV_wg += P^T_reg @ dO       (RS, trans_b=1)
 *       4) dK_wg += dS^T_reg @ Q       (RS, trans_b=1)
 *       5) dQ += dS @ K_wg (WRITE_DQ)  (SS, trans_a=1, trans_b=1 + red.add.v2)
 * ============================================================================ */
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)

template <int D, int WRITE_DQ>
static __device__ __forceinline__ void fa3_bwd_sm90_impl(
    const u16 *__restrict__ qkv,
    const u16 *__restrict__ dout,
    const float *__restrict__ fa_m,
    const float *__restrict__ fa_logl,
    const float *__restrict__ fa_delta,
    float *__restrict__ dq,
    float *__restrict__ dk,
    float *__restrict__ dv,
    int T, int n_h, int n_kv, float scale
) {
    constexpr int BM = 64;
    constexpr int BN = 128;
    constexpr int THREADS = 256;
    constexpr int HALVES = D / 64;
    constexpr u32 KV_HALF_BYTES = (u32)(BN * 64 * 2); /* 16,384 B (1024B aligned) */
    constexpr u32 Q_HALF_BYTES  = (u32)(BM * 64 * 2); /*  8,192 B (1024B aligned) */
    constexpr u32 KV_BYTES = (u32)(HALVES * KV_HALF_BYTES);
    constexpr u32 Q_BYTES  = (u32)(HALVES * Q_HALF_BYTES);
    constexpr u32 DS_WG_BYTES = WRITE_DQ ? (u32)(64 * 64 * 2) : 0u; /* 8,192 B per wg */
    constexpr u32 VEC_STAGE_BYTES = 3u * 64u * 4u; /* 768 B per stage: fa_m, fa_logl, fa_delta */
    constexpr u32 SMEM = 2u * KV_BYTES + 4u * Q_BYTES + 2u * DS_WG_BYTES + 2u * VEC_STAGE_BYTES;
    extern __shared__ __align__(1024) u16 smem[];
    asm volatile("{ .reg .u32 t; .reg .pred p; mov.u32 t, %%dynamic_smem_size;\n\t"
                 "setp.lt.u32 p, t, %0; @p trap; }" :: "n"(SMEM));
    const u32 s_k   = smem_u32(smem);
    if ((s_k & 1023u) != 0u) { asm volatile("trap;"); }

    const int tid = (int)threadIdx.x;
    const int wg = tid >> 7;
    const int warp_in_wg = (tid >> 5) & 3;
    const int lane = tid & 31;
    const int g = lane >> 2;
    const int qq = lane & 3;

    const int bkv = (int)blockIdx.x;
    const int b = bkv / n_kv;
    const int kv_h = bkv % n_kv;
    const int groups = n_h / n_kv;
    const int k0 = (int)blockIdx.y * BN;
    const int nk = imin_d(BN, T - k0);
    if (nk <= 0) return;

    const int q_dim = n_h * D;
    const int kv_dim = n_kv * D;
    const int qkv_dim = q_dim + 2 * kv_dim;

    const u16 *k_base = qkv + (u64)b * (u64)T * (u64)qkv_dim + (u64)q_dim + (u64)kv_h * D;
    const u16 *v_base = qkv + (u64)b * (u64)T * (u64)qkv_dim + (u64)(q_dim + kv_dim) + (u64)kv_h * D;
    float *dk_base = dk + (u64)b * (u64)T * (u64)kv_dim + (u64)kv_h * D;
    float *dv_base = dv + (u64)b * (u64)T * (u64)kv_dim + (u64)kv_h * D;

    const u32 s_v   = s_k + KV_BYTES;
    const u32 s_q0  = s_v + KV_BYTES;
    const u32 s_do0 = s_q0 + Q_BYTES;
    const u32 s_q1  = s_do0 + Q_BYTES;
    const u32 s_do1 = s_q1 + Q_BYTES;
    const u32 s_ds0 = s_do1 + Q_BYTES;
    const u32 s_ds_wg = s_ds0 + (u32)wg * DS_WG_BYTES;
    uint8_t *s_ds_wg_ptr = reinterpret_cast<uint8_t *>(smem) + 2u * KV_BYTES + 4u * Q_BYTES + (u32)wg * DS_WG_BYTES;
    float *s_vec0 = reinterpret_cast<float *>(reinterpret_cast<uint8_t *>(smem) + 2u * KV_BYTES + 4u * Q_BYTES + 2u * DS_WG_BYTES);
    float *s_vec1 = s_vec0 + 3 * 64;

    stage_tile_wgmma_128b<D, BN, THREADS>(s_k, k_base + (u64)k0 * (u64)qkv_dim, nk, qkv_dim, tid);
    stage_tile_wgmma_128b<D, BN, THREADS>(s_v, v_base + (u64)k0 * (u64)qkv_dim, nk, qkv_dim, tid);
    asm volatile("cp.async.commit_group;" ::: "memory");
    asm volatile("cp.async.wait_group 0;" ::: "memory");
    fence_proxy_async_shared_cta();
    __syncthreads();

    float acc_dk[HALVES * 32];
    float acc_dv[HALVES * 32];
#pragma unroll
    for (int i = 0; i < HALVES * 32; ++i) {
        acc_dk[i] = 0.0f;
        acc_dv[i] = 0.0f;
    }

    const int wg_k_rel0 = wg * 64;
    const int wg_k_start = k0 + wg_k_rel0;
    const u32 kv_wg_off = (u32)(wg_k_rel0 * 128); /* 64 * 128 B = 8,192 B (1024B aligned) */
    const int kr_lo = warp_in_wg * 16 + g;
    const int kr_hi = kr_lo + 8;
    const int k_abs_lo = wg_k_start + kr_lo;
    const int k_abs_hi = wg_k_start + kr_hi;

    const int qt_start = k0 / BM;
    const int qt_end = (T + BM - 1) / BM;
    const int nq_tiles = qt_end - qt_start;
    const int q_shift = (WRITE_DQ && nq_tiles > 1) ? ((int)blockIdx.y % nq_tiles) : 0;

    for (int g_idx = 0; g_idx < groups; ++g_idx) {
        const int h = kv_h * groups + g_idx;
        const int bh = b * n_h + h;
        const u16 *q_base = qkv + (u64)b * (u64)T * (u64)qkv_dim + (u64)h * D;
        const u16 *do_base = dout + (u64)b * (u64)T * (u64)q_dim + (u64)h * D;
        float *dq_base = dq + (u64)b * (u64)T * (u64)q_dim + (u64)h * D;

        if (nq_tiles <= 0) continue;

        /* Stage first Q/dO tile into stage 0 */
        {
            const int qt0 = qt_start + (q_shift % nq_tiles);
            const int q0_init = qt0 * BM;
            const int nq_init = imin_d(BM, T - q0_init);
            stage_tile_wgmma_128b<D, BM, THREADS>(s_q0, q_base + (u64)q0_init * (u64)qkv_dim, nq_init, qkv_dim, tid);
            stage_tile_wgmma_128b<D, BM, THREADS>(s_do0, do_base + (u64)q0_init * (u64)q_dim, nq_init, q_dim, tid);
            asm volatile("cp.async.commit_group;" ::: "memory");
            if (tid < 64) {
                const int qr = q0_init + tid;
                if (qr < T) {
                    s_vec0[tid]       = fa_m[(u64)bh * T + qr];
                    s_vec0[64 + tid]  = fa_logl[(u64)bh * T + qr];
                    s_vec0[128 + tid] = fa_delta[(u64)bh * T + qr];
                } else {
                    s_vec0[tid] = s_vec0[64 + tid] = s_vec0[128 + tid] = 0.0f;
                }
            }
            asm volatile("cp.async.wait_group 0;" ::: "memory");
            fence_proxy_async_shared_cta();
            __syncthreads();
        }

        int stage = 0;
        for (int qi = 0; qi < nq_tiles; ++qi, stage ^= 1) {
            const int qt = qt_start + ((qi + q_shift) % nq_tiles);
            const int q0 = qt * BM;
            const int nq = imin_d(BM, T - q0);
            const u32 s_q  = (stage == 0) ? s_q0  : s_q1;
            const u32 s_do = (stage == 0) ? s_do0 : s_do1;
            const float *s_m = ((stage == 0) ? s_vec0 : s_vec1);
            const float *s_l = s_m + 64;
            const float *s_d = s_l + 64;

            /* Async prefetch next Q/dO tile into opposite stage overlapped with HGMMA */
            if (qi + 1 < nq_tiles) {
                const int qt_n = qt_start + ((qi + 1 + q_shift) % nq_tiles);
                const int q0_n = qt_n * BM;
                const int nq_n = imin_d(BM, T - q0_n);
                const u32 s_qn  = (stage == 0) ? s_q1  : s_q0;
                const u32 s_don = (stage == 0) ? s_do1 : s_do0;
                float *s_vn     = (stage == 0) ? s_vec1 : s_vec0;
                stage_tile_wgmma_128b<D, BM, THREADS>(s_qn, q_base + (u64)q0_n * (u64)qkv_dim, nq_n, qkv_dim, tid);
                stage_tile_wgmma_128b<D, BM, THREADS>(s_don, do_base + (u64)q0_n * (u64)q_dim, nq_n, q_dim, tid);
                asm volatile("cp.async.commit_group;" ::: "memory");
                if (tid < 64) {
                    const int qr = q0_n + tid;
                    if (qr < T) {
                        s_vn[tid]       = fa_m[(u64)bh * T + qr];
                        s_vn[64 + tid]  = fa_logl[(u64)bh * T + qr];
                        s_vn[128 + tid] = fa_delta[(u64)bh * T + qr];
                    } else {
                        s_vn[tid] = s_vn[64 + tid] = s_vn[128 + tid] = 0.0f;
                    }
                }
            }

            /* Warpgroup-uniform causal check */
            if (wg_k_start < T && (q0 + nq - 1) >= wg_k_start) {
                float st[32], dpt[32];
                wgmma_fence();
#pragma unroll
                for (int hh = 0; hh < HALVES; ++hh) {
                    const u64 dk_d  = make_wgmma_desc_128b(s_k  + (u32)hh * KV_HALF_BYTES + kv_wg_off, 1024u);
                    const u64 dq_d  = make_wgmma_desc_128b(s_q  + (u32)hh * Q_HALF_BYTES, 1024u);
                    const u64 dv_d  = make_wgmma_desc_128b(s_v  + (u32)hh * KV_HALF_BYTES + kv_wg_off, 1024u);
                    const u64 ddo_d = make_wgmma_desc_128b(s_do + (u32)hh * Q_HALF_BYTES, 1024u);
                    if (hh == 0) {
                        wgmma_ss_m64n64k16<0>(st,  dk_d + 0ULL, dq_d  + 0ULL);
                        wgmma_ss_m64n64k16<0>(dpt, dv_d + 0ULL, ddo_d + 0ULL);
                    } else {
                        wgmma_ss_m64n64k16<1>(st,  dk_d + 0ULL, dq_d  + 0ULL);
                        wgmma_ss_m64n64k16<1>(dpt, dv_d + 0ULL, ddo_d + 0ULL);
                    }
                    wgmma_ss_m64n64k16<1>(st,  dk_d + 2ULL, dq_d  + 2ULL);
                    wgmma_ss_m64n64k16<1>(dpt, dv_d + 2ULL, ddo_d + 2ULL);
                    wgmma_ss_m64n64k16<1>(st,  dk_d + 4ULL, dq_d  + 4ULL);
                    wgmma_ss_m64n64k16<1>(dpt, dv_d + 4ULL, ddo_d + 4ULL);
                    wgmma_ss_m64n64k16<1>(st,  dk_d + 6ULL, dq_d  + 6ULL);
                    wgmma_ss_m64n64k16<1>(dpt, dv_d + 6ULL, ddo_d + 6ULL);
                }
                wgmma_commit();
                wgmma_wait_0();

                const bool full_causal = (k_abs_hi < T) && (q0 + BM - 1 < T) && (k_abs_hi <= q0);
                frag_a pt_a[4], dst_a[4];
#pragma unroll
                for (int j = 0; j < 4; ++j) {
                    float pv[8], dsv[8];
#pragma unroll
                    for (int u = 0; u < 2; ++u) {
                        const int t = 2 * j + u;
                        const int q_r0 = t * 8 + 2 * qq;
                        const int q_r1 = q_r0 + 1;
                        const float m0 = s_m[q_r0], l0 = s_l[q_r0], d0 = s_d[q_r0];
                        const float m1 = s_m[q_r1], l1 = s_l[q_r1], d1 = s_d[q_r1];
                        float p00, p01, p10, p11;
                        if (full_causal) {
                            p00 = exp_shifted((__fmul_rn(st[4 * t + 0], scale) - m0) - l0);
                            p01 = exp_shifted((__fmul_rn(st[4 * t + 1], scale) - m1) - l1);
                            p10 = exp_shifted((__fmul_rn(st[4 * t + 2], scale) - m0) - l0);
                            p11 = exp_shifted((__fmul_rn(st[4 * t + 3], scale) - m1) - l1);
                        } else {
                            const int q_a0 = q0 + q_r0;
                            const int q_a1 = q0 + q_r1;
                            p00 = (k_abs_lo < T && q_a0 < T && k_abs_lo <= q_a0)
                                ? exp_shifted((__fmul_rn(st[4 * t + 0], scale) - m0) - l0) : 0.0f;
                            p01 = (k_abs_lo < T && q_a1 < T && k_abs_lo <= q_a1)
                                ? exp_shifted((__fmul_rn(st[4 * t + 1], scale) - m1) - l1) : 0.0f;
                            p10 = (k_abs_hi < T && q_a0 < T && k_abs_hi <= q_a0)
                                ? exp_shifted((__fmul_rn(st[4 * t + 2], scale) - m0) - l0) : 0.0f;
                            p11 = (k_abs_hi < T && q_a1 < T && k_abs_hi <= q_a1)
                                ? exp_shifted((__fmul_rn(st[4 * t + 3], scale) - m1) - l1) : 0.0f;
                        }
                        pv[u * 4 + 0] = p00;
                        pv[u * 4 + 1] = p01;
                        pv[u * 4 + 2] = p10;
                        pv[u * 4 + 3] = p11;

                        dsv[u * 4 + 0] = p00 * (dpt[4 * t + 0] - d0);
                        dsv[u * 4 + 1] = p01 * (dpt[4 * t + 1] - d1);
                        dsv[u * 4 + 2] = p10 * (dpt[4 * t + 2] - d0);
                        dsv[u * 4 + 3] = p11 * (dpt[4 * t + 3] - d1);
                    }
                    pt_a[j].r[0]  = pack_bf16x2(pv[0], pv[1]);
                    pt_a[j].r[1]  = pack_bf16x2(pv[2], pv[3]);
                    pt_a[j].r[2]  = pack_bf16x2(pv[4], pv[5]);
                    pt_a[j].r[3]  = pack_bf16x2(pv[6], pv[7]);

                    dst_a[j].r[0] = pack_bf16x2(dsv[0], dsv[1]);
                    dst_a[j].r[1] = pack_bf16x2(dsv[2], dsv[3]);
                    dst_a[j].r[2] = pack_bf16x2(dsv[4], dsv[5]);
                    dst_a[j].r[3] = pack_bf16x2(dsv[6], dsv[7]);

                    if (WRITE_DQ) {
                        const u32 off_lo0 = swizzle_64(kr_lo, (2 * j + 0) * 8) + (u32)(4 * qq);
                        const u32 off_hi0 = swizzle_64(kr_hi, (2 * j + 0) * 8) + (u32)(4 * qq);
                        const u32 off_lo1 = swizzle_64(kr_lo, (2 * j + 1) * 8) + (u32)(4 * qq);
                        const u32 off_hi1 = swizzle_64(kr_hi, (2 * j + 1) * 8) + (u32)(4 * qq);
                        *reinterpret_cast<u32 *>(s_ds_wg_ptr + off_lo0) = dst_a[j].r[0];
                        *reinterpret_cast<u32 *>(s_ds_wg_ptr + off_hi0) = dst_a[j].r[1];
                        *reinterpret_cast<u32 *>(s_ds_wg_ptr + off_lo1) = dst_a[j].r[2];
                        *reinterpret_cast<u32 *>(s_ds_wg_ptr + off_hi1) = dst_a[j].r[3];
                    }
                }

                if constexpr (D == 64 && WRITE_DQ) {
                    /* Pipeline dV/dK + dQ back-to-back into Hopper's async WGMMA queue (single wait_0!) */
                    fence_proxy_async_shared_cta();
                    if (wg == 0) {
                        asm volatile("barrier.sync 1, 128;" ::: "memory");
                    } else {
                        asm volatile("barrier.sync 2, 128;" ::: "memory");
                    }
                    const u64 ddo_d = make_wgmma_desc_128b(s_do, 1024u);
                    const u64 dq_d  = make_wgmma_desc_128b(s_q,  1024u);
                    const u64 ds_d  = make_wgmma_desc_128b(s_ds_wg, 1024u);
                    const u64 dk_d  = make_wgmma_desc_128b(s_k + kv_wg_off, 1024u);
                    float dq_f[32];
                    wgmma_fence();
                    wgmma_rs_m64n64k16_tnspb<1>(acc_dv, pt_a[0],  ddo_d + 0ULL);
                    wgmma_rs_m64n64k16_tnspb<1>(acc_dk, dst_a[0], dq_d  + 0ULL);
                    wgmma_rs_m64n64k16_tnspb<1>(acc_dv, pt_a[1],  ddo_d + 128ULL);
                    wgmma_rs_m64n64k16_tnspb<1>(acc_dk, dst_a[1], dq_d  + 128ULL);
                    wgmma_rs_m64n64k16_tnspb<1>(acc_dv, pt_a[2],  ddo_d + 256ULL);
                    wgmma_rs_m64n64k16_tnspb<1>(acc_dk, dst_a[2], dq_d  + 256ULL);
                    wgmma_rs_m64n64k16_tnspb<1>(acc_dv, pt_a[3],  ddo_d + 384ULL);
                    wgmma_rs_m64n64k16_tnspb<1>(acc_dk, dst_a[3], dq_d  + 384ULL);
                    wgmma_ss_m64n64k16_tnspab<0>(dq_f, ds_d + 0ULL,   dk_d + 0ULL);
                    wgmma_ss_m64n64k16_tnspab<1>(dq_f, ds_d + 128ULL, dk_d + 128ULL);
                    wgmma_ss_m64n64k16_tnspab<1>(dq_f, ds_d + 256ULL, dk_d + 256ULL);
                    wgmma_ss_m64n64k16_tnspab<1>(dq_f, ds_d + 384ULL, dk_d + 384ULL);
                    wgmma_commit();
                    wgmma_wait_0();

                    const int q_row_lo = q0 + warp_in_wg * 16 + g;
                    const int q_row_hi = q_row_lo + 8;
#pragma unroll
                    for (int t = 0; t < 8; ++t) {
                        const int col = t * 8 + 2 * qq;
                        if (q_row_lo < T) {
                            red_add_f32x2_sm90(dq_base + (u64)q_row_lo * q_dim + col,
                                               dq_f[4 * t + 0] * scale, dq_f[4 * t + 1] * scale);
                        }
                        if (q_row_hi < T) {
                            red_add_f32x2_sm90(dq_base + (u64)q_row_hi * q_dim + col,
                                               dq_f[4 * t + 2] * scale, dq_f[4 * t + 3] * scale);
                        }
                    }
                } else {
                    /* dV_wg += P^T_reg @ dO and dK_wg += dS^T_reg @ Q (RS WGMMA, trans_b=1) */
                    wgmma_fence();
                    if constexpr (D == 128) {
                        /* Full 128-wide HGMMA.64x128x16: left & right halves separated by LBO = Q_HALF_BYTES */
                        const u64 ddo_d = make_wgmma_desc_128b_lbo(s_do, Q_HALF_BYTES, 1024u);
                        const u64 dq_d  = make_wgmma_desc_128b_lbo(s_q,  Q_HALF_BYTES, 1024u);
                        wgmma_rs_m64n128k16_tnspb<1>(acc_dv, pt_a[0],  ddo_d + 0ULL);
                        wgmma_rs_m64n128k16_tnspb<1>(acc_dk, dst_a[0], dq_d  + 0ULL);
                        wgmma_rs_m64n128k16_tnspb<1>(acc_dv, pt_a[1],  ddo_d + 128ULL);
                        wgmma_rs_m64n128k16_tnspb<1>(acc_dk, dst_a[1], dq_d  + 128ULL);
                        wgmma_rs_m64n128k16_tnspb<1>(acc_dv, pt_a[2],  ddo_d + 256ULL);
                        wgmma_rs_m64n128k16_tnspb<1>(acc_dk, dst_a[2], dq_d  + 256ULL);
                        wgmma_rs_m64n128k16_tnspb<1>(acc_dv, pt_a[3],  ddo_d + 384ULL);
                        wgmma_rs_m64n128k16_tnspb<1>(acc_dk, dst_a[3], dq_d  + 384ULL);
                    } else {
                        const u64 ddo_d = make_wgmma_desc_128b(s_do, 1024u);
                        const u64 dq_d  = make_wgmma_desc_128b(s_q,  1024u);
                        wgmma_rs_m64n64k16_tnspb<1>(acc_dv, pt_a[0],  ddo_d + 0ULL);
                        wgmma_rs_m64n64k16_tnspb<1>(acc_dk, dst_a[0], dq_d  + 0ULL);
                        wgmma_rs_m64n64k16_tnspb<1>(acc_dv, pt_a[1],  ddo_d + 128ULL);
                        wgmma_rs_m64n64k16_tnspb<1>(acc_dk, dst_a[1], dq_d  + 128ULL);
                        wgmma_rs_m64n64k16_tnspb<1>(acc_dv, pt_a[2],  ddo_d + 256ULL);
                        wgmma_rs_m64n64k16_tnspb<1>(acc_dk, dst_a[2], dq_d  + 256ULL);
                        wgmma_rs_m64n64k16_tnspb<1>(acc_dv, pt_a[3],  ddo_d + 384ULL);
                        wgmma_rs_m64n64k16_tnspb<1>(acc_dk, dst_a[3], dq_d  + 384ULL);
                    }
                    wgmma_commit();
                    wgmma_wait_0();

                    if (WRITE_DQ) {
                        /* Generic-to-async proxy fence + warpgroup-scoped unaligned barrier for s_ds_wg */
                        fence_proxy_async_shared_cta();
                        if (wg == 0) {
                            asm volatile("barrier.sync 1, 128;" ::: "memory");
                        } else {
                            asm volatile("barrier.sync 2, 128;" ::: "memory");
                        }
                        const int q_row_lo = q0 + warp_in_wg * 16 + g;
                        const int q_row_hi = q_row_lo + 8;
                        const u64 ds_d = make_wgmma_desc_128b(s_ds_wg, 1024u);
#pragma unroll
                        for (int hh = 0; hh < HALVES; ++hh) {
                            float dq_f[32];
                            const u64 dk_d = make_wgmma_desc_128b(s_k + (u32)hh * KV_HALF_BYTES + kv_wg_off, 1024u);
                            wgmma_fence();
                            wgmma_ss_m64n64k16_tnspab<0>(dq_f, ds_d + 0ULL,   dk_d + 0ULL);
                            wgmma_ss_m64n64k16_tnspab<1>(dq_f, ds_d + 128ULL, dk_d + 128ULL);
                            wgmma_ss_m64n64k16_tnspab<1>(dq_f, ds_d + 256ULL, dk_d + 256ULL);
                            wgmma_ss_m64n64k16_tnspab<1>(dq_f, ds_d + 384ULL, dk_d + 384ULL);
                            wgmma_commit();
                            wgmma_wait_0();
#pragma unroll
                            for (int t = 0; t < 8; ++t) {
                                const int col = hh * 64 + t * 8 + 2 * qq;
                                if (q_row_lo < T) {
                                    red_add_f32x2_sm90(dq_base + (u64)q_row_lo * q_dim + col,
                                                       dq_f[4 * t + 0] * scale, dq_f[4 * t + 1] * scale);
                                }
                                if (q_row_hi < T) {
                                    red_add_f32x2_sm90(dq_base + (u64)q_row_hi * q_dim + col,
                                                       dq_f[4 * t + 2] * scale, dq_f[4 * t + 3] * scale);
                                }
                            }
                        }
                    }
                }
            }

            if (qi + 1 < nq_tiles) {
                asm volatile("cp.async.wait_group 0;" ::: "memory");
                fence_proxy_async_shared_cta();
            }
            __syncthreads();
        }
    }

    /* Direct FP32 dK/dV store (zero atomics!) */
#pragma unroll
    for (int t = 0; t < HALVES * 8; ++t) {
        const int col = t * 8 + 2 * qq;
        if (k_abs_lo < T) {
            *reinterpret_cast<f2 *>(dk_base + (u64)k_abs_lo * kv_dim + col) =
                f2{acc_dk[4 * t + 0] * scale, acc_dk[4 * t + 1] * scale};
            *reinterpret_cast<f2 *>(dv_base + (u64)k_abs_lo * kv_dim + col) =
                f2{acc_dv[4 * t + 0], acc_dv[4 * t + 1]};
        }
        if (k_abs_hi < T) {
            *reinterpret_cast<f2 *>(dk_base + (u64)k_abs_hi * kv_dim + col) =
                f2{acc_dk[4 * t + 2] * scale, acc_dk[4 * t + 3] * scale};
            *reinterpret_cast<f2 *>(dv_base + (u64)k_abs_hi * kv_dim + col) =
                f2{acc_dv[4 * t + 2], acc_dv[4 * t + 3]};
        }
    }
}

#endif /* __CUDA_ARCH__ == 900 && __CUDA_ARCH_FEAT_SM90_ALL */

extern "C" __global__ void __launch_bounds__(256, 1)
k_fa3_bwd_dkv_dq_d64_sm90(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                          const float *fa_delta, float *dq, float *dk, float *dv,
                          int T, int n_h, int n_kv, float scale) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    fa3_bwd_sm90_impl<64, 1>(qkv, dout, fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
#else
    (void)qkv; (void)dout; (void)fa_m; (void)fa_logl; (void)fa_delta;
    (void)dq; (void)dk; (void)dv; (void)T; (void)n_h; (void)n_kv; (void)scale;
    asm volatile("trap;");
#endif
}

extern "C" __global__ void __launch_bounds__(256, 1)
k_fa3_bwd_dkv_dq_d128_sm90(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                           const float *fa_delta, float *dq, float *dk, float *dv,
                           int T, int n_h, int n_kv, float scale) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    fa3_bwd_sm90_impl<128, 1>(qkv, dout, fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
#else
    (void)qkv; (void)dout; (void)fa_m; (void)fa_logl; (void)fa_delta;
    (void)dq; (void)dk; (void)dv; (void)T; (void)n_h; (void)n_kv; (void)scale;
    asm volatile("trap;");
#endif
}

extern "C" __global__ void __launch_bounds__(256, 1)
k_fa3_bwd_dkv_d64_sm90(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                       const float *fa_delta, float *dq, float *dk, float *dv,
                       int T, int n_h, int n_kv, float scale) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    fa3_bwd_sm90_impl<64, 0>(qkv, dout, fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
#else
    (void)qkv; (void)dout; (void)fa_m; (void)fa_logl; (void)fa_delta;
    (void)dq; (void)dk; (void)dv; (void)T; (void)n_h; (void)n_kv; (void)scale;
    asm volatile("trap;");
#endif
}

extern "C" __global__ void __launch_bounds__(256, 1)
k_fa3_bwd_dkv_d128_sm90(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                        const float *fa_delta, float *dq, float *dk, float *dv,
                        int T, int n_h, int n_kv, float scale) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    fa3_bwd_sm90_impl<128, 0>(qkv, dout, fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
#else
    (void)qkv; (void)dout; (void)fa_m; (void)fa_logl; (void)fa_delta;
    (void)dq; (void)dk; (void)dv; (void)T; (void)n_h; (void)n_kv; (void)scale;
    asm volatile("trap;");
#endif
}

/* ============================================================================
 * 2. FlashAttention-2 Backward Preprocess: Delta[bh, q] = sum_d dO * O (FP32)
 *    Vectorized 128-bit uint4 loads (8x BF16 per load)
 * ============================================================================ */
extern "C" __global__ void __launch_bounds__(128)
k_fa2_bwd_preprocess(
    const __nv_bfloat16 *__restrict__ attn_o,
    const __nv_bfloat16 *__restrict__ d_attn_o,
    float *__restrict__ fa_delta,
    float *__restrict__ dq_zero_or_null,
    int B, int T, int n_h, int Dh
) {
    /* Contiguous (b, q, h) mapping: 100% warp lane utilization (4 heads/warp for D=64, 2 for D=128)
     * plus optional fused streaming zeroing of dq_acc (eliminates separate cudaMemsetAsync). */
    const int Dh8 = Dh >> 3;             /* 8 (Dh=64) or 16 (Dh=128) */
    const int heads_per_warp = 32 / Dh8; /* 4 or 2 */
    const int warp = (int)threadIdx.x >> 5;
    const int lane = (int)threadIdx.x & 31;
    const int sub = lane / Dh8;
    const int l = lane - sub * Dh8;
    const int head_idx = ((int)blockIdx.x * 4 + warp) * heads_per_warp + sub;
    const int total = B * T * n_h;
    const bool valid = (head_idx < total);

    float sum = 0.0f;
    int bh = 0, q = 0;
    if (valid) {
        const int h = head_idx % n_h;
        const int bq = head_idx / n_h;
        q = bq % T;
        const int b = bq / T;
        bh = b * n_h + h;
        const u64 base = (u64)head_idx * (u64)Dh;

        const uint4 *o4 = reinterpret_cast<const uint4 *>(attn_o + base);
        const uint4 *do4 = reinterpret_cast<const uint4 *>(d_attn_o + base);
        uint4 uo = o4[l];
        uint4 ud = do4[l];
        if (dq_zero_or_null) {
            float4 *dq4 = reinterpret_cast<float4 *>(dq_zero_or_null + base);
            asm volatile("st.global.cs.v4.f32 [%0], {%1, %2, %3, %4};" :: "l"(dq4 + l), "f"(0.0f), "f"(0.0f), "f"(0.0f), "f"(0.0f) : "memory");
            asm volatile("st.global.cs.v4.f32 [%0], {%1, %2, %3, %4};" :: "l"(dq4 + l + Dh8), "f"(0.0f), "f"(0.0f), "f"(0.0f), "f"(0.0f) : "memory");
        }
        float2 p0 = __bfloat1622float2(*reinterpret_cast<__nv_bfloat162 *>(&uo.x));
        float2 p1 = __bfloat1622float2(*reinterpret_cast<__nv_bfloat162 *>(&uo.y));
        float2 p2 = __bfloat1622float2(*reinterpret_cast<__nv_bfloat162 *>(&uo.z));
        float2 p3 = __bfloat1622float2(*reinterpret_cast<__nv_bfloat162 *>(&uo.w));
        float2 q0 = __bfloat1622float2(*reinterpret_cast<__nv_bfloat162 *>(&ud.x));
        float2 q1 = __bfloat1622float2(*reinterpret_cast<__nv_bfloat162 *>(&ud.y));
        float2 q2 = __bfloat1622float2(*reinterpret_cast<__nv_bfloat162 *>(&ud.z));
        float2 q3 = __bfloat1622float2(*reinterpret_cast<__nv_bfloat162 *>(&ud.w));
        sum = p0.x * q0.x + p0.y * q0.y + p1.x * q1.x + p1.y * q1.y
            + p2.x * q2.x + p2.y * q2.y + p3.x * q3.x + p3.y * q3.y;
    }
    if (Dh8 == 16) sum += __shfl_xor_sync(0xffffffffu, sum, 8);
    sum += __shfl_xor_sync(0xffffffffu, sum, 4);
    sum += __shfl_xor_sync(0xffffffffu, sum, 2);
    sum += __shfl_xor_sync(0xffffffffu, sum, 1);
    if (valid && l == 0) {
        fa_delta[(u64)bh * T + q] = sum;
    }
}

/* ============================================================================
 * 3. FlashAttention-2 Backward D=64 & D=128
 *    D=64:  BN=128, BM=64, 256 threads, MINB=1, 84,480 B SMEM (separate Qd slot for WRITE_DQ, 0 spills!)
 *    D=128: BN=128, BM=64, 256 threads, MINB=1, 133,632 B SMEM (Qd overlaid on s_ds, 0 spills!)
 *    Asynchronously overlaps next Q/dO cp.async behind dQ MMA + red.add writeback.
 * ============================================================================ */
template <int D, int BN, int THREADS, bool WRITE_DQ>
static __device__ __forceinline__ void fa2_bwd_big_impl(
    const u16 *__restrict__ qkv,
    const u16 *__restrict__ dout,
    const float *__restrict__ fa_m,
    const float *__restrict__ fa_logl,
    const float *__restrict__ fa_delta,
    float *__restrict__ dq,
    float *__restrict__ dk,
    float *__restrict__ dv,
    int T, int n_h, int n_kv, float scale
) {
    constexpr int BM = 64, QP = D + 4, ND = D / 8;
    constexpr int K_BYTES = BN * D * 2;
    constexpr int Q_BYTES = BM * D * 2;
    constexpr int DS_BYTES = BN * BM * 2;
    constexpr int QD_BYTES = BM * QP * 4;
    constexpr bool SEP_QD = (D == 64 && WRITE_DQ);
    constexpr int OVERLAY_BYTES = SEP_QD ? (DS_BYTES + QD_BYTES) : ((DS_BYTES > QD_BYTES) ? DS_BYTES : QD_BYTES);
    constexpr int SMEM = 2 * K_BYTES + 2 * Q_BYTES + OVERLAY_BYTES + 2 * 192 * 4;
    extern __shared__ __align__(128) u16 smem[];
    asm volatile("{ .reg .u32 t; .reg .pred p; mov.u32 t, %%dynamic_smem_size;\n\t"
                 "setp.lt.u32 p, t, %0; @p trap; }" :: "n"(SMEM));

    const u32 s_k = smem_u32(smem);
    const u32 s_v = s_k + (u32)K_BYTES;
    const u32 s_q = s_v + (u32)K_BYTES;
    const u32 s_do = s_q + (u32)Q_BYTES;
    const u32 s_ds = s_do + (u32)Q_BYTES;
    u16 *Ds_ptr = smem + (2 * K_BYTES + 2 * Q_BYTES) / 2;
    float *Qd = reinterpret_cast<float *>(SEP_QD ? (Ds_ptr + DS_BYTES / 2) : Ds_ptr);
    float *stats = reinterpret_cast<float *>(smem + (2 * K_BYTES + 2 * Q_BYTES + OVERLAY_BYTES) / 2);

    const int tid = (int)threadIdx.x;
    const int warp = tid >> 5;
    const int lane = tid & 31;
    const int g = lane >> 2;
    const int qq = lane & 3;

    const int bkv = (int)blockIdx.x;
    const int b = bkv / n_kv;
    const int kv_h = bkv % n_kv;
    const int groups = n_h / n_kv;
    const int k0 = (int)blockIdx.y * BN;
    const int nk = imin_d(BN, T - k0);
    if (nk <= 0) return;

    const int q_dim = n_h * D;
    const int kv_dim = n_kv * D;
    const int qkv_dim = q_dim + 2 * kv_dim;

    const u16 *k_base = qkv + (u64)b * T * qkv_dim + q_dim + (u64)kv_h * D;
    const u16 *v_base = qkv + (u64)b * T * qkv_dim + (q_dim + kv_dim) + (u64)kv_h * D;

    stage_tile_bf16<D, BN, THREADS>(s_k, k_base + (u64)k0 * qkv_dim, nk, qkv_dim, tid);
    stage_tile_bf16<D, BN, THREADS>(s_v, v_base + (u64)k0 * qkv_dim, nk, qkv_dim, tid);
    asm volatile("cp.async.commit_group;" ::: "memory");
    asm volatile("cp.async.wait_group 0;" ::: "memory");
    __syncthreads();

    frag_c gk[ND], gv[ND];
#pragma unroll
    for (int n = 0; n < ND; ++n) {
        gk[n].x[0] = gk[n].x[1] = gk[n].x[2] = gk[n].x[3] = 0.0f;
        gv[n].x[0] = gv[n].x[1] = gv[n].x[2] = gv[n].x[3] = 0.0f;
    }

    const int kr0 = warp * 16;
    const int ra = lane & 15, ca = (lane >> 4) * 8;
    const int rb = (lane & 7) + ((lane >> 4) << 3), cb = ((lane >> 3) & 1) * 8;
    const int nq_tiles = (k0 < T) ? ((T - k0 + BM - 1) / BM) : 0;

    for (int gi = 0; gi < groups; ++gi) {
        const int h = kv_h * groups + gi;
        const int bh = b * n_h + h;
        const u16 *q_base = qkv + (u64)b * T * qkv_dim + (u64)h * D;
        const u16 *do_base = dout + (u64)b * T * q_dim + (u64)h * D;
        float *dq_base = dq + (u64)b * T * q_dim + (u64)h * D;
        const float *m_base = fa_m + (u64)bh * T;
        const float *l_base = fa_logl + (u64)bh * T;
        const float *d_base = fa_delta + (u64)bh * T;

        auto stage_qo = [&](int q0, int sbuf) {
            const int nq = imin_d(BM, T - q0);
            stage_tile_bf16<D, BM, THREADS>(s_q, q_base + (u64)q0 * qkv_dim, nq, qkv_dim, tid);
            stage_tile_bf16<D, BM, THREADS>(s_do, do_base + (u64)q0 * q_dim, nq, q_dim, tid);
            float *st = stats + sbuf * 192;
            for (int idx = tid; idx < 192; idx += THREADS) {
                const int which = idx >> 6;
                const int row = idx & 63;
                const bool ok = row < nq;
                const float *src = (which == 0) ? (m_base + q0 + row)
                                 : ((which == 1) ? (l_base + q0 + row) : (d_base + q0 + row));
                asm volatile("cp.async.ca.shared.global [%0], [%1], 4, %2;"
                             :: "r"(smem_u32(st + idx)), "l"(ok ? src : m_base), "r"(ok ? 4 : 0) : "memory");
            }
            asm volatile("cp.async.commit_group;" ::: "memory");
        };

        const int q_shift = (D == 64 && WRITE_DQ && nq_tiles > 1) ? ((int)blockIdx.y % nq_tiles) : 0;
        auto q_tile_idx = [&](int step) -> int {
            if constexpr (D == 64 && WRITE_DQ) {
                int r = step + q_shift;
                return (r >= nq_tiles) ? (r - nq_tiles) : r;
            } else {
                return step;
            }
        };

        if (nq_tiles > 0) {
            stage_qo(k0 + q_tile_idx(0) * BM, 0);
            asm volatile("cp.async.wait_group 0;" ::: "memory");
            __syncthreads();
        }

        int sbuf = 0;
        for (int qi = 0; qi < nq_tiles; ++qi, sbuf ^= 1) {
            const int q0 = k0 + q_tile_idx(qi) * BM;
            const int nq = imin_d(BM, T - q0);
            const float *st_m = stats + sbuf * 192;
            const bool dead = (k0 + kr0 > q0 + nq - 1) || (kr0 >= nk);

            frag_c s[8], dp[8];
#pragma unroll
            for (int t = 0; t < 8; ++t) {
                s[t].x[0] = s[t].x[1] = s[t].x[2] = s[t].x[3] = 0.0f;
                dp[t].x[0] = dp[t].x[1] = dp[t].x[2] = dp[t].x[3] = 0.0f;
            }

            if (!dead) {
                auto do_kk = [&](int kk) {
                    const u32 oa = swizzle_b<D>(kr0 + ra, kk + ca);
                    const u32 ob = swizzle_b<D>(rb, kk + cb);
                    {
                        const frag_a ka = ld_a(s_k + oa);
#pragma unroll
                        for (int t = 0; t < 8; t += 2) {
                            frag_b q0f, q1f;
                            ld_b2(s_q + ob + (u32)(t * 8 * D * 2), q0f, q1f);
                            mma_m16n8k16(s[t], ka, q0f);
                            mma_m16n8k16(s[t + 1], ka, q1f);
                        }
                    }
                    {
                        const frag_a va = ld_a(s_v + oa);
#pragma unroll
                        for (int t = 0; t < 8; t += 2) {
                            frag_b o0f, o1f;
                            ld_b2(s_do + ob + (u32)(t * 8 * D * 2), o0f, o1f);
                            mma_m16n8k16(dp[t], va, o0f);
                            mma_m16n8k16(dp[t + 1], va, o1f);
                        }
                    }
                };
                if constexpr (D == 64 && WRITE_DQ) {
#pragma unroll
                    for (int kk = 0; kk < D; kk += 16) do_kk(kk);
                } else {
#pragma unroll 1
                    for (int kk = 0; kk < D; kk += 16) do_kk(kk);
                }
            }

            if (dead) {
                if (WRITE_DQ) {
                    for (int r = 0; r < 16; ++r) {
                        const int rr = kr0 + r;
                        const int c = (lane & 7) * 8;
                        if (lane < 8) {
                            const u32 sa = s_ds + swizzle_64(rr, c);
                            asm volatile("st.shared.v4.u32 [%0], {%1, %1, %1, %1};" :: "r"(sa), "r"(0u) : "memory");
                        }
                    }
                }
            } else {
                const bool full = (nq == BM) && (nk == BN) && !(k0 + BN - 1 > q0);
                const float scale_log2 = scale * 1.4426950408889634f;
                frag_a pa_arr[4], sa_arr[4];
#pragma unroll
                for (int t = 0; t < 8; ++t) {
                    const int ql0 = t * 8 + 2 * qq;
                    const f2 m2 = *reinterpret_cast<const f2 *>(st_m + ql0);
                    const f2 l2 = *reinterpret_cast<const f2 *>(st_m + 64 + ql0);
                    const f2 d2 = *reinterpret_cast<const f2 *>(st_m + 128 + ql0);
                    const float ml[2] = {(m2.x + l2.x) * 1.4426950408889634f, (m2.y + l2.y) * 1.4426950408889634f};
                    const float dl[2] = {d2.x, d2.y};
                    float pv[4], dsv[4];
                    if (full) {
#pragma unroll
                        for (int e = 0; e < 4; ++e) {
                            const float p = ex2_approx(fmaf(s[t].x[e], scale_log2, -ml[e & 1]));
                            dsv[e] = p * (dp[t].x[e] - dl[e & 1]);
                            pv[e] = p;
                        }
                    } else {
#pragma unroll
                        for (int e = 0; e < 4; ++e) {
                            const int key = k0 + kr0 + g + (e >> 1) * 8;
                            const int ql = ql0 + (e & 1);
                            float p = 0.0f, ds = 0.0f;
                            if (ql < nq && key < T && key <= q0 + ql) {
                                p = ex2_approx(fmaf(s[t].x[e], scale_log2, -ml[e & 1]));
                                ds = p * (dp[t].x[e] - dl[e & 1]);
                            }
                            pv[e] = p;
                            dsv[e] = ds;
                        }
                    }
                    const u32 p01 = pack_bf16x2(pv[0], pv[1]);
                    const u32 p23 = pack_bf16x2(pv[2], pv[3]);
                    const u32 ds01 = pack_bf16x2(dsv[0], dsv[1]);
                    const u32 ds23 = pack_bf16x2(dsv[2], dsv[3]);
                    pa_arr[t >> 1].r[(t & 1) * 2 + 0] = p01;
                    pa_arr[t >> 1].r[(t & 1) * 2 + 1] = p23;
                    sa_arr[t >> 1].r[(t & 1) * 2 + 0] = ds01;
                    sa_arr[t >> 1].r[(t & 1) * 2 + 1] = ds23;
                    if (WRITE_DQ) {
                        const int rA = kr0 + g, rB = rA + 8;
                        const int cA = (t * 8 + 2 * qq) ^ ((rA & 7) << 3);
                        const int cB = (t * 8 + 2 * qq) ^ ((rB & 7) << 3);
                        *reinterpret_cast<u32 *>(Ds_ptr + rA * 64 + cA) = ds01;
                        *reinterpret_cast<u32 *>(Ds_ptr + rB * 64 + cB) = ds23;
                    }
                }

#pragma unroll
                for (int j = 0; j < 4; ++j) {
                    const u32 joff = (u32)(j * 16 * D * 2);
#pragma unroll
                    for (int n = 0; n < ND; n += 2) {
                        const u32 ot = swizzle_b<D>(ra, n * 8 + ca) + joff;
                        frag_b o0f, o1f;
                        ld_b2_trans(s_do + ot, o0f, o1f);
                        mma_m16n8k16(gv[n], pa_arr[j], o0f);
                        mma_m16n8k16(gv[n + 1], pa_arr[j], o1f);
                    }
                }
#pragma unroll
                for (int j = 0; j < 4; ++j) {
                    const u32 joff = (u32)(j * 16 * D * 2);
#pragma unroll
                    for (int n = 0; n < ND; n += 2) {
                        const u32 ot = swizzle_b<D>(ra, n * 8 + ca) + joff;
                        frag_b q0f, q1f;
                        ld_b2_trans(s_q + ot, q0f, q1f);
                        mma_m16n8k16(gk[n], sa_arr[j], q0f);
                        mma_m16n8k16(gk[n + 1], sa_arr[j], q1f);
                    }
                }
            }
            __syncthreads();

            if (qi + 1 < nq_tiles) {
                stage_qo(k0 + q_tile_idx(qi + 1) * BM, sbuf ^ 1);
            }

            if (WRITE_DQ) {
                constexpr int NWARPS = THREADS / 32;
                constexpr int NQ = (NWARPS == 4) ? ND : (ND / 2);
                const int rq = (warp & 3) * 16;
                const int cq = (NWARPS == 4) ? 0 : ((warp >> 2) * (D / 2));
                frag_c gq[NQ];
#pragma unroll
                for (int n = 0; n < NQ; ++n) gq[n].x[0] = gq[n].x[1] = gq[n].x[2] = gq[n].x[3] = 0.0f;
                const int kmax = q0 + rq + 16 - k0;
                const int ds_lr = (lane & 7) + ((lane >> 4) << 3);
                const int ds_lc = rq + (((lane >> 3) & 1) << 3);
#pragma unroll
                for (int kk = 0; kk < BN; kk += 16) {
                    if (kk < kmax) {
                        const frag_a sa = ld_a_trans(s_ds + swizzle_64(kk + ds_lr, ds_lc));
                        const u32 koff = (u32)(kk * D * 2);
#pragma unroll
                        for (int n = 0; n < NQ; n += 2) {
                            frag_b k0f, k1f;
                            ld_b2_trans(s_k + swizzle_b<D>(ra, cq + n * 8 + ca) + koff, k0f, k1f);
                            mma_m16n8k16(gq[n], sa, k0f);
                            mma_m16n8k16(gq[n + 1], sa, k1f);
                        }
                    }
                }
                /* When Qd overlays s_ds (D=128), sync before overwriting s_ds; D=64 uses separate Qd slot */
                if constexpr (!SEP_QD) __syncthreads();
#pragma unroll
                for (int n = 0; n < NQ; ++n) {
                    const int col = cq + n * 8 + 2 * qq;
                    const int r0 = rq + g;
                    *reinterpret_cast<f2 *>(Qd + r0 * QP + col) = f2{gq[n].x[0] * scale, gq[n].x[1] * scale};
                    *reinterpret_cast<f2 *>(Qd + (r0 + 8) * QP + col) = f2{gq[n].x[2] * scale, gq[n].x[3] * scale};
                }
                __syncthreads();
                float *dst = dq_base + (u64)(q0 + warp) * q_dim + lane;
                const float *src = Qd + warp * QP + lane;
                if (nq == BM) {
#pragma unroll 1
                    for (int r = 0; r < BM / NWARPS; ++r) {
#pragma unroll
                        for (int c = 0; c < D; c += 32) {
                            red_add_f32(dst + (u64)(r * NWARPS) * q_dim + c, src[r * NWARPS * QP + c]);
                        }
                    }
                } else {
                    for (int r = warp; r < nq; r += NWARPS, dst += NWARPS * q_dim, src += NWARPS * QP) {
#pragma unroll
                        for (int c = 0; c < D; c += 32) red_add_f32(dst + c, src[c]);
                    }
                }
            }
            if (qi + 1 < nq_tiles) {
                asm volatile("cp.async.wait_group 0;" ::: "memory");
                __syncthreads();
            }
        }
        __syncthreads();
    }

    float *dk_base = dk + (u64)b * T * kv_dim + (u64)kv_h * D;
    float *dv_base = dv + (u64)b * T * kv_dim + (u64)kv_h * D;
#pragma unroll
    for (int n = 0; n < ND; ++n) {
        const int col = n * 8 + 2 * qq;
#pragma unroll
        for (int hrow = 0; hrow < 2; ++hrow) {
            const int r = kr0 + g + hrow * 8;
            if (r >= nk) continue;
            *reinterpret_cast<f2 *>(dk_base + (u64)(k0 + r) * kv_dim + col) =
                f2{gk[n].x[2 * hrow] * scale, gk[n].x[2 * hrow + 1] * scale};
            *reinterpret_cast<f2 *>(dv_base + (u64)(k0 + r) * kv_dim + col) =
                f2{gv[n].x[2 * hrow], gv[n].x[2 * hrow + 1]};
        }
    }
}

extern "C" __global__ void __launch_bounds__(256, 1)
k_fa2_bwd_dkv_dq_d64(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                     const float *fa_delta, float *dq, float *dk, float *dv,
                     int T, int n_h, int n_kv, float scale) {
    fa2_bwd_big_impl<64, 128, 256, true>(qkv, dout, fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
}

extern "C" __global__ void __launch_bounds__(256, 1)
k_fa2_bwd_dkv_d64(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                  const float *fa_delta, float *dq, float *dk, float *dv,
                  int T, int n_h, int n_kv, float scale) {
    fa2_bwd_big_impl<64, 128, 256, false>(qkv, dout, fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
}

extern "C" __global__ void __launch_bounds__(256, 1)
k_fa2_bwd_dkv_dq_d128(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                      const float *fa_delta, float *dq, float *dk, float *dv,
                      int T, int n_h, int n_kv, float scale) {
    fa2_bwd_big_impl<128, 128, 256, true>(qkv, dout, fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
}

extern "C" __global__ void __launch_bounds__(256, 1)
k_fa2_bwd_dkv_d128(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                   const float *fa_delta, float *dq, float *dk, float *dv,
                   int T, int n_h, int n_kv, float scale) {
    fa2_bwd_big_impl<128, 128, 256, false>(qkv, dout, fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
}

/* ============================================================================
 * 4. Deterministic Atomic-Free dQ Kernel (BM=64, BN=64, 128 threads)
 *    Owns one Q-tile exclusively, accumulates dQ in registers across K/V tiles,
 *    writes dQ directly with ZERO atomics.
 * ============================================================================ */
template <int D>
static __device__ __forceinline__ void fa2_bwd_dq_impl(
    const u16 *__restrict__ qkv,
    const u16 *__restrict__ dout,
    const float *__restrict__ fa_m,
    const float *__restrict__ fa_logl,
    const float *__restrict__ fa_delta,
    float *__restrict__ dq,
    int T, int n_h, int n_kv, float scale
) {
    constexpr int BM = 64, BN = 64;
    constexpr int Q_BYTES = BM * D * 2;
    constexpr int KV_BYTES = BN * D * 2;
    constexpr int SMEM = 2 * Q_BYTES + 2 * KV_BYTES + 3 * BM * 4;
    extern __shared__ __align__(128) u16 smem[];
    asm volatile("{ .reg .u32 t; .reg .pred p; mov.u32 t, %%dynamic_smem_size;\n\t"
                 "setp.lt.u32 p, t, %0; @p trap; }" :: "n"(SMEM));

    const u32 s_q = smem_u32(smem);
    const u32 s_do = s_q + Q_BYTES;
    const u32 s_k = s_do + Q_BYTES;
    const u32 s_v = s_k + KV_BYTES;
    float *stats = reinterpret_cast<float *>(smem + (2 * Q_BYTES + 2 * KV_BYTES) / 2);

    const int tid = (int)threadIdx.x;
    const int warp = tid >> 5;
    const int lane = tid & 31;
    const int g = lane >> 2;
    const int qq = lane & 3;

    const int bh = (int)blockIdx.x;
    const int b = bh / n_h;
    const int h = bh % n_h;
    const int groups = n_h / n_kv;
    const int kv_h = h / groups;
    const int q0 = (int)blockIdx.y * BM;
    const int nq = imin_d(BM, T - q0);
    if (nq <= 0) return;

    const int q_dim = n_h * D;
    const int kv_dim = n_kv * D;
    const int qkv_dim = q_dim + 2 * kv_dim;

    const u16 *q_base = qkv + (u64)b * T * qkv_dim + (u64)h * D;
    const u16 *k_base = qkv + (u64)b * T * qkv_dim + q_dim + (u64)kv_h * D;
    const u16 *v_base = qkv + (u64)b * T * qkv_dim + (q_dim + kv_dim) + (u64)kv_h * D;
    const u16 *do_base = dout + (u64)b * T * q_dim + (u64)h * D;
    float *dq_base = dq + (u64)b * T * q_dim + (u64)h * D;

    stage_tile_bf16<D, BM, 128>(s_q, q_base + (u64)q0 * qkv_dim, nq, qkv_dim, tid);
    stage_tile_bf16<D, BM, 128>(s_do, do_base + (u64)q0 * q_dim, nq, q_dim, tid);
    if (tid < 64) {
        const bool ok = tid < nq;
        stats[tid]       = ok ? fa_m[(u64)bh * T + q0 + tid] : 0.0f;
        stats[64 + tid]  = ok ? fa_logl[(u64)bh * T + q0 + tid] : 0.0f;
        stats[128 + tid] = ok ? fa_delta[(u64)bh * T + q0 + tid] : 0.0f;
    }
    asm volatile("cp.async.commit_group;" ::: "memory");
    asm volatile("cp.async.wait_group 0;" ::: "memory");
    __syncthreads();

    frag_c gq[D / 8];
#pragma unroll
    for (int n = 0; n < D / 8; ++n) gq[n].x[0] = gq[n].x[1] = gq[n].x[2] = gq[n].x[3] = 0.0f;

    const int qr0 = warp * 16;
    const int ra = lane & 15, ca = (lane >> 4) * 8;
    const int rb = (lane & 7) + ((lane >> 4) << 3), cb = ((lane >> 3) & 1) * 8;
    const float m_lo = stats[qr0 + g];
    const float m_hi = stats[qr0 + g + 8];
    const float l_lo = stats[64 + qr0 + g];
    const float l_hi = stats[64 + qr0 + g + 8];
    const float d_lo = stats[128 + qr0 + g];
    const float d_hi = stats[128 + qr0 + g + 8];

    const int max_k = imin_d(T, q0 + nq);
    const int nk_tiles = (max_k + BN - 1) / BN;

    for (int kt = 0; kt < nk_tiles; ++kt) {
        const int k0 = kt * BN;
        const int nk = imin_d(BN, T - k0);
        stage_tile_bf16<D, BN, 128>(s_k, k_base + (u64)k0 * qkv_dim, nk, qkv_dim, tid);
        stage_tile_bf16<D, BN, 128>(s_v, v_base + (u64)k0 * qkv_dim, nk, qkv_dim, tid);
        asm volatile("cp.async.commit_group;" ::: "memory");
        asm volatile("cp.async.wait_group 0;" ::: "memory");
        __syncthreads();

        const int warp_max_q = q0 + imin_d(qr0 + 15, nq - 1);
        if (k0 <= warp_max_q && qr0 < nq) {
            frag_c s[8], dp[8];
#pragma unroll
            for (int t = 0; t < 8; ++t) {
                s[t].x[0] = s[t].x[1] = s[t].x[2] = s[t].x[3] = 0.0f;
                dp[t].x[0] = dp[t].x[1] = dp[t].x[2] = dp[t].x[3] = 0.0f;
            }
#pragma unroll 1
            for (int kk = 0; kk < D; kk += 16) {
                const u32 oa = swizzle_b<D>(qr0 + ra, kk + ca);
                const u32 ob = swizzle_b<D>(rb, kk + cb);
                {
                    const frag_a qa = ld_a(s_q + oa);
#pragma unroll
                    for (int t = 0; t < 8; t += 2) {
                        frag_b k0f, k1f;
                        ld_b2(s_k + ob + (u32)(t * 8 * D * 2), k0f, k1f);
                        mma_m16n8k16(s[t], qa, k0f);
                        mma_m16n8k16(s[t + 1], qa, k1f);
                    }
                }
                {
                    const frag_a doa = ld_a(s_do + oa);
#pragma unroll
                    for (int t = 0; t < 8; t += 2) {
                        frag_b v0f, v1f;
                        ld_b2(s_v + ob + (u32)(t * 8 * D * 2), v0f, v1f);
                        mma_m16n8k16(dp[t], doa, v0f);
                        mma_m16n8k16(dp[t + 1], doa, v1f);
                    }
                }
            }

            const int q_lo = q0 + qr0 + g;
            const int q_hi = q_lo + 8;
            frag_a dsa[4];
#pragma unroll
            for (int j = 0; j < 4; ++j) {
                float ds_v[8];
#pragma unroll
                for (int u = 0; u < 2; ++u) {
                    const int t = 2 * j + u;
                    const int k_c0 = k0 + t * 8 + 2 * qq;
                    const int k_c1 = k_c0 + 1;
                    const float p0 = (q_lo < T && k_c0 < T && k_c0 <= q_lo) ? exp_shifted((s[t].x[0] * scale - m_lo) - l_lo) : 0.0f;
                    const float p1 = (q_lo < T && k_c1 < T && k_c1 <= q_lo) ? exp_shifted((s[t].x[1] * scale - m_lo) - l_lo) : 0.0f;
                    const float p2 = (q_hi < T && k_c0 < T && k_c0 <= q_hi) ? exp_shifted((s[t].x[2] * scale - m_hi) - l_hi) : 0.0f;
                    const float p3 = (q_hi < T && k_c1 < T && k_c1 <= q_hi) ? exp_shifted((s[t].x[3] * scale - m_hi) - l_hi) : 0.0f;
                    ds_v[u * 4 + 0] = p0 * (dp[t].x[0] - d_lo);
                    ds_v[u * 4 + 1] = p1 * (dp[t].x[1] - d_lo);
                    ds_v[u * 4 + 2] = p2 * (dp[t].x[2] - d_hi);
                    ds_v[u * 4 + 3] = p3 * (dp[t].x[3] - d_hi);
                }
                dsa[j].r[0] = pack_bf16x2(ds_v[0], ds_v[1]);
                dsa[j].r[1] = pack_bf16x2(ds_v[2], ds_v[3]);
                dsa[j].r[2] = pack_bf16x2(ds_v[4], ds_v[5]);
                dsa[j].r[3] = pack_bf16x2(ds_v[6], ds_v[7]);
            }

            /* dQ += dS @ K */
#pragma unroll
            for (int j = 0; j < 4; ++j) {
                const u32 joff = (u32)(j * 16 * D * 2);
#pragma unroll
                for (int n = 0; n < D / 8; n += 2) {
                    frag_b k0f, k1f;
                    ld_b2_trans(s_k + swizzle_b<D>(ra, n * 8 + ca) + joff, k0f, k1f);
                    mma_m16n8k16(gq[n], dsa[j], k0f);
                    mma_m16n8k16(gq[n + 1], dsa[j], k1f);
                }
            }
        }
        __syncthreads();
    }

    const int row_lo = q0 + qr0 + g;
    const int row_hi = row_lo + 8;
#pragma unroll
    for (int n = 0; n < D / 8; ++n) {
        const int col = n * 8 + 2 * qq;
        if (row_lo < T) {
            *reinterpret_cast<f2 *>(dq_base + (u64)row_lo * q_dim + col) =
                f2{gq[n].x[0] * scale, gq[n].x[1] * scale};
        }
        if (row_hi < T) {
            *reinterpret_cast<f2 *>(dq_base + (u64)row_hi * q_dim + col) =
                f2{gq[n].x[2] * scale, gq[n].x[3] * scale};
        }
    }
}

extern "C" __global__ void __launch_bounds__(128, 2)
k_fa2_bwd_dq_d64(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                 const float *fa_delta, float *dq, int T, int n_h, int n_kv, float scale) {
    fa2_bwd_dq_impl<64>(qkv, dout, fa_m, fa_logl, fa_delta, dq, T, n_h, n_kv, scale);
}

extern "C" __global__ void __launch_bounds__(128, 1)
k_fa2_bwd_dq_d128(const u16 *qkv, const u16 *dout, const float *fa_m, const float *fa_logl,
                  const float *fa_delta, float *dq, int T, int n_h, int n_kv, float scale) {
    fa2_bwd_dq_impl<128>(qkv, dout, fa_m, fa_logl, fa_delta, dq, T, n_h, n_kv, scale);
}

/* 1-thread probe kernel compiled into the exact same fatbin: writes 1 iff the active
 * driver-selected cubin image was compiled with sm_90a (__CUDA_ARCH__ == 900 && SM90_ALL). */
extern "C" __global__ void __launch_bounds__(32)
k_fa3_sm90a_probe(int *out_flag) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ == 900) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    if (threadIdx.x == 0 && blockIdx.x == 0) *out_flag = 1;
#else
    if (threadIdx.x == 0 && blockIdx.x == 0) *out_flag = 0;
#endif
}

/* Verify that the active device image genuinely carries sm_90a WGMMA kernels (not generic sm_90 or trap stubs) */
static inline int at_fa3_sm90_image_ready(cudaStream_t stream, int *d_scratch_i32) {
    cudaFuncAttributes attr{};
    if (cudaFuncGetAttributes(&attr, k_fa3_fwd_d64_sm90) != cudaSuccess ||
        attr.binaryVersion != 90 || attr.ptxVersion < 90) return 0;
    if (cudaFuncGetAttributes(&attr, k_fa3_bwd_dkv_dq_d64_sm90) != cudaSuccess ||
        attr.binaryVersion != 90 || attr.ptxVersion < 90) return 0;
    int host_flag = 0;
    k_fa3_sm90a_probe<<<1, 32, 0, stream>>>(d_scratch_i32);
    if (cudaGetLastError() != cudaSuccess) return 0;
    if (cudaMemcpyAsync(&host_flag, d_scratch_i32, sizeof(int), cudaMemcpyDeviceToHost, stream) != cudaSuccess) return 0;
    if (cudaStreamSynchronize(stream) != cudaSuccess) return 0;
    return (host_flag == 1) ? 1 : 0;
}

/* Host helpers to set max dynamic SMEM and launch */
static inline int at_fa2_init_smem_attrs(int use_sm90_fa3_mask) {
    cudaError_t e = cudaSuccess;
    e = cudaFuncSetAttribute(k_fa2_fwd_d64, cudaFuncAttributeMaxDynamicSharedMemorySize, (128 + 4 * 64) * 64 * 2);
    if (e != cudaSuccess) return -1;
    e = cudaFuncSetAttribute(k_fa2_fwd_d128, cudaFuncAttributeMaxDynamicSharedMemorySize, 5 * 64 * 128 * 2);
    if (e != cudaSuccess) return -1;
    if ((use_sm90_fa3_mask & 1) != 0) {
        e = cudaFuncSetAttribute(k_fa3_fwd_d64_sm90, cudaFuncAttributeMaxDynamicSharedMemorySize, AT_FA3_FWD_D64_SMEM);
        if (e != cudaSuccess) return -1;
        e = cudaFuncSetAttribute(k_fa3_fwd_d128_sm90, cudaFuncAttributeMaxDynamicSharedMemorySize, AT_FA3_FWD_D128_SMEM);
        if (e != cudaSuccess) return -1;
    }
    if ((use_sm90_fa3_mask & 2) != 0) {
        e = cudaFuncSetAttribute(k_fa3_bwd_dkv_dq_d64_sm90, cudaFuncAttributeMaxDynamicSharedMemorySize, AT_FA3_BWD_DQ_D64_SMEM);
        if (e != cudaSuccess) return -1;
        e = cudaFuncSetAttribute(k_fa3_bwd_dkv_dq_d128_sm90, cudaFuncAttributeMaxDynamicSharedMemorySize, AT_FA3_BWD_DQ_D128_SMEM);
        if (e != cudaSuccess) return -1;
        e = cudaFuncSetAttribute(k_fa3_bwd_dkv_d64_sm90, cudaFuncAttributeMaxDynamicSharedMemorySize, AT_FA3_BWD_DKV_D64_SMEM);
        if (e != cudaSuccess) return -1;
        e = cudaFuncSetAttribute(k_fa3_bwd_dkv_d128_sm90, cudaFuncAttributeMaxDynamicSharedMemorySize, AT_FA3_BWD_DKV_D128_SMEM);
        if (e != cudaSuccess) return -1;
    }
    e = cudaFuncSetAttribute(k_fa2_bwd_dkv_dq_d64, cudaFuncAttributeMaxDynamicSharedMemorySize, 84480);
    if (e != cudaSuccess) return -1;
    e = cudaFuncSetAttribute(k_fa2_bwd_dkv_d64, cudaFuncAttributeMaxDynamicSharedMemorySize, 68096);
    if (e != cudaSuccess) return -1;
    e = cudaFuncSetAttribute(k_fa2_bwd_dkv_dq_d128, cudaFuncAttributeMaxDynamicSharedMemorySize, 133632);
    if (e != cudaSuccess) return -1;
    e = cudaFuncSetAttribute(k_fa2_bwd_dkv_d128, cudaFuncAttributeMaxDynamicSharedMemorySize, 133632);
    if (e != cudaSuccess) return -1;
    e = cudaFuncSetAttribute(k_fa2_bwd_dq_d64, cudaFuncAttributeMaxDynamicSharedMemorySize, 4 * 64 * 64 * 2 + 3 * 64 * 4);
    if (e != cudaSuccess) return -1;
    e = cudaFuncSetAttribute(k_fa2_bwd_dq_d128, cudaFuncAttributeMaxDynamicSharedMemorySize, 4 * 64 * 128 * 2 + 3 * 64 * 4);
    if (e != cudaSuccess) return -1;
    return 0;
}

static inline void at_fa2_launch_fwd(
    const __nv_bfloat16 *qkv, __nv_bfloat16 *out_o, float *fa_m, float *fa_logl,
    int B, int T, int n_h, int n_kv, int Dh, int use_sm90_fa3, cudaStream_t stream
) {
    const float scale = 1.0f / sqrtf((float)Dh);
    if (use_sm90_fa3) {
        dim3 grid(B * n_h, (T + 127) / 128);
        if (Dh == 64) {
            k_fa3_fwd_d64_sm90<<<grid, 256, AT_FA3_FWD_D64_SMEM, stream>>>(
                reinterpret_cast<const u16 *>(qkv), reinterpret_cast<u16 *>(out_o),
                fa_m, fa_logl, T, n_h, n_kv, scale);
        } else {
            k_fa3_fwd_d128_sm90<<<grid, 256, AT_FA3_FWD_D128_SMEM, stream>>>(
                reinterpret_cast<const u16 *>(qkv), reinterpret_cast<u16 *>(out_o),
                fa_m, fa_logl, T, n_h, n_kv, scale);
        }
        return;
    }
    if (Dh == 64) {
        dim3 grid(B * n_h, (T + 127) / 128);
        k_fa2_fwd_d64<<<grid, 256, (128 + 4 * 64) * 64 * 2, stream>>>(
            reinterpret_cast<const u16 *>(qkv), reinterpret_cast<u16 *>(out_o),
            fa_m, fa_logl, T, n_h, n_kv, scale);
    } else {
        dim3 grid(B * n_h, (T + 63) / 64);
        k_fa2_fwd_d128<<<grid, 128, 5 * 64 * 128 * 2, stream>>>(
            reinterpret_cast<const u16 *>(qkv), reinterpret_cast<u16 *>(out_o),
            fa_m, fa_logl, T, n_h, n_kv, scale);
    }
}

static inline cudaError_t at_fa2_launch_bwd(
    const __nv_bfloat16 *qkv, const __nv_bfloat16 *attn_o, const __nv_bfloat16 *d_attn_o,
    const float *fa_m, const float *fa_logl, float *fa_delta,
    float *dq, float *dk, float *dv,
    int B, int T, int n_h, int n_kv, int Dh, int deterministic, int use_sm90_fa3, cudaStream_t stream
) {
    const float scale = 1.0f / sqrtf((float)Dh);
    const int total_rows = B * n_h * T;
    const int heads_per_cta = (Dh == 64) ? 16 : 8;
    k_fa2_bwd_preprocess<<<(total_rows + heads_per_cta - 1) / heads_per_cta, 128, 0, stream>>>(
        attn_o, d_attn_o, fa_delta, deterministic ? nullptr : dq, B, T, n_h, Dh);
    cudaError_t err = cudaGetLastError();
    if (err != cudaSuccess) return err;

    if (!deterministic) {
        /* Fast path: dq_acc was zeroed inside k_fa2_bwd_preprocess; dK/dV are direct stores */
        dim3 grid(B * n_kv, (T + 127) / 128);
        if (use_sm90_fa3) {
            if (Dh == 64) {
                k_fa3_bwd_dkv_dq_d64_sm90<<<grid, 256, AT_FA3_BWD_DQ_D64_SMEM, stream>>>(
                    reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                    fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
            } else {
                k_fa3_bwd_dkv_dq_d128_sm90<<<grid, 256, AT_FA3_BWD_DQ_D128_SMEM, stream>>>(
                    reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                    fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
            }
            return cudaGetLastError();
        }
        if (Dh == 64) {
            k_fa2_bwd_dkv_dq_d64<<<grid, 256, 84480, stream>>>(
                reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
        } else {
            k_fa2_bwd_dkv_dq_d128<<<grid, 256, 133632, stream>>>(
                reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
        }
    } else {
        /* Deterministic path: zero atomics in both dK/dV and dQ */
        dim3 g_kv(B * n_kv, (T + 127) / 128);
        dim3 g_q(B * n_h, (T + 63) / 64);
        if (Dh == 64) {
            if (use_sm90_fa3) {
                k_fa3_bwd_dkv_d64_sm90<<<g_kv, 256, AT_FA3_BWD_DKV_D64_SMEM, stream>>>(
                    reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                    fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
            } else {
                k_fa2_bwd_dkv_d64<<<g_kv, 256, 68096, stream>>>(
                    reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                    fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
            }
            err = cudaGetLastError();
            if (err != cudaSuccess) return err;
            k_fa2_bwd_dq_d64<<<g_q, 128, 4 * 64 * 64 * 2 + 3 * 64 * 4, stream>>>(
                reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                fa_m, fa_logl, fa_delta, dq, T, n_h, n_kv, scale);
        } else {
            if (use_sm90_fa3) {
                k_fa3_bwd_dkv_d128_sm90<<<g_kv, 256, AT_FA3_BWD_DKV_D128_SMEM, stream>>>(
                    reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                    fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
            } else {
                k_fa2_bwd_dkv_d128<<<g_kv, 256, 133632, stream>>>(
                    reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                    fa_m, fa_logl, fa_delta, dq, dk, dv, T, n_h, n_kv, scale);
            }
            err = cudaGetLastError();
            if (err != cudaSuccess) return err;
            k_fa2_bwd_dq_d128<<<g_q, 128, 4 * 64 * 128 * 2 + 3 * 64 * 4, stream>>>(
                reinterpret_cast<const u16 *>(qkv), reinterpret_cast<const u16 *>(d_attn_o),
                fa_m, fa_logl, fa_delta, dq, T, n_h, n_kv, scale);
        }
    }
    return cudaGetLastError();
}

} /* namespace at_fa */

#endif /* ALIEN_TRAIN_FLASH_ATTN_CUH */
