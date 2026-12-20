/*
 * ag_conv_ln_gelu.cuh -- Conv1/Conv2 im2col, Exact-erf GELU, Vectorized LayerNorm,
 * QKV Split/Transpose, Cross-KV Scatter, Token/Pos Embed, and Hopper FP8 Quant/Fallback.
 */
#ifndef AG_CONV_LN_GELU_CUH
#define AG_CONV_LN_GELU_CUH

#include "ag_fp8_helpers.cuh"

__device__ __forceinline__ float ag_exact_gelu(float x) {
  return 0.5f * x * (1.0f + erff(x * 0.7071067811865475244f));
}

/* Conv1 im2col: H0 [B, 128, 3000] -> col [b_mb * 3000, 384] (pad=1, stride=1) */
__global__ void ag_im2col_conv1_kernel(const half* __restrict__ mel_h0,
                                       half* __restrict__ col,
                                       int32_t item_base, int32_t b_mb,
                                       int32_t b_total) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)b_mb * 3000LL * 384LL;
  if (idx >= tot) return;
  const int col_c = (int)(idx % 384LL);
  const int64_t row = idx / 384LL;
  const int t = (int)(row % 3000LL);
  const int bm = (int)(row / 3000LL);
  const int b = item_base + bm;
  const int c = col_c / 3;
  const int k = col_c % 3;
  const int ti = t + k - 1;
  half v = __float2half_rn(0.0f);
  if (b < b_total && ti >= 0 && ti < 3000) {
    v = mel_h0[((int64_t)b * 128LL + c) * 3000LL + ti];
  }
  col[idx] = v;
}

/* Conv2 im2col: H1 [B, 3000, 1280] -> col [b_mb * 1500, 3840] (pad=1, stride=2) */
__global__ void ag_im2col_conv2_kernel(const half* __restrict__ c1_h1,
                                       half* __restrict__ col,
                                       int32_t item_base, int32_t b_mb,
                                       int32_t b_total) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)b_mb * 1500LL * 3840LL;
  if (idx >= tot) return;
  const int col_c = (int)(idx % 3840LL);
  const int64_t row = idx / 3840LL;
  const int t = (int)(row % 1500LL);
  const int bm = (int)(row / 1500LL);
  const int b = item_base + bm;
  const int c = col_c / 3;
  const int k = col_c % 3;
  const int ti = t * 2 + k - 1;
  half v = __float2half_rn(0.0f);
  if (b < b_total && ti >= 0 && ti < 3000) {
    v = c1_h1[((int64_t)b * 3000LL + ti) * 1280LL + c];
  }
  col[idx] = v;
}

/* In-place exact-erf GELU (+ optional bias if !fused_bias, + optional enc_pos_emb) */
__global__ void ag_gelu_pos_kernel(half* __restrict__ x,
                                   const half* __restrict__ bias,
                                   const half* __restrict__ pos_emb,
                                   int32_t* __restrict__ item_fault,
                                   int32_t n_rows, int32_t cols,
                                   int32_t rows_per_item, int32_t item_base,
                                   int32_t b_total) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)n_rows * (int64_t)cols;
  if (idx >= tot) return;
  const int c = (int)(idx % cols);
  const int r = (int)(idx / cols);
  const int b = item_base + (r / rows_per_item);
  half h = x[idx];
  if (ag_h_nonfin(h)) {
    if (b < b_total) atomicExch(&item_fault[b], 1);
    x[idx] = __float2half_rn(0.0f);
    return;
  }
  float v = __half2float(h);
  if (bias != nullptr) v += __half2float(bias[c]);
  v = ag_exact_gelu(v);
  if (pos_emb != nullptr) v += __half2float(pos_emb[(r % rows_per_item) * cols + c]);
  half out = __float2half_rn(v);
  if (ag_h_nonfin(out)) {
    if (b < b_total) atomicExch(&item_fault[b], 1);
    out = __float2half_rn(0.0f);
  }
  x[idx] = out;
}

/* Fused Optional-Residual + LayerNorm (cols = 1280, 1 CTA = 256 threads per row, 5 elems/thr) */
template <bool ClampEnc = false>
__global__ void ag_layernorm_kernel(half* __restrict__ residual, /* in/out if add_res */
                                    const half* __restrict__ delta, /* optional */
                                    const half* __restrict__ delta_bias, /* optional */
                                    const half* __restrict__ gamma,
                                    const half* __restrict__ beta,
                                    half* __restrict__ out,
                                    int32_t* __restrict__ item_fault,
                                    const int32_t* __restrict__ row_live,
                                    int32_t n_rows, int32_t rows_per_item) {
  const int r = blockIdx.x;
  const int tid = threadIdx.x;
  if (r >= n_rows) return;
  const int base = r * 1280;
  if (row_live != nullptr && row_live[r] == 0) {
    #pragma unroll
    for (int i = 0; i < 5; ++i) out[base + tid + i * 256] = __float2half_rn(0.0f);
    return;
  }

  const int b = r / rows_per_item;
  float vals[5];
  float sum = 0.0f;
  int nonfin = 0;

  #pragma unroll
  for (int i = 0; i < 5; ++i) {
    int c = tid + i * 256;
    half hr = residual[base + c];
    float v = __half2float(hr);
    if (delta != nullptr) {
      half hd = delta[base + c];
      if (ag_h_nonfin(hd)) nonfin = 1;
      v += __half2float(hd);
      if (delta_bias != nullptr) v += __half2float(delta_bias[c]);
      if (ClampEnc && !isnan(v)) v = fminf(fmaxf(v, -64504.0f), 64504.0f);
      half hupd = __float2half_rn(v);
      if (ag_h_nonfin(hupd)) { nonfin = 1; hupd = __float2half_rn(0.0f); }
      residual[base + c] = hupd;
      v = __half2float(hupd);
    } else if (ag_h_nonfin(hr)) {
      nonfin = 1;
      v = 0.0f;
    }
    vals[i] = v;
    sum += v;
  }

  for (int off = 16; off > 0; off >>= 1) sum += __shfl_down_sync(0xffffffffu, sum, off);
  __shared__ float s_red[8];
  __shared__ int s_nf;
  if (tid == 0) s_nf = 0;
  if ((tid & 31) == 0) s_red[tid >> 5] = sum;
  __syncthreads();
  if (nonfin) atomicExch(&s_nf, 1);
  if (tid < 8) {
    float s = s_red[tid];
    for (int off = 4; off > 0; off >>= 1) s += __shfl_down_sync(0xffu, s, off);
    if (tid == 0) s_red[0] = s / 1280.0f;
  }
  __syncthreads();
  float mean = s_red[0];
  __syncthreads();

  float vs = 0.0f;
  #pragma unroll
  for (int i = 0; i < 5; ++i) {
    float d = vals[i] - mean;
    vs += d * d;
  }
  for (int off = 16; off > 0; off >>= 1) vs += __shfl_down_sync(0xffffffffu, vs, off);
  if ((tid & 31) == 0) s_red[tid >> 5] = vs;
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
    float y = (vals[i] - mean) * inv_std * __half2float(gamma[c]) + __half2float(beta[c]);
    half hy = __float2half_rn(y);
    if (ag_h_nonfin(hy)) { atomicExch(&s_nf, 1); hy = __float2half_rn(0.0f); }
    out[base + c] = hy;
  }
  __syncthreads();
  if (tid == 0 && s_nf) atomicExch(&item_fault[b], 1);
}

/* Residual add only: residual += delta (+ optional bias, optional NaN-preserving enc clamp) */
template <bool ClampEnc = false>
__global__ void ag_residual_add_kernel(half* __restrict__ residual,
                                       const half* __restrict__ delta,
                                       const half* __restrict__ bias,
                                       int32_t* __restrict__ item_fault,
                                       const int32_t* __restrict__ row_live,
                                       int32_t n_rows, int32_t rows_per_item) {
  const int r = blockIdx.x;
  const int tid = threadIdx.x;
  if (r >= n_rows) return;
  if (row_live != nullptr && row_live[r] == 0) return;
  const int b = r / rows_per_item;
  const int base = r * 1280;
  #pragma unroll
  for (int i = 0; i < 5; ++i) {
    int c = tid + i * 256;
    half hd = delta[base + c];
    float v = __half2float(residual[base + c]) + __half2float(hd);
    if (bias != nullptr) v += __half2float(bias[c]);
    if (ClampEnc && !isnan(v)) v = fminf(fmaxf(v, -64504.0f), 64504.0f);
    half hy = __float2half_rn(v);
    if (ag_h_nonfin(hd) || ag_h_nonfin(hy)) {
      atomicExch(&item_fault[b], 1);
      hy = __float2half_rn(0.0f);
    }
    residual[base + c] = hy;
  }
}

/* Split QKV [B, S, 3840] -> Q, K, V [B, 20, S, 64] (+ nonfinite check) */
__global__ void ag_qkv_split_kernel(const half* __restrict__ qkv,
                                    const half* __restrict__ bias,
                                    half* __restrict__ q_out,
                                    half* __restrict__ k_out,
                                    half* __restrict__ v_out,
                                    int32_t* __restrict__ item_fault,
                                    int32_t B, int32_t S) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)B * S * 3840LL;
  if (idx >= tot) return;
  const int c = (int)(idx % 3840LL);
  const int64_t row = idx / 3840LL;
  const int s = (int)(row % S);
  const int b = (int)(row / S);
  const int which = c / 1280;
  const int inner = c % 1280;
  const int h = inner >> 6;
  const int d = inner & 63;
  half hv = qkv[idx];
  if (bias != nullptr) hv = __float2half_rn(__half2float(hv) + __half2float(bias[c]));
  if (ag_h_nonfin(hv)) { atomicExch(&item_fault[b], 1); hv = __float2half_rn(0.0f); }
  const int64_t dst = (((int64_t)b * 20LL + h) * S + s) * 64LL + d;
  if (which == 0) q_out[dst] = hv;
  else if (which == 1) k_out[dst] = hv;
  else v_out[dst] = hv;
}

/* Transpose Q [B, S, 1280] -> Q_out [B, 20, S, 64] (+ optional bias & nonfinite check) */
__global__ void ag_q_transpose_kernel(const half* __restrict__ q_in,
                                      const half* __restrict__ bias,
                                      half* __restrict__ q_out,
                                      int32_t* __restrict__ item_fault,
                                      int32_t B, int32_t S) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)B * S * 1280LL;
  if (idx >= tot) return;
  const int c = (int)(idx % 1280LL);
  const int64_t row = idx / 1280LL;
  const int s = (int)(row % S);
  const int b = (int)(row / S);
  const int h = c >> 6;
  const int d = c & 63;
  half hv = q_in[idx];
  if (bias != nullptr) hv = __float2half_rn(__half2float(hv) + __half2float(bias[c]));
  if (ag_h_nonfin(hv)) { atomicExch(&item_fault[b], 1); hv = __float2half_rn(0.0f); }
  q_out[(((int64_t)b * 20LL + h) * S + s) * 64LL + d] = hv;
}

/* Scatter Cross-KV [B, 1500, 2560] into A_kv_cross layer slot [B, 2, 20, 1500, 64] */
__global__ void ag_cross_kv_scatter_kernel(const half* __restrict__ kv_in,
                                           const half* __restrict__ bias,
                                           half* __restrict__ kv_cross_layer,
                                           int32_t* __restrict__ item_fault,
                                           int32_t B, int32_t max_B) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)B * 1500LL * 2560LL;
  if (idx >= tot) return;
  const int c = (int)(idx % 2560LL);
  const int64_t row = idx / 2560LL;
  const int s = (int)(row % 1500LL);
  const int b = (int)(row / 1500LL);
  const int is_v = c >= 1280 ? 1 : 0;
  const int inner = is_v ? (c - 1280) : c;
  const int h = inner >> 6;
  const int d = inner & 63;
  half hv = kv_in[idx];
  if (bias != nullptr) hv = __float2half_rn(__half2float(hv) + __half2float(bias[c]));
  if (ag_h_nonfin(hv)) { atomicExch(&item_fault[b], 1); hv = __float2half_rn(0.0f); }
  const int64_t dst = ((((int64_t)b * 2LL + is_v) * 20LL + h) * 1500LL + s) * 64LL + d;
  kv_cross_layer[dst] = hv;
}

/* Decoder Prefill / Single-Step Token + Position Embedding */
__global__ void ag_embed_tokens_pos_kernel(const int32_t* __restrict__ tok_ids,
                                           const half* __restrict__ tok_emb,
                                           const half* __restrict__ pos_emb,
                                           half* __restrict__ out,
                                           const int32_t* __restrict__ d_pos, /* optional for single-step */
                                           const int32_t* __restrict__ row_live,
                                           int32_t B, int32_t B_real,
                                           int32_t S_bucket, int32_t S_real) {
  const int r = blockIdx.x;
  const int tid = threadIdx.x;
  if (r >= B * S_bucket) return;
  if (row_live != nullptr && row_live[r] == 0) return;
  const int64_t dst_base = (int64_t)r * 1280LL;
  const int b_row = r / S_bucket;
  if (d_pos == nullptr && b_row >= B_real) {
    #pragma unroll
    for (int i = 0; i < 5; ++i) out[dst_base + tid + i * 256] = __float2half_rn(0.0f);
    return;
  }
  const int s = (d_pos != nullptr) ? (*d_pos) : (r % S_bucket);
  const int pos_safe = (s >= 0 && s < 448) ? s : 447;
  int32_t tok = (d_pos != nullptr) ? tok_ids[r]
                                   : ((s < S_real) ? tok_ids[b_row * S_real + s] : 50257);
  if (tok < 0 || tok >= 51866) tok = 50257;
  const int64_t emb_base = (int64_t)tok * 1280LL;
  const int64_t pos_base = (int64_t)pos_safe * 1280LL;
  #pragma unroll
  for (int i = 0; i < 5; ++i) {
    int c = tid + i * 256;
    float v = __half2float(tok_emb[emb_base + c]) + __half2float(pos_emb[pos_base + c]);
    out[dst_base + c] = __float2half_rn(v);
  }
}

#endif /* AG_CONV_LN_GELU_CUH */
