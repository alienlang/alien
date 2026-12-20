#include "dw_engine_internal.cuh"
#include "dw_vec_ivfpq.cuh"

extern "C" void dw_warmup_vec_ivf(cudaStream_t st) {
  dw_ivf_validate_postings_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, 0, 0, nullptr, nullptr, 1);
  dw_ivf_coarse_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, 0, 0, 0, 0, 0, 1, 5, 0, 0, nullptr, 1);
  dw_ivf_adc_probe_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 0, 1, 0, 0, 0, 1, 1, 5, 0, 0, nullptr, nullptr, 1);
  dw_vec_merge_partials_kernel<<<1, 256, 0, st>>>(nullptr, 0, 0, 1, 1, 0, nullptr, nullptr, nullptr, 1);
  dw_vec_rerank_fp32_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, 0, 0, 0, 1, 1, 0, 0, nullptr, nullptr, 1);
}

int dw_vec_ivfpq_load_prebuilt(
    DwEngine *e, uint32_t nlist, uint32_t m_sub, uint32_t metric,
    uint32_t prenormalized, uint32_t ivf_mode, const float *centroids,
    uint64_t centroids_len, const float *codebooks, uint64_t codebooks_len,
    const uint32_t *list_row_offsets, uint64_t offsets_len,
    const uint32_t *list_lengths, uint64_t lengths_len, const uint8_t *codes,
    uint64_t codes_len, const uint32_t *ids, uint64_t ids_len) {
  if (e == NULL || metric > DW_METRIC_COSINE || !dw_is_bool_u32(prenormalized) ||
      (metric == DW_METRIC_COSINE && prenormalized == 0u) ||
      (ivf_mode != DW_IVF_DIRECT && ivf_mode != DW_IVF_RESIDUAL) ||
      centroids == NULL || codebooks == NULL || list_row_offsets == NULL ||
      list_lengths == NULL) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  uint32_t N = e->vec.active_base_n, D = e->vec.active_base_dim;
  if (!e->vec.base_valid || nlist < 1u || nlist > e->cfg.max_nlist ||
      m_sub < 1u || m_sub > e->cfg.max_m_sub || (D % m_sub) != 0u) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (centroids_len != (uint64_t)nlist * (uint64_t)D ||
      codebooks_len != 256u * (uint64_t)D ||
      offsets_len != (uint64_t)nlist + 1u || lengths_len != (uint64_t)nlist ||
      list_row_offsets[0] != 0u) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  for (uint32_t c = 0u; c < nlist; ++c) {
    uint64_t exp_pad = ((uint64_t)list_lengths[c] + 31u) & ~31ULL;
    if ((uint64_t)list_row_offsets[c + 1u] < (uint64_t)list_row_offsets[c] ||
        ((uint64_t)list_row_offsets[c + 1u] - (uint64_t)list_row_offsets[c]) != exp_pad) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_INVALID_ARG;
    }
  }
  uint64_t tot_padded = (uint64_t)list_row_offsets[nlist];
  if (tot_padded > (uint64_t)N + 31u * (uint64_t)nlist ||
      codes_len != tot_padded * (uint64_t)m_sub || ids_len != tot_padded ||
      (tot_padded > 0u && (codes == NULL || ids == NULL))) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  uint64_t bit_bytes = (((uint64_t)N + 31u) / 32u) * 4u + 64u;
  if (bit_bytes > e->plan.sz_r4) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_PLAN_INVALID; }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  DwVecPtrs vp = dw_get_vec_ptrs(e);
  cudaStream_t st = e->s_compute;
  e->vec.ivf_valid = 0u;
  e->vec.ivf_gen++;
  cudaError_t ce = dw_fence_wait_writer(st, &e->vec.ivf_fence);
  int dma_enq = 0;
  uint64_t d_f32 = 0u;
  dw_align_up(D, 4u, &d_f32);
  if (ce == cudaSuccess) ce = cudaMemsetAsync(vp.ivf_centroids, 0, (size_t)((uint64_t)nlist * d_f32 * 4u), st);
  if (ce == cudaSuccess) { ce = cudaMemcpy2DAsync(vp.ivf_centroids, (size_t)(d_f32 * 4u), centroids,
      (size_t)((uint64_t)D * 4u), (size_t)((uint64_t)D * 4u), (size_t)nlist, cudaMemcpyHostToDevice, st); if (ce == cudaSuccess) dma_enq = 1; }
  if (ce == cudaSuccess) ce = cudaMemcpyAsync(vp.ivf_codebooks, codebooks, (size_t)(256u * (uint64_t)D * 4u), cudaMemcpyHostToDevice, st);
  if (ce == cudaSuccess) ce = cudaMemcpyAsync(vp.ivf_offsets, list_row_offsets, (size_t)((nlist + 1u) * 4u), cudaMemcpyHostToDevice, st);
  if (ce == cudaSuccess) ce = cudaMemcpyAsync(vp.ivf_lengths, list_lengths, (size_t)(nlist * 4u), cudaMemcpyHostToDevice, st);
  if (ce == cudaSuccess && tot_padded > 0u) {
    ce = cudaMemcpyAsync(vp.ivf_codes, codes, (size_t)(tot_padded * (uint64_t)m_sub), cudaMemcpyHostToDevice, st);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(vp.ivf_ids, ids, (size_t)(tot_padded * 4u), cudaMemcpyHostToDevice, st);
  }
  uint32_t *bitset = (uint32_t *)dw_r4_ptr(e);
  if (ce == cudaSuccess) ce = cudaMemsetAsync(bitset, 0, (size_t)bit_bytes, st);
  if (ce == cudaSuccess) ce = cudaMemsetAsync(&dw_r3_ptr(e)->device_err_word, 0, 4u, st);
  if (ce == cudaSuccess) {
    dw_ivf_validate_postings_kernel<<<nlist, 256, 0, st>>>(
        vp.ivf_offsets, vp.ivf_lengths, vp.ivf_ids, nlist, N, bitset, dw_r3_ptr(e), 0);
    ce = cudaGetLastError();
  }
  uint32_t dev_err = 0u;
  if (ce == cudaSuccess) ce = cudaMemcpyAsync(e->pinned_out[0], &dw_r3_ptr(e)->device_err_word, 4u, cudaMemcpyDeviceToHost, st);
  if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->vec.ivf_fence);
  if (ce == cudaSuccess || dma_enq) {
    cudaError_t se = cudaStreamSynchronize(st);
    if (ce == cudaSuccess) ce = se;
  }
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  dev_err = *(const uint32_t *)e->pinned_out[0];
  if (dev_err != 0u) {
    (void)cudaMemsetAsync(&dw_r3_ptr(e)->device_err_word, 0, 4u, st);
    pthread_mutex_unlock(&e->op_mu);
    return (int)dev_err;
  }
  e->vec.ivf_valid = 1u;
  e->vec.ivf_nlist = nlist;
  e->vec.ivf_m_sub = m_sub;
  e->vec.ivf_metric = metric;
  e->vec.ivf_prenorm = prenormalized;
  e->vec.ivf_mode = ivf_mode;
  e->vec.ivf_bound_base_gen = e->vec.base_vec_gen;
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_vec_ivfpq_build(DwEngine *e, uint32_t nlist, uint32_t m_sub,
                       uint32_t metric, uint32_t prenormalized,
                       uint32_t ivf_mode, uint32_t kmeans_iters,
                       uint64_t rng_seed, DwOpMetrics *metrics) {
  (void)metric; (void)ivf_mode; (void)kmeans_iters; (void)rng_seed; (void)metrics;
  if (e == NULL || !dw_is_bool_u32(prenormalized)) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&e->op_mu);
  /* Build-only preflight BEFORE invalidating any existing imported index! */
  if (!e->cfg.ivfpq_build_enabled) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_PLAN_INVALID;
  }
  if (!e->vec.base_valid || nlist < 1u || nlist > e->cfg.max_nlist ||
      m_sub < 1u || m_sub > e->cfg.max_m_sub ||
      (e->vec.active_base_dim % m_sub) != 0u) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_ERR_UNSUPPORTED;
}

int dw_vec_ivfpq_search(DwEngine *e, const DwIvfPqSearchSpec *spec,
                        DwOpMetrics *metrics) {
  if (e == NULL || spec == NULL || spec->abi_version != DW_GPU_ABI_VERSION ||
      spec->struct_size != (uint32_t)sizeof(DwIvfPqSearchSpec) ||
      spec->metric > DW_METRIC_COSINE ||
      !dw_is_bool_u32(spec->prenormalized) || !dw_is_bool_u32(spec->rerank) ||
      !dw_is_bool_u32(spec->fp16_lut_optin) ||
      dw_metrics_begin(metrics) != DW_OK) {
    return DW_ERR_INVALID_ARG;
  }
  if (spec->fp16_lut_optin != 0u) return DW_ERR_UNSUPPORTED;
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  if (!e->vec.base_valid || !e->vec.query_valid || !e->vec.ivf_valid ||
      e->vec.ivf_bound_base_gen != e->vec.base_vec_gen ||
      spec->metric != e->vec.ivf_metric ||
      spec->prenormalized != e->vec.ivf_prenorm ||
      (spec->metric == DW_METRIC_COSINE && spec->prenormalized == 0u) ||
      e->vec.active_base_dim != e->vec.active_query_dim ||
      spec->dim != e->vec.active_base_dim || spec->n != e->vec.active_base_n ||
      spec->q < 1u || spec->q > e->vec.active_query_q ||
      spec->k < 1u || spec->k > e->cfg.max_k ||
      spec->r < spec->k || spec->r > e->cfg.max_r ||
      spec->nprobe < 1u || spec->nprobe > 256u || spec->nprobe > e->vec.ivf_nlist) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (spec->rerank == 1u) {
    if (!e->cfg.rerank_fp32_enabled) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_PLAN_INVALID; }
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
  if (ce == cudaSuccess) ce = dw_fence_wait_reader(st, &e->vec.ivf_fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->vec.result_fence);

  uint32_t eb = dw_dtype_bytes(e->cfg.vec_dtype);
  uint64_t d_pad = 0u, d_f32 = 0u;
  dw_align_up(spec->dim, 16u / eb, &d_pad);
  dw_align_up(spec->dim, 4u, &d_f32);
  uint8_t *work = dw_r4_ptr(e);
  uint64_t a0 = 0u, a1 = 0u, a2 = 0u;
  dw_align256((uint64_t)spec->q * 256u * 8u, &a0);
  dw_align256((uint64_t)spec->q * (uint64_t)spec->nprobe * (uint64_t)spec->r * 8u, &a1);
  dw_align256((uint64_t)spec->q * (uint64_t)spec->r * 8u, &a2);
  DwCand *probes = (DwCand *)work;
  DwCand *partials = (DwCand *)(work + a0);
  DwCand *merged_r = (DwCand *)(work + a0 + a1);
  float *l2_luts = (float *)(work + a0 + a1 + a2);
  uint32_t adc_grid = spec->q * spec->nprobe;
  if (adc_grid > DW_PLAN_MAX_CTAS) adc_grid = DW_PLAN_MAX_CTAS;

  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t0, st);
  if (ce == cudaSuccess) {
    dw_ivf_coarse_kernel<<<spec->q, 256, 0, st>>>(
        vp.q_vecs, vp.q_scale, vp.ivf_centroids, spec->q, e->vec.ivf_nlist,
        spec->dim, (uint32_t)d_pad, (uint32_t)d_f32, spec->nprobe,
        e->cfg.vec_dtype, spec->metric, spec->prenormalized, probes, 0);
    ce = cudaGetLastError();
  }
  if (ce == cudaSuccess) {
    dw_ivf_adc_probe_kernel<<<adc_grid, 256, 0, st>>>(
        vp.q_vecs, vp.q_scale, vp.ivf_centroids, vp.ivf_codebooks,
        vp.ivf_offsets, vp.ivf_lengths, vp.ivf_codes, vp.ivf_ids, probes,
        spec->q, spec->nprobe, spec->dim, (uint32_t)d_pad, (uint32_t)d_f32,
        e->vec.ivf_m_sub, spec->r, e->cfg.vec_dtype, spec->metric,
        e->vec.ivf_mode, l2_luts, partials, 0);
    ce = cudaGetLastError();
  }
  if (ce == cudaSuccess && spec->rerank == 0u) {
    dw_vec_merge_partials_kernel<<<spec->q, 256, 0, st>>>(
        partials, spec->q, spec->nprobe, spec->r, spec->k, spec->metric,
        nullptr, vp.out_dists, vp.out_ids, 0);
    ce = cudaGetLastError();
  } else if (ce == cudaSuccess) {
    dw_vec_merge_partials_kernel<<<spec->q, 256, 0, st>>>(
        partials, spec->q, spec->nprobe, spec->r, spec->r, spec->metric,
        merged_r, nullptr, nullptr, 0);
    ce = cudaGetLastError();
    if (ce == cudaSuccess) {
      const float *qf = (e->cfg.vec_dtype == DW_TYPE_F32) ? (const float *)vp.q_vecs : vp.q_fp32;
      const float *bf = (e->cfg.vec_dtype == DW_TYPE_F32) ? (const float *)vp.b_vecs : vp.b_fp32;
      dw_vec_rerank_fp32_kernel<<<spec->q, 256, 0, st>>>(
          qf, bf, merged_r, spec->q, spec->dim, (uint32_t)d_f32, spec->r,
          spec->k, spec->metric, spec->prenormalized, vp.out_dists, vp.out_ids, 0);
      ce = cudaGetLastError();
    }
  }
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t1, st);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->vec.base_fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->vec.query_fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->vec.ivf_fence, 0);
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
    metrics->rows_in = (uint64_t)spec->q * (uint64_t)spec->nprobe;
    metrics->rows_out = (uint64_t)spec->q * (uint64_t)spec->k;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}
