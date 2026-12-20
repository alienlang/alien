#ifndef DW_VEC_IVFPQ_CUH
#define DW_VEC_IVFPQ_CUH

#include "dw_vec_exact.cuh"

/* Validate prebuilt IVF-PQ posting IDs: live < N, pad == DW_NULL_ROW, global uniqueness */
static __global__ void dw_ivf_validate_postings_kernel(
    const uint32_t *list_offsets, const uint32_t *list_lengths,
    const uint32_t *ids, uint32_t nlist, uint32_t n_vecs, uint32_t *bitset_u32,
    DwCtrlBlock *ctrl, int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint32_t c = blockIdx.x;
  if (c >= nlist) return;
  uint32_t base = list_offsets[c];
  uint32_t len = list_lengths[c];
  uint32_t pad_len = (len + 31u) & ~31u;
  for (uint32_t i = threadIdx.x; i < pad_len; i += blockDim.x) {
    uint32_t id = ids[(uint64_t)base + i];
    if (i < len) {
      if (id >= n_vecs) {
        atomicCAS(&ctrl->device_err_word, 0u, (uint32_t)DW_ERR_INVALID_ARG);
      } else {
        uint32_t mask = 1u << (id & 31u);
        uint32_t old = atomicOr(&bitset_u32[id >> 5], mask);
        if ((old & mask) != 0u) {
          atomicCAS(&ctrl->device_err_word, 0u, (uint32_t)DW_ERR_DUPLICATE_KEY);
        }
      }
    } else {
      if (id != DW_NULL_ROW) {
        atomicCAS(&ctrl->device_err_word, 0u, (uint32_t)DW_ERR_INVALID_ARG);
      }
    }
  }
}

/* Step 1: Coarse centroid quantization (canonical FP32, writes [Q, nprobe] list IDs) */
static __global__ void dw_ivf_coarse_kernel(
    const uint8_t *q_vecs, const float *q_scale, const float *centroids,
    uint32_t q_cnt, uint32_t nlist, uint32_t dim, uint32_t d_pad,
    uint32_t d_f32, uint32_t nprobe, uint32_t vec_dtype, uint32_t metric,
    uint32_t prenorm, DwCand *out_probes, int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ DwCand s_top[256];
  __shared__ DwCand s_w[8];
  uint32_t q = blockIdx.x, tid = threadIdx.x, warp = tid >> 5, lane = tid & 31u;
  if (q >= q_cnt) return;
  float worst = dw_worst_score(metric);
  if (tid < nprobe) { s_top[tid].score = worst; s_top[tid].id = DW_NULL_ROW; }
  __syncthreads();
  uint64_t q_off = (uint64_t)q * (uint64_t)d_pad;
  float sc_q = q_scale[q];
  for (uint32_t c_base = 0u; c_base < nlist; c_base += 8u) {
    uint32_t c = c_base + warp;
    float sc = worst;
    if (c < nlist) {
      const float *cent = centroids + (uint64_t)c * (uint64_t)d_f32;
      float acc = 0.0f, n2q = 0.0f, n2c = 0.0f;
      for (uint32_t i = lane; i < dim; i += 32u) {
        float qv = sc_q * dw_load_vec_elem_f32(q_vecs, q_off + i, vec_dtype);
        float cv = cent[i];
        if (metric == DW_METRIC_L2) {
          float d = qv - cv;
          acc = fmaf(d, d, acc);
        } else {
          acc = fmaf(qv, cv, acc);
          if (metric == DW_METRIC_COSINE && !prenorm) {
            n2q = fmaf(qv, qv, n2q);
            n2c = fmaf(cv, cv, n2c);
          }
        }
      }
      acc = dw_warp_sum_f32(acc);
      if (metric == DW_METRIC_COSINE && !prenorm) {
        n2q = dw_warp_sum_f32(n2q);
        n2c = dw_warp_sum_f32(n2c);
        sc = acc / fmaxf(sqrtf(n2q) * sqrtf(n2c), 1e-12f);
      } else {
        sc = acc;
      }
    }
    if (lane == 0u) {
      s_w[warp].score = sc;
      s_w[warp].id = (c < nlist) ? c : DW_NULL_ROW;
    }
    __syncthreads();
    if (tid == 0u) {
      for (uint32_t w = 0u; w < 8u; ++w) {
        if (s_w[w].id != DW_NULL_ROW) dw_topk_insert_sorted(s_top, nprobe, s_w[w], metric);
      }
    }
    __syncthreads();
  }
  if (tid < nprobe) out_probes[(uint64_t)q * (uint64_t)nprobe + tid] = s_top[tid];
}

/* Step 3: Per-Probe ADC Scan over 32-interleaved postings (supports DIRECT & RESIDUAL L2/IP/COSINE,
   including cross-list <q, centroid_c> term for residual IP/Cosine!) */
static __global__ void dw_ivf_adc_probe_kernel(
    const uint8_t *q_vecs, const float *q_scale, const float *centroids,
    const float *codebooks, const uint32_t *list_offsets,
    const uint32_t *list_lengths, const uint8_t *codes, const uint32_t *ids,
    const DwCand *probes, uint32_t q_cnt, uint32_t nprobe, uint32_t dim,
    uint32_t d_pad, uint32_t d_f32, uint32_t m_sub, uint32_t r_cnt,
    uint32_t vec_dtype, uint32_t metric, uint32_t ivf_mode,
    float *l2_lut_buf, DwCand *partials, int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ DwCand s_top[256];
  __shared__ DwCand s_lane_cands[32];
  __shared__ float s_q_cent_dot;
  uint32_t total_jobs = q_cnt * nprobe;
  uint32_t tid = threadIdx.x;
  uint32_t d_sub = dim / m_sub;
  float worst = dw_worst_score(metric);
  float *my_lut = l2_lut_buf + (uint64_t)blockIdx.x * (uint64_t)m_sub * 256u;
  for (uint32_t job = blockIdx.x; job < total_jobs; job += gridDim.x) {
    uint32_t q = job / nprobe;
    uint32_t p_ord = job % nprobe;
    uint32_t c = probes[(uint64_t)q * (uint64_t)nprobe + p_ord].id;
    if (tid < r_cnt) { s_top[tid].score = worst; s_top[tid].id = DW_NULL_ROW; }
    if (tid == 0u) s_q_cent_dot = 0.0f;
    __syncthreads();
    if (c != DW_NULL_ROW && list_lengths[c] > 0u) {
      uint64_t q_off = (uint64_t)q * (uint64_t)d_pad;
      float sc_q = q_scale[q];
      const float *cent = centroids + (uint64_t)c * (uint64_t)d_f32;
      /* Compute cross-list <q, centroid_c> for residual IP/Cosine */
      if (ivf_mode == DW_IVF_RESIDUAL && metric != DW_METRIC_L2 && tid == 0u) {
        float qcd = 0.0f;
        for (uint32_t i = 0u; i < dim; ++i) {
          float qv = sc_q * dw_load_vec_elem_f32(q_vecs, q_off + i, vec_dtype);
          qcd = fmaf(qv, cent[i], qcd);
        }
        s_q_cent_dot = qcd;
      }
      /* Build FP32 LUT[m][256] in reserved per-CTA slice (blockIdx.x < DW_PLAN_MAX_CTAS) */
      uint32_t lut_entries = m_sub * 256u;
      for (uint32_t e = tid; e < lut_entries; e += blockDim.x) {
        uint32_t m = e >> 8, cw = e & 255u;
        const float *cb = codebooks + ((uint64_t)m * 256u + cw) * (uint64_t)d_sub;
        float acc = 0.0f;
        uint32_t d0 = m * d_sub;
        for (uint32_t j = 0u; j < d_sub; ++j) {
          float qv = sc_q * dw_load_vec_elem_f32(q_vecs, q_off + d0 + j, vec_dtype);
          if (metric == DW_METRIC_L2) {
            float target = (ivf_mode == DW_IVF_RESIDUAL) ? (qv - cent[d0 + j]) : qv;
            float diff = target - cb[j];
            acc = fmaf(diff, diff, acc);
          } else {
            acc = fmaf(qv, cb[j], acc);
          }
        }
        my_lut[e] = acc;
      }
      __syncthreads();
      /* Scan 32-interleaved groups */
      uint32_t row_base = list_offsets[c];
      uint32_t len = list_lengths[c];
      uint32_t n_groups = (len + 31u) >> 5;
      float qcd = s_q_cent_dot;
      for (uint32_t g = 0u; g < n_groups; ++g) {
        if (tid < 32u) {
          uint32_t id = ids[(uint64_t)row_base + (uint64_t)g * 32u + tid];
          float sc = worst;
          if (id != DW_NULL_ROW) {
            sc = (ivf_mode == DW_IVF_RESIDUAL && metric != DW_METRIC_L2) ? qcd : 0.0f;
            for (uint32_t m = 0u; m < m_sub; ++m) {
              uint64_t code_idx = (uint64_t)row_base * (uint64_t)m_sub +
                                  ((uint64_t)g * (uint64_t)m_sub + m) * 32u + tid;
              uint8_t code = codes[code_idx];
              sc += my_lut[m * 256u + code];
            }
          }
          s_lane_cands[tid].score = sc;
          s_lane_cands[tid].id = id;
        }
        __syncthreads();
        if (tid == 0u) {
          for (uint32_t l = 0u; l < 32u; ++l) {
            if (s_lane_cands[l].id != DW_NULL_ROW) {
              dw_topk_insert_sorted(s_top, r_cnt, s_lane_cands[l], metric);
            }
          }
        }
        __syncthreads();
      }
    }
    if (tid < r_cnt) {
      uint64_t dst = ((uint64_t)q * (uint64_t)nprobe + (uint64_t)p_ord) *
                         (uint64_t)r_cnt +
                     (uint64_t)tid;
      partials[dst] = s_top[tid];
    }
    __syncthreads();
  }
}

#endif /* DW_VEC_IVFPQ_CUH */
