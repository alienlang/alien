#ifndef DW_ABI_TYPES_H
#define DW_ABI_TYPES_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define DW_GPU_ABI_VERSION 1u
#define DW_MAX_ROWS 2147483646u
#define DW_MAX_BUILD_ROWS 536870911u
#define DW_NULL_ROW 0xFFFFFFFFu
#define DW_EMPTY_KEY_32 0xFFFFFFFFu
#define DW_EMPTY_KEY_64 0xFFFFFFFFFFFFFFFFULL

/* Fixed hardware-independent planner manifest constants */
#define DW_PLAN_MAX_CTAS 512u
#define DW_PLAN_MAX_GRAPH_CTAS 512u
#define DW_PLAN_MAX_DENSE_SMEM 212992u
#define DW_PLAN_AGG_ENTRY_BYTES 224u
#define DW_PLAN_Q1_CTA_BYTES 384u
#define DW_PLAN_Q9_CTA_BYTES 2800u
#define DW_PLAN_FILTER_TILE 4096u
#define DW_PLAN_SORT_TILE_MIN 4096u
#define DW_PLAN_IVF_COARSE_SPLIT_N 8u
#define DW_PLAN_IVF_MAX_TRAIN_N 262144u
#define DW_PLAN_CTRL_BYTES 2048u

/* Physical data types (fixed-width uint32_t, no C enum in ABI structs) */
#define DW_TYPE_NONE 0u
#define DW_TYPE_I32 1u
#define DW_TYPE_U32 2u
#define DW_TYPE_I64 3u
#define DW_TYPE_U64 4u
#define DW_TYPE_F32 5u
#define DW_TYPE_F64 6u
#define DW_TYPE_F16 7u
#define DW_TYPE_BF16 8u
#define DW_TYPE_I8 9u
#define DW_TYPE_U8 10u
#define DW_TYPE_FP8_E4M3 11u

/* Error codes */
#define DW_OK 0
#define DW_ERR_INVALID_ARG 1
#define DW_ERR_PLAN_INVALID 2
#define DW_ERR_VRAM_BUDGET 3
#define DW_ERR_BOUNDS 4
#define DW_ERR_UNSUPPORTED 5
#define DW_ERR_OUT_CAPACITY 6
#define DW_ERR_DUPLICATE_KEY 7
#define DW_ERR_OVERFLOW 8
#define DW_ERR_BUSY 9
#define DW_ERR_POISONED 10
#define DW_ERR_CUDA 11

/* Execution flags */
#define DW_FLAG_NONE 0u
#define DW_FLAG_DETERMINISTIC (1u << 0)
#define DW_FLAG_NO_LOOKBACK (1u << 1)
#define DW_FLAG_ENABLE_LOOKBACK (1u << 2)

/* Filter op codes & combine modes */
#define DW_PRED_EQ 1u
#define DW_PRED_NE 2u
#define DW_PRED_LT 3u
#define DW_PRED_LE 4u
#define DW_PRED_GT 5u
#define DW_PRED_GE 6u
#define DW_PRED_BETWEEN 7u
#define DW_PRED_IS_NULL 8u
#define DW_PRED_IS_NOT_NULL 9u
#define DW_COMBINE_AND 0u
#define DW_COMBINE_OR 1u
#define DW_COMBINE_EXPR_TREE 2u

/* Sort modes & flags */
#define DW_SORT_IEEE_TOTAL_ORDER 0u
#define DW_SORT_SQL_CANONICAL (1u << 0)
#define DW_SORT_CANONICAL_OUTPUT (1u << 1)
#define DW_SORT_DESCENDING (1u << 2)
#define DW_SORT_NULLS_FIRST (1u << 3)

/* Join modes */
#define DW_JOIN_INNER 0u
#define DW_JOIN_LEFT_OUTER 1u
#define DW_JOIN_LEFT_SEMI 2u
#define DW_JOIN_LEFT_ANTI 3u

/* Aggregate op codes & NaN policies */
#define DW_AGG_COUNT_STAR 0u
#define DW_AGG_COUNT_COL 1u
#define DW_AGG_SUM 2u
#define DW_AGG_MIN 3u
#define DW_AGG_MAX 4u
#define DW_AGG_AVG 5u
#define DW_AGG_SQL_NAN 0u
#define DW_AGG_SKIP_NAN 1u

/* Fused analytical query IDs */
#define DW_QUERY_TPCH_Q6 1u
#define DW_QUERY_TPCH_Q1 2u
#define DW_QUERY_TPCH_Q9 3u
#define DW_QUERY_CB1 4u
#define DW_QUERY_CB2 5u

/* Vector metrics, IVF modes, and graph seeding */
#define DW_METRIC_L2 0u
#define DW_METRIC_IP 1u
#define DW_METRIC_COSINE 2u
#define DW_IVF_DIRECT 0u
#define DW_IVF_RESIDUAL 1u
#define DW_SEED_MEDOID 0u
#define DW_SEED_SPLITMIX64 1u

typedef struct DwEngine DwEngine;

/* 28 uint32_t (112 B) + 8 uint64_t (64 B) = 176 B, zero implicit padding */
typedef struct DwConfig {
  uint32_t abi_version, struct_size, device_id, max_col_slots;
  uint32_t max_rows_per_slot, max_col_elem_bytes, max_hash_tables;
  uint32_t max_hash_partitions, max_hash_key_bytes, max_groups;
  uint32_t max_vec_n, max_vec_d, vec_dtype, max_queries, max_k, max_r;
  uint32_t max_nlist, max_m_sub, max_graph_deg, max_upper_levels;
  uint32_t max_upper_nodes, max_upper_edges, max_graph_visited_cap;
  uint32_t max_itopk, max_search_width, rerank_fp32_enabled;
  uint32_t ivfpq_build_enabled, flags;
  uint64_t max_build_rows[6];
  uint64_t staging_bytes;
  uint64_t vram_budget_bytes;
} DwConfig;

/* 4 uint32_t (16 B) + 25 uint64_t (200 B) = 216 B, zero implicit padding */
typedef struct DwArenaPlan {
  uint32_t abi_version, struct_size, _pad0, _pad1;
  uint64_t off_r0, sz_r0, off_r1, sz_r1, off_r2, sz_r2;
  uint64_t off_r3, sz_r3, off_r4, sz_r4;
  uint64_t slot_data_bytes, slot_valid_bytes;
  uint64_t bucket_slots[6];
  uint64_t sz_filter_work, sz_sort_work, sz_join_work;
  uint64_t sz_agg_work, sz_tpch_work, sz_vec_work, total_slab_bytes;
} DwArenaPlan;

typedef struct DwOpMetrics {
  uint32_t abi_version, struct_size, arch_sm, used_graph;
  double gpu_event_ms, host_wall_ms;
  uint64_t rows_in, rows_out, bytes_read, bytes_written;
} DwOpMetrics;

typedef struct DwVramStats {
  uint32_t abi_version, struct_size, sm_major, sm_minor;
  uint32_t max_optin_smem_bytes, sm_count;
  uint64_t total_slab_bytes, pinned_host_bytes, device_total_bytes;
  uint64_t device_free_before, device_free_after, driver_delta_bytes;
} DwVramStats;

typedef struct DwFilterSpec {
  uint32_t abi_version, struct_size, n_preds, combine_mode;
  uint32_t out_idx_col, flags;
  uint32_t col_ids[8], op_codes[8], expr_nodes[16];
  uint64_t n_rows, out_cap, u_lo[8], u_hi[8], pred_dict_ids[8];
  double f_lo[8], f_hi[8];
} DwFilterSpec;

typedef struct DwSortSpec {
  uint32_t abi_version, struct_size, in_key_col, in_val_col;
  uint32_t out_key_col, out_val_col, has_val, sort_flags;
  uint32_t exec_flags, _pad0;
  uint64_t n_rows;
} DwSortSpec;

typedef struct DwJoinBuildSpec {
  uint32_t abi_version, struct_size, table_slot, build_key_col;
  uint32_t unique_keys, exec_flags;
  uint64_t n_build;
} DwJoinBuildSpec;

typedef struct DwJoinProbeSpec {
  uint32_t abi_version, struct_size, table_slot, probe_key_col;
  uint32_t out_probe_row_col, out_build_row_col, join_mode, exec_flags;
  uint64_t n_probe, out_cap;
} DwJoinProbeSpec;

typedef struct DwAggSpec {
  uint32_t abi_version, struct_size, key_col, out_key_col;
  uint32_t n_aggs, has_hint, nan_policy, exec_flags;
  uint32_t val_cols[8], out_val_cols[8], agg_ops[8];
  uint64_t n_rows, out_cap, hint_min_bits, hint_max_bits;
} DwAggSpec;

typedef struct DwQuerySpec {
  uint32_t abi_version, struct_size, query_id, exec_flags;
  uint32_t in_cols[12], out_cols[12], hash_slots[6], _pad0, _pad1;
  uint64_t n_rows, out_cap;
} DwQuerySpec;

typedef struct DwVecExactSpec {
  uint32_t abi_version, struct_size, n, q, dim, k, r, metric;
  uint32_t prenormalized, rerank, exec_flags, _pad0;
} DwVecExactSpec;

typedef struct DwIvfPqSearchSpec {
  uint32_t abi_version, struct_size, n, q, dim, k, r, nprobe;
  uint32_t metric, prenormalized, rerank, fp16_lut_optin, exec_flags, _pad0;
} DwIvfPqSearchSpec;

typedef struct DwGraphSearchSpec {
  uint32_t abi_version, struct_size, n, q, dim, k, r, itopk;
  uint32_t search_width, max_steps, metric, prenormalized;
  uint32_t rerank, seed_mode, exec_flags, _pad0;
  uint64_t rng_seed;
} DwGraphSearchSpec;

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
#define DW_STATIC_ASSERT(cond, msg) _Static_assert(cond, msg)
#elif defined(__cplusplus) && __cplusplus >= 201103L
#define DW_STATIC_ASSERT(cond, msg) static_assert(cond, msg)
#endif

#ifdef DW_STATIC_ASSERT
DW_STATIC_ASSERT(sizeof(DwConfig) == 176u, "DwConfig size must be 176 B");
DW_STATIC_ASSERT(offsetof(DwConfig, max_build_rows) == 112u, "DwConfig align");
DW_STATIC_ASSERT(sizeof(DwArenaPlan) == 216u, "DwArenaPlan size must be 216 B");
DW_STATIC_ASSERT(offsetof(DwArenaPlan, off_r0) == 16u, "DwArenaPlan align");
DW_STATIC_ASSERT(sizeof(DwOpMetrics) == 64u, "DwOpMetrics size must be 64 B");
DW_STATIC_ASSERT(sizeof(DwVramStats) == 72u, "DwVramStats size must be 72 B");
DW_STATIC_ASSERT(offsetof(DwFilterSpec, n_rows) == 152u, "DwFilterSpec align");
DW_STATIC_ASSERT(sizeof(DwFilterSpec) == 488u, "DwFilterSpec size must be 488 B");
DW_STATIC_ASSERT(sizeof(DwSortSpec) == 48u, "DwSortSpec size must be 48 B");
DW_STATIC_ASSERT(sizeof(DwJoinBuildSpec) == 32u, "DwJoinBuildSpec size");
DW_STATIC_ASSERT(sizeof(DwJoinProbeSpec) == 48u, "DwJoinProbeSpec size");
DW_STATIC_ASSERT(sizeof(DwAggSpec) == 160u, "DwAggSpec size");
DW_STATIC_ASSERT(sizeof(DwQuerySpec) == 160u, "DwQuerySpec size");
DW_STATIC_ASSERT(sizeof(DwVecExactSpec) == 48u, "DwVecExactSpec size");
DW_STATIC_ASSERT(sizeof(DwIvfPqSearchSpec) == 56u, "DwIvfPqSearchSpec size");
DW_STATIC_ASSERT(sizeof(DwGraphSearchSpec) == 72u, "DwGraphSearchSpec size");
#undef DW_STATIC_ASSERT
#endif

#ifdef __cplusplus
}
#endif

#endif /* DW_ABI_TYPES_H */
