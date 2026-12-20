#include "dw_engine_internal.cuh"
#include "dw_par_scan.cuh"
#include "dw_scan_filter.cuh"
#include "dw_radix_sort.cuh"

extern "C" void dw_warmup_filter_sort(cudaStream_t st) {
  DwFilterDevArgs fa;
  memset(&fa, 0, sizeof(fa));
  dw_warmup_par_scan(st);
  dw_filter_count_kernel<<<1, 256, 0, st>>>(fa, 0, nullptr, 1);
  dw_filter_scatter_kernel<<<1, 256, 0, st>>>(fa, 0, nullptr, nullptr, 1);
  dw_filter_lookback_kernel<<<1, 256, 0, st>>>(fa, 0, 0, nullptr, nullptr, nullptr, nullptr, nullptr, 1);
  dw_radix_prep_nonnull_kernel<<<1, 256, 0, st>>>(nullptr, 0, 0, 0, nullptr, nullptr, nullptr, 1);
  dw_radix_null_count_kernel<<<1, 256, 0, st>>>(nullptr, 0, nullptr, 1);
  dw_radix_null_scatter_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, nullptr, 0, 0, 0, 0, 0, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 1);
  dw_radix_write_valid_words_kernel<<<1, 256, 0, st>>>(0, nullptr, 0, nullptr, 1);
  dw_radix_tile_hist_8b_kernel<<<1, 256, 0, st>>>(nullptr, 0, 0, nullptr, 1);
  dw_radix_scan_8b_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, 1);
  dw_radix_scatter_8b_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, nullptr, nullptr, 0, 0, 1);
  dw_radix_final_gather_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, nullptr, 0, 0, 0, 0, 0, 0, nullptr, nullptr, nullptr, 1);
  dw_pack_valid_bytes_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, 1);
}

static int dw_fs_out_ok(DwEngine *e, uint32_t col, uint32_t req_elem_bytes) {
  if (col >= e->cfg.max_col_slots) return DW_ERR_INVALID_ARG;
  if (e->cfg.max_col_elem_bytes < req_elem_bytes) return DW_ERR_PLAN_INVALID;
  if (e->cols[col].state == DW_COL_UPLOADING || e->cols[col].owner_lease_token != 0u) {
    return DW_ERR_BUSY;
  }
  return DW_OK;
}

static int dw_is_rel_dtype(uint32_t dt) {
  return dt == DW_TYPE_I32 || dt == DW_TYPE_U32 || dt == DW_TYPE_I64 ||
         dt == DW_TYPE_U64 || dt == DW_TYPE_F32 || dt == DW_TYPE_F64;
}

int dw_op_filter_scan(DwEngine *e, const DwFilterSpec *spec,
                      uint64_t *out_count, DwOpMetrics *metrics) {
  if (e == NULL || spec == NULL || out_count == NULL ||
      spec->abi_version != DW_GPU_ABI_VERSION ||
      spec->struct_size != (uint32_t)sizeof(DwFilterSpec) ||
      spec->n_preds == 0u || spec->n_preds > 8u ||
      spec->n_rows > e->cfg.max_rows_per_slot ||
      dw_metrics_begin(metrics) != DW_OK) {
    return DW_ERR_INVALID_ARG;
  }
  if (spec->combine_mode == DW_COMBINE_EXPR_TREE) return DW_ERR_UNSUPPORTED;
  if (spec->combine_mode != DW_COMBINE_AND && spec->combine_mode != DW_COMBINE_OR) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  int wrc = dw_fs_out_ok(e, spec->out_idx_col, 4u);
  if (wrc != DW_OK) { pthread_mutex_unlock(&e->op_mu); return wrc; }
  DwFilterDevArgs da;
  memset(&da, 0, sizeof(da));
  da.n_preds = spec->n_preds;
  da.combine_mode = spec->combine_mode;
  for (uint32_t p = 0u; p < spec->n_preds; ++p) {
    uint32_t cid = spec->col_ids[p];
    if (cid >= e->cfg.max_col_slots || cid == spec->out_idx_col ||
        e->cols[cid].state != DW_COL_READY || e->cols[cid].n_rows < spec->n_rows ||
        spec->pred_dict_ids[p] != e->cols[cid].dict_id ||
        spec->op_codes[p] < DW_PRED_EQ ||
        spec->op_codes[p] > DW_PRED_IS_NOT_NULL) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_INVALID_ARG;
    }
    if (!dw_is_rel_dtype(e->cols[cid].dtype)) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_UNSUPPORTED;
    }
    if (e->cols[cid].dict_id != 0u) {
      if ((spec->op_codes[p] >= DW_PRED_LT && spec->op_codes[p] <= DW_PRED_BETWEEN) &&
          e->cols[cid].is_sorted_dict == 0u) {
        pthread_mutex_unlock(&e->op_mu);
        return DW_ERR_INVALID_ARG;
      }
      if (e->cols[cid].dict_cardinality > 0u &&
          spec->op_codes[p] <= DW_PRED_BETWEEN) {
        if (spec->u_lo[p] >= (uint64_t)e->cols[cid].dict_cardinality ||
            (spec->op_codes[p] == DW_PRED_BETWEEN &&
             spec->u_hi[p] >= (uint64_t)e->cols[cid].dict_cardinality)) {
          pthread_mutex_unlock(&e->op_mu);
          return DW_ERR_INVALID_ARG;
        }
      }
    }
    da.col_data[p] = dw_col_data_ptr(e, cid);
    da.col_valid[p] = e->cols[cid].has_valid ? dw_col_valid_ptr(e, cid) : nullptr;
    da.col_dtype[p] = e->cols[cid].dtype; da.op_codes[p] = spec->op_codes[p];
    da.u_lo[p] = spec->u_lo[p]; da.u_hi[p] = spec->u_hi[p];
    da.f_lo[p] = spec->f_lo[p]; da.f_hi[p] = spec->f_hi[p];
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cudaStream_t st = e->s_compute;
  cudaError_t ce = cudaSuccess;
  for (uint32_t p = 0u; p < spec->n_preds && ce == cudaSuccess; ++p)
    ce = dw_fence_wait_reader(st, &e->cols[spec->col_ids[p]].fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->cols[spec->out_idx_col].fence);
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  if (spec->n_rows == 0u) {
    ce = dw_fence_record_writer(st, &e->cols[spec->out_idx_col].fence);
    if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
    *out_count = 0u;
    DwColMeta *oc = &e->cols[spec->out_idx_col];
    oc->dtype = DW_TYPE_U32; oc->n_rows = 0u; oc->has_valid = 0u;
    oc->dict_id = 0u; oc->dict_cardinality = 0u; oc->state = DW_COL_READY; oc->col_gen++;
    pthread_mutex_unlock(&e->op_mu);
    return DW_OK;
  }
  uint32_t num_tiles = (uint32_t)((spec->n_rows + DW_PLAN_FILTER_TILE - 1u) / DW_PLAN_FILTER_TILE);
  uint8_t *work = dw_r4_ptr(e);
  uint64_t al0 = 0u, al1 = 0u;
  dw_align256((uint64_t)(num_tiles + 1u) * 4u, &al0);
  dw_align256((uint64_t)(num_tiles + 1u) * 8u, &al1);
  uint32_t *status = (uint32_t *)work, *out_idx = (uint32_t *)dw_col_data_ptr(e, spec->out_idx_col);
  uint64_t *agg = (uint64_t *)(work + al0), *pref = (uint64_t *)(work + al0 + al1);

  uint64_t eff_cap = (spec->out_cap < e->cfg.max_rows_per_slot)
                         ? spec->out_cap : e->cfg.max_rows_per_slot;
  bool use_lb = ((spec->flags & DW_FLAG_ENABLE_LOOKBACK) != 0u) &&
                ((spec->flags & DW_FLAG_NO_LOOKBACK) == 0u) &&
                (eff_cap >= spec->n_rows);
  uint64_t total = 0u;
  if (metrics) ce = cudaEventRecord(e->ev_t0, st);
  if (ce == cudaSuccess && use_lb) {
    int max_blks = 0;
    cudaOccupancyMaxActiveBlocksPerMultiprocessor(&max_blks, dw_filter_lookback_kernel, 256, 0);
    uint32_t max_res = (uint32_t)(max_blks * e->sm_count);
    if (max_res < 1u) use_lb = false;
    else {
      uint32_t grid = (num_tiles < max_res) ? num_tiles : max_res;
      ce = cudaMemsetAsync(&dw_r3_ptr(e)->tile_counter, 0, 4u, st);
      if (ce == cudaSuccess) ce = cudaMemsetAsync(status, 0, (size_t)(num_tiles + 1u) * 4u, st);
      if (ce == cudaSuccess) {
        dw_filter_lookback_kernel<<<grid, 256, 0, st>>>(
            da, spec->n_rows, num_tiles, dw_r3_ptr(e), status, agg, pref, out_idx, 0);
        ce = cudaGetLastError();
      }
      if (ce == cudaSuccess) ce = cudaMemcpyAsync(e->pinned_out[0], &pref[num_tiles - 1u], 8u, cudaMemcpyDeviceToHost, st);
      if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
      if (ce == cudaSuccess) total = *(const uint64_t *)e->pinned_out[0];
    }
  }
  if (ce == cudaSuccess && !use_lb) {
    dw_filter_count_kernel<<<num_tiles, 256, 0, st>>>(da, spec->n_rows, agg, 0);
    ce = cudaGetLastError();
    if (ce == cudaSuccess) {
      ce = dw_par_scan_launch(agg, pref, nullptr, num_tiles, 0u, &pref[num_tiles],
                              (uint8_t *)dw_r3_ptr(e), st);
    }
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(e->pinned_out[0], &pref[num_tiles], 8u, cudaMemcpyDeviceToHost, st);
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
    if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
    total = *(const uint64_t *)e->pinned_out[0];
    if (total > eff_cap) {
      *out_count = total;
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_OUT_CAPACITY;
    }
    dw_filter_scatter_kernel<<<num_tiles, 256, 0, st>>>(da, spec->n_rows, pref, out_idx, 0);
    ce = cudaGetLastError();
  }
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t1, st);
  for (uint32_t p = 0u; p < spec->n_preds && ce == cudaSuccess; ++p)
    ce = dw_fence_record_reader(st, &e->cols[spec->col_ids[p]].fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->cols[spec->out_idx_col].fence);
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  *out_count = total;
  DwColMeta *om = &e->cols[spec->out_idx_col];
  om->dtype = DW_TYPE_U32; om->n_rows = total; om->has_valid = 0u;
  om->dict_id = 0u; om->dict_cardinality = 0u; om->state = DW_COL_READY; om->col_gen++;
  if (metrics) {
    float ms = 0.0f; cudaEventElapsedTime(&ms, e->ev_t0, e->ev_t1);
    metrics->arch_sm = (uint32_t)(e->sm_major * 10 + e->sm_minor);
    metrics->gpu_event_ms = (double)ms; metrics->rows_in = spec->n_rows; metrics->rows_out = total;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_op_radix_sort(DwEngine *e, const DwSortSpec *spec, DwOpMetrics *metrics) {
  if (e == NULL || spec == NULL || spec->abi_version != DW_GPU_ABI_VERSION ||
      spec->struct_size != (uint32_t)sizeof(DwSortSpec) ||
      !dw_is_bool_u32(spec->has_val) || dw_metrics_begin(metrics) != DW_OK) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  if (spec->in_key_col >= e->cfg.max_col_slots ||
      e->cols[spec->in_key_col].state != DW_COL_READY ||
      e->cols[spec->in_key_col].n_rows < spec->n_rows ||
      spec->out_key_col == spec->in_key_col) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  uint32_t kdt = e->cols[spec->in_key_col].dtype;
  if (!dw_is_rel_dtype(kdt)) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_UNSUPPORTED;
  }
  uint32_t kb = dw_dtype_bytes(kdt);
  int ok_k = dw_fs_out_ok(e, spec->out_key_col, kb);
  if (ok_k != DW_OK) { pthread_mutex_unlock(&e->op_mu); return ok_k; }
  if (spec->has_val) {
    uint32_t ivc = spec->in_val_col, ovc = spec->out_val_col;
    if (ivc >= e->cfg.max_col_slots || e->cols[ivc].state != DW_COL_READY ||
        e->cols[ivc].n_rows < spec->n_rows || ovc == spec->in_key_col ||
        ovc == ivc || ovc == spec->out_key_col || spec->out_key_col == ivc) {
      pthread_mutex_unlock(&e->op_mu);
      return DW_ERR_INVALID_ARG;
    }
    int ok_v = dw_fs_out_ok(e, ovc, dw_dtype_bytes(e->cols[ivc].dtype));
    if (ok_v != DW_OK) { pthread_mutex_unlock(&e->op_mu); return ok_v; }
  }
  if (dw_validate_sort_flags(spec->sort_flags, kdt) != DW_OK ||
      (e->cols[spec->in_key_col].dict_id != 0u && !e->cols[spec->in_key_col].is_sorted_dict)) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cudaStream_t st = e->s_compute;
  cudaError_t ce = dw_fence_wait_reader(st, &e->cols[spec->in_key_col].fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->cols[spec->out_key_col].fence);
  if (ce == cudaSuccess && spec->has_val) {
    ce = dw_fence_wait_reader(st, &e->cols[spec->in_val_col].fence);
    if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->cols[spec->out_val_col].fence);
  }
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  uint64_t n = spec->n_rows;
  uint32_t vb = spec->has_val ? dw_dtype_bytes(e->cols[spec->in_val_col].dtype) : 0u;
  bool val_nullable = spec->has_val && (e->cols[spec->in_val_col].has_valid != 0u);
  uint8_t *work = dw_r4_ptr(e);
  uint64_t mr8 = 0u, st_tiles = (n + DW_PLAN_SORT_TILE_MIN - 1u) / DW_PLAN_SORT_TILE_MIN;
  if (st_tiles == 0u) st_tiles = 1u;
  dw_align256((uint64_t)e->cfg.max_rows_per_slot * 8u, &mr8);
  uint64_t *keys_a = (uint64_t *)work, *keys_b = (uint64_t *)(work + mr8);
  uint32_t *perm_a = (uint32_t *)(work + 2u * mr8), *perm_b = (uint32_t *)(work + 3u * mr8);
  uint8_t *vbytes = work + 4u * mr8;
  uint64_t *d_nvalid = (uint64_t *)(work + 5u * mr8);
  uint32_t *tile_hist = (uint32_t *)(work + 5u * mr8 + 256u);
  uint64_t hist_al = 0u;
  dw_align256(st_tiles * 256u * 4u, &hist_al);
  uint64_t *tile_off = (uint64_t *)((uint8_t *)tile_hist + hist_al);

  if (metrics) ce = cudaEventRecord(e->ev_t0, st);
  if (ce == cudaSuccess && n > 0u) {
    uint32_t grid_n = (uint32_t)((n + 255u) / 256u);
    if (!e->cols[spec->in_key_col].has_valid) {
      dw_radix_prep_nonnull_kernel<<<grid_n, 256, 0, st>>>(
          dw_col_data_ptr(e, spec->in_key_col), n, kdt, spec->sort_flags,
          keys_a, perm_a, d_nvalid, 0);
      ce = cudaGetLastError();
    } else {
      uint32_t *kvp = dw_col_valid_ptr(e, spec->in_key_col);
      uint64_t *bcnt = keys_b, *bpref = keys_b + grid_n + 1u;
      dw_radix_null_count_kernel<<<grid_n, 256, 0, st>>>(kvp, n, bcnt, 0);
      ce = cudaGetLastError();
      if (ce == cudaSuccess)
        ce = dw_par_scan_launch(bcnt, bpref, nullptr, grid_n, 0u, d_nvalid, (uint8_t *)dw_r3_ptr(e), st);
      if (ce == cudaSuccess) {
        dw_radix_null_scatter_kernel<<<grid_n, 256, 0, st>>>(
            dw_col_data_ptr(e, spec->in_key_col), kvp,
            spec->has_val ? dw_col_data_ptr(e, spec->in_val_col) : nullptr,
            val_nullable ? dw_col_valid_ptr(e, spec->in_val_col) : nullptr,
            n, kdt, vb, spec->has_val, spec->sort_flags, bpref, d_nvalid, keys_a, perm_a,
            dw_col_data_ptr(e, spec->out_key_col),
            spec->has_val ? dw_col_data_ptr(e, spec->out_val_col) : nullptr, vbytes, 0);
        ce = cudaGetLastError();
      }
      if (ce == cudaSuccess) {
        uint64_t nw = (n + 31u) >> 5;
        dw_radix_write_valid_words_kernel<<<(uint32_t)((nw + 255u) / 256u), 256, 0, st>>>(
            n, d_nvalid, spec->sort_flags, dw_col_valid_ptr(e, spec->out_key_col), 0);
        ce = cudaGetLastError();
      }
    }
    uint64_t n_valid = n;
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(e->pinned_out[0], d_nvalid, 8u, cudaMemcpyDeviceToHost, st);
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
    if (ce == cudaSuccess) n_valid = *(const uint64_t *)e->pinned_out[0];
    uint64_t valid_off = ((spec->sort_flags & DW_SORT_NULLS_FIRST) != 0u) ? (n - n_valid) : 0u;
    if (ce == cudaSuccess && n_valid > 0u) {
      uint32_t nt = (uint32_t)((n_valid + DW_PLAN_SORT_TILE_MIN - 1u) / DW_PLAN_SORT_TILE_MIN);
      uint32_t passes = (kb == 4u) ? 4u : 8u;
      for (uint32_t p = 0u; p < passes && ce == cudaSuccess; ++p) {
        uint64_t *ka = (p & 1u) ? keys_b : keys_a, *kbp = (p & 1u) ? keys_a : keys_b;
        uint32_t *pa = (p & 1u) ? perm_b : perm_a, *pb = (p & 1u) ? perm_a : perm_b;
        dw_radix_tile_hist_8b_kernel<<<nt, 256, 0, st>>>(ka, n_valid, p * 8u, tile_hist, 0);
        ce = cudaGetLastError();
        if (ce == cudaSuccess) { dw_radix_scan_8b_kernel<<<1, 256, 0, st>>>(tile_hist, tile_off, nt, 0); ce = cudaGetLastError(); }
        if (ce == cudaSuccess) { dw_radix_scatter_8b_kernel<<<nt, 256, 0, st>>>(ka, pa, kbp, pb, tile_off, n_valid, p * 8u, 0); ce = cudaGetLastError(); }
      }
      if (ce == cudaSuccess) {
        uint32_t grid_v = (uint32_t)((n_valid + 255u) / 256u);
        dw_radix_final_gather_kernel<<<grid_v, 256, 0, st>>>(
            dw_col_data_ptr(e, spec->in_key_col),
            spec->has_val ? dw_col_data_ptr(e, spec->in_val_col) : nullptr,
            val_nullable ? dw_col_valid_ptr(e, spec->in_val_col) : nullptr,
            perm_a, n_valid, valid_off, kdt, vb, spec->has_val, spec->sort_flags,
            dw_col_data_ptr(e, spec->out_key_col),
            spec->has_val ? dw_col_data_ptr(e, spec->out_val_col) : nullptr, vbytes, 0);
        ce = cudaGetLastError();
      }
    }
    if (ce == cudaSuccess && val_nullable) {
      uint64_t n_words = (n + 31u) >> 5;
      dw_pack_valid_bytes_kernel<<<(uint32_t)((n_words + 7u) / 8u), 256, 0, st>>>(
          vbytes, dw_col_valid_ptr(e, spec->out_val_col), n, 0);
      ce = cudaGetLastError();
    }
  }
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t1, st);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->cols[spec->in_key_col].fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->cols[spec->out_key_col].fence);
  if (ce == cudaSuccess && spec->has_val) {
    ce = dw_fence_record_reader(st, &e->cols[spec->in_val_col].fence, 0);
    if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->cols[spec->out_val_col].fence);
  }
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  DwColMeta *okm = &e->cols[spec->out_key_col], *ikm = &e->cols[spec->in_key_col];
  okm->dtype = kdt; okm->n_rows = n; okm->has_valid = ikm->has_valid;
  okm->dict_id = ikm->dict_id; okm->is_sorted_dict = ikm->is_sorted_dict;
  okm->dict_cardinality = ikm->dict_cardinality; okm->state = DW_COL_READY; okm->col_gen++;
  if (spec->has_val) {
    DwColMeta *ov = &e->cols[spec->out_val_col], *iv = &e->cols[spec->in_val_col];
    ov->dtype = iv->dtype; ov->n_rows = n; ov->has_valid = val_nullable ? 1u : 0u;
    ov->dict_id = iv->dict_id; ov->is_sorted_dict = iv->is_sorted_dict;
    ov->dict_cardinality = iv->dict_cardinality; ov->state = DW_COL_READY; ov->col_gen++;
  }
  if (metrics) {
    float ms = 0.0f; cudaEventElapsedTime(&ms, e->ev_t0, e->ev_t1);
    metrics->arch_sm = (uint32_t)(e->sm_major * 10 + e->sm_minor);
    metrics->gpu_event_ms = (double)ms; metrics->rows_in = n; metrics->rows_out = n;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}
