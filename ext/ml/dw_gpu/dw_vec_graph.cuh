#ifndef DW_VEC_GRAPH_CUH
#define DW_VEC_GRAPH_CUH

#include "dw_vec_exact.cuh"

/* Startup-zeroed per-CTA epoch visited table (id, epoch) preventing cross-launch/query leakage */
struct DwVisitedEntry {
  uint32_t id;
  uint32_t epoch;
};

__device__ __forceinline__ bool dw_visited_try_insert(
    DwVisitedEntry *tbl, uint32_t v_mask, uint32_t epoch, uint32_t id) {
  uint32_t home = (uint32_t)(dw_mix64_local((uint64_t)id, 0xA5A5A5A5ULL)) & v_mask;
  for (uint32_t step = 0u; step < 16u; ++step) {
    uint32_t s = (home + step) & v_mask;
    if (tbl[s].epoch == epoch && tbl[s].id == id) return false;
    if (tbl[s].epoch != epoch) {
      tbl[s].id = id;
      tbl[s].epoch = epoch;
      return true;
    }
  }
  return true; /* Best-effort visited; itopk dedup guarantees 0 duplicate IDs! */
}

/* Score a single query-vs-node pair in graph traversal (canonical FP32 or range-safe quant) */
__device__ __forceinline__ float dw_graph_score_node(
    const uint8_t *q_vecs, const float *q_norm, const float *q_scale,
    const double *q_norm2, const uint8_t *b_vecs, const float *b_norm,
    const float *b_scale, const double *b_norm2,
    uint32_t q, uint32_t node, uint32_t dim, uint32_t d_pad,
    uint32_t vec_dtype, uint32_t metric, uint32_t prenorm, uint32_t lane) {
  uint64_t q_off = (uint64_t)q * (uint64_t)d_pad;
  uint64_t b_off = (uint64_t)node * (uint64_t)d_pad;
  if (vec_dtype == DW_TYPE_F32) {
    return dw_score_fp32_canonical(((const float *)q_vecs) + q_off,
                                   ((const float *)b_vecs) + b_off,
                                   q_norm[q], b_norm[node], dim, d_pad,
                                   metric, prenorm, lane);
  }
  return dw_score_quant_safe(q_vecs, b_vecs, q_off, b_off, q_scale[q],
                             b_scale[node], q_norm[q], b_norm[node],
                             q_norm2[q], b_norm2[node], dim, vec_dtype,
                             metric, prenorm, lane, nullptr);
}

/* Persistent-CTA CAGRA (flat L_max == 0) & HNSW (L_max > 0) Beam Search Kernel:
   - Strictly gridDim.x <= DW_PLAN_MAX_GRAPH_CTAS (512)
   - Explicitly zeroes visited slice ONCE at CTA startup (epoch = 0) before Query 0!
   - Bit 31 of itopk[i].id marks expanded status (guaranteed free since DW_MAX_ROWS = 2^31 - 2) */
static __global__ void dw_vec_graph_search_kernel(
    const uint8_t *q_vecs, const float *q_norm, const float *q_scale,
    const double *q_norm2, const uint8_t *b_vecs, const float *b_norm,
    const float *b_scale, const double *b_norm2,
    const uint32_t *adj, const uint32_t *level_offsets,
    const uint32_t *row_ptr, const uint32_t *col_idx,
    const uint32_t *node_ids, const uint32_t *down_ptr,
    uint32_t n_vecs, uint32_t q_cnt, uint32_t dim, uint32_t d_pad,
    uint32_t deg, uint32_t l_max, uint32_t entry_node,
    uint32_t k_out, uint32_t itopk, uint32_t search_width, uint32_t max_steps,
    uint32_t vec_dtype, uint32_t metric, uint32_t prenorm,
    uint32_t seed_mode, uint64_t rng_seed, uint32_t q_base,
    DwVisitedEntry *visited_global, uint32_t v_cap,
    DwCand *out_cands_opt, float *out_dists_opt, uint32_t *out_ids_opt,
    int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ DwCand s_itopk[256]; /* bit 31 of .id = expanded flag */
  __shared__ uint32_t s_parents[16];
  __shared__ uint32_t s_n_parents;
  __shared__ uint32_t s_cur_node;
  __shared__ float s_cur_score;
  __shared__ DwCand s_batch[512];
  __shared__ uint32_t s_batch_cnt;
  uint32_t tid = threadIdx.x, warp = tid >> 5, lane = tid & 31u;
  DwVisitedEntry *my_vis =
      visited_global + (uint64_t)blockIdx.x * (uint64_t)v_cap;
  uint32_t v_mask = v_cap - 1u;
  /* Mandatory CTA startup zeroing BEFORE Query 0 */
  for (uint32_t i = tid; i < v_cap; i += blockDim.x) {
    my_vis[i].id = DW_NULL_ROW;
    my_vis[i].epoch = 0u;
  }
  __syncthreads();
  uint32_t epoch = 0u;
  float worst = dw_worst_score(metric);

  for (uint32_t q = blockIdx.x; q < q_cnt; q += gridDim.x) {
    epoch++;
    if (epoch == 0u) {
      for (uint32_t i = tid; i < v_cap; i += blockDim.x) {
        my_vis[i].id = DW_NULL_ROW;
        my_vis[i].epoch = 0u;
      }
      __syncthreads();
      epoch = 1u;
    }
    if (tid < itopk) {
      s_itopk[tid].score = worst;
      s_itopk[tid].id = DW_NULL_ROW;
    }
    __syncthreads();

    /* Phase 1: Optional HNSW upper-layer greedy descent (CTA-uniform barriers!) */
    uint32_t start_base = entry_node;
    if (l_max > 0u) {
      __shared__ uint32_t s_step_u, s_r0, s_r1, s_cont;
      if (tid == 0u) s_cur_node = entry_node;
      __syncthreads();
      for (int ul = (int)l_max - 1; ul >= 0; --ul) {
        if (warp == 0u) {
          uint32_t b_id = node_ids[s_cur_node];
          float sc = dw_graph_score_node(q_vecs, q_norm, q_scale, q_norm2,
                                         b_vecs, b_norm, b_scale, b_norm2,
                                         q, b_id, dim, d_pad, vec_dtype,
                                         metric, prenorm, lane);
          if (lane == 0u) s_cur_score = sc;
        }
        __syncthreads();
        for (uint32_t step = 0u; step < 256u; ++step) {
          if (tid == 0u) {
            uint32_t u = s_cur_node;
            s_step_u = u;
            s_r0 = row_ptr[u];
            s_r1 = row_ptr[u + 1u];
          }
          __syncthreads();
          uint32_t r0 = s_r0, r1 = s_r1;
          for (uint32_t e = r0; e < r1; ++e) {
            if (warp == 0u) {
              uint32_t nb_u = col_idx[e];
              uint32_t nb_b = node_ids[nb_u];
              float nsc = dw_graph_score_node(q_vecs, q_norm, q_scale, q_norm2,
                                              b_vecs, b_norm, b_scale, b_norm2,
                                              q, nb_b, dim, d_pad, vec_dtype,
                                              metric, prenorm, lane);
              if (lane == 0u) {
                DwCand cand = {nsc, nb_b};
                DwCand cur_c = {s_cur_score, node_ids[s_cur_node]};
                if (dw_cand_better(cand, cur_c, metric)) {
                  s_cur_node = nb_u;
                  s_cur_score = nsc;
                }
              }
            }
          }
          __syncthreads();
          if (tid == 0u) s_cont = (s_cur_node != s_step_u) ? 1u : 0u;
          __syncthreads();
          if (s_cont == 0u) break;
        }
        if (tid == 0u) s_cur_node = down_ptr[s_cur_node];
        __syncthreads();
      }
      start_base = s_cur_node;
    }

    /* Phase 2: Step-0 seed insertion & deduplication */
    if (tid == 0u) {
      s_batch_cnt = 0u;
      if (start_base < n_vecs && dw_visited_try_insert(my_vis, v_mask, epoch, start_base)) {
        s_batch[s_batch_cnt++].id = start_base;
      }
      uint32_t n_extra = (seed_mode == DW_SEED_SPLITMIX64) ? (itopk < 32u ? itopk : 32u) : 0u;
      for (uint32_t s = 0u; s < n_extra && s_batch_cnt < itopk; ++s) {
        uint32_t cand_id = (uint32_t)(dw_mix64((uint64_t)(q_base + q) * 131u + s, rng_seed) % n_vecs);
        if (dw_visited_try_insert(my_vis, v_mask, epoch, cand_id)) {
          s_batch[s_batch_cnt++].id = cand_id;
        }
      }
    }
    __syncthreads();
    for (uint32_t bi = warp; bi < s_batch_cnt; bi += 8u) {
      uint32_t nid = s_batch[bi].id;
      float sc = dw_graph_score_node(q_vecs, q_norm, q_scale, q_norm2,
                                     b_vecs, b_norm, b_scale, b_norm2,
                                     q, nid, dim, d_pad, vec_dtype, metric,
                                     prenorm, lane);
      if (lane == 0u) s_batch[bi].score = sc;
    }
    __syncthreads();
    if (tid == 0u) {
      for (uint32_t bi = 0u; bi < s_batch_cnt; ++bi) {
        DwCand c = s_batch[bi];
        bool dup = false;
        for (uint32_t j = 0u; j < itopk; ++j) {
          if (s_itopk[j].id == c.id) { dup = true; break; }
        }
        if (!dup) dw_topk_insert_sorted(s_itopk, itopk, c, metric);
      }
    }
    __syncthreads();

    /* Phase 3: Iterative beam expansion on Layer-0 fixed-degree adjacency */
    for (uint32_t step = 0u; step < max_steps; ++step) {
      if (tid == 0u) {
        s_n_parents = 0u;
        for (uint32_t i = 0u; i < itopk && s_n_parents < search_width; ++i) {
          uint32_t raw_id = s_itopk[i].id;
          if (raw_id != DW_NULL_ROW && (raw_id & 0x80000000u) == 0u) {
            s_parents[s_n_parents++] = raw_id;
            s_itopk[i].id = raw_id | 0x80000000u; /* mark expanded */
          }
        }
        s_batch_cnt = 0u;
        for (uint32_t p = 0u; p < s_n_parents; ++p) {
          uint64_t row_off = (uint64_t)s_parents[p] * (uint64_t)deg;
          for (uint32_t d = 0u; d < deg; ++d) {
            uint32_t nb = adj[row_off + d];
            if (nb < n_vecs && s_batch_cnt < 512u &&
                dw_visited_try_insert(my_vis, v_mask, epoch, nb)) {
              s_batch[s_batch_cnt++].id = nb;
            }
          }
        }
      }
      __syncthreads();
      if (s_n_parents == 0u) break;
      for (uint32_t bi = warp; bi < s_batch_cnt; bi += 8u) {
        uint32_t nid = s_batch[bi].id;
        float sc = dw_graph_score_node(q_vecs, q_norm, q_scale, q_norm2,
                                       b_vecs, b_norm, b_scale, b_norm2,
                                       q, nid, dim, d_pad, vec_dtype, metric,
                                       prenorm, lane);
        if (lane == 0u) s_batch[bi].score = sc;
      }
      __syncthreads();
      if (tid == 0u) {
        for (uint32_t bi = 0u; bi < s_batch_cnt; ++bi) {
          DwCand cand = s_batch[bi];
          bool dup = false;
          for (uint32_t j = 0u; j < itopk; ++j) {
            uint32_t rj = s_itopk[j].id;
            if (rj != DW_NULL_ROW && (rj & 0x7FFFFFFFu) == cand.id) {
              dup = true;
              break;
            }
          }
          if (!dup) {
            /* Compare ignoring bit 31 expanded tag */
            DwCand tail = s_itopk[itopk - 1u];
            DwCand tail_clean = {tail.score, tail.id == DW_NULL_ROW ? DW_NULL_ROW : (tail.id & 0x7FFFFFFFu)};
            if (dw_cand_better(cand, tail_clean, metric)) {
              int pos = (int)itopk - 1;
              while (pos > 0) {
                DwCand prev = s_itopk[pos - 1];
                DwCand prev_clean = {prev.score, prev.id == DW_NULL_ROW ? DW_NULL_ROW : (prev.id & 0x7FFFFFFFu)};
                if (!dw_cand_better(cand, prev_clean, metric)) break;
                s_itopk[pos] = prev;
                pos--;
              }
              s_itopk[pos] = cand;
            }
          }
        }
      }
      __syncthreads();
    }

    /* Emit final Top-K (clearing bit 31 expanded tag) */
    if (tid < k_out) {
      uint64_t dst = (uint64_t)q * (uint64_t)k_out + (uint64_t)tid;
      DwCand out_c = s_itopk[tid];
      if (out_c.id != DW_NULL_ROW) out_c.id &= 0x7FFFFFFFu;
      if (out_cands_opt != nullptr) out_cands_opt[dst] = out_c;
      if (out_dists_opt != nullptr) out_dists_opt[dst] = out_c.score;
      if (out_ids_opt != nullptr) out_ids_opt[dst] = out_c.id;
    }
    __syncthreads();
  }
}

#endif /* DW_VEC_GRAPH_CUH */
