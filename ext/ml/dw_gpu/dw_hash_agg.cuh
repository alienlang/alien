#ifndef DW_HASH_AGG_CUH
#define DW_HASH_AGG_CUH

#include "dw_engine_internal.cuh"

/* 224-byte global group-by entry matching DW_PLAN_AGG_ENTRY_BYTES = 224 */
struct DwAggSlot {
  uint64_t key;
  uint64_t group_row_count;
  uint64_t flags; /* bit 0 = occupied */
  struct {
    unsigned long long lo;
    long long hi;
    uint64_t non_null_cnt;
  } aggs[8];
};

static_assert(sizeof(DwAggSlot) == 216u || sizeof(DwAggSlot) <= DW_PLAN_AGG_ENTRY_BYTES,
              "DwAggSlot must fit in DW_PLAN_AGG_ENTRY_BYTES (224 B)");

__device__ __forceinline__ void dw_atomic_add_f64(double *addr, double val) {
  atomicAdd(addr, val);
}

__device__ __forceinline__ void dw_atomic_min_f64(double *addr, double val,
                                                  uint32_t nan_policy) {
  if (isnan(val) && nan_policy == DW_AGG_SKIP_NAN) return;
  unsigned long long *u = (unsigned long long *)addr;
  unsigned long long old = atomicAdd(u, 0ULL), assumed;
  do {
    assumed = old;
    double cur = __longlong_as_double((long long)assumed);
    double nxt = cur;
    if (isnan(val)) {
      nxt = __longlong_as_double(0x7FF8000000000000LL);
    } else if (isnan(cur)) {
      nxt = (nan_policy == DW_AGG_SQL_NAN) ? cur : val;
    } else {
      double vv = (val == 0.0) ? 0.0 : val;
      double cc = (cur == 0.0) ? 0.0 : cur;
      nxt = (vv < cc) ? vv : cc;
    }
    old = atomicCAS(u, assumed, (unsigned long long)__double_as_longlong(nxt));
  } while (assumed != old);
}

__device__ __forceinline__ void dw_atomic_max_f64(double *addr, double val,
                                                  uint32_t nan_policy) {
  if (isnan(val) && nan_policy == DW_AGG_SKIP_NAN) return;
  unsigned long long *u = (unsigned long long *)addr;
  unsigned long long old = atomicAdd(u, 0ULL), assumed;
  do {
    assumed = old;
    double cur = __longlong_as_double((long long)assumed);
    double nxt = cur;
    if (isnan(val)) {
      nxt = __longlong_as_double(0x7FF8000000000000LL);
    } else if (isnan(cur)) {
      nxt = (nan_policy == DW_AGG_SQL_NAN) ? cur : val;
    } else {
      double vv = (val == 0.0) ? 0.0 : val;
      double cc = (cur == 0.0) ? 0.0 : cur;
      nxt = (vv > cc) ? vv : cc;
    }
    old = atomicCAS(u, assumed, (unsigned long long)__double_as_longlong(nxt));
  } while (assumed != old);
}

static __global__ void dw_agg_init_slots_kernel(DwAggSlot *slots, uint64_t n_slots,
                                         uint32_t kb, uint32_t n_aggs,
                                         const uint32_t *agg_ops,
                                         const uint32_t *val_dtypes,
                                         int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t i = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (i >= n_slots) return;
  slots[i].key = (kb == 4u) ? (uint64_t)DW_EMPTY_KEY_32 : DW_EMPTY_KEY_64;
  slots[i].group_row_count = 0u;
  slots[i].flags = 0u;
  for (uint32_t a = 0u; a < n_aggs; ++a) {
    slots[i].aggs[a].lo = 0ULL;
    slots[i].aggs[a].hi = 0LL;
    slots[i].aggs[a].non_null_cnt = 0u;
    uint32_t op = agg_ops[a], dt = val_dtypes[a];
    bool is_fp = (dt == DW_TYPE_F32 || dt == DW_TYPE_F64);
    if (op == DW_AGG_MIN) {
      if (is_fp) {
        double inf = INFINITY;
        slots[i].aggs[a].lo = (unsigned long long)__double_as_longlong(inf);
      } else {
        slots[i].aggs[a].lo = (unsigned long long)INT64_MAX;
      }
    } else if (op == DW_AGG_MAX) {
      if (is_fp) {
        double ninf = -INFINITY;
        slots[i].aggs[a].lo = (unsigned long long)__double_as_longlong(ninf);
      } else {
        slots[i].aggs[a].lo = (unsigned long long)INT64_MIN;
      }
    }
  }
}

struct DwAggDevArgs {
  const uint8_t *key_data;
  const uint32_t *key_valid;
  uint32_t key_dtype;
  uint32_t kb;
  uint32_t n_aggs;
  uint32_t nan_policy;
  const uint8_t *val_data[8];
  const uint32_t *val_valid[8];
  uint32_t val_dtype[8];
  uint32_t agg_ops[8];
};

__device__ __forceinline__ void dw_agg_update_slot(DwAggSlot *slot,
                                                   const DwAggDevArgs &a,
                                                   uint64_t r) {
  atomicAdd((unsigned long long *)&slot->group_row_count, 1ULL);
  for (uint32_t k = 0u; k < a.n_aggs; ++k) {
    uint32_t op = a.agg_ops[k];
    if (op == DW_AGG_COUNT_STAR) continue;
    bool v_ok = (a.val_valid[k] == nullptr) ||
                (((a.val_valid[k][r >> 5] >> (r & 31u)) & 1u) != 0u);
    if (!v_ok) continue;
    atomicAdd((unsigned long long *)&slot->aggs[k].non_null_cnt, 1ULL);
    if (op == DW_AGG_COUNT_COL) continue;
    uint32_t dt = a.val_dtype[k];
    if (dt == DW_TYPE_I32 || dt == DW_TYPE_I64) {
      int64_t v = (dt == DW_TYPE_I32)
                      ? (int64_t)((const int32_t *)a.val_data[k])[r]
                      : ((const int64_t *)a.val_data[k])[r];
      if (op == DW_AGG_SUM || op == DW_AGG_AVG) {
        dw_atomic_add_i128_i64(&slot->aggs[k].lo, &slot->aggs[k].hi, v);
      } else if (op == DW_AGG_MIN) {
        atomicMin((long long *)&slot->aggs[k].lo, (long long)v);
      } else if (op == DW_AGG_MAX) {
        atomicMax((long long *)&slot->aggs[k].lo, (long long)v);
      }
    } else if (dt == DW_TYPE_F32 || dt == DW_TYPE_F64) {
      double v = (dt == DW_TYPE_F32)
                     ? (double)((const float *)a.val_data[k])[r]
                     : ((const double *)a.val_data[k])[r];
      double *dptr = (double *)&slot->aggs[k].lo;
      if (op == DW_AGG_SUM || op == DW_AGG_AVG) {
        dw_atomic_add_f64(dptr, v);
      } else if (op == DW_AGG_MIN) {
        if (!isnan(v)) atomicAdd((unsigned long long *)&slot->aggs[k].hi, 1ULL);
        dw_atomic_min_f64(dptr, v, a.nan_policy);
      } else if (op == DW_AGG_MAX) {
        if (!isnan(v)) atomicAdd((unsigned long long *)&slot->aggs[k].hi, 1ULL);
        dw_atomic_max_f64(dptr, v, a.nan_policy);
      }
    }
  }
}

/* Phase A: Global Hash Aggregation into A_work + R3.null_group_slot */
static __global__ void dw_agg_phase_a_kernel(DwAggDevArgs a, uint64_t n_rows,
                                      uint64_t cap_g, uint64_t hash_seed,
                                      DwAggSlot *slots, DwAggSlot *null_slot,
                                      DwCtrlBlock *ctrl,
                                      int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t r = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (r >= n_rows) return;
  bool k_null = (a.key_valid != nullptr) &&
                (((a.key_valid[r >> 5] >> (r & 31u)) & 1u) == 0u);
  if (k_null) {
    atomicOr((unsigned long long *)&null_slot->flags, 1ULL);
    dw_agg_update_slot(null_slot, a, r);
    return;
  }
  uint64_t key = 0u;
  if (a.key_dtype == DW_TYPE_F32) {
    float fv = ((const float *)a.key_data)[r];
    if (isnan(fv)) key = 0x7FC00000u;
    else key = (uint64_t)__float_as_uint(fv == 0.0f ? 0.0f : fv);
  } else if (a.key_dtype == DW_TYPE_F64) {
    double dv = ((const double *)a.key_data)[r];
    if (isnan(dv)) key = 0x7FF8000000000000ULL;
    else key = (uint64_t)__double_as_longlong(dv == 0.0 ? 0.0 : dv);
  } else {
    key = (a.kb == 4u) ? (uint64_t)((const uint32_t *)a.key_data)[r]
                       : ((const uint64_t *)a.key_data)[r];
  }
  bool is_sent = (a.kb == 4u) ? ((uint32_t)key == DW_EMPTY_KEY_32)
                              : (key == DW_EMPTY_KEY_64);
  if (is_sent) {
    atomicOr((unsigned long long *)&slots[cap_g].flags, 1ULL);
    dw_agg_update_slot(&slots[cap_g], a, r);
    return;
  }
  uint64_t mask = cap_g - 1u;
  uint64_t home = dw_mix64_local(key, hash_seed) & mask;
  uint64_t empty_k = (a.kb == 4u) ? (uint64_t)DW_EMPTY_KEY_32 : DW_EMPTY_KEY_64;
  for (uint64_t step = 0u; step < cap_g; ++step) {
    uint64_t s = (home + step) & mask;
    unsigned long long prev = atomicCAS(
        (unsigned long long *)&slots[s].key, (unsigned long long)empty_k,
        (unsigned long long)key);
    if (prev == (unsigned long long)empty_k || prev == (unsigned long long)key) {
      atomicOr((unsigned long long *)&slots[s].flags, 1ULL);
      dw_agg_update_slot(&slots[s], a, r);
      return;
    }
  }
  atomicCAS(&ctrl->device_err_word, 0u, (uint32_t)DW_ERR_OUT_CAPACITY);
}

/* Phase B (parallel): count active groups and validate 128-bit integer SUM overflow */
static __global__ void dw_agg_phase_b_validate_kernel(
    const DwAggSlot *slots, uint64_t cap_g, const DwAggSlot *null_slot,
    uint32_t n_aggs, const uint32_t *agg_ops, const uint32_t *val_dtypes,
    DwCtrlBlock *ctrl, uint64_t *out_total_groups, int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint32_t s_w[8];
  uint32_t tid = threadIdx.x, warp = tid >> 5, lane = tid & 31u;
  uint64_t n_tot = cap_g + 2u;
  uint32_t my_cnt = 0u;
  for (uint64_t s = (uint64_t)blockIdx.x * blockDim.x + tid; s < n_tot;
       s += (uint64_t)gridDim.x * blockDim.x) {
    const DwAggSlot *g = (s <= cap_g) ? &slots[s] : null_slot;
    if ((g->flags & 1ULL) == 0ULL) continue;
    my_cnt++;
    for (uint32_t k = 0u; k < n_aggs; ++k) {
      if (agg_ops[k] == DW_AGG_SUM &&
          (val_dtypes[k] == DW_TYPE_I32 || val_dtypes[k] == DW_TYPE_I64)) {
        int64_t lo_s = (int64_t)g->aggs[k].lo;
        int64_t hi_s = (int64_t)g->aggs[k].hi;
        int64_t expect_hi = (lo_s < 0) ? -1LL : 0LL;
        if (hi_s != expect_hi) {
          atomicCAS(&ctrl->device_err_word, 0u, (uint32_t)DW_ERR_OVERFLOW);
        }
      }
    }
  }
  for (int off = 16; off > 0; off >>= 1) my_cnt += __shfl_down_sync(0xFFFFFFFFu, my_cnt, off);
  if (lane == 0u) s_w[warp] = my_cnt;
  __syncthreads();
  if (tid == 0u) {
    uint64_t blk_sum = 0ULL;
    for (uint32_t w = 0u; w < 8u; ++w) blk_sum += (uint64_t)s_w[w];
    if (blk_sum > 0ULL) atomicAdd((unsigned long long *)out_total_groups, (unsigned long long)blk_sum);
  }
}

/* Phase C (parallel): Commit finalized outputs across all active slots */
static __global__ void dw_agg_phase_c_commit_kernel(
    const DwAggSlot *slots, uint64_t cap_g, const DwAggSlot *null_slot,
    uint32_t kb, uint32_t n_aggs, uint32_t nan_policy,
    const uint32_t *agg_ops, const uint32_t *val_dtypes, uint64_t *dst_cursor,
    uint8_t *out_key, uint32_t *out_key_valid, uint8_t *out_vals[8],
    uint32_t *out_val_valid[8], int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t n_tot = cap_g + 2u;
  for (uint64_t s = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x; s < n_tot;
       s += (uint64_t)gridDim.x * blockDim.x) {
    bool is_null_g = (s == cap_g + 1u);
    const DwAggSlot *g = is_null_g ? null_slot : &slots[s];
    if ((g->flags & 1ULL) == 0ULL) continue;
    uint64_t dst = (uint64_t)atomicAdd((unsigned long long *)dst_cursor, 1ULL);
    if (kb == 4u) ((uint32_t *)out_key)[dst] = is_null_g ? 0u : (uint32_t)g->key;
    else ((uint64_t *)out_key)[dst] = is_null_g ? 0ULL : g->key;
    if (out_key_valid != nullptr && !is_null_g) {
      atomicOr(&out_key_valid[dst >> 5], (1u << (dst & 31u)));
    }
    for (uint32_t k = 0u; k < n_aggs; ++k) {
      uint32_t op = agg_ops[k], dt = val_dtypes[k];
      uint64_t nn = g->aggs[k].non_null_cnt;
      bool valid_out = (op == DW_AGG_COUNT_STAR || op == DW_AGG_COUNT_COL) || (nn > 0u);
      if (out_val_valid[k] != nullptr && valid_out) {
        atomicOr(&out_val_valid[k][dst >> 5], (1u << (dst & 31u)));
      }
      if (op == DW_AGG_COUNT_STAR) {
        ((int64_t *)out_vals[k])[dst] = (int64_t)g->group_row_count;
      } else if (op == DW_AGG_COUNT_COL) {
        ((int64_t *)out_vals[k])[dst] = (int64_t)nn;
      } else if (!valid_out) {
        ((uint64_t *)out_vals[k])[dst] = 0ULL;
      } else if (op == DW_AGG_AVG) {
        double num = 0.0;
        if (dt == DW_TYPE_I32 || dt == DW_TYPE_I64) {
          uint64_t lo = (uint64_t)g->aggs[k].lo;
          int64_t hi = (int64_t)g->aggs[k].hi;
          if (hi < 0) {
            uint64_t m_lo = ~lo + 1ULL;
            uint64_t m_hi = (uint64_t)(~hi) + (m_lo == 0ULL ? 1ULL : 0ULL);
            num = -((double)m_hi * 18446744073709551616.0 + (double)m_lo);
          } else {
            num = (double)hi * 18446744073709551616.0 + (double)lo;
          }
        } else {
          num = __longlong_as_double((long long)g->aggs[k].lo);
        }
        ((double *)out_vals[k])[dst] = num / (double)nn;
      } else if (dt == DW_TYPE_I32 || dt == DW_TYPE_I64) {
        ((int64_t *)out_vals[k])[dst] = (int64_t)g->aggs[k].lo;
      } else if ((op == DW_AGG_MIN || op == DW_AGG_MAX) &&
                 nan_policy == DW_AGG_SKIP_NAN && g->aggs[k].hi == 0LL) {
        ((double *)out_vals[k])[dst] = __longlong_as_double(0x7FF8000000000000LL);
      } else {
        ((double *)out_vals[k])[dst] =
            __longlong_as_double((long long)g->aggs[k].lo);
      }
    }
  }
}

#endif /* DW_HASH_AGG_CUH */
