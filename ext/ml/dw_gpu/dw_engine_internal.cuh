#ifndef DW_ENGINE_INTERNAL_CUH
#define DW_ENGINE_INTERNAL_CUH

#include "dw_arch_common.cuh"
#include "dw_hopper_sync.cuh"
#include <pthread.h>

#define DW_COL_EMPTY 0u
#define DW_COL_UPLOADING 1u
#define DW_COL_READY 2u

struct DwFenceSet {
  cudaEvent_t ev_write_done;
  cudaEvent_t ev_last_read_compute;
  cudaEvent_t ev_last_read_d2h;
};

struct DwColMeta {
  uint32_t state;
  uint32_t dtype;
  uint64_t n_rows;
  uint32_t has_valid;
  uint64_t dict_id;
  uint32_t is_sorted_dict;
  uint32_t dict_cardinality;
  uint64_t col_gen;
  uint64_t owner_lease_token;
  uint64_t tx_start_gen;
  uint64_t tx_total_rows;
  uint32_t tx_dtype;
  uint32_t tx_has_valid;
  uint64_t next_data_row;
  uint64_t next_valid_row;
  DwFenceSet fence;
};

struct DwHashMeta {
  uint32_t valid;
  uint32_t is_tier_b;
  uint32_t unique_keys;
  uint32_t deterministic_csr;
  uint32_t key_dtype;
  uint32_t p_eff;
  uint32_t build_col_id;
  uint64_t n_build;
  uint64_t cap_a;
  uint64_t hash_gen;
  uint64_t bound_build_col_gen;
  uint64_t build_dict_id;
  uint64_t off_in_r1;
  uint64_t sz_bytes;
  DwFenceSet fence;
};

struct DwVecMeta {
  uint32_t base_valid;
  uint32_t query_valid;
  uint32_t rerank_fp32_valid;
  uint32_t query_fp32_valid;
  uint32_t ivf_valid;
  uint32_t graph_valid;
  uint32_t last_search_valid;
  uint32_t active_base_n;
  uint32_t active_base_dim;
  uint32_t active_query_q;
  uint32_t active_query_dim;
  uint32_t last_q;
  uint32_t last_k;
  uint32_t ivf_nlist;
  uint32_t ivf_m_sub;
  uint32_t ivf_metric;
  uint32_t ivf_prenorm;
  uint32_t ivf_mode;
  uint32_t graph_deg;
  uint32_t graph_l_max;
  uint32_t graph_n_upper;
  uint32_t graph_n_edges;
  uint32_t graph_entry_node;
  uint64_t base_vec_gen;
  uint64_t query_gen;
  uint64_t rerank_bound_base_gen;
  uint64_t query_fp32_bound_gen;
  uint64_t ivf_gen;
  uint64_t ivf_bound_base_gen;
  uint64_t graph_gen;
  uint64_t graph_bound_base_gen;
  DwFenceSet base_fence;
  DwFenceSet query_fence;
  DwFenceSet result_fence;
  DwFenceSet ivf_fence;
  DwFenceSet graph_fence;
};

struct DwCtrlBlock {
  uint32_t tile_counter;
  uint32_t device_err_word;
  uint64_t device_required_cap;
  uint8_t null_group_slot[256];
};

struct DwEngine {
  pthread_mutex_t op_mu;
  DwConfig cfg;
  DwArenaPlan plan;
  int device_id;
  int sm_major;
  int sm_minor;
  int sm_count;
  int max_optin_smem;
  int l2_cache_bytes;
  int poisoned;
  uint32_t lease_quarantined;
  uint64_t hash_seed;
  uint64_t device_total_bytes;
  uint64_t device_free_before;
  uint64_t device_free_after;
  uint8_t *slab;
#ifdef DW_GPU_SANITIZER_SPLIT_ALLOC
  uint8_t *split_r0, *split_r1, *split_r2, *split_r3, *split_r4;
#endif
  uint8_t *pinned_in[2];
  uint8_t *pinned_out[2];
  uint8_t *pinned_lease;
  uint64_t staging_bytes;
  cudaStream_t s_compute;
  cudaStream_t s_h2d;
  cudaStream_t s_d2h;
  cudaEvent_t ev_t0, ev_t1;
  DwColMeta cols[256];
  DwHashMeta hashes[6];
  DwVecMeta vec;
};

struct DwDeviceGuard {
  int orig_dev;
  int active;
  int ok;
  explicit DwDeviceGuard(int target_dev) : orig_dev(-1), active(0), ok(0) {
    if (cudaGetDevice(&orig_dev) == cudaSuccess) {
      if (orig_dev == target_dev) {
        ok = 1;
      } else if (cudaSetDevice(target_dev) == cudaSuccess) {
        active = 1;
        ok = 1;
      }
    }
  }
  ~DwDeviceGuard() {
    if (active && orig_dev >= 0) (void)cudaSetDevice(orig_dev);
  }
};

static inline int dw_is_poisoned(const DwEngine *e) {
  return (e == NULL) ? 1 : __atomic_load_n(&e->poisoned, __ATOMIC_ACQUIRE);
}
static inline void dw_set_poisoned(DwEngine *e) {
  if (e != NULL) __atomic_store_n(&e->poisoned, 1, __ATOMIC_RELEASE);
}
static inline uint32_t dw_is_quarantined(const DwEngine *e) {
  return (e == NULL) ? 1u : __atomic_load_n(&e->lease_quarantined, __ATOMIC_ACQUIRE);
}
static inline void dw_set_quarantined(DwEngine *e) {
  if (e != NULL) __atomic_store_n(&e->lease_quarantined, 1u, __ATOMIC_RELEASE);
}

static inline int dw_check_cuda(DwEngine *e, cudaError_t err) {
  if (err == cudaSuccess) return DW_OK;
  dw_set_poisoned(e);
  return DW_ERR_CUDA;
}

static inline int dw_metrics_begin(DwOpMetrics *m) {
  if (m == NULL) return DW_OK;
  if (m->abi_version != DW_GPU_ABI_VERSION ||
      m->struct_size != (uint32_t)sizeof(DwOpMetrics)) {
    return DW_ERR_INVALID_ARG;
  }
  uint32_t v = m->abi_version, sz = m->struct_size;
  memset(m, 0, sizeof(*m));
  m->abi_version = v;
  m->struct_size = sz;
  return DW_OK;
}

static inline uint8_t *dw_r0_ptr(DwEngine *e) {
#ifdef DW_GPU_SANITIZER_SPLIT_ALLOC
  return e->split_r0;
#else
  return e->slab + e->plan.off_r0;
#endif
}
static inline uint8_t *dw_r1_ptr(DwEngine *e) {
#ifdef DW_GPU_SANITIZER_SPLIT_ALLOC
  return e->split_r1;
#else
  return e->slab + e->plan.off_r1;
#endif
}
static inline uint8_t *dw_r2_ptr(DwEngine *e) {
#ifdef DW_GPU_SANITIZER_SPLIT_ALLOC
  return e->split_r2;
#else
  return e->slab + e->plan.off_r2;
#endif
}
static inline DwCtrlBlock *dw_r3_ptr(DwEngine *e) {
#ifdef DW_GPU_SANITIZER_SPLIT_ALLOC
  return (DwCtrlBlock *)e->split_r3;
#else
  return (DwCtrlBlock *)(e->slab + e->plan.off_r3);
#endif
}
static inline uint8_t *dw_r4_ptr(DwEngine *e) {
#ifdef DW_GPU_SANITIZER_SPLIT_ALLOC
  return e->split_r4;
#else
  return e->slab + e->plan.off_r4;
#endif
}

static inline uint8_t *dw_col_data_ptr(DwEngine *e, uint32_t col_id) {
  uint64_t stride = e->plan.slot_data_bytes + e->plan.slot_valid_bytes;
  return dw_r0_ptr(e) + (uint64_t)col_id * stride;
}

static inline uint32_t *dw_col_valid_ptr(DwEngine *e, uint32_t col_id) {
  uint64_t stride = e->plan.slot_data_bytes + e->plan.slot_valid_bytes;
  return (uint32_t *)(dw_r0_ptr(e) + (uint64_t)col_id * stride +
                      e->plan.slot_data_bytes);
}

static inline cudaError_t dw_fence_wait_writer(cudaStream_t st,
                                               const DwFenceSet *f) {
  cudaError_t err = cudaStreamWaitEvent(st, f->ev_write_done, 0);
  if (err != cudaSuccess) return err;
  err = cudaStreamWaitEvent(st, f->ev_last_read_compute, 0);
  if (err != cudaSuccess) return err;
  return cudaStreamWaitEvent(st, f->ev_last_read_d2h, 0);
}

static inline cudaError_t dw_fence_record_writer(cudaStream_t st,
                                                 DwFenceSet *f) {
  return cudaEventRecord(f->ev_write_done, st);
}

static inline cudaError_t dw_fence_wait_reader(cudaStream_t st,
                                               const DwFenceSet *f) {
  return cudaStreamWaitEvent(st, f->ev_write_done, 0);
}

static inline cudaError_t dw_fence_record_reader(cudaStream_t st,
                                                 DwFenceSet *f, int is_d2h) {
  return cudaEventRecord(is_d2h ? f->ev_last_read_d2h : f->ev_last_read_compute,
                         st);
}

/* R2 layout offset helper matching dw_compute_r2 byte-for-byte */
struct DwVecPtrs {
  uint8_t *q_vecs;
  float *q_fp32;
  float *q_norm;
  float *q_scale;
  double *q_norm2;
  float *out_dists;
  uint32_t *out_ids;
  uint8_t *b_vecs;
  float *b_fp32;
  float *b_norm;
  float *b_scale;
  double *b_norm2;
  float *ivf_centroids;
  float *ivf_codebooks;
  uint32_t *ivf_offsets;
  uint32_t *ivf_lengths;
  uint8_t *ivf_codes;
  uint32_t *ivf_ids;
  uint32_t *graph_adj;
  uint32_t *graph_level_offsets;
  uint32_t *graph_row_ptr;
  uint32_t *graph_col_idx;
  uint32_t *graph_node_ids;
  uint32_t *graph_down_ptr;
};

static inline DwVecPtrs dw_get_vec_ptrs(DwEngine *e) {
  DwVecPtrs vp;
  memset(&vp, 0, sizeof(vp));
  if (e->cfg.vec_dtype == DW_TYPE_NONE) return vp;
  uint8_t *cur = dw_r2_ptr(e);
  uint64_t eb = dw_dtype_bytes(e->cfg.vec_dtype);
  uint64_t N = e->cfg.max_vec_n, D = e->cfg.max_vec_d;
  uint64_t Q = e->cfg.max_queries, K = e->cfg.max_k;
  uint64_t NL = e->cfg.max_nlist, MS = e->cfg.max_m_sub;
  uint64_t DEG = e->cfg.max_graph_deg;
  uint64_t d_pad = 0, d_f32 = 0, al = 0;
  dw_align_up(D, 16u / eb, &d_pad);
  dw_align_up(D, 4u, &d_f32);
#define DW_CARVE(dst, typ, bytes) \
  do { dw_align256((bytes), &al); (dst) = (typ *)cur; cur += al; } while (0)
  if (Q > 0u && K > 0u) {
    DW_CARVE(vp.q_vecs, uint8_t, Q * d_pad * eb);
    if (e->cfg.rerank_fp32_enabled) DW_CARVE(vp.q_fp32, float, Q * d_f32 * 4u);
    DW_CARVE(vp.q_norm, float, Q * 4u);
    DW_CARVE(vp.q_scale, float, Q * 4u);
    DW_CARVE(vp.q_norm2, double, Q * 8u);
    DW_CARVE(vp.out_dists, float, Q * K * 4u);
    DW_CARVE(vp.out_ids, uint32_t, Q * K * 4u);
  }
  if (N > 0u) {
    DW_CARVE(vp.b_vecs, uint8_t, N * d_pad * eb);
    if (e->cfg.rerank_fp32_enabled) DW_CARVE(vp.b_fp32, float, N * d_f32 * 4u);
    DW_CARVE(vp.b_norm, float, N * 4u);
    DW_CARVE(vp.b_scale, float, N * 4u);
    DW_CARVE(vp.b_norm2, double, N * 8u);
  }
  if (NL > 0u) {
    uint64_t n_ivf = N + 31u * NL;
    DW_CARVE(vp.ivf_centroids, float, NL * d_f32 * 4u);
    DW_CARVE(vp.ivf_codebooks, float, 256u * D * 4u);
    DW_CARVE(vp.ivf_offsets, uint32_t, (NL + 1u) * 4u);
    DW_CARVE(vp.ivf_lengths, uint32_t, NL * 4u);
    DW_CARVE(vp.ivf_codes, uint8_t, n_ivf * MS);
    DW_CARVE(vp.ivf_ids, uint32_t, n_ivf * 4u);
  }
  if (DEG > 0u && N > 0u) {
    DW_CARVE(vp.graph_adj, uint32_t, N * DEG * 4u);
    if (e->cfg.max_upper_nodes > 0u) {
      uint64_t ul = e->cfg.max_upper_levels, un = e->cfg.max_upper_nodes;
      uint64_t ue = e->cfg.max_upper_edges;
      DW_CARVE(vp.graph_level_offsets, uint32_t, (ul + 1u) * 4u);
      DW_CARVE(vp.graph_row_ptr, uint32_t, (un + 1u) * 4u);
      DW_CARVE(vp.graph_col_idx, uint32_t, ue * 4u);
      DW_CARVE(vp.graph_node_ids, uint32_t, un * 4u);
      DW_CARVE(vp.graph_down_ptr, uint32_t, un * 4u);
    }
  }
#undef DW_CARVE
  return vp;
}

#endif /* DW_ENGINE_INTERNAL_CUH */
