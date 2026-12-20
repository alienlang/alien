#include "dw_engine_internal.cuh"
#include "dw_vec_exact.cuh"

extern "C" void dw_warmup_vec_exact(cudaStream_t st) {
  dw_compute_vec_norms_kernel<<<1, 32, 0, st>>>(nullptr, nullptr, nullptr, nullptr, 0, 0, 0, 0, 1);
  dw_vec_fill_empty_kernel<<<1, 32, 0, st>>>(nullptr, nullptr, 0, 0.0f, 1);
  dw_vec_exact_splitn_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 0, 0, 0, 0, 1, 5, 0, 0, 1, nullptr, nullptr, 1);
  dw_vec_merge_partials_kernel<<<1, 256, 0, st>>>(nullptr, 0, 0, 1, 1, 0, nullptr, nullptr, nullptr, 1);
  dw_vec_rerank_fp32_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, 0, 0, 0, 1, 1, 0, 0, nullptr, nullptr, 1);
}

static int dw_validate_quant_host_elems(const void *ptr, uint32_t n_vecs,
                                        uint32_t dim, uint32_t stride_elems,
                                        uint32_t dtype) {
  if (dtype == DW_TYPE_F32 || dtype == DW_TYPE_I8) return DW_OK;
  for (uint32_t r = 0u; r < n_vecs; ++r) {
    uint64_t row_off = (uint64_t)r * (uint64_t)stride_elems;
    for (uint32_t c = 0u; c < dim; ++c) {
      if (dtype == DW_TYPE_F16 && !dw_validate_fp16_bits(((const uint16_t *)ptr)[row_off + c])) return DW_ERR_INVALID_ARG;
      if (dtype == DW_TYPE_BF16 && !dw_validate_bf16_bits(((const uint16_t *)ptr)[row_off + c])) return DW_ERR_INVALID_ARG;
      if (dtype == DW_TYPE_FP8_E4M3 && !dw_validate_fp8_e4m3_bits(((const uint8_t *)ptr)[row_off + c])) return DW_ERR_INVALID_ARG;
    }
  }
  return DW_OK;
}

static int dw_upload_vec_common(DwEngine *e, int is_query, const void *host_ptr,
                                uint64_t host_bytes, uint32_t cnt, uint32_t dim,
                                uint32_t stride_elems, uint32_t dtype,
                                const float *scales_opt, uint32_t scale_count) {
  if (e == NULL || e->cfg.vec_dtype == DW_TYPE_NONE) return DW_ERR_INVALID_ARG;
  if (dtype != e->cfg.vec_dtype || dim < 1u || dim > e->cfg.max_vec_d ||
      stride_elems < dim) {
    return DW_ERR_INVALID_ARG;
  }
  uint32_t max_cnt = is_query ? e->cfg.max_queries : e->cfg.max_vec_n;
  if (max_cnt == 0u || cnt > max_cnt) return DW_ERR_INVALID_ARG;
  uint32_t eb = dw_dtype_bytes(dtype);
  uint64_t row_elems = 0u, need_bytes = 0u;
  if (!dw_u64_mul((uint64_t)cnt, (uint64_t)stride_elems, &row_elems) ||
      !dw_u64_mul(row_elems, (uint64_t)eb, &need_bytes)) {
    return DW_ERR_INVALID_ARG;
  }
  if (cnt > 0u && (host_ptr == NULL || host_bytes < need_bytes)) {
    return DW_ERR_INVALID_ARG;
  }
  bool needs_scale = (dtype == DW_TYPE_I8 || dtype == DW_TYPE_FP8_E4M3);
  if (needs_scale) {
    if (cnt > 0u && (scales_opt == NULL || (scale_count != cnt && scale_count != 1u))) {
      return DW_ERR_INVALID_ARG;
    }
    for (uint32_t i = 0u; i < (cnt > 0u ? scale_count : 0u); ++i) {
      if (!dw_validate_scale_f32(scales_opt[i])) return DW_ERR_INVALID_ARG;
    }
  } else if (scales_opt != NULL) {
    return DW_ERR_INVALID_ARG;
  }
  int qrc = dw_validate_quant_host_elems(host_ptr, cnt, dim, stride_elems, dtype);
  if (qrc != DW_OK) return qrc;

  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  DwVecPtrs vp = dw_get_vec_ptrs(e);
  uint64_t d_pad = 0u;
  dw_align_up(dim, 16u / eb, &d_pad);
  DwFenceSet *f = is_query ? &e->vec.query_fence : &e->vec.base_fence;
  uint8_t *dst_v = is_query ? vp.q_vecs : vp.b_vecs;
  float *dst_norm = is_query ? vp.q_norm : vp.b_norm;
  float *dst_sc = is_query ? vp.q_scale : vp.b_scale;
  double *dst_n2 = is_query ? vp.q_norm2 : vp.b_norm2;

  /* Pre-mutation invalidation + generation bump */
  if (is_query) {
    e->vec.query_valid = 0u; e->vec.query_fp32_valid = 0u; e->vec.query_gen++;
  } else {
    e->vec.base_valid = 0u; e->vec.rerank_fp32_valid = 0u;
    e->vec.ivf_valid = 0u; e->vec.graph_valid = 0u; e->vec.base_vec_gen++;
  }
  cudaError_t ce = dw_fence_wait_writer(e->s_h2d, f);
  int dma_enq = 0;
  if (ce == cudaSuccess && cnt > 0u) {
    uint64_t dst_row_b = d_pad * eb;
    uint64_t src_row_b = (uint64_t)stride_elems * eb;
    ce = cudaMemsetAsync(dst_v, 0, (size_t)((uint64_t)cnt * dst_row_b), e->s_h2d);
    if (ce == cudaSuccess) {
      if (dst_row_b == src_row_b && dim == d_pad) {
        ce = cudaMemcpyAsync(dst_v, host_ptr, (size_t)((uint64_t)cnt * dst_row_b),
                             cudaMemcpyHostToDevice, e->s_h2d);
      } else {
        ce = cudaMemcpy2DAsync(dst_v, (size_t)dst_row_b, host_ptr, (size_t)src_row_b,
                               (size_t)((uint64_t)dim * eb), (size_t)cnt,
                               cudaMemcpyHostToDevice, e->s_h2d);
      }
      if (ce == cudaSuccess) dma_enq = 1;
    }
    uint32_t done = 0u;
    uint32_t cap_f = (uint32_t)(e->staging_bytes / 4u);
    while (ce == cudaSuccess && done < cnt) {
      uint32_t chunk = (cnt - done < cap_f) ? (cnt - done) : cap_f;
      float *pin = (float *)e->pinned_in[0];
      for (uint32_t i = 0u; i < chunk; ++i) {
        pin[i] = needs_scale ? (scale_count == 1u ? scales_opt[0] : scales_opt[done + i]) : 1.0f;
      }
      ce = cudaMemcpyAsync(dst_sc + done, pin, (size_t)chunk * 4u, cudaMemcpyHostToDevice, e->s_h2d);
      if (ce == cudaSuccess) { dma_enq = 1; ce = cudaStreamSynchronize(e->s_h2d); }
      done += chunk;
    }
    if (ce == cudaSuccess) {
      uint32_t grid = (cnt + 7u) / 8u;
      dw_compute_vec_norms_kernel<<<grid, 256, 0, e->s_h2d>>>(
          dst_v, dst_sc, dst_norm, dst_n2, cnt, dim, (uint32_t)d_pad, dtype, 0);
      ce = cudaGetLastError();
    }
  }
  if (ce == cudaSuccess) ce = dw_fence_record_writer(e->s_h2d, f);
  if (ce == cudaSuccess || dma_enq) { cudaError_t se = cudaStreamSynchronize(e->s_h2d); if (ce == cudaSuccess) ce = se; }
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  if (is_query) { e->vec.query_valid = 1u; e->vec.active_query_q = cnt; e->vec.active_query_dim = dim; }
  else { e->vec.base_valid = 1u; e->vec.active_base_n = cnt; e->vec.active_base_dim = dim; }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_vec_upload_base(DwEngine *e, const void *host_ptr, uint64_t host_bytes,
                       uint32_t n_vecs, uint32_t dim, uint32_t stride_elems,
                       uint32_t dtype, const float *scales_opt, uint32_t scale_count) {
  return dw_upload_vec_common(e, 0, host_ptr, host_bytes, n_vecs, dim, stride_elems, dtype, scales_opt, scale_count);
}

int dw_vec_upload_queries(DwEngine *e, const void *host_ptr, uint64_t host_bytes,
                          uint32_t q_count, uint32_t dim, uint32_t stride_elems,
                          uint32_t dtype, const float *scales_opt, uint32_t scale_count) {
  return dw_upload_vec_common(e, 1, host_ptr, host_bytes, q_count, dim, stride_elems, dtype, scales_opt, scale_count);
}

static int dw_upload_aux_fp32(DwEngine *e, int is_query, const float *host_f32,
                              uint64_t host_bytes, uint32_t cnt, uint32_t dim,
                              uint32_t stride_elems) {
  uint64_t re = 0u, need_b = 0u;
  if (e == NULL || !e->cfg.rerank_fp32_enabled || stride_elems < dim ||
      !dw_u64_mul((uint64_t)cnt, (uint64_t)stride_elems, &re) ||
      !dw_u64_mul(re, 4u, &need_b) ||
      (cnt > 0u && (host_f32 == NULL || host_bytes < need_b))) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  uint32_t exp_cnt = is_query ? e->vec.active_query_q : e->vec.active_base_n;
  uint32_t exp_dim = is_query ? e->vec.active_query_dim : e->vec.active_base_dim;
  uint32_t parent_ok = is_query ? e->vec.query_valid : e->vec.base_valid;
  if (!parent_ok || cnt != exp_cnt || dim != exp_dim) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (e->cfg.vec_dtype != DW_TYPE_F32) {
    for (uint32_t r = 0u; r < cnt; ++r) {
      for (uint32_t c = 0u; c < dim; ++c) {
        if (!isfinite(host_f32[(uint64_t)r * stride_elems + c])) {
          pthread_mutex_unlock(&e->op_mu);
          return DW_ERR_INVALID_ARG;
        }
      }
    }
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  DwVecPtrs vp = dw_get_vec_ptrs(e);
  uint64_t d_f32 = 0u;
  dw_align_up(dim, 4u, &d_f32);
  float *dst = is_query ? vp.q_fp32 : vp.b_fp32;
  DwFenceSet *f = is_query ? &e->vec.query_fence : &e->vec.base_fence;
  cudaError_t ce = dw_fence_wait_writer(e->s_h2d, f);
  int dma_enq = 0;
  if (ce == cudaSuccess && cnt > 0u) {
    ce = cudaMemsetAsync(dst, 0, (size_t)((uint64_t)cnt * d_f32 * 4u), e->s_h2d);
    if (ce == cudaSuccess) {
      ce = cudaMemcpy2DAsync(dst, (size_t)(d_f32 * 4u), host_f32,
                             (size_t)((uint64_t)stride_elems * 4u),
                             (size_t)((uint64_t)dim * 4u), (size_t)cnt,
                             cudaMemcpyHostToDevice, e->s_h2d);
      if (ce == cudaSuccess) dma_enq = 1;
    }
  }
  if (ce == cudaSuccess) ce = dw_fence_record_writer(e->s_h2d, f);
  if (ce == cudaSuccess || dma_enq) { cudaError_t se = cudaStreamSynchronize(e->s_h2d); if (ce == cudaSuccess) ce = se; }
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  if (is_query) { e->vec.query_fp32_valid = 1u; e->vec.query_fp32_bound_gen = e->vec.query_gen; }
  else { e->vec.rerank_fp32_valid = 1u; e->vec.rerank_bound_base_gen = e->vec.base_vec_gen; }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_vec_upload_base_fp32(DwEngine *e, const float *host_f32,
                            uint64_t host_bytes, uint32_t n_vecs, uint32_t dim,
                            uint32_t stride_elems) {
  return dw_upload_aux_fp32(e, 0, host_f32, host_bytes, n_vecs, dim, stride_elems);
}

int dw_vec_upload_queries_fp32(DwEngine *e, const float *host_f32,
                               uint64_t host_bytes, uint32_t q_count,
                               uint32_t dim, uint32_t stride_elems) {
  return dw_upload_aux_fp32(e, 1, host_f32, host_bytes, q_count, dim, stride_elems);
}

int dw_vec_download_results(DwEngine *e, float *host_dists, uint64_t dist_cap,
                            uint32_t *host_ids, uint64_t id_cap,
                            uint32_t *out_q, uint32_t *out_k) {
  if (e == NULL || host_dists == NULL || host_ids == NULL) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  if (!e->vec.last_search_valid) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_INVALID_ARG; }
  uint64_t need = (uint64_t)e->vec.last_q * (uint64_t)e->vec.last_k;
  if (dist_cap < need || id_cap < need) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_OUT_CAPACITY; }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  DwVecPtrs vp = dw_get_vec_ptrs(e);
  cudaError_t ce = dw_fence_wait_reader(e->s_d2h, &e->vec.result_fence);
  int dma_enq = 0;
  if (ce == cudaSuccess && need > 0u) {
    ce = cudaMemcpyAsync(host_dists, vp.out_dists, (size_t)(need * 4u), cudaMemcpyDeviceToHost, e->s_d2h);
    if (ce == cudaSuccess) { dma_enq = 1; ce = cudaMemcpyAsync(host_ids, vp.out_ids, (size_t)(need * 4u), cudaMemcpyDeviceToHost, e->s_d2h); }
  }
  if (ce == cudaSuccess) ce = dw_fence_record_reader(e->s_d2h, &e->vec.result_fence, 1);
  if (ce == cudaSuccess || dma_enq) { cudaError_t se = cudaStreamSynchronize(e->s_d2h); if (ce == cudaSuccess) ce = se; }
  int rc = dw_check_cuda(e, ce);
  if (rc == DW_OK) { if (out_q) *out_q = e->vec.last_q; if (out_k) *out_k = e->vec.last_k; }
  pthread_mutex_unlock(&e->op_mu);
  return rc;
}

int dw_vec_exact_search(DwEngine *e, const DwVecExactSpec *spec,
                        DwOpMetrics *metrics) {
  if (e == NULL || spec == NULL || spec->abi_version != DW_GPU_ABI_VERSION ||
      spec->struct_size != (uint32_t)sizeof(DwVecExactSpec) ||
      spec->metric > DW_METRIC_COSINE ||
      !dw_is_bool_u32(spec->prenormalized) || !dw_is_bool_u32(spec->rerank) ||
      dw_metrics_begin(metrics) != DW_OK) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  if (!e->vec.base_valid || !e->vec.query_valid ||
      e->vec.active_base_dim != e->vec.active_query_dim ||
      spec->dim != e->vec.active_base_dim || spec->q < 1u ||
      spec->q > e->vec.active_query_q || spec->n > e->vec.active_base_n ||
      spec->k < 1u || spec->k > e->cfg.max_k) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (spec->rerank == 1u) {
    if (!e->cfg.rerank_fp32_enabled || spec->r < spec->k || spec->r > e->cfg.max_r) {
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
  if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->vec.result_fence);

  uint32_t eb = dw_dtype_bytes(e->cfg.vec_dtype);
  uint64_t d_pad = 0u, d_f32 = 0u;
  dw_align_up(spec->dim, 16u / eb, &d_pad);
  dw_align_up(spec->dim, 4u, &d_f32);
  uint32_t k_eff = spec->rerank ? spec->r : spec->k;
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t0, st);
  if (ce == cudaSuccess && spec->n == 0u) {
    /* Device-side fill: ZERO host pinned-memory overflow for any Q*K! */
    uint64_t qk = (uint64_t)spec->q * (uint64_t)spec->k;
    dw_vec_fill_empty_kernel<<<(uint32_t)((qk + 255u) / 256u), 256, 0, st>>>(
        vp.out_dists, vp.out_ids, qk, dw_worst_score(spec->metric), 0);
    ce = cudaGetLastError();
  } else if (ce == cudaSuccess) {
    uint32_t split_n = (spec->n + 1023u) / 1024u;
    if (split_n < 1u) split_n = 1u;
    if (split_n > 64u) split_n = 64u;
    DwCand *partials = (DwCand *)dw_r4_ptr(e);
    uint64_t part_al = 0u;
    dw_align256((uint64_t)spec->q * split_n * k_eff * 8u, &part_al);
    DwCand *merged_r = (DwCand *)(dw_r4_ptr(e) + part_al);
    dim3 grid(spec->q, split_n);
    dw_vec_exact_splitn_kernel<<<grid, 256, 0, st>>>(
        vp.q_vecs, vp.q_norm, vp.q_scale, vp.q_norm2,
        vp.b_vecs, vp.b_norm, vp.b_scale, vp.b_norm2,
        spec->n, spec->q, spec->dim, (uint32_t)d_pad, k_eff, e->cfg.vec_dtype,
        spec->metric, spec->prenormalized, split_n, partials, nullptr, 0);
    ce = cudaGetLastError();
    if (ce == cudaSuccess && spec->rerank == 0u) {
      dw_vec_merge_partials_kernel<<<spec->q, 256, 0, st>>>(
          partials, spec->q, split_n, k_eff, spec->k, spec->metric, nullptr,
          vp.out_dists, vp.out_ids, 0);
      ce = cudaGetLastError();
    } else if (ce == cudaSuccess) {
      dw_vec_merge_partials_kernel<<<spec->q, 256, 0, st>>>(
          partials, spec->q, split_n, k_eff, k_eff, spec->metric, merged_r,
          nullptr, nullptr, 0);
      ce = cudaGetLastError();
      if (ce == cudaSuccess) {
        const float *qf = (e->cfg.vec_dtype == DW_TYPE_F32) ? (const float *)vp.q_vecs : vp.q_fp32;
        const float *bf = (e->cfg.vec_dtype == DW_TYPE_F32) ? (const float *)vp.b_vecs : vp.b_fp32;
        dw_vec_rerank_fp32_kernel<<<spec->q, 256, 0, st>>>(
            qf, bf, merged_r, spec->q, spec->dim, (uint32_t)d_f32, k_eff,
            spec->k, spec->metric, spec->prenormalized, vp.out_dists, vp.out_ids, 0);
        ce = cudaGetLastError();
      }
    }
  }
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t1, st);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->vec.base_fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->vec.query_fence, 0);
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
    metrics->rows_in = (uint64_t)spec->q * (uint64_t)spec->n;
    metrics->rows_out = (uint64_t)spec->q * (uint64_t)spec->k;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}
