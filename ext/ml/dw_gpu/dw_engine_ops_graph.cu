#include "dw_engine_internal.cuh"
#include "dw_vec_graph.cuh"

extern "C" void dw_warmup_vec_graph(cudaStream_t st) {
  dw_vec_graph_search_kernel<<<1, 256, 0, st>>>(
      nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr,
      nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 0, 0, 0, 0, 32, 0,
      0, 1, 1, 1, 1, 5, 0, 0, 0, 0, 0u, nullptr, 64, nullptr, nullptr, nullptr, 1);
  dw_vec_rerank_fp32_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, 0, 0, 0, 1, 1, 0, 0, nullptr, nullptr, 1);
}

int dw_vec_graph_load(DwEngine *e, uint32_t deg, uint32_t l_max,
                      uint32_t n_upper, uint32_t n_edges, uint32_t entry_node,
                      const uint32_t *adj, uint64_t adj_len,
                      const uint32_t *level_offsets, uint64_t offsets_len,
                      const uint32_t *row_ptr, uint64_t row_ptr_len,
                      const uint32_t *col_idx, uint64_t col_idx_len,
                      const uint32_t *node_ids, uint64_t node_ids_len,
                      const uint32_t *down_ptr, uint64_t down_ptr_len) {
  if (e == NULL || adj == NULL) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  uint32_t N = e->vec.active_base_n;
  if (!e->vec.base_valid || N == 0u || deg != e->cfg.max_graph_deg ||
      (deg != 32u && deg != 64u) || l_max > e->cfg.max_upper_levels ||
      n_upper > e->cfg.max_upper_nodes || n_edges > e->cfg.max_upper_edges ||
      adj_len != (uint64_t)N * (uint64_t)deg) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  for (uint64_t i = 0u; i < adj_len; ++i) {
    if (adj[i] != DW_NULL_ROW && adj[i] >= N) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_INVALID_ARG;
    }
  }
  if (l_max == 0u) {
    /* Flat CAGRA mode: zero upper arrays required! */
    if (n_upper != 0u || n_edges != 0u || entry_node >= N ||
        level_offsets != NULL || row_ptr != NULL || col_idx != NULL ||
        node_ids != NULL || down_ptr != NULL) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_INVALID_ARG;
    }
  } else {
    if (e->cfg.max_upper_nodes == 0u || level_offsets == NULL || row_ptr == NULL ||
        node_ids == NULL || down_ptr == NULL || (n_edges > 0u && col_idx == NULL) ||
        offsets_len != (uint64_t)l_max + 1u || row_ptr_len != (uint64_t)n_upper + 1u ||
        col_idx_len != (uint64_t)n_edges || node_ids_len != (uint64_t)n_upper ||
        down_ptr_len != (uint64_t)n_upper || level_offsets[0] != 0u ||
        level_offsets[l_max] != n_upper || row_ptr[0] != 0u ||
        row_ptr[n_upper] != n_edges) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_INVALID_ARG;
    }
    /* Validate monotonicity and backing-array bounds BEFORE following any offsets */
    for (uint32_t ul = 0u; ul < l_max; ++ul) {
      if (level_offsets[ul] > level_offsets[ul + 1u] ||
          level_offsets[ul + 1u] > n_upper) {
        pthread_mutex_unlock(&e->op_mu);
        return DW_ERR_INVALID_ARG;
      }
    }
    if (entry_node < level_offsets[l_max - 1u] ||
        entry_node >= level_offsets[l_max]) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_INVALID_ARG;
    }
    for (uint32_t u = 0u; u < n_upper; ++u) {
      if (row_ptr[u] > row_ptr[u + 1u] || row_ptr[u + 1u] > n_edges ||
          node_ids[u] >= N) {
        pthread_mutex_unlock(&e->op_mu);
        return DW_ERR_INVALID_ARG;
      }
    }
    for (uint32_t ul = 0u; ul < l_max; ++ul) {
      uint32_t lo = level_offsets[ul], hi = level_offsets[ul + 1u];
      for (uint32_t u = lo; u < hi; ++u) {
        for (uint32_t ei = row_ptr[u]; ei < row_ptr[u + 1u]; ++ei) {
          if (col_idx[ei] < lo || col_idx[ei] >= hi) {
            pthread_mutex_unlock(&e->op_mu);
            return DW_ERR_INVALID_ARG;
          }
        }
        if (ul >= 1u) {
          uint32_t dlo = level_offsets[ul - 1u], dhi = level_offsets[ul];
          if (down_ptr[u] < dlo || down_ptr[u] >= dhi ||
              node_ids[down_ptr[u]] != node_ids[u]) {
            pthread_mutex_unlock(&e->op_mu);
            return DW_ERR_INVALID_ARG;
          }
        } else if (down_ptr[u] != node_ids[u]) {
          pthread_mutex_unlock(&e->op_mu);
          return DW_ERR_INVALID_ARG;
        }
      }
    }
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  DwVecPtrs vp = dw_get_vec_ptrs(e);
  cudaStream_t st = e->s_h2d;
  e->vec.graph_valid = 0u;
  e->vec.graph_gen++;
  cudaError_t ce = dw_fence_wait_writer(st, &e->vec.graph_fence);
  int dma_enq = 0;
  if (ce == cudaSuccess) { ce = cudaMemcpyAsync(vp.graph_adj, adj, (size_t)(adj_len * 4u), cudaMemcpyHostToDevice, st); if (ce == cudaSuccess) dma_enq = 1; }
  if (ce == cudaSuccess && l_max > 0u) {
    ce = cudaMemcpyAsync(vp.graph_level_offsets, level_offsets, (size_t)(offsets_len * 4u), cudaMemcpyHostToDevice, st);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(vp.graph_row_ptr, row_ptr, (size_t)(row_ptr_len * 4u), cudaMemcpyHostToDevice, st);
    if (ce == cudaSuccess && n_edges > 0u) ce = cudaMemcpyAsync(vp.graph_col_idx, col_idx, (size_t)(col_idx_len * 4u), cudaMemcpyHostToDevice, st);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(vp.graph_node_ids, node_ids, (size_t)(node_ids_len * 4u), cudaMemcpyHostToDevice, st);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(vp.graph_down_ptr, down_ptr, (size_t)(down_ptr_len * 4u), cudaMemcpyHostToDevice, st);
  }
  if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->vec.graph_fence);
  if (ce == cudaSuccess || dma_enq) {
    cudaError_t se = cudaStreamSynchronize(st);
    if (ce == cudaSuccess) ce = se;
  }
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  e->vec.graph_valid = 1u;
  e->vec.graph_deg = deg;
  e->vec.graph_l_max = l_max;
  e->vec.graph_n_upper = n_upper;
  e->vec.graph_n_edges = n_edges;
  e->vec.graph_entry_node = entry_node;
  e->vec.graph_bound_base_gen = e->vec.base_vec_gen;
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_vec_graph_search(DwEngine *e, const DwGraphSearchSpec *spec,
                        DwOpMetrics *metrics) {
  if (e == NULL || spec == NULL || spec->abi_version != DW_GPU_ABI_VERSION ||
      spec->struct_size != (uint32_t)sizeof(DwGraphSearchSpec) ||
      spec->metric > DW_METRIC_COSINE || spec->seed_mode > DW_SEED_SPLITMIX64 ||
      !dw_is_bool_u32(spec->prenormalized) || !dw_is_bool_u32(spec->rerank) ||
      dw_metrics_begin(metrics) != DW_OK) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  if (!e->vec.base_valid || !e->vec.query_valid || !e->vec.graph_valid ||
      e->vec.graph_bound_base_gen != e->vec.base_vec_gen ||
      e->vec.active_base_dim != e->vec.active_query_dim ||
      spec->dim != e->vec.active_base_dim || spec->n != e->vec.active_base_n ||
      spec->q < 1u || spec->q > e->vec.active_query_q ||
      spec->k < 1u || spec->k > e->cfg.max_k ||
      spec->itopk < spec->k || spec->itopk > e->cfg.max_itopk || spec->itopk > 256u ||
      spec->search_width < 1u || spec->search_width > e->cfg.max_search_width ||
      spec->search_width > 16u ||
      (uint64_t)spec->search_width * (uint64_t)e->vec.graph_deg > 512u ||
      e->cfg.max_graph_visited_cap < 64u) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (spec->rerank == 1u) {
    if (!e->cfg.rerank_fp32_enabled || spec->r < spec->k ||
        spec->r > e->cfg.max_r || spec->r > spec->itopk) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_PLAN_INVALID;
    }
    if (e->cfg.vec_dtype != DW_TYPE_F32 &&
        (!e->vec.rerank_fp32_valid || e->vec.rerank_bound_base_gen != e->vec.base_vec_gen ||
         !e->vec.query_fp32_valid || e->vec.query_fp32_bound_gen != e->vec.query_gen)) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_INVALID_ARG;
    }
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cudaStream_t st = e->s_compute;
  DwVecPtrs vp = dw_get_vec_ptrs(e);
  cudaError_t ce = dw_fence_wait_reader(st, &e->vec.base_fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_reader(st, &e->vec.query_fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_reader(st, &e->vec.graph_fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->vec.result_fence);

  uint32_t eb = dw_dtype_bytes(e->cfg.vec_dtype);
  uint64_t d_pad = 0u, d_f32 = 0u;
  dw_align_up(spec->dim, 16u / eb, &d_pad);
  dw_align_up(spec->dim, 4u, &d_f32);
  uint32_t p2 = 64u;
  while (((uint64_t)p2 << 1) <= (uint64_t)e->cfg.max_graph_visited_cap) p2 <<= 1;
  uint32_t grid = (spec->q < DW_PLAN_MAX_GRAPH_CTAS) ? spec->q : DW_PLAN_MAX_GRAPH_CTAS;
  DwVisitedEntry *vis = (DwVisitedEntry *)dw_r4_ptr(e);
  uint64_t vis_al = 0u;
  dw_align256((uint64_t)DW_PLAN_MAX_GRAPH_CTAS * (uint64_t)e->cfg.max_graph_visited_cap * 8u, &vis_al);
  DwCand *cands_r = (DwCand *)(dw_r4_ptr(e) + vis_al);

  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t0, st);
  if (ce == cudaSuccess && spec->rerank == 0u) {
    dw_vec_graph_search_kernel<<<grid, 256, 0, st>>>(
        vp.q_vecs, vp.q_norm, vp.q_scale, vp.q_norm2,
        vp.b_vecs, vp.b_norm, vp.b_scale, vp.b_norm2,
        vp.graph_adj, vp.graph_level_offsets, vp.graph_row_ptr, vp.graph_col_idx,
        vp.graph_node_ids, vp.graph_down_ptr, spec->n, spec->q, spec->dim,
        (uint32_t)d_pad, e->vec.graph_deg, e->vec.graph_l_max,
        e->vec.graph_entry_node, spec->k, spec->itopk, spec->search_width,
        spec->max_steps, e->cfg.vec_dtype, spec->metric, spec->prenormalized,
        spec->seed_mode, spec->rng_seed, 0u, vis, p2, nullptr, vp.out_dists,
        vp.out_ids, 0);
    ce = cudaGetLastError();
  } else if (ce == cudaSuccess) {
    const float *qf_all = (e->cfg.vec_dtype == DW_TYPE_F32) ? (const float *)vp.q_vecs : vp.q_fp32;
    const float *bf = (e->cfg.vec_dtype == DW_TYPE_F32) ? (const float *)vp.b_vecs : vp.b_fp32;
    /* Chunk by <= 512 queries so cands_r always fits inside R4's budgeted sz_gr! */
    for (uint32_t q0 = 0u; q0 < spec->q && ce == cudaSuccess; q0 += DW_PLAN_MAX_GRAPH_CTAS) {
      uint32_t qc = (spec->q - q0 < DW_PLAN_MAX_GRAPH_CTAS) ? (spec->q - q0) : DW_PLAN_MAX_GRAPH_CTAS;
      dw_vec_graph_search_kernel<<<qc, 256, 0, st>>>(
          vp.q_vecs + (uint64_t)q0 * d_pad * eb, vp.q_norm + q0, vp.q_scale + q0, vp.q_norm2 + q0,
          vp.b_vecs, vp.b_norm, vp.b_scale, vp.b_norm2,
          vp.graph_adj, vp.graph_level_offsets, vp.graph_row_ptr, vp.graph_col_idx,
          vp.graph_node_ids, vp.graph_down_ptr, spec->n, qc, spec->dim,
          (uint32_t)d_pad, e->vec.graph_deg, e->vec.graph_l_max,
          e->vec.graph_entry_node, spec->r, spec->itopk, spec->search_width,
          spec->max_steps, e->cfg.vec_dtype, spec->metric, spec->prenormalized,
          spec->seed_mode, spec->rng_seed, q0, vis, p2, cands_r, nullptr, nullptr, 0);
      ce = cudaGetLastError();
      if (ce == cudaSuccess) {
        dw_vec_rerank_fp32_kernel<<<qc, 256, 0, st>>>(
            qf_all + (uint64_t)q0 * d_f32, bf, cands_r, qc, spec->dim, (uint32_t)d_f32,
            spec->r, spec->k, spec->metric, spec->prenormalized,
            vp.out_dists + (uint64_t)q0 * spec->k, vp.out_ids + (uint64_t)q0 * spec->k, 0);
        ce = cudaGetLastError();
      }
    }
  }
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t1, st);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->vec.base_fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->vec.query_fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->vec.graph_fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->vec.result_fence);
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  e->vec.last_search_valid = 1u;
  e->vec.last_q = spec->q;
  e->vec.last_k = spec->k;
  if (metrics) {
    float ms = 0.0f; cudaEventElapsedTime(&ms, e->ev_t0, e->ev_t1);
    metrics->arch_sm = (uint32_t)(e->sm_major * 10 + e->sm_minor);
    metrics->gpu_event_ms = (double)ms;
    metrics->rows_in = spec->q;
    metrics->rows_out = (uint64_t)spec->q * (uint64_t)spec->k;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}
