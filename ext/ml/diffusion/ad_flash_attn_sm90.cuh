#ifndef AD_FLASH_ATTN_SM90_CUH
#define AD_FLASH_ATTN_SM90_CUH

#include <cmath>
#include <cstdint>
#include <cuda_bf16.h>
#include <cuda_runtime.h>

namespace ad {

/* ==========================================================================
 * Hopper sm_90a Native WGMMA Warp-Group FlashAttention-3 Kernels
 *
 * Uses native Hopper 4th-gen Tensor Core warpgroup async MMA instructions
 * (`wgmma.mma_async.sync.aligned.m64n64k16` / `m64n128k16` / `m64n8k16`)
 * over 128-byte swizzled SMEM descriptors (`SWIZZLE_128B`), cp.async.cg
 * double-buffered KV pipelines, and log2-domain `ex2.approx.ftz` softmax:
 *   1. FLUX D=128 BHSD (`BR=128` 2-WG, `BC=64`, 96 KiB SMEM -> 2 CTAs/SM on
 *      H100's 228 KiB SMEM/SM, 0 register spills).
 *   2. DiT  D=72  strided zero-copy QKV (`row_stride_qkv = 3 * D`, `BR=128`
 *      2-WG, `BC=64`, exact `m64n64k16 + m64n8k16` PV with zero wasted compute
 *      on cols 72..127, 96 KiB SMEM -> 2 CTAs/SM, 0 register spills).
 *
 * Compiled cleanly for both sm_80 (stub fallback) and sm_90a (native WGMMA).
 * ========================================================================== */

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)

static __device__ __forceinline__ uint32_t sm90_cvta_smem(const void* p) {
    return static_cast<uint32_t>(__cvta_generic_to_shared(p));
}

static __device__ __forceinline__ void sm90_cp_async_16(uint32_t dst_u32, const void* src, bool pred) {
    if (pred) {
        asm volatile("cp.async.cg.shared.global.L2::128B [%0], [%1], 16;\n" :: "r"(dst_u32), "l"(src) : "memory");
    } else {
        asm volatile("st.shared.v4.u32 [%0], {0, 0, 0, 0};\n" :: "r"(dst_u32) : "memory");
    }
}

static __device__ __forceinline__ void sm90_cp_async_commit() {
    asm volatile("cp.async.commit_group;\n" ::: "memory");
}

template <int N>
static __device__ __forceinline__ void sm90_cp_async_wait() {
    asm volatile("cp.async.wait_group %0;\n" :: "n"(N) : "memory");
}

static __device__ __forceinline__ float sm90_exp2f(float x) {
    float r;
    asm volatile("ex2.approx.ftz.f32 %0, %1;\n" : "=f"(r) : "f"(x));
    return r;
}

static __device__ __forceinline__ uint32_t sm90_pack_bf16x2(float a, float b) {
    __nv_bfloat162 h = __floats2bfloat162_rn(a, b);
    return *reinterpret_cast<uint32_t*>(&h);
}

static __device__ __forceinline__ void sm90_fence_proxy_async_shared() {
    asm volatile("fence.proxy.async.shared::cta;\n" ::: "memory");
}

static __device__ __forceinline__ void sm90_wgmma_fence() {
    asm volatile("wgmma.fence.sync.aligned;\n" ::: "memory");
}

static __device__ __forceinline__ void sm90_wgmma_commit() {
    asm volatile("wgmma.commit_group.sync.aligned;\n" ::: "memory");
}

template <int N>
static __device__ __forceinline__ void sm90_wgmma_wait() {
    asm volatile("wgmma.wait_group.sync.aligned %0;\n" :: "n"(N) : "memory");
}

/* 128B-swizzled K-major descriptor: 8 rows x 64 BF16 core matrix (LBO=16B, SBO=1024B) */
static __device__ __forceinline__ uint64_t sm90_desc_k128(uint32_t addr) {
    return (1ULL << 62) | (64ULL << 32) | (1ULL << 16) | static_cast<uint64_t>((addr >> 4) & 0x3FFFU);
}

/* 128B-swizzled MN-major (trans_b=1) V descriptor: SBO=1024B, LBO=slab_bytes */
static __device__ __forceinline__ uint64_t sm90_desc_v128(uint32_t addr, uint32_t slab_bytes) {
    uint64_t lbo = static_cast<uint64_t>(slab_bytes >> 4);
    return (1ULL << 62) | (64ULL << 32) | (lbo << 16) | static_cast<uint64_t>((addr >> 4) & 0x3FFFU);
}

static __device__ __forceinline__ void sm90_wgmma_m64n64k16_ss_clear(
    float d[32], uint64_t da, uint64_t db) {
    asm volatile(
        "wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 {"
        "%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31"
        "}, %32, %33, 0, 1, 1, 0, 0;\n"
        : "=f"(d[0]),"=f"(d[1]),"=f"(d[2]),"=f"(d[3]),"=f"(d[4]),"=f"(d[5]),"=f"(d[6]),"=f"(d[7]),
          "=f"(d[8]),"=f"(d[9]),"=f"(d[10]),"=f"(d[11]),"=f"(d[12]),"=f"(d[13]),"=f"(d[14]),"=f"(d[15]),
          "=f"(d[16]),"=f"(d[17]),"=f"(d[18]),"=f"(d[19]),"=f"(d[20]),"=f"(d[21]),"=f"(d[22]),"=f"(d[23]),
          "=f"(d[24]),"=f"(d[25]),"=f"(d[26]),"=f"(d[27]),"=f"(d[28]),"=f"(d[29]),"=f"(d[30]),"=f"(d[31])
        : "l"(da), "l"(db));
}

template <int SCALE_D>
static __device__ __forceinline__ void sm90_wgmma_m64n64k16_ss(
    float d[32], uint64_t da, uint64_t db) {
    asm volatile(
        "wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 {"
        "%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31"
        "}, %32, %33, %34, 1, 1, 0, 0;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
          "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
          "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31])
        : "l"(da), "l"(db), "n"(SCALE_D));
}

template <int SCALE_D>
static __device__ __forceinline__ void sm90_wgmma_m64n128k16_rs_tb1(
    float d[64], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t db) {
    asm volatile(
        "wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 {"
        "%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31,"
        "%32,%33,%34,%35,%36,%37,%38,%39,%40,%41,%42,%43,%44,%45,%46,%47,"
        "%48,%49,%50,%51,%52,%53,%54,%55,%56,%57,%58,%59,%60,%61,%62,%63"
        "}, {%64,%65,%66,%67}, %68, %69, 1, 1, 1;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
          "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
          "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31]),
          "+f"(d[32]),"+f"(d[33]),"+f"(d[34]),"+f"(d[35]),"+f"(d[36]),"+f"(d[37]),"+f"(d[38]),"+f"(d[39]),
          "+f"(d[40]),"+f"(d[41]),"+f"(d[42]),"+f"(d[43]),"+f"(d[44]),"+f"(d[45]),"+f"(d[46]),"+f"(d[47]),
          "+f"(d[48]),"+f"(d[49]),"+f"(d[50]),"+f"(d[51]),"+f"(d[52]),"+f"(d[53]),"+f"(d[54]),"+f"(d[55]),
          "+f"(d[56]),"+f"(d[57]),"+f"(d[58]),"+f"(d[59]),"+f"(d[60]),"+f"(d[61]),"+f"(d[62]),"+f"(d[63])
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(db), "n"(SCALE_D));
}

template <int SCALE_D>
static __device__ __forceinline__ void sm90_wgmma_m64n64k16_rs_tb1(
    float d[32], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t db) {
    asm volatile(
        "wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 {"
        "%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31"
        "}, {%32,%33,%34,%35}, %36, %37, 1, 1, 1;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
          "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
          "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31])
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(db), "n"(SCALE_D));
}

template <int SCALE_D>
static __device__ __forceinline__ void sm90_wgmma_m64n8k16_rs_tb1(
    float d[4], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t db) {
    asm volatile(
        "wgmma.mma_async.sync.aligned.m64n8k16.f32.bf16.bf16 {"
        "%0,%1,%2,%3}, {%4,%5,%6,%7}, %8, %9, 1, 1, 1;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3])
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(db), "n"(SCALE_D));
}

#endif /* __CUDA_ARCH_FEAT_SM90_ALL */

/* Runtime probe kernel: writes 1 iff the active cubin was compiled with sm_90a WGMMA */
__global__ void ad_sm90_wgmma_probe_kernel(int32_t* out_flag) {
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    *out_flag = 1;
#else
    *out_flag = 0;
#endif
}

/* ==========================================================================
 * 1. FLUX D=128 Hopper WGMMA FA3 Kernel (BHSD contiguous Q/K/V -> [B, S, ld_o])
 *    BR=128 (2 Warp-Groups = 256 threads), BC=64, 2-stage double-buffered K/V.
 *    SMEM layout (96 KiB -> 2 CTAs/SM on H100's 228 KiB SMEM!):
 *      sQ  [2 WGs][2 slabs][64 x 64 BF16] = 32 KiB (WG0 at +0, WG1 at +16 KiB)
 *      sK0 [2 slabs][64 x 64 BF16]        = 16 KiB
 *      sK1 [2 slabs][64 x 64 BF16]        = 16 KiB
 *      sV0 [2 slabs][64 x 64 BF16]        = 16 KiB
 *      sV1 [2 slabs][64 x 64 BF16]        = 16 KiB
 * ========================================================================== */
template <bool FULL_KV>
__global__ void __launch_bounds__(256, 2)
ad_fa3_wgmma_d128_bhsd_bf16_kernel(
    const __nv_bfloat16* __restrict__ Q,
    const __nv_bfloat16* __restrict__ K,
    const __nv_bfloat16* __restrict__ V,
    __nv_bfloat16* __restrict__ O,
    int32_t B,
    int32_t H,
    int32_t S_q,
    int32_t S_kv,
    int32_t ld_o,
    float softmax_scale) {
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    constexpr int D = 128;
    constexpr int BR = 128;
    constexpr int BC = 64;
    constexpr uint32_t SLAB_B  = 64 * 128;   /* 8 KiB = 64 rows x 64 BF16 */
    constexpr uint32_t TILE_B  = 2 * SLAB_B; /* 16 KiB = 64 rows x 128 BF16 */
    constexpr uint32_t OFF_K0  = 2 * TILE_B; /* 32 KiB */
    constexpr uint32_t OFF_K1  = OFF_K0 + TILE_B;
    constexpr uint32_t OFF_V0  = OFF_K1 + TILE_B;
    constexpr uint32_t OFF_V1  = OFF_V0 + TILE_B;
    constexpr float LOG2E = 1.4426950408889634074f;

    extern __shared__ __align__(1024) uint8_t smem_sm90[];
    const uint32_t s_base = sm90_cvta_smem(smem_sm90);

    const int32_t q_blk = static_cast<int32_t>(blockIdx.x);
    const int32_t h     = static_cast<int32_t>(blockIdx.y);
    const int32_t b     = static_cast<int32_t>(blockIdx.z);
    const int32_t q0    = q_blk * BR;
    if (q0 >= S_q) return;

    const int tid  = static_cast<int>(threadIdx.x);
    const int wg   = tid >> 7;        /* 0 or 1 */
    const int wgt  = tid & 127;       /* 0..127 */
    const int warp = wgt >> 5;        /* 0..3 inside WG */
    const int lane = wgt & 31;
    const int g    = lane >> 2;       /* 0..7 */
    const int t    = lane & 3;        /* 0..3 */

    const int64_t bh_off = (static_cast<int64_t>(b) * H + h) * S_q * D;
    const int64_t kv_off = (static_cast<int64_t>(b) * H + h) * S_kv * D;
    const __nv_bfloat16* Q_bh = Q + bh_off;
    const __nv_bfloat16* K_bh = K + kv_off;
    const __nv_bfloat16* V_bh = V + kv_off;

    /* 256 threads cooperatively load [64, 128] = 1024 uint4s -> 4 uint4s/thread! */
    const int ld_r0 = tid >> 4;        /* 0..15 */
    const int ld_sl = (tid >> 3) & 1;  /* 0..1 (d=0..63 or 64..127) */
    const int ld_c  = tid & 7;         /* 0..7 uint4 inside slab */
    const int ld_col = (ld_sl << 6) + (ld_c << 3);

    auto load_64x128 = [&](const __nv_bfloat16* src, int32_t row0, int32_t S_lim, uint32_t dst_base, bool check_row) {
        #pragma unroll
        for (int i = 0; i < 4; ++i) {
            int r = ld_r0 + (i << 4);
            bool valid = !check_row || (row0 + r < S_lim);
            uint32_t sw_c = static_cast<uint32_t>(ld_c ^ (r & 7));
            uint32_t dst = dst_base + static_cast<uint32_t>(ld_sl) * SLAB_B +
                           (static_cast<uint32_t>(r) << 7) + (sw_c << 4);
            sm90_cp_async_16(dst, valid ? (src + static_cast<int64_t>(row0 + r) * D + ld_col) : src, valid);
        }
    };

    /* Stage Q[0..63] -> +0, Q[64..127] -> +16 KiB, K(0) -> OFF_K0, V(0) -> OFF_V0 */
    load_64x128(Q_bh, q0,      S_q, s_base,          true);
    load_64x128(Q_bh, q0 + 64, S_q, s_base + TILE_B, true);
    const int32_t num_kv_tiles = (S_kv + BC - 1) / BC;
    if (num_kv_tiles > 0) {
        load_64x128(K_bh, 0, S_kv, s_base + OFF_K0, !FULL_KV);
        load_64x128(V_bh, 0, S_kv, s_base + OFF_V0, !FULL_KV);
    }
    sm90_cp_async_commit();
    sm90_cp_async_wait<0>();
    sm90_fence_proxy_async_shared();
    __syncthreads();

    const uint32_t s_q_wg = s_base + static_cast<uint32_t>(wg) * TILE_B;
    const float scale_l2 = softmax_scale * LOG2E;

    float m0 = -INFINITY, m1 = -INFINITY;
    float l0 = 0.0f, l1 = 0.0f;
    float accO[64];
    #pragma unroll
    for (int i = 0; i < 64; ++i) accO[i] = 0.0f;

    for (int32_t tile = 0; tile < num_kv_tiles; ++tile) {
        const uint32_t sk_cur = s_base + ((tile & 1) ? OFF_K1 : OFF_K0);
        const uint32_t sv_cur = s_base + ((tile & 1) ? OFF_V1 : OFF_V0);
        if (tile + 1 < num_kv_tiles) {
            const int32_t kn = (tile + 1) * BC;
            load_64x128(K_bh, kn, S_kv, s_base + ((tile & 1) ? OFF_K0 : OFF_K1), !FULL_KV);
            load_64x128(V_bh, kn, S_kv, s_base + ((tile & 1) ? OFF_V0 : OFF_V1), !FULL_KV);
            sm90_cp_async_commit();
        }

        /* 1. S = Q_wg[64,128] @ K_tile[64,128]^T -> accS[32] via 8 native WGMMA m64n64k16! */
        float accS[32];
        {
            const uint64_t dq0 = sm90_desc_k128(s_q_wg);
            const uint64_t dq1 = sm90_desc_k128(s_q_wg + SLAB_B);
            const uint64_t dk0 = sm90_desc_k128(sk_cur);
            const uint64_t dk1 = sm90_desc_k128(sk_cur + SLAB_B);
            sm90_wgmma_fence();
            sm90_wgmma_m64n64k16_ss_clear(accS, dq0,     dk0);
            sm90_wgmma_m64n64k16_ss<1>(accS, dq0 + 2, dk0 + 2);
            sm90_wgmma_m64n64k16_ss<1>(accS, dq0 + 4, dk0 + 4);
            sm90_wgmma_m64n64k16_ss<1>(accS, dq0 + 6, dk0 + 6);
            sm90_wgmma_m64n64k16_ss<1>(accS, dq1,     dk1);
            sm90_wgmma_m64n64k16_ss<1>(accS, dq1 + 2, dk1 + 2);
            sm90_wgmma_m64n64k16_ss<1>(accS, dq1 + 4, dk1 + 4);
            sm90_wgmma_m64n64k16_ss<1>(accS, dq1 + 6, dk1 + 6);
            sm90_wgmma_commit();
            sm90_wgmma_wait<0>();
        }

        /* 2. Online log2 softmax + in-place pack P into accS[0..15] (0 extra regs -> 0 spills at 2 CTAs/SM!) */
        const int32_t j_rem = S_kv - tile * BC - 2 * t;
        float rm0 = m0, rm1 = m1;
        #pragma unroll
        for (int nt = 0; nt < 8; ++nt) {
            if (!FULL_KV) {
                if (nt * 8 >= j_rem)     { accS[4 * nt]     = -INFINITY; accS[4 * nt + 2] = -INFINITY; }
                if (nt * 8 + 1 >= j_rem) { accS[4 * nt + 1] = -INFINITY; accS[4 * nt + 3] = -INFINITY; }
            }
            rm0 = fmaxf(rm0, fmaxf(accS[4 * nt],     accS[4 * nt + 1]));
            rm1 = fmaxf(rm1, fmaxf(accS[4 * nt + 2], accS[4 * nt + 3]));
        }
        rm0 = fmaxf(rm0, __shfl_xor_sync(0xffffffffu, rm0, 1));
        rm0 = fmaxf(rm0, __shfl_xor_sync(0xffffffffu, rm0, 2));
        rm1 = fmaxf(rm1, __shfl_xor_sync(0xffffffffu, rm1, 1));
        rm1 = fmaxf(rm1, __shfl_xor_sync(0xffffffffu, rm1, 2));

        if (tile > 0) {
            float al0 = (m0 == -INFINITY || rm0 == -INFINITY) ? 0.0f : sm90_exp2f((m0 - rm0) * scale_l2);
            float al1 = (m1 == -INFINITY || rm1 == -INFINITY) ? 0.0f : sm90_exp2f((m1 - rm1) * scale_l2);
            #pragma unroll
            for (int dt = 0; dt < 16; ++dt) {
                accO[4 * dt]     *= al0; accO[4 * dt + 1] *= al0;
                accO[4 * dt + 2] *= al1; accO[4 * dt + 3] *= al1;
            }
            l0 *= al0;
            l1 *= al1;
        }
        float ps0 = 0.0f, ps1 = 0.0f;
        /* Subtract max BEFORE scaling so score==rm guarantees exact 0.0f exponent even for large finite logits.
         * In-place pack: kt reads accS[8*kt..8*kt+7], writes u32 into accS[4*kt..4*kt+3] (strictly <= read idx!) */
        #pragma unroll
        for (int kt = 0; kt < 4; ++kt) {
            int n0 = kt * 2, n1 = n0 + 1;
            float p00 = sm90_exp2f((accS[4 * n0]     - rm0) * scale_l2);
            float p01 = sm90_exp2f((accS[4 * n0 + 1] - rm0) * scale_l2);
            float p02 = sm90_exp2f((accS[4 * n0 + 2] - rm1) * scale_l2);
            float p03 = sm90_exp2f((accS[4 * n0 + 3] - rm1) * scale_l2);
            float p10 = sm90_exp2f((accS[4 * n1]     - rm0) * scale_l2);
            float p11 = sm90_exp2f((accS[4 * n1 + 1] - rm0) * scale_l2);
            float p12 = sm90_exp2f((accS[4 * n1 + 2] - rm1) * scale_l2);
            float p13 = sm90_exp2f((accS[4 * n1 + 3] - rm1) * scale_l2);
            ps0 += (p00 + p01) + (p10 + p11);
            ps1 += (p02 + p03) + (p12 + p13);
            accS[kt * 4]     = __uint_as_float(sm90_pack_bf16x2(p00, p01));
            accS[kt * 4 + 1] = __uint_as_float(sm90_pack_bf16x2(p02, p03));
            accS[kt * 4 + 2] = __uint_as_float(sm90_pack_bf16x2(p10, p11));
            accS[kt * 4 + 3] = __uint_as_float(sm90_pack_bf16x2(p12, p13));
        }
        ps0 += __shfl_xor_sync(0xffffffffu, ps0, 1);
        ps0 += __shfl_xor_sync(0xffffffffu, ps0, 2);
        ps1 += __shfl_xor_sync(0xffffffffu, ps1, 1);
        ps1 += __shfl_xor_sync(0xffffffffu, ps1, 2);
        l0 += ps0; l1 += ps1;
        m0 = rm0;  m1 = rm1;

        /* 3. O += P[64,64] @ V[64,128] via 4 native WGMMA m64n128k16 RS trans_b=1! */
        const uint64_t dv0 = sm90_desc_v128(sv_cur, SLAB_B);
        sm90_wgmma_fence();
        if (tile == 0) {
            sm90_wgmma_m64n128k16_rs_tb1<0>(accO,
                __float_as_uint(accS[0]),  __float_as_uint(accS[1]),
                __float_as_uint(accS[2]),  __float_as_uint(accS[3]),  dv0);
        } else {
            sm90_wgmma_m64n128k16_rs_tb1<1>(accO,
                __float_as_uint(accS[0]),  __float_as_uint(accS[1]),
                __float_as_uint(accS[2]),  __float_as_uint(accS[3]),  dv0);
        }
        sm90_wgmma_m64n128k16_rs_tb1<1>(accO,
            __float_as_uint(accS[4]),  __float_as_uint(accS[5]),
            __float_as_uint(accS[6]),  __float_as_uint(accS[7]),  dv0 + 128);
        sm90_wgmma_m64n128k16_rs_tb1<1>(accO,
            __float_as_uint(accS[8]),  __float_as_uint(accS[9]),
            __float_as_uint(accS[10]), __float_as_uint(accS[11]), dv0 + 256);
        sm90_wgmma_m64n128k16_rs_tb1<1>(accO,
            __float_as_uint(accS[12]), __float_as_uint(accS[13]),
            __float_as_uint(accS[14]), __float_as_uint(accS[15]), dv0 + 384);
        sm90_wgmma_commit();
        sm90_wgmma_wait<0>();

        if (tile + 1 < num_kv_tiles) {
            sm90_cp_async_wait<0>();
            sm90_fence_proxy_async_shared();
            __syncthreads();
        }
    }

    /* 4. Normalize & packed 32-bit writeback to O[b, S_q, ld_o] */
    __nv_bfloat16* O_bh = O + static_cast<int64_t>(b) * S_q * ld_o + static_cast<int64_t>(h) * D;
    const float inv0 = (l0 > 0.0f) ? (1.0f / l0) : 0.0f;
    const float inv1 = (l1 > 0.0f) ? (1.0f / l1) : 0.0f;
    const int32_t r0 = q0 + wg * 64 + warp * 16 + g;
    const int32_t r1 = r0 + 8;
    #pragma unroll
    for (int dt = 0; dt < 16; ++dt) {
        int c0 = dt * 8 + 2 * t;
        if (r0 < S_q) {
            *reinterpret_cast<uint32_t*>(&O_bh[static_cast<int64_t>(r0) * ld_o + c0]) =
                sm90_pack_bf16x2(accO[4 * dt] * inv0, accO[4 * dt + 1] * inv0);
        }
        if (r1 < S_q) {
            *reinterpret_cast<uint32_t*>(&O_bh[static_cast<int64_t>(r1) * ld_o + c0]) =
                sm90_pack_bf16x2(accO[4 * dt + 2] * inv1, accO[4 * dt + 3] * inv1);
        }
    }
#else
    (void)Q; (void)K; (void)V; (void)O; (void)B; (void)H; (void)S_q; (void)S_kv; (void)ld_o; (void)softmax_scale;
#endif
}

/* ==========================================================================
 * 2. DiT D=72 Hopper WGMMA FA3 Kernel (Zero-Copy Strided QKV -> [B, S, ld_o])
 *    BR=128 (2 WGs = 256 threads), BC=64, 5 QK WGMMAs + 4 m64n64 + 4 m64n8 PV!
 * ========================================================================== */
__global__ void __launch_bounds__(256, 2)
ad_fa3_wgmma_d72_bf16_kernel(
    const __nv_bfloat16* __restrict__ Q,
    const __nv_bfloat16* __restrict__ K,
    const __nv_bfloat16* __restrict__ V,
    __nv_bfloat16* __restrict__ O,
    int32_t B,
    int32_t H,
    int32_t S_q,
    int32_t S_kv,
    int32_t row_stride_qkv,
    int32_t ld_o,
    float softmax_scale) {
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    constexpr int D_REAL = 72;
    constexpr int BR = 128;
    constexpr int BC = 64;
    constexpr uint32_t SLAB_B  = 64 * 128;   /* 8 KiB = 64 rows x 64 BF16 */
    constexpr uint32_t TILE_B  = 2 * SLAB_B; /* 16 KiB */
    constexpr uint32_t OFF_K0  = 2 * TILE_B;
    constexpr uint32_t OFF_K1  = OFF_K0 + TILE_B;
    constexpr uint32_t OFF_V0  = OFF_K1 + TILE_B;
    constexpr uint32_t OFF_V1  = OFF_V0 + TILE_B;
    constexpr float LOG2E = 1.4426950408889634074f;

    extern __shared__ __align__(1024) uint8_t smem_sm90[];
    const uint32_t s_base = sm90_cvta_smem(smem_sm90);

    const int32_t q_blk = static_cast<int32_t>(blockIdx.x);
    const int32_t h     = static_cast<int32_t>(blockIdx.y);
    const int32_t b     = static_cast<int32_t>(blockIdx.z);
    const int32_t q0    = q_blk * BR;
    if (q0 >= S_q) return;

    const int tid  = static_cast<int>(threadIdx.x);
    const int wg   = tid >> 7;
    const int wgt  = tid & 127;
    const int warp = wgt >> 5;
    const int lane = wgt & 31;
    const int g    = lane >> 2;
    const int t    = lane & 3;

    const __nv_bfloat16* Q_bh = Q + static_cast<int64_t>(b) * S_q  * row_stride_qkv + static_cast<int64_t>(h) * D_REAL;
    const __nv_bfloat16* K_bh = K + static_cast<int64_t>(b) * S_kv * row_stride_qkv + static_cast<int64_t>(h) * D_REAL;
    const __nv_bfloat16* V_bh = V + static_cast<int64_t>(b) * S_kv * row_stride_qkv + static_cast<int64_t>(h) * D_REAL;

    const int ld_r0  = tid >> 4;
    const int ld_sl  = (tid >> 3) & 1;
    const int ld_c   = tid & 7;
    const int ld_col = (ld_sl << 6) + (ld_c << 3);
    const bool valid_col = (ld_col < D_REAL); /* 9 valid uint4s: slab0 all 8, slab1 col 0 */

    auto load_64x72 = [&](const __nv_bfloat16* src, int32_t row0, int32_t S_lim, uint32_t dst_base) {
        #pragma unroll
        for (int i = 0; i < 4; ++i) {
            int r = ld_r0 + (i << 4);
            bool valid = valid_col && (row0 + r < S_lim);
            uint32_t sw_c = static_cast<uint32_t>(ld_c ^ (r & 7));
            uint32_t dst = dst_base + static_cast<uint32_t>(ld_sl) * SLAB_B +
                           (static_cast<uint32_t>(r) << 7) + (sw_c << 4);
            sm90_cp_async_16(dst, valid ? (src + static_cast<int64_t>(row0 + r) * row_stride_qkv + ld_col) : src, valid);
        }
    };

    load_64x72(Q_bh, q0,      S_q, s_base);
    load_64x72(Q_bh, q0 + 64, S_q, s_base + TILE_B);
    const int32_t num_kv_tiles = (S_kv + BC - 1) / BC;
    if (num_kv_tiles > 0) {
        load_64x72(K_bh, 0, S_kv, s_base + OFF_K0);
        load_64x72(V_bh, 0, S_kv, s_base + OFF_V0);
    }
    sm90_cp_async_commit();
    sm90_cp_async_wait<0>();
    sm90_fence_proxy_async_shared();
    __syncthreads();

    const uint64_t dq0 = sm90_desc_k128(s_base + static_cast<uint32_t>(wg) * TILE_B);
    const uint64_t dq1 = sm90_desc_k128(s_base + static_cast<uint32_t>(wg) * TILE_B + SLAB_B);
    const float scale_l2 = softmax_scale * LOG2E;

    float m0 = -INFINITY, m1 = -INFINITY;
    float l0 = 0.0f, l1 = 0.0f;
    float accO0[32]; /* cols 0..63 */
    float accO1[4];  /* cols 64..71 */
    #pragma unroll
    for (int i = 0; i < 32; ++i) accO0[i] = 0.0f;
    #pragma unroll
    for (int i = 0; i < 4; ++i) accO1[i] = 0.0f;

    for (int32_t tile = 0; tile < num_kv_tiles; ++tile) {
        const uint32_t sk_cur = s_base + ((tile & 1) ? OFF_K1 : OFF_K0);
        const uint32_t sv_cur = s_base + ((tile & 1) ? OFF_V1 : OFF_V0);
        if (tile + 1 < num_kv_tiles) {
            const int32_t kn = (tile + 1) * BC;
            load_64x72(K_bh, kn, S_kv, s_base + ((tile & 1) ? OFF_K0 : OFF_K1));
            load_64x72(V_bh, kn, S_kv, s_base + ((tile & 1) ? OFF_V0 : OFF_V1));
            sm90_cp_async_commit();
        }

        /* 5 WGMMA m64n64k16 instructions cover d=0..71 exactly! */
        float accS[32];
        const uint64_t dk0 = sm90_desc_k128(sk_cur);
        const uint64_t dk1 = sm90_desc_k128(sk_cur + SLAB_B);
        sm90_wgmma_fence();
        sm90_wgmma_m64n64k16_ss_clear(accS, dq0,     dk0);
        sm90_wgmma_m64n64k16_ss<1>(accS, dq0 + 2, dk0 + 2);
        sm90_wgmma_m64n64k16_ss<1>(accS, dq0 + 4, dk0 + 4);
        sm90_wgmma_m64n64k16_ss<1>(accS, dq0 + 6, dk0 + 6);
        sm90_wgmma_m64n64k16_ss<1>(accS, dq1,     dk1);
        sm90_wgmma_commit();
        sm90_wgmma_wait<0>();

        const int32_t k0 = tile * BC;
        float rm0 = m0, rm1 = m1;
        #pragma unroll
        for (int nt = 0; nt < 8; ++nt) {
            int32_t j0 = k0 + nt * 8 + 2 * t;
            if (j0 >= S_kv)     { accS[4 * nt]     = -INFINITY; accS[4 * nt + 2] = -INFINITY; }
            if (j0 + 1 >= S_kv) { accS[4 * nt + 1] = -INFINITY; accS[4 * nt + 3] = -INFINITY; }
            rm0 = fmaxf(rm0, fmaxf(accS[4 * nt],     accS[4 * nt + 1]));
            rm1 = fmaxf(rm1, fmaxf(accS[4 * nt + 2], accS[4 * nt + 3]));
        }
        rm0 = fmaxf(rm0, __shfl_xor_sync(0xffffffffu, rm0, 1));
        rm0 = fmaxf(rm0, __shfl_xor_sync(0xffffffffu, rm0, 2));
        rm1 = fmaxf(rm1, __shfl_xor_sync(0xffffffffu, rm1, 1));
        rm1 = fmaxf(rm1, __shfl_xor_sync(0xffffffffu, rm1, 2));

        float al0 = (m0 == -INFINITY || rm0 == -INFINITY) ? 0.0f : sm90_exp2f((m0 - rm0) * scale_l2);
        float al1 = (m1 == -INFINITY || rm1 == -INFINITY) ? 0.0f : sm90_exp2f((m1 - rm1) * scale_l2);
        if (tile > 0) {
            #pragma unroll
            for (int dt = 0; dt < 8; ++dt) {
                accO0[4 * dt]     *= al0; accO0[4 * dt + 1] *= al0;
                accO0[4 * dt + 2] *= al1; accO0[4 * dt + 3] *= al1;
            }
            accO1[0] *= al0; accO1[1] *= al0; accO1[2] *= al1; accO1[3] *= al1;
            l0 *= al0; l1 *= al1;
        }
        float ps0 = 0.0f, ps1 = 0.0f;
        uint32_t rP[16];
        #pragma unroll
        for (int kt = 0; kt < 4; ++kt) {
            int n0 = kt * 2, n1 = n0 + 1;
            float p00 = sm90_exp2f((accS[4 * n0]     - rm0) * scale_l2);
            float p01 = sm90_exp2f((accS[4 * n0 + 1] - rm0) * scale_l2);
            float p02 = sm90_exp2f((accS[4 * n0 + 2] - rm1) * scale_l2);
            float p03 = sm90_exp2f((accS[4 * n0 + 3] - rm1) * scale_l2);
            float p10 = sm90_exp2f((accS[4 * n1]     - rm0) * scale_l2);
            float p11 = sm90_exp2f((accS[4 * n1 + 1] - rm0) * scale_l2);
            float p12 = sm90_exp2f((accS[4 * n1 + 2] - rm1) * scale_l2);
            float p13 = sm90_exp2f((accS[4 * n1 + 3] - rm1) * scale_l2);
            ps0 += (p00 + p01) + (p10 + p11);
            ps1 += (p02 + p03) + (p12 + p13);
            rP[kt * 4]     = sm90_pack_bf16x2(p00, p01);
            rP[kt * 4 + 1] = sm90_pack_bf16x2(p02, p03);
            rP[kt * 4 + 2] = sm90_pack_bf16x2(p10, p11);
            rP[kt * 4 + 3] = sm90_pack_bf16x2(p12, p13);
        }
        ps0 += __shfl_xor_sync(0xffffffffu, ps0, 1);
        ps0 += __shfl_xor_sync(0xffffffffu, ps0, 2);
        ps1 += __shfl_xor_sync(0xffffffffu, ps1, 1);
        ps1 += __shfl_xor_sync(0xffffffffu, ps1, 2);
        l0 += ps0; l1 += ps1; m0 = rm0; m1 = rm1;

        /* Exact PV: m64n64k16 (cols 0..63) + m64n8k16 (cols 64..71)! */
        const uint64_t dv0 = sm90_desc_v128(sv_cur, SLAB_B);
        const uint64_t dv1 = sm90_desc_v128(sv_cur + SLAB_B, SLAB_B);
        sm90_wgmma_fence();
        if (tile == 0) {
            sm90_wgmma_m64n64k16_rs_tb1<0>(accO0, rP[0],  rP[1],  rP[2],  rP[3],  dv0);
            sm90_wgmma_m64n8k16_rs_tb1<0> (accO1, rP[0],  rP[1],  rP[2],  rP[3],  dv1);
        } else {
            sm90_wgmma_m64n64k16_rs_tb1<1>(accO0, rP[0],  rP[1],  rP[2],  rP[3],  dv0);
            sm90_wgmma_m64n8k16_rs_tb1<1> (accO1, rP[0],  rP[1],  rP[2],  rP[3],  dv1);
        }
        sm90_wgmma_m64n64k16_rs_tb1<1>(accO0, rP[4],  rP[5],  rP[6],  rP[7],  dv0 + 128);
        sm90_wgmma_m64n8k16_rs_tb1<1> (accO1, rP[4],  rP[5],  rP[6],  rP[7],  dv1 + 128);
        sm90_wgmma_m64n64k16_rs_tb1<1>(accO0, rP[8],  rP[9],  rP[10], rP[11], dv0 + 256);
        sm90_wgmma_m64n8k16_rs_tb1<1> (accO1, rP[8],  rP[9],  rP[10], rP[11], dv1 + 256);
        sm90_wgmma_m64n64k16_rs_tb1<1>(accO0, rP[12], rP[13], rP[14], rP[15], dv0 + 384);
        sm90_wgmma_m64n8k16_rs_tb1<1> (accO1, rP[12], rP[13], rP[14], rP[15], dv1 + 384);
        sm90_wgmma_commit();
        sm90_wgmma_wait<0>();

        if (tile + 1 < num_kv_tiles) {
            sm90_cp_async_wait<0>();
            sm90_fence_proxy_async_shared();
            __syncthreads();
        }
    }

    __nv_bfloat16* O_bh = O + static_cast<int64_t>(b) * S_q * ld_o + static_cast<int64_t>(h) * D_REAL;
    const float inv0 = (l0 > 0.0f) ? (1.0f / l0) : 0.0f;
    const float inv1 = (l1 > 0.0f) ? (1.0f / l1) : 0.0f;
    const int32_t r0 = q0 + wg * 64 + warp * 16 + g;
    const int32_t r1 = r0 + 8;
    #pragma unroll
    for (int dt = 0; dt < 8; ++dt) {
        int c0 = dt * 8 + 2 * t;
        if (r0 < S_q) {
            *reinterpret_cast<uint32_t*>(&O_bh[static_cast<int64_t>(r0) * ld_o + c0]) =
                sm90_pack_bf16x2(accO0[4 * dt] * inv0, accO0[4 * dt + 1] * inv0);
        }
        if (r1 < S_q) {
            *reinterpret_cast<uint32_t*>(&O_bh[static_cast<int64_t>(r1) * ld_o + c0]) =
                sm90_pack_bf16x2(accO0[4 * dt + 2] * inv1, accO0[4 * dt + 3] * inv1);
        }
    }
    int c1 = 64 + 2 * t;
    if (r0 < S_q) {
        *reinterpret_cast<uint32_t*>(&O_bh[static_cast<int64_t>(r0) * ld_o + c1]) =
            sm90_pack_bf16x2(accO1[0] * inv0, accO1[1] * inv0);
    }
    if (r1 < S_q) {
        *reinterpret_cast<uint32_t*>(&O_bh[static_cast<int64_t>(r1) * ld_o + c1]) =
            sm90_pack_bf16x2(accO1[2] * inv1, accO1[3] * inv1);
    }
#else
    (void)Q; (void)K; (void)V; (void)O; (void)B; (void)H; (void)S_q; (void)S_kv;
    (void)row_stride_qkv; (void)ld_o; (void)softmax_scale;
#endif
}

} /* namespace ad */

#endif /* AD_FLASH_ATTN_SM90_CUH */
