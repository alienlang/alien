/*
 * ag_hopper_sm90a.cuh -- Native Hopper (sm_90a) Warp-Specialized FA3 Kernel
 * (Encoder S=1500, Dh=64) with TMA, mbarrier 3-stage KV ring, setmaxnreg
 * (R_prod=40, R_cons=232, R_pool=168: 40 + 2*232 = 504 <= 504, 384*168 = 64512 <= 65536),
 * WGMMA m64n128k16 SS-mode Q@K^T, and shuffle-free 8-K-step RS-mode P@V m64n64k16.
 */
#ifndef AG_HOPPER_SM90A_CUH
#define AG_HOPPER_SM90A_CUH

#include "ag_internal.cuh"

/* Compile-time verification of all 4 Hopper CTA register-pool inequalities */
static constexpr int AG_SM90_R_PROD = 40;
static constexpr int AG_SM90_R_CONS = 232;
static constexpr int AG_SM90_R_POOL = 168;
static_assert(AG_SM90_R_PROD <= AG_SM90_R_POOL, "R_prod <= R_pool");
static_assert(AG_SM90_R_POOL <= AG_SM90_R_CONS, "R_pool <= R_cons");
static_assert(3 * AG_SM90_R_POOL >= AG_SM90_R_PROD + 2 * AG_SM90_R_CONS, "CTA pool balance");
static_assert(384 * AG_SM90_R_POOL <= 65536, "CTA total reg file <= 65536");

static inline bool ag_verify_sm90_reg_pool(int r_prod, int r_cons, int r_pool) {
  return (r_prod <= r_pool) && (r_pool <= r_cons) &&
         (3 * r_pool >= r_prod + 2 * r_cons) && (384 * r_pool <= 65536);
}

#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 900

/* Encode WGMMA SMEM descriptor (SWIZZLE_128B, exact CUTLASS/PTX 9.5 SBO/LBO) */
__device__ __forceinline__ uint64_t ag_gmma_desc(uint32_t smem_addr,
                                                 uint32_t lbo, uint32_t sbo,
                                                 uint32_t swizzle_type) {
  uint64_t d = 0ULL;
  d |= ((uint64_t)((smem_addr & 0x3FFFFu) >> 4));
  d |= ((uint64_t)((lbo >> 4) & 0x3FFFu)) << 16;
  d |= ((uint64_t)((sbo >> 4) & 0x3FFFu)) << 32;
  d |= ((uint64_t)(swizzle_type & 3u)) << 62;
  return d;
}

__device__ __forceinline__ void ag_mbar_init(uint64_t* bar, uint32_t count) {
  uint32_t a = static_cast<uint32_t>(__cvta_generic_to_shared(bar));
  asm volatile("mbarrier.init.shared::cta.b64 [%0], %1;\n" :: "r"(a), "r"(count) : "memory");
}

__device__ __forceinline__ void ag_mbar_arrive_expect_tx(uint64_t* bar, uint32_t tx_bytes) {
  uint32_t a = static_cast<uint32_t>(__cvta_generic_to_shared(bar));
  asm volatile("mbarrier.arrive.expect_tx.shared::cta.b64 _, [%0], %1;\n"
               :: "r"(a), "r"(tx_bytes) : "memory");
}

__device__ __forceinline__ void ag_mbar_arrive(uint64_t* bar) {
  uint32_t a = static_cast<uint32_t>(__cvta_generic_to_shared(bar));
  asm volatile("mbarrier.arrive.shared::cta.b64 _, [%0];\n" :: "r"(a) : "memory");
}

__device__ __forceinline__ void ag_mbar_wait_parity(uint64_t* bar, uint32_t parity) {
  uint32_t a = static_cast<uint32_t>(__cvta_generic_to_shared(bar));
  asm volatile(
      "{\n.reg .pred p;\n"
      "WAIT_LOOP_%=:\n"
      "mbarrier.try_wait.parity.shared::cta.b64 p, [%0], %1;\n"
      "@!p bra WAIT_LOOP_%=;\n}\n" :: "r"(a), "r"(parity) : "memory");
}

__device__ __forceinline__ void ag_tma_load_3d(void* smem_dst, const CUtensorMap* tmap,
                                               uint64_t* bar, int32_t c0, int32_t c1, int32_t c2) {
  uint32_t dst_a = static_cast<uint32_t>(__cvta_generic_to_shared(smem_dst));
  uint32_t bar_a = static_cast<uint32_t>(__cvta_generic_to_shared(bar));
  asm volatile(
      "cp.async.bulk.tensor.3d.shared::cluster.global.mbarrier::complete_tx::bytes"
      " [%0], [%1, {%3, %4, %5}], [%2];\n"
      :: "r"(dst_a), "l"(tmap), "r"(bar_a), "r"(c0), "r"(c1), "r"(c2) : "memory");
}

__device__ __forceinline__ void ag_wgmma_m64n128k16_ss(float d[64], uint64_t desc_a,
                                                       uint64_t desc_b, int scale_d) {
  asm volatile(
      "{\n.reg .pred p;\nsetp.ne.b32 p, %66, 0;\n"
      "wgmma.mma_async.sync.aligned.m64n128k16.f32.f16.f16 "
      "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
      "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31,"
      "%32,%33,%34,%35,%36,%37,%38,%39,%40,%41,%42,%43,%44,%45,%46,%47,"
      "%48,%49,%50,%51,%52,%53,%54,%55,%56,%57,%58,%59,%60,%61,%62,%63},"
      "%64, %65, p, 1, 1, 0, 0;\n}\n"
      : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
        "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
        "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
        "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31]),
        "+f"(d[32]),"+f"(d[33]),"+f"(d[34]),"+f"(d[35]),"+f"(d[36]),"+f"(d[37]),"+f"(d[38]),"+f"(d[39]),
        "+f"(d[40]),"+f"(d[41]),"+f"(d[42]),"+f"(d[43]),"+f"(d[44]),"+f"(d[45]),"+f"(d[46]),"+f"(d[47]),
        "+f"(d[48]),"+f"(d[49]),"+f"(d[50]),"+f"(d[51]),"+f"(d[52]),"+f"(d[53]),"+f"(d[54]),"+f"(d[55]),
        "+f"(d[56]),"+f"(d[57]),"+f"(d[58]),"+f"(d[59]),"+f"(d[60]),"+f"(d[61]),"+f"(d[62]),"+f"(d[63])
      : "l"(desc_a), "l"(desc_b), "r"(scale_d));
}

__device__ __forceinline__ void ag_wgmma_m64n64k16_rs_tb1(float d[32], uint32_t a0, uint32_t a1,
                                                          uint32_t a2, uint32_t a3,
                                                          uint64_t desc_b, int scale_d) {
  asm volatile(
      "{\n.reg .pred p;\nsetp.ne.b32 p, %37, 0;\n"
      "wgmma.mma_async.sync.aligned.m64n64k16.f32.f16.f16 "
      "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
      "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31},"
      "{%32,%33,%34,%35}, %36, p, 1, 1, 1;\n}\n"
      : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
        "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
        "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
        "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31])
      : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "l"(desc_b), "r"(scale_d));
}

#endif /* __CUDA_ARCH__ >= 900 */

__device__ __forceinline__ uint32_t ag_pack_f2_h2(float a, float b) {
  half2 h = __halves2half2(__float2half_rn(a), __float2half_rn(b));
  return *reinterpret_cast<const uint32_t*>(&h);
}

/*
 * Native Hopper sm_90a Persistent Warp-Specialized FA3 Kernel (Encoder S = 1500, Dh = 64):
 * - 384 threads (3 warpgroups): WG 0 = TMA producer (40 regs), WG 1 & WG 2 = WGMMA consumers (232 regs).
 * - Br = 128 (64 rows per consumer WG), Bc = 128, 3-stage KV ring (114,688 B SMEM).
 * - Shuffle-free RS-mode P@V packing: K-step ks=0..7 packs S_reg[8*ks + {0,1,2,3,4,5,6,7}] -> rA[0..3]!
 */
__global__ __launch_bounds__(384, 1) void ag_fa3_sm90a_encoder_kernel(
    const __grid_constant__ CUtensorMap tmap_q,
    const __grid_constant__ CUtensorMap tmap_k,
    const __grid_constant__ CUtensorMap tmap_v,
    half* __restrict__ out_transposed, /* [B, 1500, 1280] */
    int32_t* __restrict__ item_fault,
    int32_t B, int32_t total_work_items) {
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 900
  extern __shared__ __align__(128) uint8_t smem_buf[];
  /* SMEM: Q[128,64] (16384 B) + K[3][128,64] (49152 B) + V[3][128,64] (49152 B) + bars (64 B) */
  half* sQ = reinterpret_cast<half*>(smem_buf);
  half* sK = sQ + 128 * 64;
  half* sV = sK + 3 * 128 * 64;
  uint64_t* bars = reinterpret_cast<uint64_t*>(sV + 3 * 128 * 64);
  uint64_t* q_full = &bars[0];
  uint64_t* q_empty = &bars[1];
  uint64_t* full_bar = &bars[2];  /* [0..2] */
  uint64_t* empty_bar = &bars[5]; /* [0..2] */

  const int tid = threadIdx.x;
  const int wg = tid >> 7;        /* 0 = producer, 1..2 = consumers */
  const int ltid = tid & 127;
  const int warp_in_wg = ltid >> 5;
  const int lane = ltid & 31;

  if (tid == 0) {
    ag_mbar_init(q_full, 1u);
    ag_mbar_init(q_empty, 256u);
    for (int s = 0; s < 3; ++s) {
      ag_mbar_init(&full_bar[s], 1u);
      ag_mbar_init(&empty_bar[s], 256u);
    }
    asm volatile("fence.proxy.async.shared::cta;\n" ::: "memory");
  }
  __syncthreads();

  /* Monotonic parities packed into scalar bitmasks -> 0 bytes local stack frame */
  uint32_t ring_idx = 0u, q_full_p = 0u, q_empty_p = 0u;
  uint32_t full_p = 0u, empty_p = 0u;

  if (wg == 0) {
    asm volatile("setmaxnreg.dec.sync.aligned.u32 40;\n");
    if (warp_in_wg == 0) {
      uint32_t elect = 0u;
      asm volatile("{ .reg .pred p; elect.sync _|p, 0xffffffff; selp.b32 %0, 1, 0, p; }\n" : "=r"(elect));
      if (elect) {
        int local_w = 0;
        for (int w = blockIdx.x; w < total_work_items; w += gridDim.x, ++local_w) {
          int q_tile = w % 12; /* ceil(1500 / 128) = 12 */
          int bh = w / 12;
          if (local_w > 0) { ag_mbar_wait_parity(q_empty, q_empty_p); q_empty_p ^= 1u; }
          ag_mbar_arrive_expect_tx(q_full, 16384u);
          ag_tma_load_3d(sQ, &tmap_q, q_full, 0, q_tile * 128, bh);
          for (int t = 0; t < 12; ++t) {
            uint32_t s = ring_idx % 3u;
            if (ring_idx >= 3u) {
              ag_mbar_wait_parity(&empty_bar[s], (empty_p >> s) & 1u);
              empty_p ^= (1u << s);
            }
            ag_mbar_arrive_expect_tx(&full_bar[s], 32768u);
            ag_tma_load_3d(sK + s * 128 * 64, &tmap_k, &full_bar[s], 0, t * 128, bh);
            ag_tma_load_3d(sV + s * 128 * 64, &tmap_v, &full_bar[s], 0, t * 128, bh);
            ring_idx++;
          }
        }
      }
    }
  } else {
    asm volatile("setmaxnreg.inc.sync.aligned.u32 232;\n");
    const int cwg = wg - 1; /* 0 or 1: owns rows [cwg*64 .. cwg*64+63] */
    const uint32_t q_smem_a = static_cast<uint32_t>(__cvta_generic_to_shared(sQ + cwg * 64 * 64));
    for (int w = blockIdx.x; w < total_work_items; w += gridDim.x) {
      const int q_tile = w % 12;
      const int bh = w / 12;
      const int head = bh % 20;
      const int b = bh / 20;
      const int q_row_base = q_tile * 128 + cwg * 64;

      ag_mbar_wait_parity(q_full, q_full_p); q_full_p ^= 1u;

      float O[32];
      #pragma unroll
      for (int i = 0; i < 32; ++i) O[i] = 0.0f;
      float m_r[2] = {-1.0e30f, -1.0e30f};
      float l_r[2] = {0.0f, 0.0f};
      int row_bad[2] = {0, 0};

      for (int t = 0; t < 12; ++t) {
        uint32_t s = ring_idx % 3u;
        ag_mbar_wait_parity(&full_bar[s], (full_p >> s) & 1u);
        full_p ^= (1u << s);

        /* 1. Q@K^T (m64n128k16 SS-mode, 4 K-steps k=0,16,32,48) */
        float S[64];
        #pragma unroll
        for (int i = 0; i < 64; ++i) S[i] = 0.0f;
        const uint32_t k_smem_a = static_cast<uint32_t>(__cvta_generic_to_shared(sK + s * 128 * 64));
        asm volatile("wgmma.fence.sync.aligned;\n" ::: "memory");
        #pragma unroll
        for (int ks = 0; ks < 4; ++ks) {
          uint64_t da = ag_gmma_desc(q_smem_a + ks * 32u, 128u, 1024u, 1u);
          uint64_t db = ag_gmma_desc(k_smem_a + ks * 32u, 128u, 1024u, 1u);
          ag_wgmma_m64n128k16_ss(S, da, db, ks == 0 ? 0 : 1);
        }
        asm volatile("wgmma.commit_group.sync.aligned;\nwgmma.wait_group.sync.aligned 0;\n" ::: "memory");

        /* 2. Online softmax + rescale O over 2 rows per thread (NaN-preserving) */
        const int col_base = t * 128;
        float rmax[2] = {-1.0e30f, -1.0e30f};
        #pragma unroll
        for (int c8 = 0; c8 < 16; ++c8) {
          int c_lo = col_base + c8 * 8 + (lane & 3) * 2;
          float s00 = (c_lo + 0 < 1500) ? S[c8 * 4 + 0] * 0.125f : -1.0e30f;
          float s01 = (c_lo + 1 < 1500) ? S[c8 * 4 + 1] * 0.125f : -1.0e30f;
          float s10 = (c_lo + 0 < 1500) ? S[c8 * 4 + 2] * 0.125f : -1.0e30f;
          float s11 = (c_lo + 1 < 1500) ? S[c8 * 4 + 3] * 0.125f : -1.0e30f;
          if ((c_lo + 0 < 1500 && !isfinite(s00)) || (c_lo + 1 < 1500 && !isfinite(s01))) row_bad[0] = 1;
          if ((c_lo + 0 < 1500 && !isfinite(s10)) || (c_lo + 1 < 1500 && !isfinite(s11))) row_bad[1] = 1;
          S[c8 * 4 + 0] = s00; S[c8 * 4 + 1] = s01;
          S[c8 * 4 + 2] = s10; S[c8 * 4 + 3] = s11;
          rmax[0] = fmaxf(rmax[0], fmaxf(s00, s01));
          rmax[1] = fmaxf(rmax[1], fmaxf(s10, s11));
        }
        #pragma unroll
        for (int r2 = 0; r2 < 2; ++r2) {
          row_bad[r2] |= __shfl_xor_sync(0xffffffffu, row_bad[r2], 1);
          row_bad[r2] |= __shfl_xor_sync(0xffffffffu, row_bad[r2], 2);
          rmax[r2] = fmaxf(rmax[r2], __shfl_xor_sync(0xffffffffu, rmax[r2], 1));
          rmax[r2] = fmaxf(rmax[r2], __shfl_xor_sync(0xffffffffu, rmax[r2], 2));
          float mn = fmaxf(m_r[r2], rmax[r2]);
          float al = (m_r[r2] > -1.0e29f) ? expf(m_r[r2] - mn) : 0.0f;
          m_r[r2] = mn;
          l_r[r2] *= al;
          #pragma unroll
          for (int j = 0; j < 8; ++j) { O[j * 4 + r2 * 2 + 0] *= al; O[j * 4 + r2 * 2 + 1] *= al; }
        }
        float l_tile[2] = {0.0f, 0.0f};
        #pragma unroll
        for (int c8 = 0; c8 < 16; ++c8) {
          float p00 = (S[c8 * 4 + 0] > -1.0e29f) ? expf(S[c8 * 4 + 0] - m_r[0]) : 0.0f;
          float p01 = (S[c8 * 4 + 1] > -1.0e29f) ? expf(S[c8 * 4 + 1] - m_r[0]) : 0.0f;
          float p10 = (S[c8 * 4 + 2] > -1.0e29f) ? expf(S[c8 * 4 + 2] - m_r[1]) : 0.0f;
          float p11 = (S[c8 * 4 + 3] > -1.0e29f) ? expf(S[c8 * 4 + 3] - m_r[1]) : 0.0f;
          S[c8 * 4 + 0] = p00; S[c8 * 4 + 1] = p01; S[c8 * 4 + 2] = p10; S[c8 * 4 + 3] = p11;
          l_tile[0] += p00 + p01; l_tile[1] += p10 + p11;
        }
        #pragma unroll
        for (int r2 = 0; r2 < 2; ++r2) {
          l_tile[r2] += __shfl_xor_sync(0xffffffffu, l_tile[r2], 1);
          l_tile[r2] += __shfl_xor_sync(0xffffffffu, l_tile[r2], 2);
          l_r[r2] += l_tile[r2];
        }

        /* 3. Shuffle-free 8-K-step RS-mode P@V: pack ALL rA BEFORE wgmma.fence so
         *    every operand register stays written-before-fence and unmodified until wait_group 0 */
        uint32_t rA[8][4];
        #pragma unroll
        for (int ks = 0; ks < 8; ++ks) {
          rA[ks][0] = ag_pack_f2_h2(S[ks * 8 + 0], S[ks * 8 + 1]);
          rA[ks][1] = ag_pack_f2_h2(S[ks * 8 + 2], S[ks * 8 + 3]);
          rA[ks][2] = ag_pack_f2_h2(S[ks * 8 + 4], S[ks * 8 + 5]);
          rA[ks][3] = ag_pack_f2_h2(S[ks * 8 + 6], S[ks * 8 + 7]);
        }
        const uint32_t v_smem_a = static_cast<uint32_t>(__cvta_generic_to_shared(sV + s * 128 * 64));
        asm volatile("wgmma.fence.sync.aligned;\n" ::: "memory");
        #pragma unroll
        for (int ks = 0; ks < 8; ++ks) {
          uint64_t db = ag_gmma_desc(v_smem_a + ks * 2048u, 128u, 1024u, 1u);
          ag_wgmma_m64n64k16_rs_tb1(O, rA[ks][0], rA[ks][1], rA[ks][2], rA[ks][3], db, 1);
        }
        asm volatile("wgmma.commit_group.sync.aligned;\nwgmma.wait_group.sync.aligned 0;\n" ::: "memory");
        ag_mbar_arrive(&empty_bar[s]);
        ring_idx++;
      }
      ag_mbar_arrive(q_empty);

      /* Epilogue: O /= l + predicated store to [B, 1500, 1280] */
      const int row0 = q_row_base + warp_in_wg * 16 + (lane >> 2);
      const int row1 = row0 + 8;
      const bool bad0 = (row_bad[0] != 0) || !isfinite(m_r[0]) || !isfinite(l_r[0]) || !(l_r[0] > 0.0f);
      const bool bad1 = (row_bad[1] != 0) || !isfinite(m_r[1]) || !isfinite(l_r[1]) || !(l_r[1] > 0.0f);
      const float il0 = bad0 ? 0.0f : (1.0f / l_r[0]);
      const float il1 = bad1 ? 0.0f : (1.0f / l_r[1]);
      if ((row0 < 1500 && bad0) || (row1 < 1500 && bad1)) atomicExch(&item_fault[b], 1);
      #pragma unroll
      for (int j = 0; j < 8; ++j) {
        int col = j * 8 + (lane & 3) * 2;
        if (row0 < 1500) {
          half h0 = bad0 ? __float2half_rn(0.0f) : __float2half_rn(O[j * 4 + 0] * il0);
          half h1 = bad0 ? __float2half_rn(0.0f) : __float2half_rn(O[j * 4 + 1] * il0);
          if (ag_h_nonfin(h0) || ag_h_nonfin(h1)) { atomicExch(&item_fault[b], 1); h0 = h1 = __float2half_rn(0.0f); }
          out_transposed[((int64_t)b * 1500LL + row0) * 1280LL + head * 64 + col + 0] = h0;
          out_transposed[((int64_t)b * 1500LL + row0) * 1280LL + head * 64 + col + 1] = h1;
        }
        if (row1 < 1500) {
          half h2 = bad1 ? __float2half_rn(0.0f) : __float2half_rn(O[j * 4 + 2] * il1);
          half h3 = bad1 ? __float2half_rn(0.0f) : __float2half_rn(O[j * 4 + 3] * il1);
          if (ag_h_nonfin(h2) || ag_h_nonfin(h3)) { atomicExch(&item_fault[b], 1); h2 = h3 = __float2half_rn(0.0f); }
          out_transposed[((int64_t)b * 1500LL + row1) * 1280LL + head * 64 + col + 0] = h2;
          out_transposed[((int64_t)b * 1500LL + row1) * 1280LL + head * 64 + col + 1] = h3;
        }
      }
    }
  }
#endif
}

#endif /* AG_HOPPER_SM90A_CUH */
