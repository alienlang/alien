#ifndef DW_GUARDS_H
#define DW_GUARDS_H

#ifndef ALIEN_ML_HAVE_C9D_DW_ARENA_LEAVES
#error "dw_guards.h requires -DALIEN_ML_HAVE_C9D_DW_ARENA_LEAVES + rt_c9d_dw_arena_guards_leaves.o"
#endif

#include "alien_dw_gpu_cuda.h"
#include <assert.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Typed Alien-S leaves of ext/ml/kernels/rt_c9d_dw_arena_guards_leaves.aln.
 * Every pointer is followed by its size in bytes. */
extern int64_t c9d_validate_config(const void *cfg, int64_t cfg_bytes);
extern int64_t c9d_plan_equal(const void *a, int64_t a_bytes, const void *b,
                              int64_t b_bytes);
extern int64_t c9d_dense_hint(uint64_t hmin, uint64_t hmax, uint64_t dense_cap,
                              int64_t is_signed, void *out, int64_t out_bytes);
extern int64_t c9d_mask_valid_tail(void *words, int64_t bytes, uint64_t n_rows);
extern int64_t c9d_sort_flags(uint64_t sort_flags, uint64_t dtype);
extern int64_t c9d_scale_f32_ok(float s);
extern int64_t c9d_bf16_bits_ok(uint64_t bits);

/* The leaves hard-code this ABI. static_assert is C11 (assert.h) and C++11. */
#define C9D_PIN(cond) static_assert(cond, "C9D leaf ABI: " #cond)
#define C9D_FIELD(type, field, off, size)                                      \
  C9D_PIN(offsetof(type, field) == (off) &&                                    \
          sizeof(((type *)0)->field) == (size))
C9D_FIELD(DwConfig, abi_version, 0, 4);
C9D_FIELD(DwConfig, struct_size, 4, 4);
C9D_FIELD(DwConfig, device_id, 8, 4);
C9D_FIELD(DwConfig, max_col_slots, 12, 4);
C9D_FIELD(DwConfig, max_rows_per_slot, 16, 4);
C9D_FIELD(DwConfig, max_col_elem_bytes, 20, 4);
C9D_FIELD(DwConfig, max_hash_tables, 24, 4);
C9D_FIELD(DwConfig, max_hash_partitions, 28, 4);
C9D_FIELD(DwConfig, max_hash_key_bytes, 32, 4);
C9D_FIELD(DwConfig, max_groups, 36, 4);
C9D_FIELD(DwConfig, max_vec_n, 40, 4);
C9D_FIELD(DwConfig, max_vec_d, 44, 4);
C9D_FIELD(DwConfig, vec_dtype, 48, 4);
C9D_FIELD(DwConfig, max_queries, 52, 4);
C9D_FIELD(DwConfig, max_k, 56, 4);
C9D_FIELD(DwConfig, max_r, 60, 4);
C9D_FIELD(DwConfig, max_nlist, 64, 4);
C9D_FIELD(DwConfig, max_m_sub, 68, 4);
C9D_FIELD(DwConfig, max_graph_deg, 72, 4);
C9D_FIELD(DwConfig, max_upper_levels, 76, 4);
C9D_FIELD(DwConfig, max_upper_nodes, 80, 4);
C9D_FIELD(DwConfig, max_upper_edges, 84, 4);
C9D_FIELD(DwConfig, max_graph_visited_cap, 88, 4);
C9D_FIELD(DwConfig, max_itopk, 92, 4);
C9D_FIELD(DwConfig, max_search_width, 96, 4);
C9D_FIELD(DwConfig, rerank_fp32_enabled, 100, 4);
C9D_FIELD(DwConfig, ivfpq_build_enabled, 104, 4);
C9D_FIELD(DwConfig, flags, 108, 4);
C9D_FIELD(DwConfig, max_build_rows, 112, 48);
C9D_FIELD(DwConfig, staging_bytes, 160, 8);
C9D_FIELD(DwConfig, vram_budget_bytes, 168, 8);
C9D_PIN(sizeof(DwConfig) == 176);
C9D_FIELD(DwArenaPlan, abi_version, 0, 4);
C9D_FIELD(DwArenaPlan, struct_size, 4, 4);
C9D_FIELD(DwArenaPlan, _pad0, 8, 4);
C9D_FIELD(DwArenaPlan, _pad1, 12, 4);
C9D_FIELD(DwArenaPlan, off_r0, 16, 8);
C9D_FIELD(DwArenaPlan, sz_r0, 24, 8);
C9D_FIELD(DwArenaPlan, off_r1, 32, 8);
C9D_FIELD(DwArenaPlan, sz_r1, 40, 8);
C9D_FIELD(DwArenaPlan, off_r2, 48, 8);
C9D_FIELD(DwArenaPlan, sz_r2, 56, 8);
C9D_FIELD(DwArenaPlan, off_r3, 64, 8);
C9D_FIELD(DwArenaPlan, sz_r3, 72, 8);
C9D_FIELD(DwArenaPlan, off_r4, 80, 8);
C9D_FIELD(DwArenaPlan, sz_r4, 88, 8);
C9D_FIELD(DwArenaPlan, slot_data_bytes, 96, 8);
C9D_FIELD(DwArenaPlan, slot_valid_bytes, 104, 8);
C9D_FIELD(DwArenaPlan, bucket_slots, 112, 48);
C9D_FIELD(DwArenaPlan, sz_filter_work, 160, 8);
C9D_FIELD(DwArenaPlan, sz_sort_work, 168, 8);
C9D_FIELD(DwArenaPlan, sz_join_work, 176, 8);
C9D_FIELD(DwArenaPlan, sz_agg_work, 184, 8);
C9D_FIELD(DwArenaPlan, sz_tpch_work, 192, 8);
C9D_FIELD(DwArenaPlan, sz_vec_work, 200, 8);
C9D_FIELD(DwArenaPlan, total_slab_bytes, 208, 8);
C9D_PIN(sizeof(DwArenaPlan) == 216);
C9D_PIN(DW_GPU_ABI_VERSION == 1u);
C9D_PIN(DW_MAX_ROWS == 2147483646u);
C9D_PIN(DW_MAX_BUILD_ROWS == 536870911u);
C9D_PIN(DW_OK == 0);
C9D_PIN(DW_ERR_INVALID_ARG == 1);
C9D_PIN(DW_ERR_PLAN_INVALID == 2);
C9D_PIN(DW_TYPE_NONE == 0u);
C9D_PIN(DW_TYPE_F32 == 5u);
C9D_PIN(DW_TYPE_F64 == 6u);
C9D_PIN(DW_TYPE_F16 == 7u);
C9D_PIN(DW_TYPE_BF16 == 8u);
C9D_PIN(DW_TYPE_I8 == 9u);
C9D_PIN(DW_TYPE_FP8_E4M3 == 11u);
C9D_PIN(DW_SORT_SQL_CANONICAL == 1u);
C9D_PIN(DW_SORT_CANONICAL_OUTPUT == 2u);

static inline int dw_validate_scale_f32(float s) {
  return (int)c9d_scale_f32_ok(s);
}

static inline int dw_validate_bf16_bits(uint16_t b) {
  return (int)c9d_bf16_bits_ok(b);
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
  return (int)c9d_dense_hint((uint64_t)hmin, (uint64_t)hmax, dense_cap, 1,
                             out_span, sizeof(*out_span));
}

static inline int dw_validate_dense_hint_u64(uint64_t hmin, uint64_t hmax,
                                             uint64_t dense_cap,
                                             uint64_t *out_span) {
  return (int)c9d_dense_hint(hmin, hmax, dense_cap, 0, out_span,
                             sizeof(*out_span));
}

static inline void dw_mask_valid_tail(uint32_t *valid_words, uint64_t n_rows) {
  int64_t bytes = (int64_t)((n_rows >> 5) + 1u) * 4;
  (void)c9d_mask_valid_tail(valid_words, bytes, n_rows);
}

static inline int dw_validate_config(const DwConfig *cfg) {
  return (int)c9d_validate_config(cfg, sizeof(*cfg));
}

static inline int dw_validate_sort_flags(uint32_t sort_flags, uint32_t dtype) {
  return (int)c9d_sort_flags(sort_flags, dtype);
}

static inline int dw_validate_join_dicts(uint64_t left_dict_id,
                                         uint64_t right_dict_id) {
  return (left_dict_id == right_dict_id) ? DW_OK : DW_ERR_INVALID_ARG;
}

static inline int dw_arena_plan_equal_inline(const DwArenaPlan *a,
                                             const DwArenaPlan *b) {
  return (int)c9d_plan_equal(a, sizeof(*a), b, sizeof(*b));
}

/* Closed-form R0-R4 arena planner leaf; writes out only when it returns DW_OK. */
extern int64_t c9d_arena_plan(const void *cfg, int64_t cfg_bytes, void *out,
                              int64_t out_bytes);

/* Manifest constants the leaf hard-codes. */
C9D_PIN(DW_ERR_VRAM_BUDGET == 3);
C9D_PIN(DW_PLAN_CTRL_BYTES == 2048u);
C9D_PIN(DW_PLAN_FILTER_TILE == 4096u);
C9D_PIN(DW_PLAN_SORT_TILE_MIN == 4096u);
C9D_PIN(DW_PLAN_MAX_CTAS == 512u);
C9D_PIN(DW_PLAN_MAX_GRAPH_CTAS == 512u);
C9D_PIN(DW_PLAN_MAX_DENSE_SMEM == 212992u);
C9D_PIN(DW_PLAN_AGG_ENTRY_BYTES == 224u);
C9D_PIN(DW_PLAN_Q1_CTA_BYTES == 384u);
C9D_PIN(DW_PLAN_Q9_CTA_BYTES == 2800u);
C9D_PIN(DW_PLAN_IVF_COARSE_SPLIT_N == 8u);
C9D_PIN(DW_PLAN_IVF_MAX_TRAIN_N == 262144u);

static inline int dw_compute_plan_inline(const DwConfig *cfg,
                                         DwArenaPlan *out_plan) {
  return (int)c9d_arena_plan(cfg, sizeof(*cfg), out_plan, sizeof(*out_plan));
}

#ifdef __cplusplus
}
#endif

#endif /* DW_GUARDS_H */
