#ifndef ALIEN_DW_GPU_CUDA_H
#define ALIEN_DW_GPU_CUDA_H

#include "dw_abi_types.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Pure planning & lifecycle APIs */
int dw_compute_plan(const DwConfig *cfg, DwArenaPlan *out_plan);
int dw_arena_plan_equal(const DwArenaPlan *a, const DwArenaPlan *b);
int dw_engine_create(const DwConfig *cfg, DwEngine **out_eng);
void dw_engine_destroy(DwEngine *eng);
int dw_engine_sync(DwEngine *eng);
int dw_engine_get_vram_stats(DwEngine *eng, DwVramStats *out_stats);
int dw_graph_invalidate(DwEngine *eng);

/* Column APIs */
int dw_col_upload(DwEngine *eng, uint32_t col_id, const void *data,
                  uint64_t data_bytes, const uint32_t *valid_words,
                  uint64_t valid_bytes, uint64_t n_rows, uint32_t dtype);
int dw_col_download(DwEngine *eng, uint32_t col_id, void *out_data,
                    uint64_t data_cap, uint32_t *out_valid, uint64_t valid_cap,
                    uint64_t *out_n_rows, uint32_t *out_dtype);
int dw_col_set_dict_meta(DwEngine *eng, uint32_t col_id, uint64_t dict_id,
                         uint32_t is_sorted_dict, uint32_t dict_cardinality);
int dw_col_clear(DwEngine *eng, uint32_t col_id);

/* Relational operator APIs */
int dw_op_filter_scan(DwEngine *eng, const DwFilterSpec *spec,
                      uint64_t *out_count, DwOpMetrics *metrics);
int dw_op_radix_sort(DwEngine *eng, const DwSortSpec *spec,
                     DwOpMetrics *metrics);
int dw_op_hash_join_build(DwEngine *eng, const DwJoinBuildSpec *spec,
                          DwOpMetrics *metrics);
int dw_op_hash_join_probe(DwEngine *eng, const DwJoinProbeSpec *spec,
                          uint64_t *out_matches, DwOpMetrics *metrics);
int dw_op_hash_groupby(DwEngine *eng, const DwAggSpec *spec,
                       uint64_t *out_groups, DwOpMetrics *metrics);
int dw_op_tpch_query(DwEngine *eng, const DwQuerySpec *spec,
                     uint64_t *out_rows, DwOpMetrics *metrics);

/* Vector APIs (resident R2, zero raw device pointers) */
int dw_vec_upload_base(DwEngine *eng, const void *host_ptr, uint64_t host_bytes,
                       uint32_t n_vecs, uint32_t dim, uint32_t stride_elems,
                       uint32_t dtype, const float *scales_opt,
                       uint32_t scale_count);
int dw_vec_upload_queries(DwEngine *eng, const void *host_ptr,
                          uint64_t host_bytes, uint32_t q_count, uint32_t dim,
                          uint32_t stride_elems, uint32_t dtype,
                          const float *scales_opt, uint32_t scale_count);
int dw_vec_upload_base_fp32(DwEngine *eng, const float *host_f32,
                            uint64_t host_bytes, uint32_t n_vecs, uint32_t dim,
                            uint32_t stride_elems);
int dw_vec_upload_queries_fp32(DwEngine *eng, const float *host_f32,
                               uint64_t host_bytes, uint32_t q_count,
                               uint32_t dim, uint32_t stride_elems);
int dw_vec_download_results(DwEngine *eng, float *host_dists, uint64_t dist_cap,
                            uint32_t *host_ids, uint64_t id_cap,
                            uint32_t *out_q, uint32_t *out_k);
int dw_vec_exact_search(DwEngine *eng, const DwVecExactSpec *spec,
                        DwOpMetrics *metrics);
int dw_vec_ivfpq_load_prebuilt(
    DwEngine *eng, uint32_t nlist, uint32_t m_sub, uint32_t metric,
    uint32_t prenormalized, uint32_t ivf_mode, const float *centroids,
    uint64_t centroids_len, const float *codebooks, uint64_t codebooks_len,
    const uint32_t *list_row_offsets, uint64_t offsets_len,
    const uint32_t *list_lengths, uint64_t lengths_len, const uint8_t *codes,
    uint64_t codes_len, const uint32_t *ids, uint64_t ids_len);
int dw_vec_ivfpq_build(DwEngine *eng, uint32_t nlist, uint32_t m_sub,
                       uint32_t metric, uint32_t prenormalized,
                       uint32_t ivf_mode, uint32_t kmeans_iters,
                       uint64_t rng_seed, DwOpMetrics *metrics);
int dw_vec_ivfpq_search(DwEngine *eng, const DwIvfPqSearchSpec *spec,
                        DwOpMetrics *metrics);
int dw_vec_graph_load(DwEngine *eng, uint32_t deg, uint32_t l_max,
                      uint32_t n_upper, uint32_t n_edges, uint32_t entry_node,
                      const uint32_t *adj, uint64_t adj_len,
                      const uint32_t *level_offsets, uint64_t offsets_len,
                      const uint32_t *row_ptr, uint64_t row_ptr_len,
                      const uint32_t *col_idx, uint64_t col_idx_len,
                      const uint32_t *node_ids, uint64_t node_ids_len,
                      const uint32_t *down_ptr, uint64_t down_ptr_len);
int dw_vec_graph_search(DwEngine *eng, const DwGraphSearchSpec *spec,
                        DwOpMetrics *metrics);

/* Safe Pure-Alien FFI registry & exclusive lease staging APIs */
int dw_ffi_engine_create(const DwConfig *cfg, uint64_t *out_handle);
int dw_ffi_engine_destroy(uint64_t handle);
int dw_ffi_stage_acquire_lease(uint64_t handle, uint64_t *out_token);
int dw_ffi_stage_abort_lease(uint64_t handle, uint64_t token);
int dw_ffi_stage_begin_col(uint64_t handle, uint64_t token, uint32_t col_id,
                           uint64_t total_rows, uint32_t dtype,
                           uint32_t has_valid_mask);
int dw_ffi_stage_write(uint64_t handle, uint64_t token, uint64_t offset,
                       const uint8_t *src, uint64_t len);
int dw_ffi_stage_read(uint64_t handle, uint64_t token, uint64_t offset,
                      uint8_t *dst, uint64_t len);
int dw_ffi_stage_commit_chunk(uint64_t handle, uint64_t token, uint32_t col_id,
                              uint64_t row_offset, uint64_t chunk_rows,
                              uint32_t is_valid_mask);
int dw_ffi_stage_finalize_col(uint64_t handle, uint64_t token, uint32_t col_id);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_DW_GPU_CUDA_H */
