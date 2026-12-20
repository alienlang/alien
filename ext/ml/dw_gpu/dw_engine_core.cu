#include "dw_engine_internal.cuh"

extern "C" {
void dw_warmup_filter_sort(cudaStream_t st);
void dw_warmup_join(cudaStream_t st);
void dw_warmup_agg(cudaStream_t st);
void dw_warmup_vec_exact(cudaStream_t st);
void dw_warmup_vec_ivf(cudaStream_t st);
void dw_warmup_vec_graph(cudaStream_t st);
}

static int dw_fence_init(DwFenceSet *f, cudaStream_t st) {
  if (cudaEventCreateWithFlags(&f->ev_write_done, cudaEventDisableTiming) != cudaSuccess) return 0;
  if (cudaEventCreateWithFlags(&f->ev_last_read_compute, cudaEventDisableTiming) != cudaSuccess) return 0;
  if (cudaEventCreateWithFlags(&f->ev_last_read_d2h, cudaEventDisableTiming) != cudaSuccess) return 0;
  if (cudaEventRecord(f->ev_write_done, st) != cudaSuccess ||
      cudaEventRecord(f->ev_last_read_compute, st) != cudaSuccess ||
      cudaEventRecord(f->ev_last_read_d2h, st) != cudaSuccess) return 0;
  return 1;
}

static void dw_fence_destroy(DwFenceSet *f) {
  if (f->ev_write_done) cudaEventDestroy(f->ev_write_done);
  if (f->ev_last_read_compute) cudaEventDestroy(f->ev_last_read_compute);
  if (f->ev_last_read_d2h) cudaEventDestroy(f->ev_last_read_d2h);
  memset(f, 0, sizeof(*f));
}

int dw_compute_plan(const DwConfig *cfg, DwArenaPlan *out_plan) {
  return dw_compute_plan_inline(cfg, out_plan);
}

int dw_arena_plan_equal(const DwArenaPlan *a, const DwArenaPlan *b) {
  return dw_arena_plan_equal_inline(a, b);
}

int dw_engine_create(const DwConfig *cfg, DwEngine **out_eng) {
  if (cfg == NULL || out_eng == NULL) return DW_ERR_INVALID_ARG;
  *out_eng = NULL;
  DwArenaPlan plan;
  int rc = dw_compute_plan_inline(cfg, &plan);
  if (rc != DW_OK) return rc;

  int dev_cnt = 0;
  if (cudaGetDeviceCount(&dev_cnt) != cudaSuccess ||
      (int)cfg->device_id >= dev_cnt) {
    return DW_ERR_UNSUPPORTED;
  }
  DwDeviceGuard dev_guard((int)cfg->device_id);
  if (!dev_guard.ok) return DW_ERR_CUDA;
  cudaDeviceProp prop;
  if (cudaGetDeviceProperties(&prop, (int)cfg->device_id) != cudaSuccess) {
    return DW_ERR_CUDA;
  }
  int optin_smem = 0;
  cudaDeviceGetAttribute(&optin_smem, cudaDevAttrMaxSharedMemoryPerBlockOptin,
                         (int)cfg->device_id);
  bool is_sm80 = (prop.major == 8 && prop.minor == 0 && optin_smem >= 166912);
  bool is_sm90 = (prop.major == 9 && prop.minor == 0 && optin_smem >= 232448);
  if (!is_sm80 && !is_sm90) return DW_ERR_UNSUPPORTED;

  size_t free_b = 0, total_b = 0;
  if (cudaMemGetInfo(&free_b, &total_b) != cudaSuccess) return DW_ERR_CUDA;
  uint64_t limit = (cfg->vram_budget_bytes > 0u)
                       ? cfg->vram_budget_bytes
                       : ((uint64_t)free_b / 100u) * 85u;
  if (plan.total_slab_bytes > limit) return DW_ERR_VRAM_BUDGET;

  DwEngine *e = (DwEngine *)calloc(1, sizeof(DwEngine));
  if (e == NULL) return DW_ERR_VRAM_BUDGET;
  pthread_mutex_init(&e->op_mu, NULL);
  e->cfg = *cfg;
  e->plan = plan;
  e->device_id = (int)cfg->device_id;
  e->sm_major = prop.major;
  e->sm_minor = prop.minor;
  e->sm_count = prop.multiProcessorCount;
  e->max_optin_smem = optin_smem;
  e->l2_cache_bytes = prop.l2CacheSize;
  e->device_total_bytes = (uint64_t)total_b;
  e->device_free_before = (uint64_t)free_b;
  e->hash_seed = 0x9e3779b97f4a7c15ULL ^ (uint64_t)(uintptr_t)e;
  e->staging_bytes =
      (cfg->staging_bytes > 0u) ? cfg->staging_bytes : (4u * 1024u * 1024u);

  cudaError_t ce = cudaSuccess;
#ifdef DW_GPU_SANITIZER_SPLIT_ALLOC
  if (plan.sz_r0 > 0u) ce = cudaMalloc((void **)&e->split_r0, (size_t)plan.sz_r0);
  if (ce == cudaSuccess && plan.sz_r1 > 0u) ce = cudaMalloc((void **)&e->split_r1, (size_t)plan.sz_r1);
  if (ce == cudaSuccess && plan.sz_r2 > 0u) ce = cudaMalloc((void **)&e->split_r2, (size_t)plan.sz_r2);
  if (ce == cudaSuccess && plan.sz_r3 > 0u) ce = cudaMalloc((void **)&e->split_r3, (size_t)plan.sz_r3);
  if (ce == cudaSuccess && plan.sz_r4 > 0u) ce = cudaMalloc((void **)&e->split_r4, (size_t)plan.sz_r4);
#else
  ce = cudaMalloc((void **)&e->slab, (size_t)plan.total_slab_bytes);
#endif
  if (ce != cudaSuccess) { dw_engine_destroy(e); return DW_ERR_VRAM_BUDGET; }

  if (cudaHostAlloc((void **)&e->pinned_in[0], (size_t)e->staging_bytes, cudaHostAllocDefault) != cudaSuccess ||
      cudaHostAlloc((void **)&e->pinned_in[1], (size_t)e->staging_bytes, cudaHostAllocDefault) != cudaSuccess ||
      cudaHostAlloc((void **)&e->pinned_out[0], (size_t)e->staging_bytes, cudaHostAllocDefault) != cudaSuccess ||
      cudaHostAlloc((void **)&e->pinned_out[1], (size_t)e->staging_bytes, cudaHostAllocDefault) != cudaSuccess ||
      cudaHostAlloc((void **)&e->pinned_lease, (size_t)e->staging_bytes, cudaHostAllocDefault) != cudaSuccess) {
    dw_engine_destroy(e);
    return DW_ERR_VRAM_BUDGET;
  }
  if (cudaStreamCreateWithFlags(&e->s_compute, cudaStreamNonBlocking) != cudaSuccess ||
      cudaStreamCreateWithFlags(&e->s_h2d, cudaStreamNonBlocking) != cudaSuccess ||
      cudaStreamCreateWithFlags(&e->s_d2h, cudaStreamNonBlocking) != cudaSuccess ||
      cudaEventCreate(&e->ev_t0) != cudaSuccess ||
      cudaEventCreate(&e->ev_t1) != cudaSuccess) {
    dw_engine_destroy(e);
    return DW_ERR_CUDA;
  }
  for (uint32_t i = 0u; i < cfg->max_col_slots; ++i) {
    if (!dw_fence_init(&e->cols[i].fence, e->s_compute)) { dw_engine_destroy(e); return DW_ERR_CUDA; }
  }
  uint64_t r1_off = 0u;
  for (uint32_t t = 0u; t < cfg->max_hash_tables; ++t) {
    if (!dw_fence_init(&e->hashes[t].fence, e->s_compute)) { dw_engine_destroy(e); return DW_ERR_CUDA; }
    e->hashes[t].off_in_r1 = r1_off;
    uint64_t b = cfg->max_build_rows[t];
    if (b > 0u) {
      uint64_t sl = plan.bucket_slots[t], P = cfg->max_hash_partitions, sz = 0u;
      dw_add_aligned(&sz, sl, cfg->max_hash_key_bytes);
      dw_add_aligned(&sz, sl, 4u);
      dw_add_aligned(&sz, sl, 4u);
      dw_add_aligned(&sz, b, 4u);
      dw_add_aligned(&sz, P + 1u, 4u);
      dw_add_aligned(&sz, P + 1u, 4u);
      e->hashes[t].sz_bytes = sz;
      r1_off += sz;
    }
  }
  if (!dw_fence_init(&e->vec.base_fence, e->s_compute) ||
      !dw_fence_init(&e->vec.query_fence, e->s_compute) ||
      !dw_fence_init(&e->vec.result_fence, e->s_compute) ||
      !dw_fence_init(&e->vec.ivf_fence, e->s_compute) ||
      !dw_fence_init(&e->vec.graph_fence, e->s_compute)) {
    dw_engine_destroy(e);
    return DW_ERR_CUDA;
  }
  if (cudaMemsetAsync(dw_r3_ptr(e), 0, DW_PLAN_CTRL_BYTES, e->s_compute) != cudaSuccess ||
      cudaEventRecord(e->ev_t0, e->s_h2d) != cudaSuccess ||
      cudaStreamWaitEvent(e->s_compute, e->ev_t0, 0) != cudaSuccess ||
      cudaEventRecord(e->ev_t1, e->s_compute) != cudaSuccess ||
      cudaStreamWaitEvent(e->s_h2d, e->ev_t1, 0) != cudaSuccess ||
      cudaStreamWaitEvent(e->s_d2h, e->ev_t1, 0) != cudaSuccess ||
      cudaEventRecord(e->ev_t0, e->s_d2h) != cudaSuccess ||
      cudaStreamWaitEvent(e->s_compute, e->ev_t0, 0) != cudaSuccess ||
      cudaMemcpyAsync(e->pinned_out[0], dw_r3_ptr(e), 8u, cudaMemcpyDeviceToHost, e->s_compute) != cudaSuccess) {
    dw_engine_destroy(e);
    return DW_ERR_CUDA;
  }
  dw_warmup_filter_sort(e->s_compute);
  dw_warmup_join(e->s_compute);
  dw_warmup_agg(e->s_compute);
  dw_warmup_vec_exact(e->s_compute);
  dw_warmup_vec_ivf(e->s_compute);
  dw_warmup_vec_graph(e->s_compute);
  if (cudaGetLastError() != cudaSuccess ||
      cudaStreamSynchronize(e->s_compute) != cudaSuccess) {
    dw_engine_destroy(e);
    return DW_ERR_CUDA;
  }

  size_t free_after = 0;
  if (cudaMemGetInfo(&free_after, &total_b) == cudaSuccess) {
    e->device_free_after = (uint64_t)free_after;
  }
  *out_eng = e;
  return DW_OK;
}

#ifdef DW_GPU_TEST_FAULT_INJECT
extern int g_dw_inject_fail_dev_sel;
extern int g_dw_inject_fail_dev_sync;
extern int g_dw_freed_pinned_lease;
extern int g_dw_freed_pinned_io;
#endif

void dw_engine_destroy(DwEngine *e) {
  if (e == NULL) return;
  DwDeviceGuard dev_guard(e->device_id);
  int dev_ok = dev_guard.ok;
#ifdef DW_GPU_TEST_FAULT_INJECT
  if (g_dw_inject_fail_dev_sel) dev_ok = 0;
#endif
  int streams_ok = 0;
  if (dev_ok) {
    cudaError_t c1 = e->s_compute ? cudaStreamSynchronize(e->s_compute) : cudaSuccess;
    cudaError_t c2 = e->s_h2d ? cudaStreamSynchronize(e->s_h2d) : cudaSuccess;
    cudaError_t c3 = e->s_d2h ? cudaStreamSynchronize(e->s_d2h) : cudaSuccess;
    streams_ok = (c1 == cudaSuccess && c2 == cudaSuccess && c3 == cudaSuccess) ? 1 : 0;
  }
  int need_dev_sync = (!streams_ok || dw_is_poisoned(e) || dw_is_quarantined(e)) ? 1 : 0;
  int dev_sync_ok = 0;
  if (dev_ok && need_dev_sync) {
    cudaError_t dse = cudaDeviceSynchronize();
#ifdef DW_GPU_TEST_FAULT_INJECT
    if (g_dw_inject_fail_dev_sync) dse = cudaErrorUnknown;
#endif
    dev_sync_ok = (dse == cudaSuccess) ? 1 : 0;
  }
  int pinned_free_ok = (dev_ok && (!need_dev_sync || dev_sync_ok)) ? 1 : 0;
  for (uint32_t i = 0u; i < e->cfg.max_col_slots; ++i) dw_fence_destroy(&e->cols[i].fence);
  for (uint32_t t = 0u; t < e->cfg.max_hash_tables; ++t) dw_fence_destroy(&e->hashes[t].fence);
  dw_fence_destroy(&e->vec.base_fence);
  dw_fence_destroy(&e->vec.query_fence);
  dw_fence_destroy(&e->vec.result_fence);
  dw_fence_destroy(&e->vec.ivf_fence);
  dw_fence_destroy(&e->vec.graph_fence);
  if (e->ev_t0) cudaEventDestroy(e->ev_t0);
  if (e->ev_t1) cudaEventDestroy(e->ev_t1);
  if (e->s_compute) cudaStreamDestroy(e->s_compute);
  if (e->s_h2d) cudaStreamDestroy(e->s_h2d);
  if (e->s_d2h) cudaStreamDestroy(e->s_d2h);
  if (pinned_free_ok) {
    for (int i = 0; i < 2; ++i) {
      if (e->pinned_in[i]) { cudaFreeHost(e->pinned_in[i]);
#ifdef DW_GPU_TEST_FAULT_INJECT
        g_dw_freed_pinned_io++;
#endif
      }
      if (e->pinned_out[i]) { cudaFreeHost(e->pinned_out[i]);
#ifdef DW_GPU_TEST_FAULT_INJECT
        g_dw_freed_pinned_io++;
#endif
      }
    }
    if (e->pinned_lease) {
      cudaFreeHost(e->pinned_lease);
#ifdef DW_GPU_TEST_FAULT_INJECT
      g_dw_freed_pinned_lease++;
#endif
    }
  }
#ifdef DW_GPU_SANITIZER_SPLIT_ALLOC
  if (e->split_r0) cudaFree(e->split_r0);
  if (e->split_r1) cudaFree(e->split_r1);
  if (e->split_r2) cudaFree(e->split_r2);
  if (e->split_r3) cudaFree(e->split_r3);
  if (e->split_r4) cudaFree(e->split_r4);
#else
  if (e->slab) cudaFree(e->slab);
#endif
  pthread_mutex_destroy(&e->op_mu);
  free(e);
}

int dw_engine_sync(DwEngine *e) {
  if (e == NULL) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cudaError_t ce = cudaStreamSynchronize(e->s_compute);
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(e->s_h2d);
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(e->s_d2h);
  if (ce != cudaSuccess) e->poisoned = 1;
  pthread_mutex_unlock(&e->op_mu);
  return (ce == cudaSuccess) ? DW_OK : DW_ERR_CUDA;
}

int dw_engine_get_vram_stats(DwEngine *e, DwVramStats *out) {
  if (e == NULL || out == NULL) return DW_ERR_INVALID_ARG;
  if (out->abi_version != DW_GPU_ABI_VERSION ||
      out->struct_size != (uint32_t)sizeof(DwVramStats)) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  out->sm_major = (uint32_t)e->sm_major;
  out->sm_minor = (uint32_t)e->sm_minor;
  out->max_optin_smem_bytes = (uint32_t)e->max_optin_smem;
  out->sm_count = (uint32_t)e->sm_count;
  out->total_slab_bytes = e->plan.total_slab_bytes;
  out->pinned_host_bytes = 5u * e->staging_bytes;
  out->device_total_bytes = e->device_total_bytes;
  out->device_free_before = e->device_free_before;
  out->device_free_after = e->device_free_after;
  out->driver_delta_bytes = (e->device_free_before >= e->device_free_after)
                                ? (e->device_free_before - e->device_free_after)
                                : 0u;
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_graph_invalidate(DwEngine *e) {
  if (e == NULL) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  e->vec.graph_valid = 0u;
  e->vec.graph_gen++;
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}
