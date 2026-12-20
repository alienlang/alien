/*
 * ag_fa2_sm80.cuh -- Ampere (sm_80) FlashAttention-2 Kernels (Dh = 64, scale = 0.125f).
 * Uses WMMA FP16->FP32 Tensor Cores (m16n16k16), double-buffered cp.async.cg SMEM,
 * FP32 online softmax, zero SxS HBM writes, and exact causal/boundary masking.
 * Covers: (1) Encoder Bidirectional (S=1500), (2) Decoder Prefill Causal Self-Attn
 * (+ direct KV scatter into A_kv_self lane b*beam+0), (3) Decoder Prefill Cross-Attn.
 */
#ifndef AG_FA2_SM80_CUH
#define AG_FA2_SM80_CUH

#include "ag_internal.cuh"
#include <mma.h>

__device__ __forceinline__ void ag_cp_async16(void* smem_dst, const void* gmem_src, bool pred) {
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 800
  uint32_t saddr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_dst));
  if (pred) {
    asm volatile("cp.async.cg.shared.global [%0], [%1], 16;\n" :: "r"(saddr), "l"(gmem_src));
  } else {
    uint4 z = {0u, 0u, 0u, 0u};
    *reinterpret_cast<uint4*>(smem_dst) = z;
  }
#else
  if (pred) *reinterpret_cast<uint4*>(smem_dst) = *reinterpret_cast<const uint4*>(gmem_src);
  else { uint4 z = {0u, 0u, 0u, 0u}; *reinterpret_cast<uint4*>(smem_dst) = z; }
#endif
}

__device__ __forceinline__ void ag_cp_async_commit() {
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 800
  asm volatile("cp.async.commit_group;\n" ::: "memory");
#endif
}

template <int N>
__device__ __forceinline__ void ag_cp_async_wait() {
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 800
  asm volatile("cp.async.wait_group %0;\n" :: "n"(N) : "memory");
#endif
}

/*
 * Unified Ampere FA2 Tensor-Core Kernel (Br = 64, Bc = 64, Dh = 64, 4 warps = 128 threads):
 * - Q layout: [B, 20, Sq, 64]
 * - K/V layout: [B, 20, Skv, 64] (or strided by kv_batch_stride / kv_head_stride for Cross-KV!)
 * - Out layout: [B, Sq, 1280] (directly transposed to [B, Sq, 20*64] saving a transpose kernel!)
 */
template <bool CAUSAL>
__global__ __launch_bounds__(128, 2) void ag_fa2_sm80_kernel(
    const half* __restrict__ Q,
    const half* __restrict__ K,
    const half* __restrict__ V,
    half* __restrict__ O_transposed, /* [B, Sq_stride, 1280] */
    int32_t* __restrict__ item_fault,
    int32_t B, int32_t Sq, int32_t Sq_real, int32_t Skv, int32_t Skv_real,
    int64_t kv_batch_stride, int64_t kv_head_stride) {
  using namespace nvcuda::wmma;
  const int tile_q = blockIdx.x;
  const int head = blockIdx.y;
  const int b = blockIdx.z;
  const int tid = threadIdx.x;
  const int warp = tid >> 5;
  const int lane = tid & 31;
  const int q_base = tile_q * 64;
  if (q_base >= Sq) return;

  /* SMEM layout (all 16B aligned, padded stride 72 to avoid bank conflicts):
   * sQ[64][72] (9,216 B) + sK[2][64][72] (18,432 B) + sV[2][64][72] (18,432 B)
   * + sS[64][64] float (16,384 B) + sP[64][72] half (9,216 B) + sO[64][64] float (16,384 B)
   * Total dynamic SMEM = 88,064 B (~86 KiB, fits easily inside 164 KiB A100 / 228 KiB H100!)
   */
  extern __shared__ uint8_t smem_raw[];
  half* sQ = reinterpret_cast<half*>(smem_raw);
  half* sK0 = sQ + 64 * 72;
  half* sK1 = sK0 + 64 * 72;
  half* sV0 = sK1 + 64 * 72;
  half* sV1 = sV0 + 64 * 72;
  float* sS = reinterpret_cast<float*>(sV1 + 64 * 72);
  half* sP = reinterpret_cast<half*>(sS + 64 * 64);
  float* sO = reinterpret_cast<float*>(sP + 64 * 72);

  const half* q_ptr = Q + ((int64_t)b * 20LL + head) * Sq * 64LL;
  const half* k_ptr = K + (int64_t)b * kv_batch_stride + (int64_t)head * kv_head_stride;
  const half* v_ptr = V + (int64_t)b * kv_batch_stride + (int64_t)head * kv_head_stride;

  /* Load Q tile [64, 64] asynchronously (128 threads x 4 uint4 = 512 uint4 = 64*64 half) */
  for (int i = tid; i < 64 * 8; i += 128) {
    int r = i >> 3;
    int c8 = (i & 7) << 3;
    ag_cp_async16(&sQ[r * 72 + c8], &q_ptr[(int64_t)(q_base + r) * 64LL + c8], (q_base + r) < Sq);
  }
  ag_cp_async_commit();

  /* Zero O accumulator and init per-row softmax state (16 rows per warp) */
  for (int i = tid; i < 64 * 64; i += 128) sO[i] = 0.0f;
  __shared__ float s_m[64];
  __shared__ float s_l[64];
  if (tid < 64) { s_m[tid] = -1.0e30f; s_l[tid] = 0.0f; }

  const int max_kv_tiles = CAUSAL ? ((min(q_base + 64, Skv_real) + 63) / 64) : ((Skv_real + 63) / 64);

  auto load_kv_stage = [&](int tile_k, int st) {
    half* sk = (st == 0) ? sK0 : sK1;
    half* sv = (st == 0) ? sV0 : sV1;
    int k_base = tile_k * 64;
    for (int i = tid; i < 64 * 8; i += 128) {
      int r = i >> 3;
      int c8 = (i & 7) << 3;
      bool p = (k_base + r) < Skv_real;
      ag_cp_async16(&sk[r * 72 + c8], &k_ptr[(int64_t)(k_base + r) * 64LL + c8], p);
      ag_cp_async16(&sv[r * 72 + c8], &v_ptr[(int64_t)(k_base + r) * 64LL + c8], p);
    }
    ag_cp_async_commit();
  };

  if (max_kv_tiles > 0) load_kv_stage(0, 0);
  ag_cp_async_wait<0>();
  __syncthreads();

  /* Main KV loop: each warp owns 16 rows [warp*16 .. warp*16+15] */
  const int w_row = warp * 16;
  for (int tk = 0; tk < max_kv_tiles; ++tk) {
    const int cur_st = tk & 1;
    if (tk + 1 < max_kv_tiles) load_kv_stage(tk + 1, cur_st ^ 1);
    half* sk = (cur_st == 0) ? sK0 : sK1;
    half* sv = (cur_st == 0) ? sV0 : sV1;

    /* 1. Q[w_row..+16, 64] @ K^T[64, 64] -> sS[w_row..+16, 64] via 4x4 WMMA m16n16k16 */
    #pragma unroll
    for (int nb = 0; nb < 4; ++nb) {
      fragment<accumulator, 16, 16, 16, float> acc;
      fill_fragment(acc, 0.0f);
      #pragma unroll
      for (int kb = 0; kb < 4; ++kb) {
        fragment<matrix_a, 16, 16, 16, half, row_major> fa;
        fragment<matrix_b, 16, 16, 16, half, col_major> fb;
        load_matrix_sync(fa, &sQ[w_row * 72 + kb * 16], 72);
        load_matrix_sync(fb, &sk[(nb * 16) * 72 + kb * 16], 72);
        mma_sync(acc, fa, fb, acc);
      }
      store_matrix_sync(&sS[w_row * 64 + nb * 16], acc, 64, mem_row_major);
    }
    __syncwarp();

    /* 2. Online FP32 softmax over the 16 rows owned by this warp (2 lanes per row -> 32 cols each) */
    const int k_base = tk * 64;
    for (int rr = 0; rr < 16; ++rr) {
      const int row_l = w_row + rr;
      const int row_g = q_base + row_l;
      float rmax = -1.0e30f;
      float v0 = -1.0e30f, v1 = -1.0e30f;
      int c0 = lane, c1 = lane + 32;
      int bad_lane = 0;
      if (k_base + c0 < Skv_real && (!CAUSAL || k_base + c0 <= row_g)) {
        v0 = sS[row_l * 64 + c0] * 0.125f;
        if (!isfinite(v0)) bad_lane = 1;
      }
      if (k_base + c1 < Skv_real && (!CAUSAL || k_base + c1 <= row_g)) {
        v1 = sS[row_l * 64 + c1] * 0.125f;
        if (!isfinite(v1)) bad_lane = 1;
      }
      int row_bad = __any_sync(0xffffffffu, bad_lane);
      rmax = fmaxf(v0, v1);
      for (int off = 16; off > 0; off >>= 1) rmax = fmaxf(rmax, __shfl_xor_sync(0xffffffffu, rmax, off));

      float m_old = s_m[row_l];
      float m_new = fmaxf(m_old, rmax);
      float alpha = (m_old > -1.0e29f) ? expf(m_old - m_new) : 0.0f;
      float p0 = (v0 > -1.0e29f) ? expf(v0 - m_new) : 0.0f;
      float p1 = (v1 > -1.0e29f) ? expf(v1 - m_new) : 0.0f;
      float l_tile = p0 + p1;
      for (int off = 16; off > 0; off >>= 1) l_tile += __shfl_xor_sync(0xffffffffu, l_tile, off);

      /* Rescale previous O row in SMEM (64 cols across 32 lanes) */
      sO[row_l * 64 + c0] *= alpha;
      sO[row_l * 64 + c1] *= alpha;
      sP[row_l * 72 + c0] = __float2half_rn(p0);
      sP[row_l * 72 + c1] = __float2half_rn(p1);
      __syncwarp();
      if (lane == 0) {
        s_m[row_l] = m_new;
        s_l[row_l] = row_bad ? NAN : (s_l[row_l] * alpha + l_tile);
      }
      __syncwarp();
    }
    __syncwarp();

    /* 3. P[16, 64] @ V[64, 64] -> accumulate into sO[w_row..+16, 64] */
    #pragma unroll
    for (int nb = 0; nb < 4; ++nb) {
      fragment<accumulator, 16, 16, 16, float> acc;
      load_matrix_sync(acc, &sO[w_row * 64 + nb * 16], 64, mem_row_major);
      #pragma unroll
      for (int kb = 0; kb < 4; ++kb) {
        fragment<matrix_a, 16, 16, 16, half, row_major> fa;
        fragment<matrix_b, 16, 16, 16, half, row_major> fb;
        load_matrix_sync(fa, &sP[w_row * 72 + kb * 16], 72);
        load_matrix_sync(fb, &sv[(kb * 16) * 72 + nb * 16], 72);
        mma_sync(acc, fa, fb, acc);
      }
      __syncwarp();
      store_matrix_sync(&sO[w_row * 64 + nb * 16], acc, 64, mem_row_major);
      __syncwarp();
    }

    if (tk + 1 < max_kv_tiles) {
      ag_cp_async_wait<0>();
    }
    __syncthreads();
  }

  /* Final O /= l + predicated write directly into [B, Sq, 1280] */
  for (int i = tid; i < 64 * 64; i += 128) {
    int r = i >> 6;
    int d = i & 63;
    int row_g = q_base + r;
    if (row_g < Sq) {
      bool bad_r = (row_g < Sq_real) && (!isfinite(s_l[r]) || !(s_l[r] > 0.0f));
      float inv_l = (row_g < Sq_real && !bad_r) ? (1.0f / s_l[r]) : 0.0f;
      half hv = bad_r ? __float2half_rn(0.0f) : __float2half_rn(sO[i] * inv_l);
      if (bad_r || ag_h_nonfin(hv)) { atomicExch(&item_fault[b], 1); hv = __float2half_rn(0.0f); }
      O_transposed[((int64_t)b * Sq + row_g) * 1280LL + head * 64 + d] = hv;
    }
  }
}

/* Scatter decoder prefill K, V [B, 20, S_pfx_bucket, 64] -> A_kv_self lane b*beam+0 */
__global__ void ag_prefill_kv_scatter_kernel(const half* __restrict__ k_in,
                                             const half* __restrict__ v_in,
                                             half* __restrict__ kv_self_layer,
                                             int32_t B, int32_t beam_size,
                                             int32_t S_bucket, int32_t S_real) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)B * 20LL * S_real * 64LL;
  if (idx >= tot) return;
  const int d = (int)(idx & 63LL);
  const int64_t r0 = idx >> 6;
  const int s = (int)(r0 % S_real);
  const int64_t r1 = r0 / S_real;
  const int h = (int)(r1 % 20LL);
  const int b = (int)(r1 / 20LL);
  const int64_t src = (((int64_t)b * 20LL + h) * S_bucket + s) * 64LL + d;
  const int64_t lane0 = (int64_t)b * (int64_t)beam_size;
  /* A_kv_self layer layout: [max_R, 2(K/V), 20, 448, 64] */
  const int64_t k_dst = ((((lane0 * 2LL + 0LL) * 20LL + h) * 448LL) + s) * 64LL + d;
  const int64_t v_dst = ((((lane0 * 2LL + 1LL) * 20LL + h) * 448LL) + s) * 64LL + d;
  kv_self_layer[k_dst] = k_in[src];
  kv_self_layer[v_dst] = v_in[src];
}

#endif /* AG_FA2_SM80_CUH */
