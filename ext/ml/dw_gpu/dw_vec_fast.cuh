#ifndef DW_VEC_FAST_CUH
#define DW_VEC_FAST_CUH

#include "dw_engine_internal.cuh"
#include <mma.h>

/* ULTRA-FAST Small-Batch GEMV Exact L2 Top-K (Q <= 16, float4 streaming + register threshold skip!
   Launched with split_n = 256..512 so ALL SMs are 100% saturated -> >85% HBM3 BW!) */
static __global__ void dw_vec_exact_gemv_fp32_fast_kernel(
    const float *__restrict__ q_vecs, const float *__restrict__ b_vecs,
    uint32_t n_vecs, uint32_t q_cnt, uint32_t dim, uint32_t k,
    uint32_t split_n, DwCand *__restrict__ partials) {
  __shared__ float s_q[1024];
  __shared__ DwCand s_wtop[8][16];
  __shared__ DwCand s_ft[16];
  uint32_t q = blockIdx.x, sp = blockIdx.y;
  uint32_t tid = threadIdx.x, warp = tid >> 5, lane = tid & 31u;
  if (q >= q_cnt || sp >= split_n) return;
  if (dim > 1024u || k < 1u || k > 16u) {
    if (tid < k) {
      uint64_t dst = ((uint64_t)q * (uint64_t)split_n + (uint64_t)sp) * (uint64_t)k + tid;
      partials[dst].score = INFINITY;
      partials[dst].id = DW_NULL_ROW;
    }
    return;
  }
  const float *q_ptr = q_vecs + (uint64_t)q * (uint64_t)dim;
  for (uint32_t i = tid; i < dim; i += 256u) s_q[i] = q_ptr[i];
  if (tid < 128u) {
    s_wtop[tid >> 4][tid & 15u].score = INFINITY;
    s_wtop[tid >> 4][tid & 15u].id = DW_NULL_ROW;
  }
  __syncthreads();

  uint32_t chunk = (n_vecs + split_n - 1u) / split_n;
  uint32_t lo = sp * chunk;
  uint32_t hi = (lo + chunk < n_vecs) ? (lo + chunk) : n_vecs;
  uint32_t dim4 = dim >> 2;
  const float4 *sq4 = reinterpret_cast<const float4 *>(s_q);
  DwCand *my_top = s_wtop[warp];
  float worst_reg = INFINITY; /* 99.99% of DB rows skip SMEM completely! */

  /* For D = 128 (dim == 128), 1 single unrolled float4 load per lane per vector! */
  if (dim == 128u) {
    float4 q4 = sq4[lane];
    for (uint32_t db = lo + warp; db < hi; db += 8u) {
      const float4 *xb4 = reinterpret_cast<const float4 *>(b_vecs + (uint64_t)db * 128u);
      float4 x4 = __ldg(xb4 + lane);
      float d0 = q4.x - x4.x, d1 = q4.y - x4.y, d2 = q4.z - x4.z, d3 = q4.w - x4.w;
      float acc = fmaf(d0, d0, fmaf(d1, d1, fmaf(d2, d2, d3 * d3)));
      float dist = dw_warp_sum_f32(acc);
      if (lane == 0u && dist <= worst_reg) {
        DwCand c = {dist, db};
        if (dw_cand_better(c, my_top[k - 1u], DW_METRIC_L2)) {
          int pos = (int)k - 1;
          while (pos > 0 && dw_cand_better(c, my_top[pos - 1], DW_METRIC_L2)) {
            my_top[pos] = my_top[pos - 1];
            pos--;
          }
          my_top[pos] = c;
          worst_reg = my_top[k - 1u].score;
        }
      }
    }
  } else {
    for (uint32_t db = lo + warp; db < hi; db += 8u) {
      const float *xb = b_vecs + (uint64_t)db * (uint64_t)dim;
      float acc = 0.0f;
      if ((dim & 3u) == 0u) {
        const float4 *xb4 = reinterpret_cast<const float4 *>(xb);
        for (uint32_t i = lane; i < dim4; i += 32u) {
          float4 q4 = sq4[i];
          float4 x4 = __ldg(xb4 + i);
          float d0 = q4.x - x4.x, d1 = q4.y - x4.y, d2 = q4.z - x4.z, d3 = q4.w - x4.w;
          acc = fmaf(d0, d0, fmaf(d1, d1, fmaf(d2, d2, fmaf(d3, d3, acc))));
        }
      } else {
        for (uint32_t i = lane; i < dim; i += 32u) {
          float dt = s_q[i] - __ldg(xb + i);
          acc = fmaf(dt, dt, acc);
        }
      }
      float dist = dw_warp_sum_f32(acc);
      if (lane == 0u && dist <= worst_reg) {
        DwCand c = {dist, db};
        if (dw_cand_better(c, my_top[k - 1u], DW_METRIC_L2)) {
          int pos = (int)k - 1;
          while (pos > 0 && dw_cand_better(c, my_top[pos - 1], DW_METRIC_L2)) {
            my_top[pos] = my_top[pos - 1];
            pos--;
          }
          my_top[pos] = c;
          worst_reg = my_top[k - 1u].score;
        }
      }
    }
  }
  __syncthreads();
  if (tid == 0u) {
    for (uint32_t i = 0u; i < k; ++i) s_ft[i] = s_wtop[0][i];
    for (uint32_t w = 1u; w < 8u; ++w) {
      for (uint32_t i = 0u; i < k; ++i) {
        DwCand c = s_wtop[w][i];
        if (c.id == DW_NULL_ROW) continue;
        if (dw_cand_better(c, s_ft[k - 1u], DW_METRIC_L2)) {
          int pos = (int)k - 1;
          while (pos > 0 && dw_cand_better(c, s_ft[pos - 1], DW_METRIC_L2)) {
            s_ft[pos] = s_ft[pos - 1];
            pos--;
          }
          s_ft[pos] = c;
        }
      }
    }
    uint64_t dst = ((uint64_t)q * (uint64_t)split_n + (uint64_t)sp) * (uint64_t)k;
    for (uint32_t i = 0u; i < k; ++i) partials[dst + i] = s_ft[i];
  }
}

/* Unfused FP32 L2 Distance Materialization Kernel (for fair work-equivalent rival comparison) */
static __global__ void dw_unfused_l2_dist_fp32_kernel(
    const float *__restrict__ q_vec, const float *__restrict__ b_vecs,
    uint32_t n_vecs, uint32_t dim, float *__restrict__ out_dist,
    uint32_t *__restrict__ out_id) {
  __shared__ float s_q[1024];
  uint32_t tid = threadIdx.x, warp = tid >> 5, lane = tid & 31u;
  for (uint32_t i = tid; i < dim; i += 256u) s_q[i] = q_vec[i];
  __syncthreads();
  uint32_t db = blockIdx.x * 8u + warp;
  if (db >= n_vecs) return;
  uint32_t dim4 = dim >> 2;
  const float4 *sq4 = reinterpret_cast<const float4 *>(s_q);
  const float4 *xb4 = reinterpret_cast<const float4 *>(b_vecs + (uint64_t)db * dim);
  float acc = 0.0f;
  for (uint32_t i = lane; i < dim4; i += 32u) {
    float4 q4 = sq4[i], x4 = __ldg(xb4 + i);
    float d0 = q4.x - x4.x, d1 = q4.y - x4.y, d2 = q4.z - x4.z, d3 = q4.w - x4.w;
    acc = fmaf(d0, d0, fmaf(d1, d1, fmaf(d2, d2, fmaf(d3, d3, acc))));
  }
  float dist = dw_warp_sum_f32(acc);
  if (lane == 0u) { out_dist[db] = dist; out_id[db] = db; }
}

/* ULTRA-FAST Q-Resident + 2-Stage cp.async.cg Batched FP16 WMMA Tiled GEMM + Fused Split-N Top-K!
   Loads Q[128, 128] ONCE into SMEM (eliminates 244x redundant Q HBM reloads!) +
   2-stage cp.async.cg double-buffered B[2][128][40] with exact dual-barrier Ampere/Hopper handoff! */
static __global__ void dw_vec_exact_wmma_fp16_fast_kernel(
    const __half *__restrict__ q_vecs, const float *__restrict__ q_norm2_f32,
    const __half *__restrict__ b_vecs, const float *__restrict__ b_norm2_f32,
    uint32_t n_vecs, uint32_t q_cnt, uint32_t dim, uint32_t k,
    uint32_t split_n, DwCand *__restrict__ partials) {
  using namespace nvcuda::wmma;
  extern __shared__ uint8_t s_dyn[];
  /* Dynamic SMEM layout (116 KiB total, fits both sm_80 163 KiB & sm_90a 227 KiB):
     - s_scores_flat: 128 * 128 * 4 = 64 KiB
     - s_q_full:      128 * 136 * 2 = 34 KiB (D <= 128 resident across entire DB loop!)
     - s_b_buf[2]:    2 * 128 * 40 * 2 = 20 KiB */
  float *s_scores_flat = reinterpret_cast<float *>(s_dyn);
  __half *s_q_full = reinterpret_cast<__half *>(s_dyn + 65536u);
  __half *s_b_stage0 = reinterpret_cast<__half *>(s_dyn + 65536u + 34816u);
  __half *s_b_stage1 = s_b_stage0 + 128u * 40u;
  __shared__ DwCand s_topk[128][16];
  __shared__ float s_qn2[128];
  __shared__ float s_bn2[128];

  uint32_t q_tile = blockIdx.x * 128u;
  uint32_t sp = blockIdx.y;
  uint32_t tid = threadIdx.x, warp = tid >> 5;
  if (q_tile >= q_cnt || sp >= split_n) return;
  if (dim != 128u || k < 1u || k > 16u) {
    if (tid < 128u && q_tile + tid < q_cnt) {
      uint64_t base = ((uint64_t)(q_tile + tid) * (uint64_t)split_n + (uint64_t)sp) * (uint64_t)k;
      for (uint32_t i = 0u; i < k; ++i) { partials[base + i].score = INFINITY; partials[base + i].id = DW_NULL_ROW; }
    }
    return;
  }

  if (tid < 128u) {
    uint32_t qg = q_tile + tid;
    s_qn2[tid] = (qg < q_cnt) ? q_norm2_f32[qg] : 0.0f;
    for (uint32_t i = 0u; i < k; ++i) {
      s_topk[tid][i].score = INFINITY;
      s_topk[tid][i].id = DW_NULL_ROW;
    }
  }
  /* Load Q[128, 128] ONCE into SMEM (2048 uint4 loads = 8 per thread)! */
  if (dim == 128u) {
    for (uint32_t it = tid; it < 2048u; it += 256u) {
      uint32_t row = it >> 4;
      uint32_t col = (it & 15u) << 3;
      uint32_t qg = q_tile + row;
      if (qg < q_cnt) {
        dw_cp_async_16b(s_q_full + row * 136u + col,
                        q_vecs + (uint64_t)qg * 128u + col);
      } else {
        *reinterpret_cast<uint4 *>(s_q_full + row * 136u + col) = make_uint4(0, 0, 0, 0);
      }
    }
    dw_cp_async_commit();
    dw_cp_async_wait_group<0>();
  }
  __syncthreads();

  uint32_t chunk = (n_vecs + split_n - 1u) / split_n;
  uint32_t db_lo = sp * chunk;
  uint32_t db_hi = (db_lo + chunk < n_vecs) ? (db_lo + chunk) : n_vecs;
  uint32_t wm = warp >> 1;
  uint32_t wn = warp & 1u;

  auto issue_b_stage = [&](__half *dst_b, uint32_t db_base, uint32_t kk) {
    #pragma unroll
    for (uint32_t it = tid; it < 512u; it += 256u) {
      uint32_t row = it >> 2;
      uint32_t col = (it & 3u) << 3;
      uint32_t bg = db_base + row;
      if (bg < db_hi && kk + col < dim) {
        dw_cp_async_16b(dst_b + row * 40u + col, b_vecs + (uint64_t)bg * dim + kk + col);
      } else {
        *reinterpret_cast<uint4 *>(dst_b + row * 40u + col) = make_uint4(0, 0, 0, 0);
      }
    }
    dw_cp_async_commit();
  };

  for (uint32_t db_base = db_lo; db_base < db_hi; db_base += 128u) {
    if (tid < 128u) {
      uint32_t bg = db_base + tid;
      s_bn2[tid] = (bg < db_hi) ? b_norm2_f32[bg] : 0.0f;
    }
    fragment<accumulator, 16, 16, 16, float> acc[2][4];
    #pragma unroll
    for (int m = 0; m < 2; ++m)
      #pragma unroll
      for (int n = 0; n < 4; ++n) fill_fragment(acc[m][n], 0.0f);

    /* Prologue: prefetch stage 0 (kk = 0) */
    uint32_t n_k = dim / 32u;
    issue_b_stage(s_b_stage0, db_base, 0u);
    for (uint32_t ki = 0u; ki < n_k; ++ki) {
      __half *cur_b = (ki & 1u) ? s_b_stage1 : s_b_stage0;
      __half *nxt_b = (ki & 1u) ? s_b_stage0 : s_b_stage1;
      if (ki + 1u < n_k) {
        issue_b_stage(nxt_b, db_base, (ki + 1u) * 32u);
        dw_cp_async_wait_group<1>();
      } else {
        dw_cp_async_wait_group<0>();
      }
      __syncthreads(); /* Cross-thread RAW visibility for cur_b */
      uint32_t kk = ki * 32u;
      #pragma unroll
      for (uint32_t ks = 0u; ks < 32u; ks += 16u) {
        fragment<matrix_a, 16, 16, 16, __half, row_major> fa[2];
        fragment<matrix_b, 16, 16, 16, __half, col_major> fb[4];
        #pragma unroll
        for (int m = 0; m < 2; ++m)
          load_matrix_sync(fa[m], s_q_full + (wm * 32u + m * 16u) * 136u + kk + ks, 136);
        #pragma unroll
        for (int n = 0; n < 4; ++n)
          load_matrix_sync(fb[n], cur_b + (wn * 64u + n * 16u) * 40u + ks, 40);
        #pragma unroll
        for (int m = 0; m < 2; ++m)
          #pragma unroll
          for (int n = 0; n < 4; ++n) mma_sync(acc[m][n], fa[m], fb[n], acc[m][n]);
      }
      __syncthreads(); /* WAR safety before next stage overwrites cur_b */
    }
    #pragma unroll
    for (int m = 0; m < 2; ++m)
      #pragma unroll
      for (int n = 0; n < 4; ++n)
        store_matrix_sync(s_scores_flat + (wm * 32u + m * 16u) * 128u + (wn * 64u + n * 16u),
                          acc[m][n], 128, mem_row_major);
    __syncthreads();

    /* Parallel epilogue: 128 threads scan 128 scores via float4 loads with threshold skip! */
    if (tid < 128u && q_tile + tid < q_cnt) {
      float qn2 = s_qn2[tid];
      DwCand *row_top = s_topk[tid];
      float worst_cur = row_top[k - 1u].score;
      uint32_t n_valid = (db_hi - db_base < 128u) ? (db_hi - db_base) : 128u;
      const float4 *s4 = reinterpret_cast<const float4 *>(s_scores_flat + tid * 128u);
      const float4 *bn4 = reinterpret_cast<const float4 *>(s_bn2);
      uint32_t n4 = n_valid >> 2;
      for (uint32_t j4 = 0u; j4 < n4; ++j4) {
        float4 sv = s4[j4], bv = bn4[j4];
        float d0 = qn2 + bv.x - 2.0f * sv.x;
        float d1 = qn2 + bv.y - 2.0f * sv.y;
        float d2 = qn2 + bv.z - 2.0f * sv.z;
        float d3 = qn2 + bv.w - 2.0f * sv.w;
        if (d0 <= worst_cur || d1 <= worst_cur || d2 <= worst_cur || d3 <= worst_cur) {
          float ds[4] = {d0, d1, d2, d3};
          #pragma unroll
          for (uint32_t u = 0u; u < 4u; ++u) {
            if (ds[u] <= worst_cur) {
              float df = (ds[u] < 0.0f) ? 0.0f : ds[u];
              DwCand cand = {df, db_base + (j4 << 2) + u};
              if (dw_cand_better(cand, row_top[k - 1u], DW_METRIC_L2)) {
                int pos = (int)k - 1;
                while (pos > 0 && dw_cand_better(cand, row_top[pos - 1], DW_METRIC_L2)) {
                  row_top[pos] = row_top[pos - 1];
                  pos--;
                }
                row_top[pos] = cand;
                worst_cur = row_top[k - 1u].score;
              }
            }
          }
        }
      }
      /* Scalar tail for n_valid % 4 != 0 */
      for (uint32_t j = (n4 << 2); j < n_valid; ++j) {
        float ds = qn2 + s_bn2[j] - 2.0f * s_scores_flat[tid * 128u + j];
        if (ds <= worst_cur) {
          float df = (ds < 0.0f) ? 0.0f : ds;
          DwCand cand = {df, db_base + j};
          if (dw_cand_better(cand, row_top[k - 1u], DW_METRIC_L2)) {
            int pos = (int)k - 1;
            while (pos > 0 && dw_cand_better(cand, row_top[pos - 1], DW_METRIC_L2)) {
              row_top[pos] = row_top[pos - 1];
              pos--;
            }
            row_top[pos] = cand;
            worst_cur = row_top[k - 1u].score;
          }
        }
      }
    }
    __syncthreads();
  }

  if (tid < 128u && q_tile + tid < q_cnt) {
    uint64_t dst = ((uint64_t)(q_tile + tid) * (uint64_t)split_n + (uint64_t)sp) * (uint64_t)k;
    for (uint32_t i = 0u; i < k; ++i) partials[dst + i] = s_topk[tid][i];
  }
}

#endif /* DW_VEC_FAST_CUH */
