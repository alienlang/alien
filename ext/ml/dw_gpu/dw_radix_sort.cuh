#ifndef DW_RADIX_SORT_CUH
#define DW_RADIX_SORT_CUH

#include "dw_engine_internal.cuh"

/* Encode arbitrary supported key dtype into ascending sortable uint64_t */
__device__ __forceinline__ uint64_t dw_encode_sort_key(
    const uint8_t *in_key, uint64_t row, uint32_t dtype, uint32_t sort_flags) {
  uint64_t enc = 0ULL;
  bool desc = (sort_flags & DW_SORT_DESCENDING) != 0u;
  bool sql_f = (sort_flags & DW_SORT_SQL_CANONICAL) != 0u;
  switch (dtype) {
    case DW_TYPE_U32:
      enc = (uint64_t)((const uint32_t *)in_key)[row];
      return desc ? (0xFFFFFFFFULL - enc) : enc;
    case DW_TYPE_I32: {
      uint32_t b = ((const uint32_t *)in_key)[row] ^ 0x80000000u;
      return desc ? (0xFFFFFFFFULL - (uint64_t)b) : (uint64_t)b;
    }
    case DW_TYPE_F32: {
      uint32_t b = ((const uint32_t *)in_key)[row];
      uint32_t e = sql_f ? dw_enc_f32_sql(b) : dw_enc_f32_ieee(b);
      return desc ? (0xFFFFFFFFULL - (uint64_t)e) : (uint64_t)e;
    }
    case DW_TYPE_U64:
      enc = ((const uint64_t *)in_key)[row];
      return desc ? ~enc : enc;
    case DW_TYPE_I64:
      enc = ((const uint64_t *)in_key)[row] ^ 0x8000000000000000ULL;
      return desc ? ~enc : enc;
    case DW_TYPE_F64: {
      uint64_t b = ((const uint64_t *)in_key)[row];
      uint64_t e = sql_f ? dw_enc_f64_sql(b) : dw_enc_f64_ieee(b);
      return desc ? ~e : e;
    }
    default:
      return 0ULL;
  }
}

/* Step 1 (non-nullable fast path) */
static __global__ void dw_radix_prep_nonnull_kernel(
    const uint8_t *in_key, uint64_t n_rows, uint32_t key_dtype,
    uint32_t sort_flags, uint64_t *enc_keys, uint32_t *perm_ids,
    uint64_t *out_n_valid, int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t i = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (i < n_rows) {
    enc_keys[i] = dw_encode_sort_key(in_key, i, key_dtype, sort_flags);
    perm_ids[i] = (uint32_t)i;
  }
  if (blockIdx.x == 0u && threadIdx.x == 0u) *out_n_valid = n_rows;
}

/* Nullable Step 1a: parallel valid-row count per 256-row block */
static __global__ void dw_radix_null_count_kernel(const uint32_t *in_key_valid,
                                                  uint64_t n_rows,
                                                  uint64_t *blk_valid_cnt,
                                                  int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint32_t s_w[8];
  uint64_t i = (uint64_t)blockIdx.x * 256u + (uint64_t)threadIdx.x;
  uint32_t lane = threadIdx.x & 31u, warp = threadIdx.x >> 5;
  bool kv = (i < n_rows) && (((in_key_valid[i >> 5] >> (i & 31u)) & 1u) != 0u);
  uint32_t m = __ballot_sync(0xFFFFFFFFu, kv);
  if (lane == 0u) s_w[warp] = __popc(m);
  __syncthreads();
  if (threadIdx.x == 0u) {
    uint64_t tot = 0ULL;
    for (uint32_t w = 0u; w < 8u; ++w) tot += (uint64_t)s_w[w];
    blk_valid_cnt[blockIdx.x] = tot;
  }
}

/* Nullable Step 1b: parallel order-preserving partition of valid & null rows */
static __global__ void dw_radix_null_scatter_kernel(
    const uint8_t *in_key, const uint32_t *in_key_valid,
    const uint8_t *in_val, const uint32_t *in_val_valid,
    uint64_t n_rows, uint32_t key_dtype, uint32_t val_bytes,
    uint32_t has_val, uint32_t sort_flags, const uint64_t *blk_valid_pref,
    const uint64_t *n_valid_ptr, uint64_t *enc_keys, uint32_t *perm_ids,
    uint8_t *out_key, uint8_t *out_val, uint8_t *val_valid_bytes,
    int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint32_t s_vcnt[8], s_voff[8], s_ncnt[8], s_noff[8];
  uint32_t tid = threadIdx.x, warp = tid >> 5, lane = tid & 31u;
  uint64_t blk_base = (uint64_t)blockIdx.x * 256u;
  uint64_t i = blk_base + (uint64_t)tid;
  bool in_b = (i < n_rows);
  bool kv = in_b && (((in_key_valid[i >> 5] >> (i & 31u)) & 1u) != 0u);
  bool kn = in_b && !kv;
  uint32_t mv = __ballot_sync(0xFFFFFFFFu, kv);
  uint32_t mn = __ballot_sync(0xFFFFFFFFu, kn);
  uint32_t vr = __popc(mv & ((1u << lane) - 1u));
  uint32_t nr = __popc(mn & ((1u << lane) - 1u));
  if (lane == 0u) { s_vcnt[warp] = __popc(mv); s_ncnt[warp] = __popc(mn); }
  __syncthreads();
  if (tid == 0u) {
    uint32_t rv = 0u, rn = 0u;
    for (uint32_t w = 0u; w < 8u; ++w) {
      s_voff[w] = rv; rv += s_vcnt[w];
      s_noff[w] = rn; rn += s_ncnt[w];
    }
  }
  __syncthreads();
  if (!in_b) return;
  uint64_t v_base = blk_valid_pref[blockIdx.x];
  uint64_t n_base = blk_base - v_base;
  if (kv) {
    uint64_t vi = v_base + (uint64_t)s_voff[warp] + (uint64_t)vr;
    enc_keys[vi] = dw_encode_sort_key(in_key, i, key_dtype, sort_flags);
    perm_ids[vi] = (uint32_t)i;
  } else {
    bool nulls_first = (sort_flags & DW_SORT_NULLS_FIRST) != 0u;
    uint64_t null_dst = nulls_first ? 0ULL : *n_valid_ptr;
    uint64_t dst = null_dst + n_base + (uint64_t)s_noff[warp] + (uint64_t)nr;
    uint32_t kb = dw_dtype_bytes(key_dtype);
    for (uint32_t b = 0u; b < kb; ++b) out_key[dst * kb + b] = in_key[i * kb + b];
    if (has_val) {
      for (uint32_t b = 0u; b < val_bytes; ++b) out_val[dst * val_bytes + b] = in_val[i * val_bytes + b];
      if (in_val_valid != nullptr) {
        val_valid_bytes[dst] = (uint8_t)((in_val_valid[i >> 5] >> (i & 31u)) & 1u);
      }
    }
  }
}

/* Nullable Step 1c: parallel output key validity bitmap writer */
static __global__ void dw_radix_write_valid_words_kernel(
    uint64_t n_rows, const uint64_t *n_valid_ptr, uint32_t sort_flags,
    uint32_t *out_key_valid, int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t w = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  uint64_t n_words = (n_rows + 31u) >> 5;
  if (w >= n_words) return;
  uint64_t n_valid = *n_valid_ptr;
  uint64_t v_lo = ((sort_flags & DW_SORT_NULLS_FIRST) != 0u) ? (n_rows - n_valid) : 0ULL;
  uint64_t v_hi = v_lo + n_valid;
  uint32_t mask = 0u;
  for (uint32_t b = 0u; b < 32u; ++b) {
    uint64_t r = (w << 5) + (uint64_t)b;
    if (r < n_rows && r >= v_lo && r < v_hi) mask |= (1u << b);
  }
  out_key_valid[w] = mask;
}

/* 8-bit Tile Histogram (TILE = 4096, 256 threads -> 16 keys/thread, 0 spills!) */
static __global__ void dw_radix_tile_hist_8b_kernel(const uint64_t *keys,
                                             uint64_t n_valid, uint32_t shift,
                                             uint32_t *tile_hist,
                                             int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint32_t s_hist[256];
  uint32_t tid = threadIdx.x;
  s_hist[tid] = 0u;
  __syncthreads();
  uint64_t base = (uint64_t)blockIdx.x * (uint64_t)DW_PLAN_SORT_TILE_MIN;
  for (uint32_t off = tid; off < DW_PLAN_SORT_TILE_MIN; off += 256u) {
    uint64_t idx = base + off;
    if (idx < n_valid) {
      uint32_t d = (uint32_t)((keys[idx] >> shift) & 0xFFULL);
      atomicAdd(&s_hist[d], 1u);
    }
  }
  __syncthreads();
  tile_hist[(uint64_t)blockIdx.x * 256u + tid] = s_hist[tid];
}

/* 8-bit Exclusive Scan across tiles & 256 bins (256 threads, zero spin!) */
static __global__ void dw_radix_scan_8b_kernel(uint32_t *tile_hist,
                                        uint64_t *tile_bin_off,
                                        uint32_t num_tiles,
                                        int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint64_t s_bin_tot[256];
  __shared__ uint64_t s_bin_base[256];
  uint32_t d = threadIdx.x;
  uint64_t run = 0u;
  for (uint32_t t = 0u; t < num_tiles; ++t) {
    tile_bin_off[(uint64_t)t * 256u + d] = run;
    run += (uint64_t)tile_hist[(uint64_t)t * 256u + d];
  }
  s_bin_tot[d] = run;
  __syncthreads();
  if (d == 0u) {
    uint64_t g = 0u;
    for (uint32_t b = 0u; b < 256u; ++b) {
      s_bin_base[b] = g;
      g += s_bin_tot[b];
    }
  }
  __syncthreads();
  uint64_t base = s_bin_base[d];
  for (uint32_t t = 0u; t < num_tiles; ++t) {
    tile_bin_off[(uint64_t)t * 256u + d] += base;
  }
}

/* 8-bit Order-Preserving Stable Scatter: dst = global_prefix + tile_bin_off + local_rank!
   Uses WLMS warp-level match + CTA sequential 256-row chunking -> 100% stable, 0 spills! */
static __global__ void dw_radix_scatter_8b_kernel(
    const uint64_t *in_keys, const uint32_t *in_perm,
    uint64_t *out_keys, uint32_t *out_perm,
    const uint64_t *tile_bin_off, uint64_t n_valid, uint32_t shift,
    int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint64_t s_bin_cur[256];
  __shared__ uint16_t s_warp_bin[8 * 256];
  uint32_t tid = threadIdx.x;
  uint32_t warp = tid >> 5, lane = tid & 31u;
  s_bin_cur[tid] = tile_bin_off[(uint64_t)blockIdx.x * 256u + tid];
  __syncthreads();
  uint64_t tile_base = (uint64_t)blockIdx.x * (uint64_t)DW_PLAN_SORT_TILE_MIN;
  for (uint32_t chunk = 0u; chunk < DW_PLAN_SORT_TILE_MIN; chunk += 256u) {
    for (uint32_t b = 0u; b < 8u; ++b) s_warp_bin[b * 256u + tid] = 0u;
    __syncthreads();
    uint64_t idx = tile_base + chunk + tid;
    bool active = idx < n_valid;
    uint64_t k = active ? in_keys[idx] : 0ULL;
    uint32_t p = active ? in_perm[idx] : 0u;
    uint32_t d = active ? (uint32_t)((k >> shift) & 0xFFULL) : 256u;
    uint32_t match = __match_any_sync(0xFFFFFFFFu, d);
    uint32_t lane_rank = __popc(match & ((1u << lane) - 1u));
    uint32_t warp_cnt = __popc(match);
    if (active && lane_rank == 0u) s_warp_bin[warp * 256u + d] = (uint16_t)warp_cnt;
    __syncthreads();
    /* Prefix across the 8 warps for each bin tid in [0..255] */
    uint32_t w_sum = 0u;
    for (uint32_t w = 0u; w < 8u; ++w) {
      uint32_t c = s_warp_bin[w * 256u + tid];
      s_warp_bin[w * 256u + tid] = (uint16_t)w_sum;
      w_sum += c;
    }
    __syncthreads();
    if (active) {
      uint64_t dst = s_bin_cur[d] + (uint64_t)s_warp_bin[warp * 256u + d] +
                     (uint64_t)lane_rank;
      out_keys[dst] = k;
      out_perm[dst] = p;
    }
    __syncthreads();
    s_bin_cur[tid] += (uint64_t)w_sum;
    __syncthreads();
  }
}

/* Final Gather: writes keys (canonicalizing ONLY when DW_SORT_CANONICAL_OUTPUT is set!),
   payloads, and unpacked payload validity bytes for valid-key rows! */
static __global__ void dw_radix_final_gather_kernel(
    const uint8_t *in_key, const uint8_t *in_val, const uint32_t *in_val_valid,
    const uint32_t *perm, uint64_t n_valid, uint64_t valid_off,
    uint32_t key_dtype, uint32_t val_bytes, uint32_t has_val,
    uint32_t sort_flags, uint8_t *out_key, uint8_t *out_val,
    uint8_t *val_valid_bytes, int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t i = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
  if (i >= n_valid) return;
  uint64_t src = (uint64_t)perm[i];
  uint64_t dst = valid_off + i;
  uint32_t kb = dw_dtype_bytes(key_dtype);
  bool canon_out = (sort_flags & DW_SORT_CANONICAL_OUTPUT) != 0u;
  if (canon_out && key_dtype == DW_TYPE_F32) {
    ((uint32_t *)out_key)[dst] = dw_canon_f32_bits(((const uint32_t *)in_key)[src]);
  } else if (canon_out && key_dtype == DW_TYPE_F64) {
    ((uint64_t *)out_key)[dst] = dw_canon_f64_bits(((const uint64_t *)in_key)[src]);
  } else if (kb == 4u) {
    ((uint32_t *)out_key)[dst] = ((const uint32_t *)in_key)[src];
  } else if (kb == 8u) {
    ((uint64_t *)out_key)[dst] = ((const uint64_t *)in_key)[src];
  } else {
    for (uint32_t b = 0u; b < kb; ++b) out_key[dst * kb + b] = in_key[src * kb + b];
  }
  if (has_val) {
    if (val_bytes == 4u) {
      ((uint32_t *)out_val)[dst] = ((const uint32_t *)in_val)[src];
    } else if (val_bytes == 8u) {
      ((uint64_t *)out_val)[dst] = ((const uint64_t *)in_val)[src];
    } else {
      for (uint32_t b = 0u; b < val_bytes; ++b) {
        out_val[dst * val_bytes + b] = in_val[src * val_bytes + b];
      }
    }
    if (in_val_valid != nullptr) {
      val_valid_bytes[dst] =
          (uint8_t)((in_val_valid[src >> 5] >> (src & 31u)) & 1u);
    }
  }
}

/* Single-writer warp-ballot bit-pack pass for out_val_valid[0..n_words-1] (0 word races!) */
static __global__ void dw_pack_valid_bytes_kernel(const uint8_t *valid_bytes,
                                           uint32_t *out_valid_words,
                                           uint64_t n_rows,
                                           int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t w = (uint64_t)blockIdx.x * (blockDim.x >> 5) + (threadIdx.x >> 5);
  uint32_t lane = threadIdx.x & 31u;
  uint64_t n_words = (n_rows + 31u) >> 5;
  if (w >= n_words) return;
  uint64_t r = (w << 5) + lane;
  bool bit = (r < n_rows) && (valid_bytes[r] != 0u);
  uint32_t word = __ballot_sync(0xFFFFFFFFu, bit);
  if (lane == 0u) out_valid_words[w] = word;
}

#endif /* DW_RADIX_SORT_CUH */
