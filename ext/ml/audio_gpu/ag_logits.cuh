/*
 * ag_logits.cuh -- Bandwidth-Saturated lm_head GEMV, Exact On-Device Whisper
 * Logit Processor (suppress_tokens, begin_suppress, fixed_tokens=64, timestamps),
 * and Deterministic Greedy Decode Step.
 */
#ifndef AG_LOGITS_CUH
#define AG_LOGITS_CUH

#include "ag_internal.cuh"

/* Bandwidth-Saturated Custom lm_head GEMV for R_phys <= 4 (N = 51968, K = 1280) */
__global__ void ag_lm_head_gemv_kernel(
    const half* __restrict__ h_in,
    const half* __restrict__ emb_w,
    float* __restrict__ logits_f32,
    const int32_t* __restrict__ row_live,
    int32_t R_phys) {
  const int r = blockIdx.y;
  if (r >= R_phys || (row_live != nullptr && row_live[r] == 0)) return;
  const int warp = threadIdx.x >> 5;
  const int lane = threadIdx.x & 31;
  const int v = blockIdx.x * 8 + warp;
  if (v >= 51968) return;

  __shared__ float s_h[1280];
  const half* hr = h_in + (int64_t)r * 1280LL;
  for (int i = threadIdx.x; i < 1280; i += 256) s_h[i] = __half2float(hr[i]);
  __syncthreads();

  const uint4* wr = reinterpret_cast<const uint4*>(emb_w + (int64_t)v * 1280LL);
  float acc = 0.0f;
  /* 1280 halves = 160 uint4 (16B vectorized loads) -> 5 iterations per warp lane! */
  #pragma unroll 5
  for (int k8 = lane; k8 < 160; k8 += 32) {
    uint4 pack = wr[k8];
    const half2* hp = reinterpret_cast<const half2*>(&pack);
    int base = k8 * 8;
    float2 f0 = __half22float2(hp[0]);
    float2 f1 = __half22float2(hp[1]);
    float2 f2 = __half22float2(hp[2]);
    float2 f3 = __half22float2(hp[3]);
    acc = fmaf(f0.x, s_h[base + 0], acc);
    acc = fmaf(f0.y, s_h[base + 1], acc);
    acc = fmaf(f1.x, s_h[base + 2], acc);
    acc = fmaf(f1.y, s_h[base + 3], acc);
    acc = fmaf(f2.x, s_h[base + 4], acc);
    acc = fmaf(f2.y, s_h[base + 5], acc);
    acc = fmaf(f3.x, s_h[base + 6], acc);
    acc = fmaf(f3.y, s_h[base + 7], acc);
  }
  for (int off = 16; off > 0; off >>= 1) acc += __shfl_down_sync(0xffffffffu, acc, off);
  if (lane == 0) logits_f32[(int64_t)r * 51968LL + v] = acc;
}

__global__ void ag_f16_to_f32_logits_kernel(const half* __restrict__ in_f16,
                                            float* __restrict__ out_f32,
                                            int32_t R_phys) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)R_phys * 51968LL;
  if (idx < tot) out_f32[idx] = __half2float(in_f16[idx]);
}

/* Exact On-Device Whisper Logit Processor + Log-Softmax (1 CTA = 256 threads/row) */
__global__ void ag_whisper_logit_proc_logsoftmax_kernel(
    float* __restrict__ logits,
    const uint32_t* __restrict__ sup_mask,
    const int32_t* __restrict__ ts0,
    const int32_t* __restrict__ ts1,
    const int32_t* __restrict__ d_buf_idx,
    const int32_t* __restrict__ row_live,
    const int32_t* __restrict__ d_gen_step,
    const int32_t* __restrict__ d_step_params,
    int32_t* __restrict__ item_fault,
    int32_t R_phys, int32_t beam_size) {
  const int r = blockIdx.x;
  const int tid = threadIdx.x;
  if (r >= R_phys || row_live[r] == 0) return;

  const int b = r / beam_size;
  const int gstep = *d_gen_step;
  const uint32_t decode_flags = (uint32_t)d_step_params[3];
  const int32_t max_init_ts_idx = d_step_params[5];
  const bool with_ts = (decode_flags & AG_DEC_TIMESTAMPS) != 0u;
  const bool sup_blank = (decode_flags & AG_DEC_SUPPRESS_BLANK) != 0u;
  const bool fixed64 = (decode_flags & AG_DEC_FIXED_STEPS_BENCH) != 0u;
  const int32_t* ts_state_cur = (beam_size > 1 && *d_buf_idx != 0) ? ts1 : ts0;
  const int32_t last_ts = ts_state_cur[r * 4 + 0];
  const int32_t was_ts = ts_state_cur[r * 4 + 1];
  const int32_t penultimate_ts = ts_state_cur[r * 4 + 3];
  float* row = logits + (int64_t)r * 51968LL;

  __shared__ float s_red[8];
  __shared__ int s_nf;
  if (tid == 0) s_nf = 0;
  __syncthreads();

  /* 1. Compute exact raw log_softmax over [0, 51866) FIRST (matching HF _beam_search order) */
  float lmax = -1.0e30f;
  for (int v = tid; v < 51866; v += 256) {
    float val = row[v];
    if (!isfinite(val)) { atomicExch(&s_nf, 1); val = -1.0e30f; row[v] = val; }
    if (val > lmax) lmax = val;
  }
  for (int off = 16; off > 0; off >>= 1) lmax = fmaxf(lmax, __shfl_down_sync(0xffffffffu, lmax, off));
  if ((tid & 31) == 0) s_red[tid >> 5] = lmax;
  __syncthreads();
  if (tid < 8) {
    float x = s_red[tid];
    for (int off = 4; off > 0; off >>= 1) x = fmaxf(x, __shfl_down_sync(0xffu, x, off));
    if (tid == 0) s_red[0] = x;
  }
  __syncthreads();
  float gmax = s_red[0];
  __syncthreads();

  auto block_sum = [&](float x) -> float {
    for (int off = 16; off > 0; off >>= 1) x += __shfl_down_sync(0xffffffffu, x, off);
    if ((tid & 31) == 0) s_red[tid >> 5] = x;
    __syncthreads();
    if (tid < 8) {
      float y = s_red[tid];
      for (int off = 4; off > 0; off >>= 1) y += __shfl_down_sync(0xffu, y, off);
      if (tid == 0) s_red[0] = y;
    }
    __syncthreads();
    float out = s_red[0];
    __syncthreads();
    return out;
  };

  float raw_exp_sum = 0.0f;
  for (int v = tid; v < 51866; v += 256) {
    float val = row[v];
    if (val > -1.0e29f) raw_exp_sum += expf(val - gmax);
  }
  float lse_raw = gmax + logf(fmaxf(block_sum(raw_exp_sum), 1.0e-30f));

  /* 2. Apply HF suppression & WhisperTimeStampLogitsProcessor masks on log-probs (no renorm) */
  const bool pen_ts = (gstep < 2) || (penultimate_ts != 0);
  const int32_t ts_floor = (was_ts && !pen_ts) ? last_ts : (last_ts + 1);
  float m_max = -1.0e30f;
  for (int v = tid; v < 51968; v += 256) {
    bool masked = (v >= 51866);
    if (!masked && ((sup_mask[v >> 5] >> (v & 31)) & 1u)) masked = true;
    if (!masked && sup_blank && gstep == 0 && (v == AG_TOK_BLANK || v == AG_TOK_EOT)) masked = true;
    if (!masked && fixed64 && gstep < 64 && v == AG_TOK_EOT) masked = true;
    if (!masked && with_ts) {
      if (v == AG_TOK_NO_TIMESTAMPS) masked = true;
      else if (gstep == 0) {
        if (v < AG_TOK_TIMESTAMP_BEGIN || v > AG_TOK_TIMESTAMP_BEGIN + max_init_ts_idx) masked = true;
      } else {
        if (was_ts) {
          if (pen_ts) {
            if (v >= AG_TOK_TIMESTAMP_BEGIN) masked = true;
          } else {
            if (v < AG_TOK_EOT) masked = true;
          }
        }
        if (last_ts >= AG_TOK_TIMESTAMP_BEGIN && v >= AG_TOK_TIMESTAMP_BEGIN && v < ts_floor) masked = true;
      }
    }
    float lp = masked ? -1.0e30f : (row[v] - lse_raw);
    row[v] = lp;
    if (with_ts && lp > m_max) m_max = lp;
  }

  /* 3. Exact HF timestamp probability-sum rule (without renormalizing surviving log-probs) */
  if (with_ts && gstep > 0) {
    for (int off = 16; off > 0; off >>= 1) m_max = fmaxf(m_max, __shfl_down_sync(0xffffffffu, m_max, off));
    if ((tid & 31) == 0) s_red[tid >> 5] = m_max;
    __syncthreads();
    if (tid < 8) {
      float x = s_red[tid];
      for (int off = 4; off > 0; off >>= 1) x = fmaxf(x, __shfl_down_sync(0xffu, x, off));
      if (tid == 0) s_red[0] = x;
    }
    __syncthreads();
    float mgmax = s_red[0];
    __syncthreads();

    float sum_ts = 0.0f, max_txt = -1.0e30f;
    for (int v = tid; v < 51866; v += 256) {
      float lp = row[v];
      if (lp > -1.0e29f) {
        if (v >= AG_TOK_TIMESTAMP_BEGIN) sum_ts += expf(lp - mgmax);
        else if (lp > max_txt) max_txt = lp;
      }
    }
    float ts_exp = block_sum(sum_ts);
    for (int off = 16; off > 0; off >>= 1) max_txt = fmaxf(max_txt, __shfl_down_sync(0xffffffffu, max_txt, off));
    if ((tid & 31) == 0) s_red[tid >> 5] = max_txt;
    __syncthreads();
    if (tid < 8) {
      float y = s_red[tid];
      for (int off = 4; off > 0; off >>= 1) y = fmaxf(y, __shfl_down_sync(0xffu, y, off));
      if (tid == 0) s_red[0] = y;
    }
    __syncthreads();
    float max_txt_g = s_red[0];
    __syncthreads();

    bool force_ts = (ts_exp > 0.0f) && ((mgmax + logf(ts_exp)) > max_txt_g);
    if (force_ts) {
      for (int v = tid; v < AG_TOK_TIMESTAMP_BEGIN; v += 256) row[v] = -1.0e30f;
    }
  }
  if (tid == 0 && s_nf) atomicExch(&item_fault[b], 1);
}

/* Deterministic Greedy Argmax Step (beam_size == 1, 1 CTA = 256 threads per item) */
__global__ void ag_greedy_step_kernel(
    const float* __restrict__ logits,
    int32_t* __restrict__ cur_tok,
    int32_t* __restrict__ out_tokens,
    int32_t* __restrict__ out_lens,
    float* __restrict__ out_scores,
    int32_t* __restrict__ ts_state,
    int32_t* __restrict__ row_live,
    int32_t* __restrict__ active_items,
    int32_t* __restrict__ d_cur_pos,
    int32_t* __restrict__ d_gen_step,
    const int32_t* __restrict__ d_step_params) {
  const int b = blockIdx.x;
  const int tid = threadIdx.x;
  const int32_t B_real = d_step_params[0];
  const int32_t max_new_tokens = d_step_params[2];
  if (b >= B_real) return;
  const int gstep = *d_gen_step;
  if (row_live[b] != 0 && gstep < max_new_tokens) {
    const float* row = logits + (int64_t)b * 51968LL;
    float best_v = -1.0e30f;
    int32_t best_id = 0x7fffffff;
    for (int v = tid; v < 51866; v += 256) {
      float x = row[v];
      if (x > -1.0e29f && (x > best_v || (x == best_v && v < best_id))) { best_v = x; best_id = v; }
    }
    __shared__ float sv[8];
    __shared__ int32_t si[8];
    for (int off = 16; off > 0; off >>= 1) {
      float ov = __shfl_down_sync(0xffffffffu, best_v, off);
      int32_t oi = __shfl_down_sync(0xffffffffu, best_id, off);
      if (ov > best_v || (ov == best_v && oi < best_id)) { best_v = ov; best_id = oi; }
    }
    if ((tid & 31) == 0) { sv[tid >> 5] = best_v; si[tid >> 5] = best_id; }
    __syncthreads();
    if (tid == 0) {
      float fv = sv[0]; int32_t fi = si[0];
      for (int w = 1; w < 8; ++w) {
        if (sv[w] > fv || (sv[w] == fv && si[w] < fi)) { fv = sv[w]; fi = si[w]; }
      }
      if (fi >= 51866 || fv <= -1.0e29f) {
        /* All tokens masked: halt item cleanly without emitting an invalid masked token */
        row_live[b] = 0;
        atomicSub(active_items, 1);
      } else {
        out_tokens[(int64_t)b * 448LL + gstep] = fi;
        out_lens[b] = gstep + 1;
        out_scores[b] += fv;
        cur_tok[b] = fi;
        int32_t prev_was_ts = ts_state[b * 4 + 1];
        bool is_ts = (fi >= AG_TOK_TIMESTAMP_BEGIN);
        ts_state[b * 4 + 3] = (gstep == 0) ? 1 : prev_was_ts;
        ts_state[b * 4 + 1] = is_ts ? 1 : 0;
        if (is_ts) ts_state[b * 4 + 0] = fi;
        if (fi == AG_TOK_EOT || (gstep + 1) >= max_new_tokens) {
          row_live[b] = 0;
          atomicSub(active_items, 1);
        }
      }
    }
  }
}

__global__ void ag_advance_step_counters_kernel(int32_t* d_cur_pos, int32_t* d_gen_step,
                                                const int32_t* d_step_params) {
  if (threadIdx.x == 0 && blockIdx.x == 0) {
    int32_t max_new_tokens = d_step_params[2];
    if (*d_gen_step < max_new_tokens) *d_gen_step += 1;
    if (*d_cur_pos < 447) *d_cur_pos += 1;
  }
}

#endif /* AG_LOGITS_CUH */
