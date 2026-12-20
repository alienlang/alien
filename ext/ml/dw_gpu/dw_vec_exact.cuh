#ifndef DW_VEC_EXACT_CUH
#define DW_VEC_EXACT_CUH

#include "dw_engine_internal.cuh"

/* Canonical 32-lane strided fmaf + warp binary tree FP32 scorer (matches CPU oracle bit-for-bit!) */
__device__ __forceinline__ float dw_score_fp32_canonical(
    const float *q_row, const float *x_row, float norm_q, float norm_x,
    uint32_t dim, uint32_t d_pad, uint32_t metric, uint32_t prenorm,
    uint32_t lane) {
  float acc = 0.0f;
  if (metric == DW_METRIC_L2) {
    for (uint32_t i = lane; i < d_pad; i += 32u) {
      float diff = (i < dim) ? (q_row[i] - x_row[i]) : 0.0f;
      acc = fmaf(diff, diff, acc);
    }
    float s = dw_warp_sum_f32(acc);
    return isnan(s) ? __uint_as_float(0x7FC00000u) : s;
  } else {
    for (uint32_t i = lane; i < d_pad; i += 32u) {
      float qv = (i < dim) ? q_row[i] : 0.0f;
      float xv = (i < dim) ? x_row[i] : 0.0f;
      acc = fmaf(qv, xv, acc);
    }
    float dot = dw_warp_sum_f32(acc);
    float res = dot;
    if (metric == DW_METRIC_COSINE && !prenorm) {
      float den = fmaxf(norm_q * norm_x, 1e-12f);
      res = dot / den;
    }
    return isnan(res) ? __uint_as_float(0x7FC00000u) : res;
  }
}

/* Range- & cancellation-safe quantized scorer with tight tile-aware FP64 direct-diff fallback */
__device__ __forceinline__ float dw_score_quant_safe(
    const uint8_t *q_vecs, const uint8_t *b_vecs, uint64_t q_off,
    uint64_t b_off, float sc_q, float sc_x, float norm_q, float norm_x,
    double norm2_q, double norm2_x, uint32_t dim, uint32_t vec_dtype,
    uint32_t metric, uint32_t prenorm, uint32_t lane, uint64_t *fb_cnt) {
  float raw_acc = 0.0f;
  int32_t i8_acc = 0;
  if (vec_dtype == DW_TYPE_I8) {
    const int8_t *qi = (const int8_t *)(q_vecs + q_off);
    const int8_t *xi = (const int8_t *)(b_vecs + b_off);
    for (uint32_t i = lane; i < dim; i += 32u) {
      i8_acc += (int32_t)qi[i] * (int32_t)xi[i];
    }
    for (int off = 16; off > 0; off >>= 1) {
      i8_acc += __shfl_down_sync(0xFFFFFFFFu, i8_acc, off);
    }
    raw_acc = (float)i8_acc;
  } else {
    for (uint32_t i = lane; i < dim; i += 32u) {
      float qv = dw_load_vec_elem_f32(q_vecs, q_off + i, vec_dtype);
      float xv = dw_load_vec_elem_f32(b_vecs, b_off + i, vec_dtype);
      raw_acc = fmaf(qv, xv, raw_acc);
    }
    raw_acc = dw_warp_sum_f32(raw_acc);
  }
  double raw_dot_d = (vec_dtype == DW_TYPE_I8) ? (double)i8_acc : (double)raw_acc;
  double dot_d = ((double)sc_q * (double)sc_x) * raw_dot_d;
  if (metric == DW_METRIC_IP) {
    return (float)dot_d;
  }
  if (metric == DW_METRIC_COSINE) {
    if (prenorm) return (float)dot_d;
    if (norm_q == 0.0f || norm_x == 0.0f) return 0.0f;
    return (float)(dot_d / ((double)norm_q * (double)norm_x));
  }
  /* L2 with tight tile-aware FP64 direct-difference fallback BEFORE Top-K selection */
  double d_d = norm2_q + norm2_x - 2.0 * dot_d;
  double eps_term = 0.0;
  if (vec_dtype == DW_TYPE_I8) {
    eps_term = 8.0 * (double)dim * DBL_EPSILON;
  } else if (vec_dtype == DW_TYPE_FP8_E4M3) {
    uint32_t d_tile = (dim < 128u) ? dim : 128u;
    uint32_t n_tiles = (dim + 127u) / 128u;
    eps_term = 2.0 * ((double)d_tile * (1.0 / 8192.0) +
                      (double)(n_tiles + 6u) * (double)FLT_EPSILON);
  } else {
    eps_term = 2.0 * (double)dim * (double)FLT_EPSILON;
  }
  int need_fb = __shfl_sync(0xFFFFFFFFu,
                            (d_d < eps_term * (norm2_q + norm2_x)) ? 1 : 0, 0);
  if (need_fb) {
    if (lane == 0u && fb_cnt != nullptr) {
      atomicAdd((unsigned long long *)fb_cnt, 1ULL);
    }
    double exact_acc = 0.0;
    for (uint32_t i = lane; i < dim; i += 32u) {
      double qd = (double)sc_q * (double)dw_load_vec_elem_f32(q_vecs, q_off + i, vec_dtype);
      double xd = (double)sc_x * (double)dw_load_vec_elem_f32(b_vecs, b_off + i, vec_dtype);
      double diff = qd - xd;
      exact_acc += diff * diff;
    }
    d_d = dw_warp_sum_f64(exact_acc);
  }
  if (isnan(d_d)) return __uint_as_float(0x7FC00000u);
  if (d_d <= 0.0) return 0.0f;
  float df = (float)d_d;
  return (df < FLT_TRUE_MIN) ? FLT_TRUE_MIN : df;
}

/* Maintain sorted Top-K_eff insertion into SMEM buffer (size <= 256, 0 duplicates!) */
__device__ __forceinline__ void dw_topk_insert_sorted(
    DwCand *buf, uint32_t k_eff, DwCand cand, uint32_t metric) {
  if (!dw_cand_better(cand, buf[k_eff - 1u], metric)) return;
  int pos = (int)k_eff - 1;
  while (pos > 0 && dw_cand_better(cand, buf[pos - 1], metric)) {
    buf[pos] = buf[pos - 1];
    pos--;
  }
  buf[pos] = cand;
}

/* Split-N Persistent Exact Search Kernel:
   gridDim.x = Q, gridDim.y = split_n (<= 64), blockDim.x = 256 (8 warps cooperatively score DB) */
static __global__ void dw_vec_exact_splitn_kernel(
    const uint8_t *q_vecs, const float *q_norm, const float *q_scale,
    const double *q_norm2, const uint8_t *b_vecs, const float *b_norm,
    const float *b_scale, const double *b_norm2,
    uint32_t n_vecs, uint32_t q_cnt, uint32_t dim, uint32_t d_pad,
    uint32_t k_eff, uint32_t vec_dtype, uint32_t metric, uint32_t prenorm,
    uint32_t split_n, DwCand *partials, uint64_t *fb_cnt,
    int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ DwCand s_topk[256];
  __shared__ DwCand s_warp_cand[8];
  uint32_t q = blockIdx.x, sp = blockIdx.y;
  if (q >= q_cnt || sp >= split_n) return;
  uint32_t tid = threadIdx.x, warp = tid >> 5, lane = tid & 31u;
  float worst = dw_worst_score(metric);
  if (tid < k_eff) {
    s_topk[tid].score = worst;
    s_topk[tid].id = DW_NULL_ROW;
  }
  __syncthreads();
  uint32_t chunk = (n_vecs + split_n - 1u) / split_n;
  uint32_t db_lo = sp * chunk;
  uint32_t db_hi = db_lo + chunk;
  if (db_hi > n_vecs) db_hi = n_vecs;
  uint64_t q_elem_off = (uint64_t)q * (uint64_t)d_pad;
  float nq = q_norm[q], sq = q_scale[q];
  double n2q = q_norm2[q];
  for (uint32_t base = db_lo; base < db_hi; base += 8u) {
    uint32_t db = base + warp;
    float sc = worst;
    uint32_t id = DW_NULL_ROW;
    if (db < db_hi) {
      uint64_t b_elem_off = (uint64_t)db * (uint64_t)d_pad;
      if (vec_dtype == DW_TYPE_F32) {
        sc = dw_score_fp32_canonical(((const float *)q_vecs) + q_elem_off,
                                     ((const float *)b_vecs) + b_elem_off,
                                     nq, b_norm[db], dim, d_pad, metric,
                                     prenorm, lane);
      } else {
        sc = dw_score_quant_safe(q_vecs, b_vecs, q_elem_off, b_elem_off,
                                 sq, b_scale[db], nq, b_norm[db], n2q,
                                 b_norm2[db], dim, vec_dtype, metric, prenorm,
                                 lane, fb_cnt);
      }
      id = db;
    }
    if (lane == 0u) {
      s_warp_cand[warp].score = sc;
      s_warp_cand[warp].id = id;
    }
    __syncthreads();
    if (tid == 0u) {
      for (uint32_t w = 0u; w < 8u; ++w) {
        if (s_warp_cand[w].id != DW_NULL_ROW) {
          dw_topk_insert_sorted(s_topk, k_eff, s_warp_cand[w], metric);
        }
      }
    }
    __syncthreads();
  }
  if (tid < k_eff) {
    uint64_t dst = ((uint64_t)q * (uint64_t)split_n + (uint64_t)sp) *
                       (uint64_t)k_eff +
                   (uint64_t)tid;
    partials[dst] = s_topk[tid];
  }
}

/* CTA-per-query merge of split_n * k_eff partials -> [Q, k_eff] (or directly R2 [Q, K]) */
/* Device-side empty-dataset fill (ZERO host staging buffer overflow!) */
static __global__ void dw_vec_fill_empty_kernel(float *out_dists,
                                                uint32_t *out_ids, uint64_t qk,
                                                float worst,
                                                int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t i = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (i >= qk) return;
  out_dists[i] = worst;
  out_ids[i] = DW_NULL_ROW;
}

/* True O(S + K log S) binary tournament-tree merge over n_groups <= 512 disjoint sorted partial lists;
 * direct cooperative copy bypass when n_groups == 1, dynamically sized to P = next_pow2(n_groups). */
static __global__ void dw_vec_merge_partials_kernel(
    const DwCand *partials, uint32_t q_cnt, uint32_t n_groups, uint32_t k_in,
    uint32_t k_out, uint32_t metric, DwCand *out_cands_opt,
    float *out_dists_opt, uint32_t *out_ids_opt, int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint32_t s_ptr[512];
  __shared__ DwCand s_tree[1024];
  __shared__ uint32_t s_grp[1024];
  __shared__ DwCand s_top[256];
  uint32_t q = blockIdx.x, tid = threadIdx.x;
  if (q >= q_cnt) return;
  float worst = dw_worst_score(metric);
  uint32_t ng = (n_groups <= 512u) ? n_groups : 512u;
  uint64_t stride_g = (uint64_t)k_in;
  uint64_t base = (uint64_t)q * (uint64_t)n_groups * stride_g;
  if (ng <= 1u) {
    if (tid < k_out) {
      DwCand c = (ng == 1u && tid < k_in) ? partials[base + (uint64_t)tid] : DwCand{worst, DW_NULL_ROW};
      uint64_t dst = (uint64_t)q * (uint64_t)k_out + (uint64_t)tid;
      if (out_cands_opt != nullptr) out_cands_opt[dst] = c;
      if (out_dists_opt != nullptr) out_dists_opt[dst] = c.score;
      if (out_ids_opt != nullptr) out_ids_opt[dst] = c.id;
    }
    return;
  }
  uint32_t P = 2u; while (P < ng) P <<= 1;
  if (tid < k_out) { s_top[tid].score = worst; s_top[tid].id = DW_NULL_ROW; }
  for (uint32_t g = tid; g < P; g += 256u) {
    s_ptr[g] = 0u;
    DwCand c = {worst, DW_NULL_ROW}; uint32_t gr = 0xFFFFFFFFu;
    if (g < ng && k_in > 0u) {
      c = partials[base + (uint64_t)g * stride_g];
      if (c.id != DW_NULL_ROW) gr = g;
    }
    s_tree[P + g] = c; s_grp[P + g] = gr;
  }
  __syncthreads();
  for (uint32_t lvl = P >> 1; lvl >= 1u; lvl >>= 1) {
    if (tid < lvl) {
      uint32_t idx = lvl + tid;
      uint32_t l = idx << 1, r = l | 1u;
      bool r_win = (s_grp[r] != 0xFFFFFFFFu) &&
                   (s_grp[l] == 0xFFFFFFFFu || dw_cand_better(s_tree[r], s_tree[l], metric));
      s_tree[idx] = r_win ? s_tree[r] : s_tree[l];
      s_grp[idx] = r_win ? s_grp[r] : s_grp[l];
    }
    __syncthreads();
  }
  if (tid == 0u) {
    for (uint32_t rank = 0u; rank < k_out; ++rank) {
      uint32_t bg = s_grp[1];
      if (bg == 0xFFFFFFFFu) break;
      s_top[rank] = s_tree[1];
      uint32_t np = ++s_ptr[bg];
      DwCand nc = {worst, DW_NULL_ROW};
      uint32_t ngr = 0xFFFFFFFFu;
      if (np < k_in) {
        nc = partials[base + (uint64_t)bg * stride_g + np];
        if (nc.id != DW_NULL_ROW) ngr = bg;
      }
      uint32_t node = P + bg;
      s_tree[node] = nc;
      s_grp[node] = ngr;
      for (node >>= 1; node >= 1u; node >>= 1) {
        uint32_t l = node << 1, r = l | 1u;
        bool r_win = (s_grp[r] != 0xFFFFFFFFu) &&
                     (s_grp[l] == 0xFFFFFFFFu || dw_cand_better(s_tree[r], s_tree[l], metric));
        s_tree[node] = r_win ? s_tree[r] : s_tree[l];
        s_grp[node] = r_win ? s_grp[r] : s_grp[l];
      }
    }
  }
  __syncthreads();
  if (tid < k_out) {
    uint64_t dst = (uint64_t)q * (uint64_t)k_out + (uint64_t)tid;
    if (out_cands_opt != nullptr) out_cands_opt[dst] = s_top[tid];
    if (out_dists_opt != nullptr) out_dists_opt[dst] = s_top[tid].score;
    if (out_ids_opt != nullptr) out_ids_opt[dst] = s_top[tid].id;
  }
}

/* Exact FP32 Top-R Re-Rank Kernel (excludes DW_NULL_ROW before gather, metric-matched!) */
static __global__ void dw_vec_rerank_fp32_kernel(
    const float *q_fp32, const float *b_fp32, const DwCand *in_r,
    uint32_t q_cnt, uint32_t dim, uint32_t d_f32, uint32_t r_cnt,
    uint32_t k_out, uint32_t metric, uint32_t prenorm,
    float *out_dists, uint32_t *out_ids, int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ DwCand s_top[256];
  __shared__ float s_nq;
  uint32_t q = blockIdx.x, tid = threadIdx.x, warp = tid >> 5, lane = tid & 31u;
  if (q >= q_cnt) return;
  float worst = dw_worst_score(metric);
  if (tid < k_out) {
    s_top[tid].score = worst;
    s_top[tid].id = DW_NULL_ROW;
  }
  const float *qv = q_fp32 + (uint64_t)q * (uint64_t)d_f32;
  if (warp == 0u) {
    float acc = 0.0f;
    for (uint32_t i = lane; i < d_f32; i += 32u) {
      float v = (i < dim) ? qv[i] : 0.0f;
      acc = fmaf(v, v, acc);
    }
    float n2 = dw_warp_sum_f32(acc);
    if (lane == 0u) s_nq = sqrtf(n2);
  }
  __syncthreads();
  __shared__ DwCand s_scored[256];
  for (uint32_t idx = warp; idx < r_cnt; idx += 8u) {
    DwCand c = in_r[(uint64_t)q * (uint64_t)r_cnt + idx];
    if (c.id == DW_NULL_ROW) {
      if (lane == 0u) { s_scored[idx].score = worst; s_scored[idx].id = DW_NULL_ROW; }
      continue;
    }
    const float *xv = b_fp32 + (uint64_t)c.id * (uint64_t)d_f32;
    float nx = 1.0f;
    if (metric == DW_METRIC_COSINE && !prenorm) {
      float acc = 0.0f;
      for (uint32_t i = lane; i < d_f32; i += 32u) {
        float v = (i < dim) ? xv[i] : 0.0f;
        acc = fmaf(v, v, acc);
      }
      nx = sqrtf(dw_warp_sum_f32(acc));
    }
    float sc = dw_score_fp32_canonical(qv, xv, s_nq, nx, dim, d_f32, metric,
                                       prenorm, lane);
    if (lane == 0u) { s_scored[idx].score = sc; s_scored[idx].id = c.id; }
  }
  __syncthreads();
  if (tid == 0u) {
    for (uint32_t idx = 0u; idx < r_cnt; ++idx) {
      if (s_scored[idx].id != DW_NULL_ROW) {
        dw_topk_insert_sorted(s_top, k_out, s_scored[idx], metric);
      }
    }
  }
  __syncthreads();
  if (tid < k_out) {
    uint64_t dst = (uint64_t)q * (uint64_t)k_out + (uint64_t)tid;
    out_dists[dst] = s_top[tid].score;
    out_ids[dst] = s_top[tid].id;
  }
}

#endif /* DW_VEC_EXACT_CUH */
