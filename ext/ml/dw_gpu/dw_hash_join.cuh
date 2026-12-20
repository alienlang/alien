#ifndef DW_HASH_JOIN_CUH
#define DW_HASH_JOIN_CUH

#include "dw_engine_internal.cuh"

/* Canonicalize FP join keys (-0.0 -> +0.0) and report NaN as non-matching */
__device__ __forceinline__ bool dw_load_canon_join_key(const uint8_t *col,
                                                       uint64_t row,
                                                       uint32_t dtype,
                                                       uint32_t kb,
                                                       uint64_t *out_key) {
  if (dtype == DW_TYPE_F32) {
    float v = ((const float *)col)[row];
    if (isnan(v)) return false;
    if (v == 0.0f) v = 0.0f;
    *out_key = (uint64_t)__float_as_uint(v);
    return true;
  }
  if (dtype == DW_TYPE_F64) {
    double v = ((const double *)col)[row];
    if (isnan(v)) return false;
    if (v == 0.0) v = 0.0;
    *out_key = (uint64_t)__double_as_longlong(v);
    return true;
  }
  *out_key = (kb == 4u) ? (uint64_t)((const uint32_t *)col)[row]
                        : ((const uint64_t *)col)[row];
  return true;
}

__device__ __forceinline__ bool dw_is_empty_sentinel(uint64_t key, uint32_t kb) {
  return (kb == 4u) ? ((uint32_t)key == DW_EMPTY_KEY_32)
                    : (key == DW_EMPTY_KEY_64);
}

/* Fill bucket_keys with width-specific empty sentinel and zero bucket_counts */
static __global__ void dw_hash_init_kernel(uint8_t *bucket_keys,
                                    uint32_t *bucket_counts, uint64_t n_slots,
                                    uint32_t kb, int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t i = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (i >= n_slots) return;
  if (kb == 4u) ((uint32_t *)bucket_keys)[i] = DW_EMPTY_KEY_32;
  else ((uint64_t *)bucket_keys)[i] = DW_EMPTY_KEY_64;
  bucket_counts[i] = 0u;
}

/* Tier A Build Pass 1: key-deduplicated insert + bucket_counts + unique_keys check */
static __global__ void dw_join_build_p1_kernel(
    const uint8_t *build_keys, const uint32_t *build_valid, uint64_t n_build,
    uint32_t key_dtype, uint32_t kb, uint64_t cap, uint64_t hash_seed,
    uint32_t unique_keys, uint8_t *bucket_keys, uint32_t *bucket_counts,
    uint32_t *row_slots, DwCtrlBlock *ctrl, int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t r = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (r >= n_build) return;
  if (build_valid != nullptr &&
      (((build_valid[r >> 5] >> (r & 31u)) & 1u) == 0u)) {
    row_slots[r] = DW_NULL_ROW;
    return;
  }
  uint64_t key = 0u;
  if (!dw_load_canon_join_key(build_keys, r, key_dtype, kb, &key)) {
    row_slots[r] = DW_NULL_ROW;
    return;
  }
  uint64_t slot = cap;
  if (!dw_is_empty_sentinel(key, kb)) {
    uint64_t mask = cap - 1u;
    uint64_t home = dw_mix64_local(key, hash_seed) & mask;
    for (uint64_t step = 0u; step < cap; ++step) {
      uint64_t s = (home + step) & mask;
      if (kb == 4u) {
        uint32_t k32 = (uint32_t)key;
        uint32_t prev = atomicCAS(&((uint32_t *)bucket_keys)[s],
                                  DW_EMPTY_KEY_32, k32);
        if (prev == DW_EMPTY_KEY_32 || prev == k32) {
          slot = s;
          break;
        }
      } else {
        unsigned long long prev = atomicCAS(
            &((unsigned long long *)bucket_keys)[s],
            (unsigned long long)DW_EMPTY_KEY_64, (unsigned long long)key);
        if (prev == (unsigned long long)DW_EMPTY_KEY_64 ||
            prev == (unsigned long long)key) {
          slot = s;
          break;
        }
      }
    }
  }
  row_slots[r] = (uint32_t)slot;
  uint32_t old_cnt = atomicAdd(&bucket_counts[slot], 1u);
  if (unique_keys && old_cnt >= 1u) {
    atomicCAS(&ctrl->device_err_word, 0u, (uint32_t)DW_ERR_DUPLICATE_KEY);
  }
}

/* Build Pass 2: parallel atomic CSR scatter across all build rows */
static __global__ void dw_join_build_csr_kernel(const uint32_t *row_slots,
                                         uint64_t n_build,
                                         uint32_t *bucket_cursors,
                                         uint32_t *csr_rows,
                                         int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t r = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (r >= n_build) return;
  uint32_t s = row_slots[r];
  if (s != DW_NULL_ROW) {
    uint32_t pos = atomicAdd(&bucket_cursors[s], 1u);
    csr_rows[pos] = (uint32_t)r;
  }
}

/* Deterministic multimap CSR build: prep (slot_id, row_id) for O(N) GPU-parallel stable 4-pass radix grouping */
static __global__ void dw_join_prep_det_radix_kernel(const uint32_t *row_slots,
                                                     uint64_t n_build,
                                                     uint64_t *keys_out,
                                                     uint32_t *vals_out,
                                                     int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t r = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (r >= n_build) return;
  keys_out[r] = (uint64_t)row_slots[r];
  vals_out[r] = (uint32_t)r;
}

static __global__ void dw_join_copy_det_csr_kernel(const uint64_t *sorted_slots,
                                                   const uint32_t *sorted_rows,
                                                   uint64_t n_build,
                                                   uint32_t *csr_rows,
                                                   int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t r = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (r < n_build && sorted_slots[r] != (uint64_t)DW_NULL_ROW) {
    csr_rows[r] = sorted_rows[r];
  }
}

/* Lookup helper returning bucket slot (or DW_NULL_ROW if not found) */
__device__ __forceinline__ uint32_t dw_hash_lookup(
    uint64_t key, uint32_t kb, uint64_t cap, uint64_t hash_seed,
    const uint8_t *bucket_keys, const uint32_t *bucket_counts) {
  if (dw_is_empty_sentinel(key, kb)) {
    return (bucket_counts[cap] > 0u) ? (uint32_t)cap : DW_NULL_ROW;
  }
  uint64_t mask = cap - 1u;
  uint64_t home = dw_mix64_local(key, hash_seed) & mask;
  for (uint64_t step = 0u; step < cap; ++step) {
    uint64_t s = (home + step) & mask;
    if (kb == 4u) {
      uint32_t cur = ((const uint32_t *)bucket_keys)[s];
      if (cur == DW_EMPTY_KEY_32) return DW_NULL_ROW;
      if (cur == (uint32_t)key) return (uint32_t)s;
    } else {
      uint64_t cur = ((const uint64_t *)bucket_keys)[s];
      if (cur == DW_EMPTY_KEY_64) return DW_NULL_ROW;
      if (cur == key) return (uint32_t)s;
    }
  }
  return DW_NULL_ROW;
}

/* Probe Phase 1: compute exact per-probe emit count match_count[orig_probe_row] */
static __global__ void dw_join_probe_count_kernel(
    const uint8_t *probe_keys, const uint32_t *probe_valid, uint64_t n_probe,
    uint32_t key_dtype, uint32_t kb, uint64_t cap, uint64_t hash_seed,
    uint32_t join_mode, const uint8_t *bucket_keys,
    const uint32_t *bucket_counts, uint32_t *match_count,
    int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t r = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (r >= n_probe) return;
  bool is_null = (probe_valid != nullptr) &&
                 (((probe_valid[r >> 5] >> (r & 31u)) & 1u) == 0u);
  uint32_t cnt = 0u;
  uint64_t key = 0u;
  if (!is_null && dw_load_canon_join_key(probe_keys, r, key_dtype, kb, &key)) {
    uint32_t s = dw_hash_lookup(key, kb, cap, hash_seed, bucket_keys, bucket_counts);
    if (s != DW_NULL_ROW) cnt = bucket_counts[s];
  }
  uint32_t emit = 0u;
  switch (join_mode) {
    case DW_JOIN_INNER: emit = cnt; break;
    case DW_JOIN_LEFT_OUTER: emit = (cnt == 0u) ? 1u : cnt; break;
    case DW_JOIN_LEFT_SEMI: emit = (cnt > 0u) ? 1u : 0u; break;
    case DW_JOIN_LEFT_ANTI: emit = (cnt == 0u) ? 1u : 0u; break;
    default: emit = 0u; break;
  }
  match_count[r] = emit;
}

/* Probe scan uses dw_par_scan_launch (mode=2) + dw_scan_cap_check_kernel from dw_par_scan.cuh */

/* Probe Phase 2: materialize exact pairs using out_offsets[r] */
static __global__ void dw_join_probe_emit_kernel(
    const uint8_t *probe_keys, const uint32_t *probe_valid, uint64_t n_probe,
    uint32_t key_dtype, uint32_t kb, uint64_t cap, uint64_t hash_seed,
    uint32_t join_mode, const uint8_t *bucket_keys,
    const uint32_t *bucket_counts, const uint32_t *bucket_offsets,
    const uint32_t *csr_rows, const uint64_t *out_offsets,
    uint32_t *out_probe_rows, uint32_t *out_build_rows,
    uint32_t *out_build_valid, int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t r = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (r >= n_probe) return;
  bool is_null = (probe_valid != nullptr) &&
                 (((probe_valid[r >> 5] >> (r & 31u)) & 1u) == 0u);
  uint32_t s = DW_NULL_ROW;
  uint32_t cnt = 0u;
  uint64_t key = 0u;
  if (!is_null && dw_load_canon_join_key(probe_keys, r, key_dtype, kb, &key)) {
    s = dw_hash_lookup(key, kb, cap, hash_seed, bucket_keys, bucket_counts);
    if (s != DW_NULL_ROW) cnt = bucket_counts[s];
  }
  uint64_t dst = out_offsets[r];
  if (join_mode == DW_JOIN_INNER) {
    if (cnt > 0u) {
      uint32_t off = bucket_offsets[s];
      for (uint32_t j = 0u; j < cnt; ++j) {
        out_probe_rows[dst + j] = (uint32_t)r;
        out_build_rows[dst + j] = csr_rows[off + j];
      }
    }
  } else if (join_mode == DW_JOIN_LEFT_OUTER) {
    if (cnt == 0u) {
      out_probe_rows[dst] = (uint32_t)r;
      out_build_rows[dst] = DW_NULL_ROW;
    } else {
      uint32_t off = bucket_offsets[s];
      for (uint32_t j = 0u; j < cnt; ++j) {
        uint64_t p = dst + j;
        out_probe_rows[p] = (uint32_t)r;
        out_build_rows[p] = csr_rows[off + j];
        if (out_build_valid != nullptr) atomicOr(&out_build_valid[p >> 5], 1u << (p & 31u));
      }
    }
  } else if (join_mode == DW_JOIN_LEFT_SEMI) {
    if (cnt > 0u) out_probe_rows[dst] = (uint32_t)r;
  } else if (join_mode == DW_JOIN_LEFT_ANTI) {
    if (cnt == 0u) out_probe_rows[dst] = (uint32_t)r;
  }
}

#endif /* DW_HASH_JOIN_CUH */
