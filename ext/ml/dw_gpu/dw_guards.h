#ifndef DW_GUARDS_H
#define DW_GUARDS_H

#include "alien_dw_gpu_cuda.h"
#include <math.h>
#include <string.h>

#ifdef __cplusplus
extern "C" {
#endif

static inline int dw_u64_add(uint64_t a, uint64_t b, uint64_t *out) {
  if (a > UINT64_MAX - b) return 0;
  *out = a + b;
  return 1;
}

static inline int dw_u64_mul(uint64_t a, uint64_t b, uint64_t *out) {
  if (a != 0u && b > UINT64_MAX / a) return 0;
  *out = a * b;
  return 1;
}

static inline int dw_align_up(uint64_t x, uint64_t a, uint64_t *out) {
  uint64_t t = 0;
  if (a == 0u || (a & (a - 1u)) != 0u) return 0;
  if (!dw_u64_add(x, a - 1u, &t)) return 0;
  *out = t & ~(a - 1u);
  return 1;
}

static inline int dw_align256(uint64_t x, uint64_t *out) {
  return dw_align_up(x, 256u, out);
}

static inline int dw_is_pow2_u32(uint32_t x) {
  return x != 0u && (x & (x - 1u)) == 0u;
}

static inline int dw_next_pow2_u64(uint64_t x, uint64_t *out) {
  uint64_t p = 1u;
  if (x <= 1u) {
    *out = 1u;
    return 1;
  }
  if (x > (1ULL << 63)) return 0;
  while (p < x) p <<= 1;
  *out = p;
  return 1;
}

#ifdef __CUDACC__
#define DW_HD __host__ __device__
#else
#define DW_HD
#endif

static DW_HD inline uint32_t dw_dtype_bytes(uint32_t dt) {
  switch (dt) {
    case DW_TYPE_I8:
    case DW_TYPE_U8:
    case DW_TYPE_FP8_E4M3:
      return 1u;
    case DW_TYPE_F16:
    case DW_TYPE_BF16:
      return 2u;
    case DW_TYPE_I32:
    case DW_TYPE_U32:
    case DW_TYPE_F32:
      return 4u;
    case DW_TYPE_I64:
    case DW_TYPE_U64:
    case DW_TYPE_F64:
      return 8u;
    default:
      return 0u;
  }
}

static inline int dw_is_valid_vec_dtype(uint32_t dt) {
  return dt == DW_TYPE_F32 || dt == DW_TYPE_F16 || dt == DW_TYPE_BF16 ||
         dt == DW_TYPE_I8 || dt == DW_TYPE_FP8_E4M3;
}

static inline int dw_is_float_dtype(uint32_t dt) {
  return dt == DW_TYPE_F32 || dt == DW_TYPE_F64;
}

static inline int dw_is_bool_u32(uint32_t v) { return v == 0u || v == 1u; }

static inline int dw_validate_scale_f32(float s) {
  return isfinite(s) && s >= 1e-12f && s <= 1e12f;
}

static inline float dw_bf16_bits_to_f32(uint16_t b) {
  uint32_t u = ((uint32_t)b) << 16;
  float f = 0.0f;
  memcpy(&f, &u, sizeof(f));
  return f;
}

static inline int dw_validate_bf16_bits(uint16_t b) {
  float f = dw_bf16_bits_to_f32(b);
  float a = fabsf(f);
  if (!isfinite(f)) return 0;
  return a == 0.0f || (a >= 1e-12f && a <= 1e12f);
}

static inline int dw_validate_fp16_bits(uint16_t h) {
  /* IEEE-754 binary16: exponent == 0x1F is Inf or NaN */
  return ((h >> 10) & 0x1Fu) != 0x1Fu;
}

static inline int dw_validate_fp8_e4m3_bits(uint8_t x) {
  /* E4M3FN: 0x7F and 0xFF are NaN (no Inf encodings) */
  return (x & 0x7Fu) != 0x7Fu;
}

static inline int dw_validate_dense_hint_i64(int64_t hmin, int64_t hmax,
                                             uint64_t dense_cap,
                                             uint64_t *out_span) {
  uint64_t delta = 0;
  if (dense_cap == 0u || hmin > hmax) return 0;
  delta = (uint64_t)hmax - (uint64_t)hmin;
  if (delta >= dense_cap) return 0;
  *out_span = delta + 1u;
  return 1;
}

static inline int dw_validate_dense_hint_u64(uint64_t hmin, uint64_t hmax,
                                             uint64_t dense_cap,
                                             uint64_t *out_span) {
  uint64_t delta = 0;
  if (dense_cap == 0u || hmin > hmax) return 0;
  delta = hmax - hmin;
  if (delta >= dense_cap) return 0;
  *out_span = delta + 1u;
  return 1;
}

static inline void dw_mask_valid_tail(uint32_t *valid_words, uint64_t n_rows) {
  uint32_t rem = 0;
  if (valid_words == NULL || n_rows == 0u) return;
  rem = (uint32_t)(n_rows & 31u);
  if (rem != 0u) {
    valid_words[n_rows >> 5] &= (1u << rem) - 1u;
  }
}

static inline int dw_validate_config(const DwConfig *cfg) {
  uint32_t t = 0;
  if (cfg == NULL) return DW_ERR_INVALID_ARG;
  if (cfg->abi_version != DW_GPU_ABI_VERSION ||
      cfg->struct_size != (uint32_t)sizeof(DwConfig)) {
    return DW_ERR_INVALID_ARG;
  }
  if (!dw_is_bool_u32(cfg->rerank_fp32_enabled) ||
      !dw_is_bool_u32(cfg->ivfpq_build_enabled)) {
    return DW_ERR_INVALID_ARG;
  }
  if (cfg->max_col_slots < 1u || cfg->max_col_slots > 256u) {
    return DW_ERR_PLAN_INVALID;
  }
  if (cfg->max_rows_per_slot > DW_MAX_ROWS) return DW_ERR_PLAN_INVALID;
  if (cfg->max_col_elem_bytes != 1u && cfg->max_col_elem_bytes != 2u &&
      cfg->max_col_elem_bytes != 4u && cfg->max_col_elem_bytes != 8u) {
    return DW_ERR_PLAN_INVALID;
  }
  if (cfg->max_groups > (1u << 29)) return DW_ERR_PLAN_INVALID;
  if (cfg->staging_bytes != 0u &&
      (cfg->staging_bytes < 4096u || (cfg->staging_bytes & 15u) != 0u ||
       cfg->staging_bytes > (256ull << 20))) {
    return DW_ERR_PLAN_INVALID;
  }
  if (cfg->max_hash_tables > 6u) return DW_ERR_PLAN_INVALID;
  if (cfg->max_hash_key_bytes != 4u && cfg->max_hash_key_bytes != 8u) {
    return DW_ERR_PLAN_INVALID;
  }
  if (cfg->max_hash_partitions < 1u || cfg->max_hash_partitions > 512u ||
      !dw_is_pow2_u32(cfg->max_hash_partitions)) {
    return DW_ERR_PLAN_INVALID;
  }
  for (t = 0; t < cfg->max_hash_tables; ++t) {
    if (cfg->max_build_rows[t] > (uint64_t)DW_MAX_BUILD_ROWS) {
      return DW_ERR_PLAN_INVALID;
    }
  }
  if (cfg->vec_dtype == DW_TYPE_NONE) {
    if (cfg->max_vec_n != 0u || cfg->max_queries != 0u ||
        cfg->max_vec_d != 0u || cfg->max_k != 0u || cfg->max_r != 0u ||
        cfg->max_nlist != 0u || cfg->max_m_sub != 0u ||
        cfg->max_graph_deg != 0u || cfg->max_upper_levels != 0u ||
        cfg->max_upper_nodes != 0u || cfg->max_upper_edges != 0u ||
        cfg->rerank_fp32_enabled != 0u || cfg->ivfpq_build_enabled != 0u) {
      return DW_ERR_PLAN_INVALID;
    }
  } else {
    if (!dw_is_valid_vec_dtype(cfg->vec_dtype)) return DW_ERR_PLAN_INVALID;
    if (cfg->max_vec_n > DW_MAX_ROWS) return DW_ERR_PLAN_INVALID;
    if (cfg->max_vec_d < 1u || cfg->max_vec_d > 4096u) {
      return DW_ERR_PLAN_INVALID;
    }
    if (!((cfg->max_queries == 0u && cfg->max_k == 0u) ||
          (cfg->max_queries >= 1u && cfg->max_queries <= 65536u &&
           cfg->max_k >= 1u && cfg->max_k <= 256u))) {
      return DW_ERR_PLAN_INVALID;
    }
    if (cfg->max_k > 0u) {
      if (cfg->max_r < cfg->max_k || cfg->max_r > 256u) {
        return DW_ERR_PLAN_INVALID;
      }
    } else if (cfg->max_r > 256u) {
      return DW_ERR_PLAN_INVALID;
    }
    if (cfg->max_nlist > 65536u || cfg->max_m_sub > 256u) {
      return DW_ERR_PLAN_INVALID;
    }
    if (cfg->max_graph_deg != 0u && cfg->max_graph_deg != 32u &&
        cfg->max_graph_deg != 64u) {
      return DW_ERR_PLAN_INVALID;
    }
    if (cfg->max_graph_deg != 0u) {
      if (cfg->max_graph_visited_cap < 64u ||
          cfg->max_graph_visited_cap > (1u << 20) ||
          cfg->max_itopk < 1u || cfg->max_itopk > 256u ||
          cfg->max_search_width < 1u || cfg->max_search_width > 16u) {
        return DW_ERR_PLAN_INVALID;
      }
    }
    if (cfg->max_upper_levels > 32u) return DW_ERR_PLAN_INVALID;
  }
  return DW_OK;
}

static inline int dw_validate_sort_flags(uint32_t sort_flags, uint32_t dtype) {
  int is_sql = (sort_flags & DW_SORT_SQL_CANONICAL) != 0u;
  int is_canon_out = (sort_flags & DW_SORT_CANONICAL_OUTPUT) != 0u;
  if (is_canon_out) {
    if (!is_sql || !dw_is_float_dtype(dtype)) return DW_ERR_INVALID_ARG;
  }
  return DW_OK;
}

static inline int dw_validate_join_dicts(uint64_t left_dict_id,
                                         uint64_t right_dict_id) {
  return (left_dict_id == right_dict_id) ? DW_OK : DW_ERR_INVALID_ARG;
}

static inline int dw_arena_plan_equal_inline(const DwArenaPlan *a,
                                             const DwArenaPlan *b) {
  uint32_t i = 0;
  if (a == NULL || b == NULL) return 0;
  if (a->abi_version != b->abi_version || a->struct_size != b->struct_size ||
      a->off_r0 != b->off_r0 || a->sz_r0 != b->sz_r0 ||
      a->off_r1 != b->off_r1 || a->sz_r1 != b->sz_r1 ||
      a->off_r2 != b->off_r2 || a->sz_r2 != b->sz_r2 ||
      a->off_r3 != b->off_r3 || a->sz_r3 != b->sz_r3 ||
      a->off_r4 != b->off_r4 || a->sz_r4 != b->sz_r4 ||
      a->slot_data_bytes != b->slot_data_bytes ||
      a->slot_valid_bytes != b->slot_valid_bytes ||
      a->sz_filter_work != b->sz_filter_work ||
      a->sz_sort_work != b->sz_sort_work ||
      a->sz_join_work != b->sz_join_work ||
      a->sz_agg_work != b->sz_agg_work ||
      a->sz_tpch_work != b->sz_tpch_work ||
      a->sz_vec_work != b->sz_vec_work ||
      a->total_slab_bytes != b->total_slab_bytes) {
    return 0;
  }
  for (i = 0; i < 6u; ++i) {
    if (a->bucket_slots[i] != b->bucket_slots[i]) return 0;
  }
  return 1;
}

#ifdef __cplusplus
}
#endif

#endif /* DW_GUARDS_H */
