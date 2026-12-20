/*
 * ag_lm_head_mr.cuh -- Multi-Row Weight-Reuse lm_head GEMV & Fused Residual GEMV
 * (reads 133 MB embedding table and fc2 weights ONCE across all R_phys rows).
 */
#ifndef AG_LM_HEAD_MR_CUH
#define AG_LM_HEAD_MR_CUH

#include "ag_conv_ln_gelu.cuh"

/* Split-K K=5120 Multi-Row GEMV for fc2 (N=1280, K=5120: y += x @ w^T + b) */
template <int R_STATIC>
__global__ void ag_dec_fc2_mr_kernel(
    const half* __restrict__ x_in, const half* __restrict__ w_mat,
    const half* __restrict__ bias, half* __restrict__ y_out,
    int32_t* __restrict__ item_fault, const int32_t* __restrict__ row_live,
    int32_t beam_size) {
  const int warp = threadIdx.x >> 5;
  const int lane = threadIdx.x & 31;
  const int row_in_cta = warp >> 1;
  const int khalf = warp & 1;
  const int n = blockIdx.x * 4 + row_in_cta;
  if (n >= 1280) return;

  float acc[R_STATIC];
  #pragma unroll
  for (int r = 0; r < R_STATIC; ++r) acc[r] = 0.0f;
  const uint4* wr = reinterpret_cast<const uint4*>(w_mat + (int64_t)n * 5120LL);
  const uint4* xg = reinterpret_cast<const uint4*>(x_in);
  const int k_start = khalf * 320 + lane;
  const int k_end = (khalf + 1) * 320;
  #pragma unroll 4
  for (int k8 = k_start; k8 < k_end; k8 += 32) {
    uint4 wpk = wr[k8];
    const half2* wh = reinterpret_cast<const half2*>(&wpk);
    float2 w0 = __half22float2(wh[0]); float2 w1 = __half22float2(wh[1]);
    float2 w2 = __half22float2(wh[2]); float2 w3 = __half22float2(wh[3]);
    #pragma unroll
    for (int r = 0; r < R_STATIC; ++r) {
      uint4 xpk = xg[(int64_t)r * 640LL + k8];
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
  __shared__ float s_part[4][2][R_STATIC];
  #pragma unroll
  for (int r = 0; r < R_STATIC; ++r) {
    float a = acc[r];
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) a += __shfl_down_sync(0xffffffffu, a, off);
    if (lane == 0) s_part[row_in_cta][khalf][r] = a;
  }
  __syncthreads();
  if (khalf == 0 && lane == 0) {
    float bval = (bias != nullptr) ? __half2float(bias[n]) : 0.0f;
    #pragma unroll
    for (int r = 0; r < R_STATIC; ++r) {
      if (row_live[r] != 0) {
        float a = s_part[row_in_cta][0][r] + s_part[row_in_cta][1][r] + bval +
                  __half2float(y_out[(int64_t)r * 1280LL + n]);
        half hy = __float2half_rn(a);
        if (ag_h_nonfin(hy)) { atomicExch(&item_fault[r / beam_size], 1); hy = __float2half_rn(0.0f); }
        y_out[(int64_t)r * 1280LL + n] = hy;
      }
    }
  }
}

/* Multi-Row Weight-Reuse lm_head GEMV: reads 133 MB embedding table ONCE */
template <int R_STATIC>
__global__ void ag_lm_head_mr_kernel(
    const half* __restrict__ h_in, const half* __restrict__ emb_w,
    float* __restrict__ logits_f32, const int32_t* __restrict__ row_live) {
  const int warp = threadIdx.x >> 5;
  const int lane = threadIdx.x & 31;
  const int v = blockIdx.x * 8 + warp;
  if (v >= 51968) return;
  __shared__ uint4 s_h[R_STATIC][160];
  const uint4* hg = reinterpret_cast<const uint4*>(h_in);
  for (int i = threadIdx.x; i < R_STATIC * 160; i += 256) { int r = i / 160; s_h[r][i - r * 160] = hg[i]; }
  __syncthreads();
  float acc[R_STATIC];
  #pragma unroll
  for (int r = 0; r < R_STATIC; ++r) acc[r] = 0.0f;
  const uint4* wr = reinterpret_cast<const uint4*>(emb_w + (int64_t)v * 1280LL);
  #pragma unroll 5
  for (int k8 = lane; k8 < 160; k8 += 32) {
    uint4 wpk = wr[k8];
    const half2* wh = reinterpret_cast<const half2*>(&wpk);
    float2 w0 = __half22float2(wh[0]); float2 w1 = __half22float2(wh[1]);
    float2 w2 = __half22float2(wh[2]); float2 w3 = __half22float2(wh[3]);
    #pragma unroll
    for (int r = 0; r < R_STATIC; ++r) {
      uint4 xpk = s_h[r][k8];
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
  #pragma unroll
  for (int r = 0; r < R_STATIC; ++r) {
    float a = acc[r];
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) a += __shfl_down_sync(0xffffffffu, a, off);
    if (lane == 0 && (row_live == nullptr || row_live[r] != 0)) logits_f32[(int64_t)r * 51968LL + v] = a;
  }
}

static inline void ag_launch_lm_head_mr(
    AgEngine* eng, const half* h_in, float* logits_f32, uint32_t R_phys) {
  int gx = 51968 / 8;
  switch (R_phys) {
    case 1u: ag_lm_head_mr_kernel<1><<<gx, 256, 0, eng->stream>>>(h_in, eng->w.dec_tok_emb, logits_f32, eng->p.d_row_live); break;
    case 2u: ag_lm_head_mr_kernel<2><<<gx, 256, 0, eng->stream>>>(h_in, eng->w.dec_tok_emb, logits_f32, eng->p.d_row_live); break;
    case 4u: ag_lm_head_mr_kernel<4><<<gx, 256, 0, eng->stream>>>(h_in, eng->w.dec_tok_emb, logits_f32, eng->p.d_row_live); break;
    case 5u: ag_lm_head_mr_kernel<5><<<gx, 256, 0, eng->stream>>>(h_in, eng->w.dec_tok_emb, logits_f32, eng->p.d_row_live); break;
    case 8u: ag_lm_head_mr_kernel<8><<<gx, 256, 0, eng->stream>>>(h_in, eng->w.dec_tok_emb, logits_f32, eng->p.d_row_live); break;
  }
}

#endif /* AG_LM_HEAD_MR_CUH */
