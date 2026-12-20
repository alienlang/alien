#ifndef DW_TPCH_FUSED_CUH
#define DW_TPCH_FUSED_CUH

#include "dw_hash_join.cuh"

/* TPC-H Q6: 1994-01-01 (8766) <= shipdate < 1995-01-01 (9131), 0.05 <= disc <= 0.07, qty < 24.
 * (TPC-H Q1/Q9/CB1/CB2 fused pipelines are deferred post-v1 and return DW_ERR_UNSUPPORTED.) */
static __global__ void dw_tpch_q6_partials_kernel(
    const int32_t *shipdate, const uint32_t *v_ship,
    const double *discount, const uint32_t *v_disc,
    const double *quantity, const uint32_t *v_qty,
    const double *extprice, const uint32_t *v_ext,
    uint64_t n_rows, double *cta_partials, int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ double s_warp[8];
  uint32_t tid = threadIdx.x, warp = tid >> 5, lane = tid & 31u;
  uint64_t grid_warps = (uint64_t)gridDim.x * 8u;
  uint64_t gw = (uint64_t)blockIdx.x * 8u + warp;
  uint64_t rows_per_w = (n_rows + grid_warps - 1u) / grid_warps;
  uint64_t lo = gw * rows_per_w;
  uint64_t hi = lo + rows_per_w;
  if (hi > n_rows) hi = n_rows;
  double acc = 0.0;
  for (uint64_t r = lo + lane; r < hi; r += 32u) {
    bool ok = (v_ship == nullptr || ((v_ship[r >> 5] >> (r & 31u)) & 1u)) &&
              (v_disc == nullptr || ((v_disc[r >> 5] >> (r & 31u)) & 1u)) &&
              (v_qty == nullptr || ((v_qty[r >> 5] >> (r & 31u)) & 1u)) &&
              (v_ext == nullptr || ((v_ext[r >> 5] >> (r & 31u)) & 1u));
    if (ok) {
      int32_t sd = shipdate[r];
      double d = discount[r], q = quantity[r];
      if (sd >= 8766 && sd < 9131 && d >= 0.05 && d <= 0.07 && q < 24.0) {
        acc = __dadd_rn(acc, __dmul_rn(extprice[r], d));
      }
    }
  }
  acc = dw_warp_sum_f64(acc);
  if (lane == 0u) s_warp[warp] = acc;
  __syncthreads();
  if (tid == 0u) {
    double a0 = __dadd_rn(s_warp[0], s_warp[1]);
    double a1 = __dadd_rn(s_warp[2], s_warp[3]);
    double a2 = __dadd_rn(s_warp[4], s_warp[5]);
    double a3 = __dadd_rn(s_warp[6], s_warp[7]);
    cta_partials[blockIdx.x] = __dadd_rn(__dadd_rn(a0, a1), __dadd_rn(a2, a3));
  }
}

static __global__ void dw_tpch_q6_finalize_kernel(const double *cta_partials,
                                                  uint32_t n_ctas, double *out_rev,
                                                  int early_exit_warmup) {
  if (early_exit_warmup) return;
  if (blockIdx.x == 0u && threadIdx.x == 0u) {
    double sum = 0.0;
    for (uint32_t c = 0u; c < n_ctas; ++c) sum = __dadd_rn(sum, cta_partials[c]);
    *out_rev = sum;
  }
}

#endif /* DW_TPCH_FUSED_CUH */
