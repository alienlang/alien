#ifndef DW_SCAN_FILTER_CUH
#define DW_SCAN_FILTER_CUH

#include "dw_engine_internal.cuh"

/* Kleene 3VL result: 0 = FALSE, 1 = TRUE, 2 = UNKNOWN */
__device__ __forceinline__ uint8_t dw_k3_not(uint8_t a) {
  return (a == 2u) ? 2u : (uint8_t)(1u - a);
}
__device__ __forceinline__ uint8_t dw_k3_and(uint8_t a, uint8_t b) {
  if (a == 0u || b == 0u) return 0u;
  return (a == 1u && b == 1u) ? 1u : 2u;
}
__device__ __forceinline__ uint8_t dw_k3_or(uint8_t a, uint8_t b) {
  if (a == 1u || b == 1u) return 1u;
  return (a == 0u && b == 0u) ? 0u : 2u;
}

struct DwFilterDevArgs {
  const uint8_t *col_data[8];
  const uint32_t *col_valid[8];
  uint32_t col_dtype[8];
  uint32_t op_codes[8];
  uint64_t u_lo[8];
  uint64_t u_hi[8];
  double f_lo[8];
  double f_hi[8];
  uint32_t n_preds;
  uint32_t combine_mode;
};

__device__ __forceinline__ uint8_t dw_eval_leaf(const DwFilterDevArgs &a,
                                                uint32_t p, uint64_t row) {
  uint32_t op = a.op_codes[p];
  bool valid = true;
  if (a.col_valid[p] != nullptr) {
    valid = ((a.col_valid[p][row >> 5] >> (row & 31u)) & 1u) != 0u;
  }
  if (op == DW_PRED_IS_NULL) return valid ? 0u : 1u;
  if (op == DW_PRED_IS_NOT_NULL) return valid ? 1u : 0u;
  if (!valid) return 2u;
  uint32_t dt = a.col_dtype[p];
  if (dt == DW_TYPE_I32 || dt == DW_TYPE_I64) {
    int64_t v = (dt == DW_TYPE_I32)
                    ? (int64_t)((const int32_t *)a.col_data[p])[row]
                    : ((const int64_t *)a.col_data[p])[row];
    int64_t lo = (int64_t)a.u_lo[p], hi = (int64_t)a.u_hi[p];
    switch (op) {
      case DW_PRED_EQ: return v == lo ? 1u : 0u;
      case DW_PRED_NE: return v != lo ? 1u : 0u;
      case DW_PRED_LT: return v < lo ? 1u : 0u;
      case DW_PRED_LE: return v <= lo ? 1u : 0u;
      case DW_PRED_GT: return v > lo ? 1u : 0u;
      case DW_PRED_GE: return v >= lo ? 1u : 0u;
      case DW_PRED_BETWEEN: return (v >= lo && v <= hi) ? 1u : 0u;
      default: return 0u;
    }
  } else if (dt == DW_TYPE_U32 || dt == DW_TYPE_U64) {
    uint64_t v = (dt == DW_TYPE_U32)
                     ? (uint64_t)((const uint32_t *)a.col_data[p])[row]
                     : ((const uint64_t *)a.col_data[p])[row];
    uint64_t lo = a.u_lo[p], hi = a.u_hi[p];
    switch (op) {
      case DW_PRED_EQ: return v == lo ? 1u : 0u;
      case DW_PRED_NE: return v != lo ? 1u : 0u;
      case DW_PRED_LT: return v < lo ? 1u : 0u;
      case DW_PRED_LE: return v <= lo ? 1u : 0u;
      case DW_PRED_GT: return v > lo ? 1u : 0u;
      case DW_PRED_GE: return v >= lo ? 1u : 0u;
      case DW_PRED_BETWEEN: return (v >= lo && v <= hi) ? 1u : 0u;
      default: return 0u;
    }
  } else if (dt == DW_TYPE_F32 || dt == DW_TYPE_F64) {
    double v = (dt == DW_TYPE_F32)
                   ? (double)((const float *)a.col_data[p])[row]
                   : ((const double *)a.col_data[p])[row];
    double lo = a.f_lo[p], hi = a.f_hi[p];
    if (isnan(v)) return (op == DW_PRED_NE) ? 1u : 0u;
    switch (op) {
      case DW_PRED_EQ: return v == lo ? 1u : 0u;
      case DW_PRED_NE: return v != lo ? 1u : 0u;
      case DW_PRED_LT: return v < lo ? 1u : 0u;
      case DW_PRED_LE: return v <= lo ? 1u : 0u;
      case DW_PRED_GT: return v > lo ? 1u : 0u;
      case DW_PRED_GE: return v >= lo ? 1u : 0u;
      case DW_PRED_BETWEEN: return (v >= lo && v <= hi) ? 1u : 0u;
      default: return 0u;
    }
  }
  return 0u;
}

__device__ __forceinline__ bool dw_eval_filter_row(const DwFilterDevArgs &a,
                                                   uint64_t row) {
  if (a.n_preds == 0u) return true;
  uint8_t acc = dw_eval_leaf(a, 0u, row);
  for (uint32_t p = 1u; p < a.n_preds; ++p) {
    uint8_t cur = dw_eval_leaf(a, p, row);
    acc = (a.combine_mode == DW_COMBINE_OR) ? dw_k3_or(acc, cur)
                                            : dw_k3_and(acc, cur);
  }
  return acc == 1u;
}

/* Default 3-step zero-spin Filter: Step 1 per-tile count (TILE = 4096) */
static __global__ void dw_filter_count_kernel(DwFilterDevArgs args, uint64_t n_rows,
                                       uint64_t *tile_agg,
                                       int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint32_t s_warp[8];
  uint64_t tile_base = (uint64_t)blockIdx.x * (uint64_t)DW_PLAN_FILTER_TILE;
  uint32_t tid = threadIdx.x;
  uint32_t warp = tid >> 5, lane = tid & 31u;
  uint32_t local_cnt = 0u;
  for (uint32_t off = tid; off < DW_PLAN_FILTER_TILE; off += 256u) {
    uint64_t r = tile_base + off;
    bool keep = (r < n_rows) && dw_eval_filter_row(args, r);
    uint32_t m = __ballot_sync(0xFFFFFFFFu, keep);
    if (lane == 0u) local_cnt += __popc(m);
  }
  if (lane == 0u) s_warp[warp] = local_cnt;
  __syncthreads();
  if (tid == 0u) {
    uint64_t tot = 0u;
    for (uint32_t w = 0u; w < 8u; ++w) tot += s_warp[w];
    tile_agg[blockIdx.x] = tot;
  }
}

/* Step 2 uses dw_par_scan_launch from dw_par_scan.cuh (multi-block parallel exclusive scan). */

/* Default 3-step zero-spin Filter: Step 3 exact order-preserving scatter */
static __global__ void dw_filter_scatter_kernel(DwFilterDevArgs args, uint64_t n_rows,
                                         const uint64_t *tile_pref,
                                         uint32_t *out_idx,
                                         int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint32_t s_warp_cnt[8];
  __shared__ uint32_t s_warp_off[8];
  uint64_t tile_base = (uint64_t)blockIdx.x * (uint64_t)DW_PLAN_FILTER_TILE;
  uint32_t tid = threadIdx.x;
  uint32_t warp = tid >> 5, lane = tid & 31u;
  uint64_t base_out = tile_pref[blockIdx.x];
  /* Process 16 sequential chunks of 256 rows so output stays strictly ascending! */
  for (uint32_t chunk = 0u; chunk < DW_PLAN_FILTER_TILE; chunk += 256u) {
    uint64_t r = tile_base + chunk + tid;
    bool keep = (r < n_rows) && dw_eval_filter_row(args, r);
    uint32_t mask = __ballot_sync(0xFFFFFFFFu, keep);
    uint32_t lane_rank = __popc(mask & ((1u << lane) - 1u));
    if (lane == 0u) s_warp_cnt[warp] = __popc(mask);
    __syncthreads();
    if (tid == 0u) {
      uint32_t run = 0u;
      for (uint32_t w = 0u; w < 8u; ++w) {
        s_warp_off[w] = run;
        run += s_warp_cnt[w];
      }
    }
    __syncthreads();
    if (keep) {
      out_idx[base_out + s_warp_off[warp] + lane_rank] = (uint32_t)r;
    }
    uint64_t chunk_tot = (uint64_t)(s_warp_off[7] + s_warp_cnt[7]);
    __syncthreads();
    base_out += chunk_tot;
  }
}

/* Opt-in DW_FLAG_ENABLE_LOOKBACK persistent-ticket single-pass warp-32 decoupled lookback */
static __global__ void dw_filter_lookback_kernel(DwFilterDevArgs args, uint64_t n_rows,
                                          uint32_t num_tiles,
                                          DwCtrlBlock *ctrl, uint32_t *status,
                                          uint64_t *agg, uint64_t *pref,
                                          uint32_t *out_idx,
                                          int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint32_t s_tile_id;
  __shared__ uint32_t s_warp_cnt[8];
  __shared__ uint32_t s_warp_off[8];
  __shared__ uint64_t s_excl_pref;
  uint32_t tid = threadIdx.x;
  uint32_t warp = tid >> 5, lane = tid & 31u;
  while (true) {
    if (tid == 0u) s_tile_id = atomicAdd(&ctrl->tile_counter, 1u);
    __syncthreads();
    uint32_t tile_id = s_tile_id;
    if (tile_id >= num_tiles) break;
    uint64_t tile_base = (uint64_t)tile_id * (uint64_t)DW_PLAN_FILTER_TILE;
    /* Pass A: count surviving rows in tile */
    uint32_t local_cnt = 0u;
    for (uint32_t off = tid; off < DW_PLAN_FILTER_TILE; off += 256u) {
      uint64_t r = tile_base + off;
      bool keep = (r < n_rows) && dw_eval_filter_row(args, r);
      uint32_t m = __ballot_sync(0xFFFFFFFFu, keep);
      if (lane == 0u) local_cnt += __popc(m);
    }
    if (lane == 0u) s_warp_cnt[warp] = local_cnt;
    __syncthreads();
    if (tid == 0u) {
      uint64_t tot = 0u;
      for (uint32_t w = 0u; w < 8u; ++w) tot += s_warp_cnt[w];
      agg[tile_id] = tot;
      dw_st_release_u32(&status[tile_id], DW_STATUS_AGGREGATE);
    }
    /* Warp-32 decoupled lookback with exact unchanged-cur retry rule */
    if (warp == 0u) {
      uint64_t excl = 0u;
      int64_t cur = (int64_t)tile_id - 1;
      while (cur >= 0) {
        int64_t idx = cur - (int64_t)lane;
        uint32_t st = (idx >= 0) ? dw_ld_acquire_u32(&status[idx])
                                 : DW_STATUS_PREFIX;
        uint32_t inv_m = __ballot_sync(0xFFFFFFFFu, st == DW_STATUS_INVALID);
        uint32_t pref_m = __ballot_sync(0xFFFFFFFFu, st == DW_STATUS_PREFIX);
        if (inv_m != 0u && (pref_m == 0u || __ffs(inv_m) < __ffs(pref_m))) {
          /* Retry exact same window from UNCHANGED cur with ZERO mutation! */
          __nanosleep(64u);
          continue;
        }
        if (pref_m != 0u) {
          uint32_t p = (uint32_t)(__ffs(pref_m) - 1);
          uint64_t val = 0u;
          if (lane < p && idx >= 0) val = agg[idx];
          else if (lane == p && idx >= 0) val = pref[idx];
          excl += (uint64_t)dw_warp_sum_f64((double)val); /* exact <= 2^53 */
          break;
        } else {
          uint64_t val = (idx >= 0) ? agg[idx] : 0u;
          excl += (uint64_t)dw_warp_sum_f64((double)val);
          cur -= 32;
        }
      }
      if (lane == 0u) {
        s_excl_pref = excl;
        pref[tile_id] = excl + agg[tile_id];
        dw_st_release_u32(&status[tile_id], DW_STATUS_PREFIX);
      }
    }
    __syncthreads();
    /* Pass B: scatter in exact ascending row order */
    uint64_t base_out = s_excl_pref;
    for (uint32_t chunk = 0u; chunk < DW_PLAN_FILTER_TILE; chunk += 256u) {
      uint64_t r = tile_base + chunk + tid;
      bool keep = (r < n_rows) && dw_eval_filter_row(args, r);
      uint32_t mask = __ballot_sync(0xFFFFFFFFu, keep);
      uint32_t lane_rank = __popc(mask & ((1u << lane) - 1u));
      if (lane == 0u) s_warp_cnt[warp] = __popc(mask);
      __syncthreads();
      if (tid == 0u) {
        uint32_t run = 0u;
        for (uint32_t w = 0u; w < 8u; ++w) {
          s_warp_off[w] = run;
          run += s_warp_cnt[w];
        }
      }
      __syncthreads();
      if (keep) {
        out_idx[base_out + s_warp_off[warp] + lane_rank] = (uint32_t)r;
      }
      uint64_t chunk_tot = (uint64_t)(s_warp_off[7] + s_warp_cnt[7]);
      __syncthreads();
      base_out += chunk_tot;
    }
  }
}

#endif /* DW_SCAN_FILTER_CUH */
