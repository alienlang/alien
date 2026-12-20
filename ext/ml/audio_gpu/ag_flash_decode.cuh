/*
 * ag_flash_decode.cuh -- Zero-Barrier Single-Warp half2 Split-K Flash-Decode.
 * 1 warp (32 threads, 2 elems/lane = Dh=64) per (row, head, split):
 * ZERO __syncthreads() inside the KV loop, coalesced 128B cache-line loads,
 * and register-only __shfl_xor_sync reductions!
 */
#ifndef AG_FLASH_DECODE_CUH
#define AG_FLASH_DECODE_CUH

#include "ag_internal.cuh"

/* Append single-step K, V from QKV [R_phys, 3840] into A_kv_self[row, K/V, h, *d_pos, d] */
__global__ void ag_dec_self_kv_append_kernel(
    const half* __restrict__ qkv,
    const half* __restrict__ bias,
    half* __restrict__ kv_self_layer,
    int32_t* __restrict__ item_fault,
    const int32_t* __restrict__ row_live,
    const int32_t* __restrict__ d_pos,
    int32_t R_phys, int32_t beam_size) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)R_phys * 2560LL;
  if (idx >= tot) return;
  const int c = (int)(idx % 2560LL);
  const int r = (int)(idx / 2560LL);
  if (row_live[r] == 0) return;
  const int pos = *d_pos;
  if (pos < 0 || pos >= 448) return;
  const int is_v = c >= 1280 ? 1 : 0;
  const int inner = is_v ? (c - 1280) : c;
  const int h = inner >> 6;
  const int d = inner & 63;
  const int qkv_c = 1280 + c;
  half hv = qkv[(int64_t)r * 3840LL + qkv_c];
  if (bias != nullptr) hv = __float2half_rn(__half2float(hv) + __half2float(bias[qkv_c]));
  if (ag_h_nonfin(hv)) {
    atomicExch(&item_fault[r / beam_size], 1);
    hv = __float2half_rn(0.0f);
  }
  const int64_t dst = (((((int64_t)r * 2LL + is_v) * 20LL + h) * 448LL) + pos) * 64LL + d;
  kv_self_layer[dst] = hv;
}

/*
 * Causal Self-Attention Split-K Flash-Decode (1 CTA = 32 threads, 1 half2/lane = Dh 64):
 * ZERO __syncthreads() in KV loop!
 */
__global__ void ag_dec_self_attn_splitk_kernel(
    const half* __restrict__ qkv,
    const half* __restrict__ q_bias,
    const half* __restrict__ kv_self_layer,
    const int32_t* __restrict__ anc0,
    const int32_t* __restrict__ anc1,
    const int32_t* __restrict__ d_buf_idx,
    const int32_t* __restrict__ row_live,
    const int32_t* __restrict__ d_pos,
    const int32_t* __restrict__ d_step_params, /* [1] = S_pfx */
    float* __restrict__ split_o,
    float* __restrict__ split_ml,
    int32_t R_phys, int32_t beam_size, int32_t split_k) {
  const int sp = blockIdx.x;
  const int h = blockIdx.y;
  const int r = blockIdx.z;
  const int lane = threadIdx.x; /* 0..31 -> d = 2*lane, 2*lane+1 */
  if (r >= R_phys || row_live[r] == 0) return;

  const int pos = *d_pos;
  const int S_pfx = d_step_params[1];
  const int total_len = min(pos + 1, 448);
  const int chunk = (total_len + split_k - 1) / split_k;
  const int t0 = sp * chunk;
  const int t1 = min(total_len, t0 + chunk);

  const int64_t ml_off = (((int64_t)r * 20LL + h) * split_k + sp) * 2LL;
  const int64_t o_off = (((int64_t)r * 20LL + h) * split_k + sp) * 64LL + lane * 2;
  if (t0 >= t1) {
    if (lane == 0) { split_ml[ml_off] = -1.0e30f; split_ml[ml_off + 1] = 0.0f; }
    split_o[o_off] = 0.0f;
    split_o[o_off + 1] = 0.0f;
    return;
  }

  const half2* q_h2 = reinterpret_cast<const half2*>(qkv + (int64_t)r * 3840LL + h * 64);
  float2 qv = __half22float2(q_h2[lane]);
  if (q_bias != nullptr) {
    float2 qb = __half22float2(reinterpret_cast<const half2*>(q_bias + h * 64)[lane]);
    qv.x += qb.x; qv.y += qb.y;
  }
  qv.x *= 0.125f; qv.y *= 0.125f;

  const int b = r / beam_size;
  const int lane0 = b * beam_size;
  const int32_t* anc = (*d_buf_idx == 0) ? anc0 : anc1;

  float m_cur = -1.0e30f;
  float l_cur = 0.0f;
  float o0 = 0.0f, o1 = 0.0f;
  int bad = __any_sync(0xffffffffu, !isfinite(qv.x) || !isfinite(qv.y));

  for (int t = t0; t < t1; ++t) {
    int src_lane = r;
    if (beam_size > 1) {
      if (t < S_pfx) src_lane = lane0;
      else if (t < pos) src_lane = lane0 + anc[(int64_t)r * 448LL + t];
    } else if (t < S_pfx) {
      src_lane = lane0;
    }
    const int64_t k_idx = (((((int64_t)src_lane * 2LL + 0LL) * 20LL + h) * 448LL) + t) * 32LL + lane;
    const int64_t v_idx = k_idx + 20LL * 448LL * 32LL;
    const half2* kv_h2 = reinterpret_cast<const half2*>(kv_self_layer);
    float2 kf = __half22float2(kv_h2[k_idx]);
    float2 vf = __half22float2(kv_h2[v_idx]);

    float score = fmaf(qv.x, kf.x, qv.y * kf.y);
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) score += __shfl_xor_sync(0xffffffffu, score, off);

    /* Flag NaN, +Inf, and -Inf scores (including finite Q with -Inf K) */
    bad |= !isfinite(score);
    float m_new = fmaxf(m_cur, score);
    float alpha = (m_cur > -1.0e29f) ? expf(m_cur - m_new) : 0.0f;
    float p = expf(score - m_new);
    o0 = fmaf(o0, alpha, p * vf.x);
    o1 = fmaf(o1, alpha, p * vf.y);
    l_cur = fmaf(l_cur, alpha, p);
    m_cur = m_new;
  }
  if (bad) { m_cur = NAN; l_cur = NAN; }

  split_o[o_off] = o0;
  split_o[o_off + 1] = o1;
  if (lane == 0) {
    split_ml[ml_off] = m_cur;
    split_ml[ml_off + 1] = l_cur;
  }
}

/*
 * Cross-Attention Split-K Flash-Decode (S_kv = 1500, split_k = 16 -> 320 CTAs at B = 1):
 * 1 warp (32 threads, 1 half2/lane) per CTA, ZERO __syncthreads(), pure coalesced half2 loads!
 */
__global__ void ag_dec_cross_attn_splitk_kernel(
    const half* __restrict__ q_in,
    const half* __restrict__ q_bias,
    const half* __restrict__ kv_cross_layer,
    const int32_t* __restrict__ row_live,
    float* __restrict__ split_o,
    float* __restrict__ split_ml,
    int32_t R_phys, int32_t beam_size, int32_t split_k) {
  const int sp = blockIdx.x;
  const int h = blockIdx.y;
  const int r = blockIdx.z;
  const int lane = threadIdx.x; /* 0..31 */
  if (r >= R_phys || row_live[r] == 0) return;

  const int chunk = (1500 + split_k - 1) / split_k;
  const int t0 = sp * chunk;
  const int t1 = min(1500, t0 + chunk);
  const int64_t ml_off = (((int64_t)r * 20LL + h) * split_k + sp) * 2LL;
  const int64_t o_off = (((int64_t)r * 20LL + h) * split_k + sp) * 64LL + lane * 2;
  if (t0 >= t1) {
    if (lane == 0) { split_ml[ml_off] = -1.0e30f; split_ml[ml_off + 1] = 0.0f; }
    split_o[o_off] = 0.0f;
    split_o[o_off + 1] = 0.0f;
    return;
  }

  float2 qv = __half22float2(reinterpret_cast<const half2*>(q_in + (int64_t)r * 1280LL + h * 64)[lane]);
  if (q_bias != nullptr) {
    float2 qb = __half22float2(reinterpret_cast<const half2*>(q_bias + h * 64)[lane]);
    qv.x += qb.x; qv.y += qb.y;
  }
  qv.x *= 0.125f; qv.y *= 0.125f;

  const int b = r / beam_size;
  const half2* k_base = reinterpret_cast<const half2*>(
      kv_cross_layer + (((int64_t)b * 2LL + 0LL) * 20LL + h) * 1500LL * 64LL) + lane;
  const half2* v_base = reinterpret_cast<const half2*>(
      kv_cross_layer + (((int64_t)b * 2LL + 1LL) * 20LL + h) * 1500LL * 64LL) + lane;

  float m_cur = -1.0e30f;
  float l_cur = 0.0f;
  float o0 = 0.0f, o1 = 0.0f;
  int bad = __any_sync(0xffffffffu, !isfinite(qv.x) || !isfinite(qv.y));

  #pragma unroll 4
  for (int t = t0; t < t1; ++t) {
    float2 kf = __half22float2(k_base[(int64_t)t * 32LL]);
    float2 vf = __half22float2(v_base[(int64_t)t * 32LL]);
    float score = fmaf(qv.x, kf.x, qv.y * kf.y);
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) score += __shfl_xor_sync(0xffffffffu, score, off);

    /* Flag NaN, +Inf, and -Inf scores (including finite Q with -Inf K) */
    bad |= !isfinite(score);
    float m_new = fmaxf(m_cur, score);
    float alpha = (m_cur > -1.0e29f) ? expf(m_cur - m_new) : 0.0f;
    float p = expf(score - m_new);
    o0 = fmaf(o0, alpha, p * vf.x);
    o1 = fmaf(o1, alpha, p * vf.y);
    l_cur = fmaf(l_cur, alpha, p);
    m_cur = m_new;
  }
  if (bad) { m_cur = NAN; l_cur = NAN; }

  split_o[o_off] = o0;
  split_o[o_off + 1] = o1;
  if (lane == 0) {
    split_ml[ml_off] = m_cur;
    split_ml[ml_off + 1] = l_cur;
  }
}

/* Unified Split-K Merge -> FP16 [R_phys, 1280] (1 warp = 32 threads, 2 elems/lane) */
__global__ void ag_dec_splitk_merge_kernel(
    const float* __restrict__ split_o,
    const float* __restrict__ split_ml,
    half* __restrict__ out_f16,
    int32_t* __restrict__ item_fault,
    const int32_t* __restrict__ row_live,
    int32_t R_phys, int32_t beam_size, int32_t split_k) {
  const int h = blockIdx.x;
  const int r = blockIdx.y;
  const int lane = threadIdx.x; /* 0..31 */
  if (r >= R_phys || row_live[r] == 0) return;

  const int64_t ml_base = ((int64_t)r * 20LL + h) * split_k * 2LL;
  const int64_t o_base = ((int64_t)r * 20LL + h) * split_k * 64LL;

  bool bad = false;
  float m_all = -1.0e30f;
  for (int sp = 0; sp < split_k; ++sp) {
    float ms = split_ml[ml_base + sp * 2];
    float ls = split_ml[ml_base + sp * 2 + 1];
    if (!isfinite(ms) || !isfinite(ls)) bad = true;
    else m_all = fmaxf(m_all, ms);
  }

  float l_all = 0.0f, o0 = 0.0f, o1 = 0.0f;
  if (!bad) {
    for (int sp = 0; sp < split_k; ++sp) {
      float ms = split_ml[ml_base + sp * 2];
      float ls = split_ml[ml_base + sp * 2 + 1];
      if (ls > 0.0f) {
        float w = expf(ms - m_all);
        l_all = fmaf(ls, w, l_all);
        o0 = fmaf(split_o[o_base + (int64_t)sp * 64LL + lane * 2 + 0], w, o0);
        o1 = fmaf(split_o[o_base + (int64_t)sp * 64LL + lane * 2 + 1], w, o1);
      }
    }
  }
  if (bad || !isfinite(l_all) || !(l_all > 0.0f)) {
    atomicExch(&item_fault[r / beam_size], 1);
    reinterpret_cast<half2*>(out_f16 + (int64_t)r * 1280LL + h * 64)[lane] =
        __halves2half2(__float2half_rn(0.0f), __float2half_rn(0.0f));
    return;
  }
  float inv_l = 1.0f / l_all;
  half h0 = __float2half_rn(o0 * inv_l);
  half h1 = __float2half_rn(o1 * inv_l);
  if (ag_h_nonfin(h0) || ag_h_nonfin(h1)) {
    atomicExch(&item_fault[r / beam_size], 1);
    h0 = h1 = __float2half_rn(0.0f);
  }
  reinterpret_cast<half2*>(out_f16 + (int64_t)r * 1280LL + h * 64)[lane] = __halves2half2(h0, h1);
}

#endif /* AG_FLASH_DECODE_CUH */
