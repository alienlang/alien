/*
 * ag_decode_gemv.cuh -- Fused LayerNorm+GEMV, Fused sa_qkv+KV-Append, and
 * Fused Residual GEMV (K=1280) with Multi-Row Weight Reuse.
 */
#ifndef AG_DECODE_GEMV_CUH
#define AG_DECODE_GEMV_CUH

#include "ag_lm_head_mr.cuh"

/*
 * Fused LayerNorm + Multi-Row Weight-Reuse uint4 GEMV (K = 1280):
 *   MODE 0: Y = LN(X) @ W^T + bias (xa_q)
 *   MODE 1: Y = GELU(LN(X) @ W^T + bias) (LN3 + fc1 + GELU)
 *   MODE 3: sa_qkv + direct Self-KV append into kv_self_layer for n >= 1280
 */
template <int R_STATIC, int MODE>
__global__ void ag_dec_ln_gemv_mr_kernel(
    const half* __restrict__ x_in,
    const half* __restrict__ ln_gamma,
    const half* __restrict__ ln_beta,
    const half* __restrict__ w_mat,
    const half* __restrict__ bias,
    half* __restrict__ y_out,
    half* __restrict__ kv_self_layer,
    const int32_t* __restrict__ d_pos,
    int32_t* __restrict__ item_fault,
    const int32_t* __restrict__ row_live,
    int32_t N, int32_t beam_size) {
  const int tid = threadIdx.x;
  const int warp = tid >> 5;
  const int lane = tid & 31;
  const int n = blockIdx.x * 8 + warp;

  __shared__ float s_x[R_STATIC][1280];
  __shared__ float s_red[8];

  #pragma unroll
  for (int r = 0; r < R_STATIC; ++r) {
    float vals[5];
    float sum = 0.0f;
    const half* xr = x_in + (int64_t)r * 1280LL;
    #pragma unroll
    for (int i = 0; i < 5; ++i) {
      int c = tid + i * 256;
      float v = __half2float(xr[c]);
      vals[i] = v;
      sum += v;
    }
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) sum += __shfl_down_sync(0xffffffffu, sum, off);
    if (lane == 0) s_red[warp] = sum;
    __syncthreads();
    if (tid < 8) {
      float s = s_red[tid];
      for (int off = 4; off > 0; off >>= 1) s += __shfl_down_sync(0xffu, s, off);
      if (tid == 0) s_red[0] = s / 1280.0f;
    }
    __syncthreads();
    float mean = s_red[0];

    float vs = 0.0f;
    #pragma unroll
    for (int i = 0; i < 5; ++i) { float d = vals[i] - mean; vs = fmaf(d, d, vs); }
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) vs += __shfl_down_sync(0xffffffffu, vs, off);
    __syncthreads(); /* guard s_red before overwrite */
    if (lane == 0) s_red[warp] = vs;
    __syncthreads();
    if (tid < 8) {
      float s = s_red[tid];
      for (int off = 4; off > 0; off >>= 1) s += __shfl_down_sync(0xffu, s, off);
      if (tid == 0) s_red[0] = rsqrtf(s / 1280.0f + 1.0e-5f);
    }
    __syncthreads();
    float inv_std = s_red[0];

    #pragma unroll
    for (int i = 0; i < 5; ++i) {
      int c = tid + i * 256;
      float y = (vals[i] - mean) * inv_std * __half2float(ln_gamma[c]) + __half2float(ln_beta[c]);
      s_x[r][c] = __half2float(__float2half_rn(y));
    }
    __syncthreads(); /* guard s_red before next iteration r+1! */
  }
  if (n >= N) return;

  float acc[R_STATIC];
  #pragma unroll
  for (int r = 0; r < R_STATIC; ++r) acc[r] = 0.0f;

  const uint4* wr = reinterpret_cast<const uint4*>(w_mat + (int64_t)n * 1280LL);
  #pragma unroll 5
  for (int k8 = lane; k8 < 160; k8 += 32) {
    uint4 wpk = wr[k8];
    const half2* wh = reinterpret_cast<const half2*>(&wpk);
    float2 w0 = __half22float2(wh[0]); float2 w1 = __half22float2(wh[1]);
    float2 w2 = __half22float2(wh[2]); float2 w3 = __half22float2(wh[3]);
    int base = k8 * 8;
    #pragma unroll
    for (int r = 0; r < R_STATIC; ++r) {
      float a = acc[r];
      a = fmaf(w0.x, s_x[r][base + 0], a); a = fmaf(w0.y, s_x[r][base + 1], a);
      a = fmaf(w1.x, s_x[r][base + 2], a); a = fmaf(w1.y, s_x[r][base + 3], a);
      a = fmaf(w2.x, s_x[r][base + 4], a); a = fmaf(w2.y, s_x[r][base + 5], a);
      a = fmaf(w3.x, s_x[r][base + 6], a); a = fmaf(w3.y, s_x[r][base + 7], a);
      acc[r] = a;
    }
  }

  float bval = (bias != nullptr) ? __half2float(bias[n]) : 0.0f;
  const int pos = (MODE == 3) ? (*d_pos) : 0;
  #pragma unroll
  for (int r = 0; r < R_STATIC; ++r) {
    float a = acc[r];
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) a += __shfl_down_sync(0xffffffffu, a, off);
    if (lane == 0 && row_live[r] != 0) {
      a += bval;
      if (MODE == 1) a = ag_exact_gelu(a);
      half hy = __float2half_rn(a);
      if (ag_h_nonfin(hy)) { atomicExch(&item_fault[r / beam_size], 1); hy = __float2half_rn(0.0f); }
      if (MODE == 3) {
        if (n < 1280) {
          y_out[(int64_t)r * 3840LL + n] = hy;
        } else if (pos >= 0 && pos < 448) {
          int c = n - 1280;
          int is_v = c >= 1280 ? 1 : 0;
          int inner = is_v ? (c - 1280) : c;
          int h = inner >> 6;
          int d = inner & 63;
          kv_self_layer[(((((int64_t)r * 2LL + is_v) * 20LL + h) * 448LL) + pos) * 64LL + d] = hy;
        }
      } else {
        y_out[(int64_t)r * N + n] = hy;
      }
    }
  }
}

/* Fused Multi-Row Residual GEMV (K = 1280, N = 1280: sa_out / xa_out: y += x @ w^T + b) */
template <int R_STATIC>
__global__ void ag_dec_res_gemv_mr_kernel(
    const half* __restrict__ x_in, const half* __restrict__ w_mat,
    const half* __restrict__ bias, half* __restrict__ y_out,
    int32_t* __restrict__ item_fault, const int32_t* __restrict__ row_live,
    int32_t beam_size) {
  const int warp = threadIdx.x >> 5;
  const int lane = threadIdx.x & 31;
  const int n = blockIdx.x * 8 + warp;
  if (n >= 1280) return;

  __shared__ uint4 s_x[R_STATIC][160];
  const uint4* xg = reinterpret_cast<const uint4*>(x_in);
  for (int i = threadIdx.x; i < R_STATIC * 160; i += 256) { int r = i / 160; s_x[r][i - r * 160] = xg[i]; }
  __syncthreads();

  float acc[R_STATIC];
  #pragma unroll
  for (int r = 0; r < R_STATIC; ++r) acc[r] = 0.0f;

  const uint4* wr = reinterpret_cast<const uint4*>(w_mat + (int64_t)n * 1280LL);
  #pragma unroll 5
  for (int k8 = lane; k8 < 160; k8 += 32) {
    uint4 wpk = wr[k8];
    const half2* wh = reinterpret_cast<const half2*>(&wpk);
    float2 w0 = __half22float2(wh[0]); float2 w1 = __half22float2(wh[1]);
    float2 w2 = __half22float2(wh[2]); float2 w3 = __half22float2(wh[3]);
    #pragma unroll
    for (int r = 0; r < R_STATIC; ++r) {
      uint4 xpk = s_x[r][k8];
      const half2* xh = reinterpret_cast<const half2*>(&xpk);
      float2 x0 = __half22float2(xh[0]); float2 x1 = __half22float2(xh[1]);
      float2 x2 = __half22float2(xh[2]); float2 x3 = __half22float2(xh[3]);
      float a = acc[r];
      a = fmaf(w0.x, x0.x, a); a = fmaf(w0.y, x0.y, a);
      a = fmaf(w1.x, x1.x, a); a = fmaf(w1.y, x1.y, a);
      a = fmaf(w2.x, x2.x, a); a = fmaf(w2.y, x2.y, a);
      a = fmaf(w3.x, x3.x, a); a = fmaf(w3.y, x3.y, a);
      acc[r] = a;
    }
  }
  float bval = (bias != nullptr) ? __half2float(bias[n]) : 0.0f;
  #pragma unroll
  for (int r = 0; r < R_STATIC; ++r) {
    float a = acc[r];
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) a += __shfl_down_sync(0xffffffffu, a, off);
    if (lane == 0 && row_live[r] != 0) {
      a += bval + __half2float(y_out[(int64_t)r * 1280LL + n]);
      half hy = __float2half_rn(a);
      if (ag_h_nonfin(hy)) { atomicExch(&item_fault[r / beam_size], 1); hy = __float2half_rn(0.0f); }
      y_out[(int64_t)r * 1280LL + n] = hy;
    }
  }
}

static inline bool ag_dec_has_mr_gemv(uint32_t R_phys) {
  return R_phys == 1u || R_phys == 2u || R_phys == 4u || R_phys == 5u || R_phys == 8u;
}

template <int MODE>
static inline void ag_launch_ln_mr(
    AgEngine* eng, const half* x, const half* g, const half* b_ln,
    const half* w, const half* b_w, half* y, half* kvs_layer,
    uint32_t R_phys, uint32_t N, uint32_t beam_size) {
  int gx = (int)((N + 7u) / 8u);
  eng->dma_state = AG_DMA_IN_FLIGHT;
  switch (R_phys) {
    case 1u: ag_dec_ln_gemv_mr_kernel<1, MODE><<<gx, 256, 0, eng->stream>>>(x, g, b_ln, w, b_w, y, kvs_layer, eng->p.d_cur_pos, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)N, (int32_t)beam_size); break;
    case 2u: ag_dec_ln_gemv_mr_kernel<2, MODE><<<gx, 256, 0, eng->stream>>>(x, g, b_ln, w, b_w, y, kvs_layer, eng->p.d_cur_pos, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)N, (int32_t)beam_size); break;
    case 4u: ag_dec_ln_gemv_mr_kernel<4, MODE><<<gx, 256, 0, eng->stream>>>(x, g, b_ln, w, b_w, y, kvs_layer, eng->p.d_cur_pos, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)N, (int32_t)beam_size); break;
    case 5u: ag_dec_ln_gemv_mr_kernel<5, MODE><<<gx, 256, 0, eng->stream>>>(x, g, b_ln, w, b_w, y, kvs_layer, eng->p.d_cur_pos, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)N, (int32_t)beam_size); break;
    case 8u: ag_dec_ln_gemv_mr_kernel<8, MODE><<<gx, 256, 0, eng->stream>>>(x, g, b_ln, w, b_w, y, kvs_layer, eng->p.d_cur_pos, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)N, (int32_t)beam_size); break;
  }
}

static inline void ag_launch_res_mr(
    AgEngine* eng, const half* x, const half* w, const half* b, half* y,
    uint32_t R_phys, uint32_t K, uint32_t beam_size) {
  eng->dma_state = AG_DMA_IN_FLIGHT;
  if (K == 1280u) {
    int gx = 1280 / 8;
    switch (R_phys) {
      case 1u: ag_dec_res_gemv_mr_kernel<1><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
      case 2u: ag_dec_res_gemv_mr_kernel<2><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
      case 4u: ag_dec_res_gemv_mr_kernel<4><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
      case 5u: ag_dec_res_gemv_mr_kernel<5><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
      case 8u: ag_dec_res_gemv_mr_kernel<8><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
    }
  } else {
    int gx = 1280 / 4;
    switch (R_phys) {
      case 1u: ag_dec_fc2_mr_kernel<1><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
      case 2u: ag_dec_fc2_mr_kernel<2><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
      case 4u: ag_dec_fc2_mr_kernel<4><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
      case 5u: ag_dec_fc2_mr_kernel<5><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
      case 8u: ag_dec_fc2_mr_kernel<8><<<gx, 256, 0, eng->stream>>>(x, w, b, y, eng->p.d_item_fault, eng->p.d_row_live, (int32_t)beam_size); break;
    }
  }
}

#endif /* AG_DECODE_GEMV_CUH */
