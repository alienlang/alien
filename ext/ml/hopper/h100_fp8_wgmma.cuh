/* Alien-ML Hopper sm_90a Persistent Warp-Specialized 3-Warpgroup FP8 WGMMA + 2D TMA GEMM (<= 350 lines).
 * 384 threads = 1 TMA Producer WG (setmaxnreg.dec 40) + 2 WGMMA Consumer WGs (setmaxnreg.inc 232).
 * Tile: BM=128, BN=256, BK=128, STAGES=4 (192 KB SMEM inside H100's 228 KB SMEM!),
 * dual-interleaved wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 + wait<1> pipelining + CS epilogue!
 */
#ifndef ALIEN_ML_H100_FP8_WGMMA_CUH
#define ALIEN_ML_H100_FP8_WGMMA_CUH

#include "h100_tma_common.cuh"

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
__device__ __forceinline__ void h100_setmaxnreg_dec_40() {
    asm volatile("setmaxnreg.dec.sync.aligned.u32 40;\n" ::: "memory");
}
__device__ __forceinline__ void h100_setmaxnreg_inc_232() {
    asm volatile("setmaxnreg.inc.sync.aligned.u32 232;\n" ::: "memory");
}

template <int SCALE_D>
__device__ __forceinline__ void h100_wgmma_m64n128k32_fp8_t(float d[64], uint64_t da, uint64_t db) {
    if constexpr (SCALE_D == 1) {
        asm volatile(
            "wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 "
            "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
            "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31,"
            "%32,%33,%34,%35,%36,%37,%38,%39,%40,%41,%42,%43,%44,%45,%46,%47,"
            "%48,%49,%50,%51,%52,%53,%54,%55,%56,%57,%58,%59,%60,%61,%62,%63}, "
            "%64, %65, 1, 1, 1;\n"
            : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
              "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
              "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
              "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31]),
              "+f"(d[32]),"+f"(d[33]),"+f"(d[34]),"+f"(d[35]),"+f"(d[36]),"+f"(d[37]),"+f"(d[38]),"+f"(d[39]),
              "+f"(d[40]),"+f"(d[41]),"+f"(d[42]),"+f"(d[43]),"+f"(d[44]),"+f"(d[45]),"+f"(d[46]),"+f"(d[47]),
              "+f"(d[48]),"+f"(d[49]),"+f"(d[50]),"+f"(d[51]),"+f"(d[52]),"+f"(d[53]),"+f"(d[54]),"+f"(d[55]),
              "+f"(d[56]),"+f"(d[57]),"+f"(d[58]),"+f"(d[59]),"+f"(d[60]),"+f"(d[61]),"+f"(d[62]),"+f"(d[63])
            : "l"(da), "l"(db));
    } else {
        asm volatile(
            "wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 "
            "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
            "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31,"
            "%32,%33,%34,%35,%36,%37,%38,%39,%40,%41,%42,%43,%44,%45,%46,%47,"
            "%48,%49,%50,%51,%52,%53,%54,%55,%56,%57,%58,%59,%60,%61,%62,%63}, "
            "%64, %65, 0, 1, 1;\n"
            : "=f"(d[0]),"=f"(d[1]),"=f"(d[2]),"=f"(d[3]),"=f"(d[4]),"=f"(d[5]),"=f"(d[6]),"=f"(d[7]),
              "=f"(d[8]),"=f"(d[9]),"=f"(d[10]),"=f"(d[11]),"=f"(d[12]),"=f"(d[13]),"=f"(d[14]),"=f"(d[15]),
              "=f"(d[16]),"=f"(d[17]),"=f"(d[18]),"=f"(d[19]),"=f"(d[20]),"=f"(d[21]),"=f"(d[22]),"=f"(d[23]),
              "=f"(d[24]),"=f"(d[25]),"=f"(d[26]),"=f"(d[27]),"=f"(d[28]),"=f"(d[29]),"=f"(d[30]),"=f"(d[31]),
              "=f"(d[32]),"=f"(d[33]),"=f"(d[34]),"=f"(d[35]),"=f"(d[36]),"=f"(d[37]),"=f"(d[38]),"=f"(d[39]),
              "=f"(d[40]),"=f"(d[41]),"=f"(d[42]),"=f"(d[43]),"=f"(d[44]),"=f"(d[45]),"=f"(d[46]),"=f"(d[47]),
              "=f"(d[48]),"=f"(d[49]),"=f"(d[50]),"=f"(d[51]),"=f"(d[52]),"=f"(d[53]),"=f"(d[54]),"=f"(d[55]),
              "=f"(d[56]),"=f"(d[57]),"=f"(d[58]),"=f"(d[59]),"=f"(d[60]),"=f"(d[61]),"=f"(d[62]),"=f"(d[63])
            : "l"(da), "l"(db));
    }
}
#endif

__device__ __forceinline__ bool h100_wgmma_producer_needs_wait(int &issued, int stages) {
    if (issued >= stages) return true;
    ++issued;
    return false;
}

__device__ __forceinline__ void h100_swizzle_tile(int64_t linear, int num_m, int num_n, int &bm, int &bn) {
    constexpr int64_t GRP_M = 8;
    int64_t cta_per_grp = GRP_M * (int64_t)num_n;
    int64_t grp_id = linear / cta_per_grp;
    int64_t first_m = grp_id * GRP_M;
    int64_t gm_sz = ((int64_t)num_m - first_m < GRP_M) ? ((int64_t)num_m - first_m) : GRP_M;
    int64_t in_grp = linear - grp_id * cta_per_grp;
    bm = (int)(first_m + (in_grp % gm_sz));
    bn = (int)(in_grp / gm_sz);
}

__global__ void __launch_bounds__(384, 1)
k_h100_fp8_wgmma_gemm(const __grid_constant__ CUtensorMap tmap_A,
                      const __grid_constant__ CUtensorMap tmap_B,
                      __nv_bfloat16 *__restrict__ C,
                      const float *__restrict__ scale_a,
                      const float *__restrict__ scale_b,
                      int M, int N, int K) {
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
    constexpr int BM = 128, BN = 256, BK = 128, STAGES = 4;
    constexpr int A_TILE = BM * BK;
    constexpr int B_HALF = 128 * BK;
    constexpr int B_TILE = BN * BK;

    int num_m = M / BM, num_n = N / BN;
    int64_t total_tiles = (int64_t)num_m * (int64_t)num_n;
    int num_k = K / BK;
    if (num_m <= 0 || num_n <= 0 || num_k <= 0) return;

    extern __shared__ __align__(1024) uint8_t smem_raw[];
    uint8_t *smA = smem_raw;
    uint8_t *smB = smem_raw + STAGES * A_TILE;
    uint64_t *full_bar  = reinterpret_cast<uint64_t *>(smB + STAGES * B_TILE);
    uint64_t *empty_bar = full_bar + STAGES;

    int tid = threadIdx.x;
    int wg = tid >> 7;
    int wg_tid = tid & 127;

    if (tid == 0) {
        #pragma unroll
        for (int s = 0; s < STAGES; ++s) {
            h100_mbar_init(&full_bar[s], 1u);
            h100_mbar_init(&empty_bar[s], 2u);
        }
        h100_fence_mbar_init();
        h100_fence_proxy_async();
    }
    __syncthreads();

    if (wg == 2) {
        h100_setmaxnreg_dec_40();
        if (wg_tid == 0) {
            int stage = 0;
            uint32_t empty_parity = 0u;
            int total_issued = 0;
            for (int64_t tile_id = blockIdx.x; tile_id < total_tiles; tile_id += gridDim.x) {
                int bm, bn;
                h100_swizzle_tile(tile_id, num_m, num_n, bm, bn);
                for (int kt = 0; kt < num_k; ++kt) {
                    if (h100_wgmma_producer_needs_wait(total_issued, STAGES)) {
                        h100_mbar_wait(&empty_bar[stage], (empty_parity >> stage) & 1u);
                        empty_parity ^= (1u << stage);
                    }
                    h100_mbar_arrive_expect_tx(&full_bar[stage], A_TILE + B_TILE);
                    h100_tma_load_2d(&tmap_A, smA + stage * A_TILE, &full_bar[stage], kt * BK, bm * BM);
                    h100_tma_load_2d(&tmap_B, smB + stage * B_TILE, &full_bar[stage], kt * BK, bn * BN);
                    h100_tma_load_2d(&tmap_B, smB + stage * B_TILE + B_HALF, &full_bar[stage], kt * BK, bn * BN + 128);
                    stage = (stage + 1) & (STAGES - 1);
                }
            }
        }
    } else {
        h100_setmaxnreg_inc_232();
        float sa = *scale_a;
        float sb = *scale_b;
        float sc = sa * sb;
        double sc_d = (double)sa * (double)sb;
        /* Use FP64 product when sa*sb overflows, underflows, or enters subnormal range (< FLT_MIN). */
        bool use_f64 = (!isfinite(sc) && isfinite(sa) && isfinite(sb)) ||
                       (fabsf(sc) < 1.17549435e-38f && sa != 0.0f && sb != 0.0f);
        auto apply_sc = [sc, sc_d, use_f64](float v) -> float {
            return use_f64 ? (float)((double)v * sc_d) : (v * sc);
        };
        int warp = wg_tid >> 5, lane = wg_tid & 31;
        int stage = 0;
        uint32_t full_parity = 0u;

        for (int64_t tile_id = blockIdx.x; tile_id < total_tiles; tile_id += gridDim.x) {
            int bm, bn;
            h100_swizzle_tile(tile_id, num_m, num_n, bm, bn);
            float acc0[64], acc1[64];

            h100_mbar_wait(&full_bar[stage], (full_parity >> stage) & 1u);
            full_parity ^= (1u << stage);
            uint8_t *a_base  = smA + stage * A_TILE + wg * 64 * BK;
            uint8_t *b0_base = smB + stage * B_TILE;
            uint8_t *b1_base = b0_base + B_HALF;
            h100_wgmma_fence();
            h100_wgmma_m64n128k32_fp8_t<0>(acc0, h100_wgmma_desc_sw128(a_base, 1024ULL), h100_wgmma_desc_sw128(b0_base, 1024ULL));
            h100_wgmma_m64n128k32_fp8_t<0>(acc1, h100_wgmma_desc_sw128(a_base, 1024ULL), h100_wgmma_desc_sw128(b1_base, 1024ULL));
            #pragma unroll
            for (int kk = 1; kk < 4; ++kk) {
                uint64_t da = h100_wgmma_desc_sw128(a_base + kk * 32, 1024ULL);
                h100_wgmma_m64n128k32_fp8_t<1>(acc0, da, h100_wgmma_desc_sw128(b0_base + kk * 32, 1024ULL));
                h100_wgmma_m64n128k32_fp8_t<1>(acc1, da, h100_wgmma_desc_sw128(b1_base + kk * 32, 1024ULL));
            }
            h100_wgmma_commit();
            int prev_stage = stage;
            stage = (stage + 1) & (STAGES - 1);

            for (int kt = 1; kt < num_k; ++kt) {
                h100_mbar_wait(&full_bar[stage], (full_parity >> stage) & 1u);
                full_parity ^= (1u << stage);
                uint8_t *ab  = smA + stage * A_TILE + wg * 64 * BK;
                uint8_t *b0b = smB + stage * B_TILE;
                uint8_t *b1b = b0b + B_HALF;
                h100_wgmma_fence();
                #pragma unroll
                for (int kk = 0; kk < 4; ++kk) {
                    uint64_t da = h100_wgmma_desc_sw128(ab + kk * 32, 1024ULL);
                    h100_wgmma_m64n128k32_fp8_t<1>(acc0, da, h100_wgmma_desc_sw128(b0b + kk * 32, 1024ULL));
                    h100_wgmma_m64n128k32_fp8_t<1>(acc1, da, h100_wgmma_desc_sw128(b1b + kk * 32, 1024ULL));
                }
                h100_wgmma_commit();
                h100_wgmma_wait<1>();
                if (wg_tid == 0) h100_mbar_arrive(&empty_bar[prev_stage]);
                prev_stage = stage;
                stage = (stage + 1) & (STAGES - 1);
            }
            h100_wgmma_wait<0>();
            if (wg_tid == 0) h100_mbar_arrive(&empty_bar[prev_stage]);

            int r0 = bm * BM + wg * 64 + warp * 16 + (lane >> 2);
            int c0 = bn * BN + (lane & 3) * 2;
            #pragma unroll
            for (int ni = 0; ni < 16; ++ni) {
                int col0 = c0 + ni * 8;
                int col1 = col0 + 128;
                __nv_bfloat162 v0 = __floats2bfloat162_rn(apply_sc(acc0[4*ni + 0]), apply_sc(acc0[4*ni + 1]));
                __nv_bfloat162 v1 = __floats2bfloat162_rn(apply_sc(acc0[4*ni + 2]), apply_sc(acc0[4*ni + 3]));
                __nv_bfloat162 u0 = __floats2bfloat162_rn(apply_sc(acc1[4*ni + 0]), apply_sc(acc1[4*ni + 1]));
                __nv_bfloat162 u1 = __floats2bfloat162_rn(apply_sc(acc1[4*ni + 2]), apply_sc(acc1[4*ni + 3]));
                asm volatile("st.global.cs.u32 [%0], %1;" :: "l"(C + (int64_t)r0 * N + col0), "r"(*reinterpret_cast<uint32_t*>(&v0)) : "memory");
                asm volatile("st.global.cs.u32 [%0], %1;" :: "l"(C + (int64_t)(r0 + 8) * N + col0), "r"(*reinterpret_cast<uint32_t*>(&v1)) : "memory");
                asm volatile("st.global.cs.u32 [%0], %1;" :: "l"(C + (int64_t)r0 * N + col1), "r"(*reinterpret_cast<uint32_t*>(&u0)) : "memory");
                asm volatile("st.global.cs.u32 [%0], %1;" :: "l"(C + (int64_t)(r0 + 8) * N + col1), "r"(*reinterpret_cast<uint32_t*>(&u1)) : "memory");
            }
        }
    }
#else
    (void)tmap_A; (void)tmap_B; (void)C; (void)scale_a; (void)scale_b; (void)M; (void)N; (void)K;
    __trap();
#endif
}

#endif /* ALIEN_ML_H100_FP8_WGMMA_CUH */
