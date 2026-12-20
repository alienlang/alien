#include "dw_engine_internal.cuh"
#include "dw_par_scan.cuh"
#include "dw_hash_agg.cuh"
#include "dw_tpch_fused.cuh"

extern "C" void dw_warmup_agg(cudaStream_t st) {
  DwAggDevArgs aa;
  memset(&aa, 0, sizeof(aa));
  dw_warmup_par_scan(st);
  dw_agg_init_slots_kernel<<<1, 256, 0, st>>>(nullptr, 0, 4, 0, nullptr, nullptr, 1);
  dw_agg_phase_a_kernel<<<1, 256, 0, st>>>(aa, 0, 16, 0, nullptr, nullptr, nullptr, 1);
  dw_agg_phase_b_validate_kernel<<<1, 256, 0, st>>>(nullptr, 0, nullptr, 0, nullptr, nullptr, nullptr, nullptr, 1);
  dw_agg_phase_c_commit_kernel<<<1, 256, 0, st>>>(nullptr, 0, nullptr, 4, 0, 0, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 1);
  dw_tpch_q6_partials_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 0, nullptr, 1);
  dw_tpch_q6_finalize_kernel<<<1, 1, 0, st>>>(nullptr, 0, nullptr, 1);
}

static int dw_out_col_ok(DwEngine *e, uint32_t cid, uint32_t req_eb) {
  if (cid >= e->cfg.max_col_slots) return DW_ERR_INVALID_ARG;
  if (e->cfg.max_col_elem_bytes < req_eb) return DW_ERR_PLAN_INVALID;
  if (e->cols[cid].state == DW_COL_UPLOADING ||
      e->cols[cid].owner_lease_token != 0u) {
    return DW_ERR_BUSY;
  }
  return DW_OK;
}

int dw_op_hash_groupby(DwEngine *e, const DwAggSpec *spec,
                       uint64_t *out_groups, DwOpMetrics *metrics) {
  if (e == NULL || spec == NULL || out_groups == NULL ||
      spec->abi_version != DW_GPU_ABI_VERSION ||
      spec->struct_size != (uint32_t)sizeof(DwAggSpec) ||
      spec->n_aggs == 0u || spec->n_aggs > 8u ||
      spec->nan_policy > DW_AGG_SKIP_NAN || dw_metrics_begin(metrics) != DW_OK) {
    return DW_ERR_INVALID_ARG;
  }
  if ((spec->exec_flags & DW_FLAG_DETERMINISTIC) != 0u) {
    return DW_ERR_UNSUPPORTED;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  if (spec->key_col >= e->cfg.max_col_slots ||
      e->cols[spec->key_col].state != DW_COL_READY ||
      e->cols[spec->key_col].n_rows < spec->n_rows ||
      spec->out_key_col == spec->key_col) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  uint32_t kdt = e->cols[spec->key_col].dtype;
  uint32_t kb = dw_dtype_bytes(kdt);
  if (kb != 4u && kb != 8u) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_UNSUPPORTED; }
  int ok_k = dw_out_col_ok(e, spec->out_key_col, kb);
  if (ok_k != DW_OK) { pthread_mutex_unlock(&e->op_mu); return ok_k; }

  DwAggDevArgs da;
  memset(&da, 0, sizeof(da));
  da.key_data = dw_col_data_ptr(e, spec->key_col);
  da.key_valid = e->cols[spec->key_col].has_valid ? dw_col_valid_ptr(e, spec->key_col) : nullptr;
  da.key_dtype = kdt; da.kb = kb; da.n_aggs = spec->n_aggs; da.nan_policy = spec->nan_policy;
  uint32_t h_ops[8] = {0}, h_dts[8] = {0};
  uint8_t *h_ovals[8] = {0};
  uint32_t *h_oval_v[8] = {0};
  for (uint32_t a = 0u; a < spec->n_aggs; ++a) {
    if (spec->agg_ops[a] > DW_AGG_AVG) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_INVALID_ARG; }
    uint32_t oc = spec->out_val_cols[a];
    int ok_o = dw_out_col_ok(e, oc, 8u);
    if (ok_o != DW_OK) { pthread_mutex_unlock(&e->op_mu); return ok_o; }
    if (oc == spec->key_col || oc == spec->out_key_col) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_INVALID_ARG; }
    for (uint32_t j = 0u; j < a; ++j) {
      if (oc == spec->out_val_cols[j]) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_INVALID_ARG; }
    }
    h_ops[a] = spec->agg_ops[a]; da.agg_ops[a] = spec->agg_ops[a];
    if (spec->agg_ops[a] != DW_AGG_COUNT_STAR) {
      uint32_t vc = spec->val_cols[a];
      if (vc >= e->cfg.max_col_slots || e->cols[vc].state != DW_COL_READY ||
          e->cols[vc].n_rows < spec->n_rows || vc == spec->out_key_col) {
        pthread_mutex_unlock(&e->op_mu);
        return DW_ERR_INVALID_ARG;
      }
      uint32_t vdt = e->cols[vc].dtype;
      if (spec->agg_ops[a] != DW_AGG_COUNT_COL &&
          vdt != DW_TYPE_I32 && vdt != DW_TYPE_I64 &&
          vdt != DW_TYPE_F32 && vdt != DW_TYPE_F64) {
        pthread_mutex_unlock(&e->op_mu);
        return DW_ERR_UNSUPPORTED;
      }
      if ((spec->exec_flags & DW_FLAG_DETERMINISTIC) != 0u &&
          (vdt == DW_TYPE_F32 || vdt == DW_TYPE_F64) &&
          (spec->agg_ops[a] == DW_AGG_SUM || spec->agg_ops[a] == DW_AGG_AVG)) {
        pthread_mutex_unlock(&e->op_mu);
        return DW_ERR_UNSUPPORTED;
      }
      for (uint32_t j = 0u; j < spec->n_aggs; ++j) {
        if (vc == spec->out_val_cols[j]) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_INVALID_ARG; }
      }
      da.val_data[a] = dw_col_data_ptr(e, vc);
      da.val_valid[a] = e->cols[vc].has_valid ? dw_col_valid_ptr(e, vc) : nullptr;
      da.val_dtype[a] = vdt; h_dts[a] = vdt;
    } else {
      da.val_dtype[a] = DW_TYPE_I64; h_dts[a] = DW_TYPE_I64;
    }
    h_ovals[a] = dw_col_data_ptr(e, oc); h_oval_v[a] = dw_col_valid_ptr(e, oc);
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cudaStream_t st = e->s_compute;
  cudaError_t ce = dw_fence_wait_reader(st, &e->cols[spec->key_col].fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->cols[spec->out_key_col].fence);
  for (uint32_t a = 0u; a < spec->n_aggs && ce == cudaSuccess; ++a) {
    if (spec->agg_ops[a] != DW_AGG_COUNT_STAR) ce = dw_fence_wait_reader(st, &e->cols[spec->val_cols[a]].fence);
    if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->cols[spec->out_val_cols[a]].fence);
  }

  uint64_t cap_g = 16u;
  dw_next_pow2_u64(dw_max_u64(16u, 2u * (uint64_t)e->cfg.max_groups), &cap_g);
  uint8_t *work = dw_r4_ptr(e);
  DwAggSlot *slots = (DwAggSlot *)work;
  uint64_t slots_al = 0u;
  dw_align256((cap_g + 1u) * (uint64_t)DW_PLAN_AGG_ENTRY_BYTES, &slots_al);
  uint32_t *d_ops = (uint32_t *)(work + slots_al), *d_dts = d_ops + 8u;
  uint64_t *d_tot = (uint64_t *)(work + slots_al + 128u);
  uint8_t **d_ovals = (uint8_t **)(work + slots_al + 256u);
  uint32_t **d_oval_v = (uint32_t **)(work + slots_al + 384u);
  DwAggSlot *null_slot = (DwAggSlot *)dw_r3_ptr(e)->null_group_slot;

  uint8_t *pin = e->pinned_in[0];
  memcpy(pin, h_ops, 32u); memcpy(pin + 32u, h_dts, 32u);
  memcpy(pin + 256u, h_ovals, 64u); memcpy(pin + 384u, h_oval_v, 64u);
  if (ce == cudaSuccess) ce = cudaMemcpyAsync(d_ops, pin, 448u, cudaMemcpyHostToDevice, st);
  if (ce == cudaSuccess) ce = cudaMemsetAsync(&dw_r3_ptr(e)->device_err_word, 0, 4u, st);

  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t0, st);
  uint64_t n_slots = cap_g + 1u;
  if (ce == cudaSuccess) {
    dw_agg_init_slots_kernel<<<(uint32_t)((n_slots + 255u) / 256u), 256, 0, st>>>(
        slots, n_slots, kb, spec->n_aggs, d_ops, d_dts, 0);
    ce = cudaGetLastError();
  }
  if (ce == cudaSuccess) {
    dw_agg_init_slots_kernel<<<1, 1, 0, st>>>(null_slot, 1u, kb, spec->n_aggs, d_ops, d_dts, 0);
    ce = cudaGetLastError();
  }
  if (ce == cudaSuccess && spec->n_rows > 0u) {
    uint32_t gn = (uint32_t)((spec->n_rows + 255u) / 256u);
    dw_agg_phase_a_kernel<<<gn, 256, 0, st>>>(
        da, spec->n_rows, cap_g, e->hash_seed, slots, null_slot, dw_r3_ptr(e), 0);
    ce = cudaGetLastError();
  }
  uint64_t eff_cap = (spec->out_cap < e->cfg.max_rows_per_slot)
                         ? spec->out_cap : e->cfg.max_rows_per_slot;
  uint64_t *d_cursor = d_tot + 1u;
  uint32_t g_slots = (uint32_t)((cap_g + 2u + 255u) / 256u);
  if (g_slots > DW_PLAN_MAX_CTAS) g_slots = DW_PLAN_MAX_CTAS;
  if (ce == cudaSuccess) ce = cudaMemsetAsync(d_tot, 0, 16u, st);
  if (ce == cudaSuccess) {
    dw_agg_phase_b_validate_kernel<<<g_slots, 256, 0, st>>>(
        slots, cap_g, null_slot, spec->n_aggs, d_ops, d_dts, dw_r3_ptr(e), d_tot, 0);
    ce = cudaGetLastError();
  }
  if (ce == cudaSuccess) {
    dw_scan_cap_check_kernel<<<1, 1, 0, st>>>(d_tot, eff_cap, dw_r3_ptr(e), 0);
    ce = cudaGetLastError();
  }
  uint32_t dev_err = 0u; uint64_t total_g = 0u;
  if (ce == cudaSuccess) ce = cudaMemcpyAsync(e->pinned_out[0], &dw_r3_ptr(e)->device_err_word, 4u, cudaMemcpyDeviceToHost, st);
  if (ce == cudaSuccess) ce = cudaMemcpyAsync(e->pinned_out[0] + 8u, d_tot, 8u, cudaMemcpyDeviceToHost, st);
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  dev_err = *(const uint32_t *)e->pinned_out[0];
  total_g = *(const uint64_t *)(e->pinned_out[0] + 8u);
  if (dev_err != 0u) {
    (void)cudaMemsetAsync(&dw_r3_ptr(e)->device_err_word, 0, 4u, st);
    *out_groups = total_g;
    pthread_mutex_unlock(&e->op_mu);
    return (int)dev_err;
  }
  uint64_t v_bytes = ((total_g + 31u) / 32u) * 4u + 64u;
  ce = cudaMemsetAsync(dw_col_valid_ptr(e, spec->out_key_col), 0, (size_t)v_bytes, st);
  for (uint32_t a = 0u; a < spec->n_aggs && ce == cudaSuccess; ++a)
    ce = cudaMemsetAsync(dw_col_valid_ptr(e, spec->out_val_cols[a]), 0, (size_t)v_bytes, st);
  if (ce == cudaSuccess) {
    dw_agg_phase_c_commit_kernel<<<g_slots, 256, 0, st>>>(
        slots, cap_g, null_slot, kb, spec->n_aggs, spec->nan_policy, d_ops, d_dts, d_cursor,
        dw_col_data_ptr(e, spec->out_key_col), dw_col_valid_ptr(e, spec->out_key_col),
        d_ovals, d_oval_v, 0);
    ce = cudaGetLastError();
  }
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t1, st);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->cols[spec->key_col].fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->cols[spec->out_key_col].fence);
  for (uint32_t a = 0u; a < spec->n_aggs && ce == cudaSuccess; ++a) {
    if (spec->agg_ops[a] != DW_AGG_COUNT_STAR) ce = dw_fence_record_reader(st, &e->cols[spec->val_cols[a]].fence, 0);
    if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->cols[spec->out_val_cols[a]].fence);
  }
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  DwColMeta *ok = &e->cols[spec->out_key_col];
  ok->dtype = kdt; ok->n_rows = total_g; ok->has_valid = 1u;
  ok->dict_id = e->cols[spec->key_col].dict_id; ok->is_sorted_dict = e->cols[spec->key_col].is_sorted_dict;
  ok->dict_cardinality = e->cols[spec->key_col].dict_cardinality;
  ok->state = DW_COL_READY; ok->col_gen++;
  for (uint32_t a = 0u; a < spec->n_aggs; ++a) {
    DwColMeta *ov = &e->cols[spec->out_val_cols[a]];
    uint32_t op = spec->agg_ops[a], idt = h_dts[a];
    ov->dtype = (op == DW_AGG_COUNT_STAR || op == DW_AGG_COUNT_COL) ? DW_TYPE_I64
                : (op == DW_AGG_AVG || idt == DW_TYPE_F32 || idt == DW_TYPE_F64) ? DW_TYPE_F64 : DW_TYPE_I64;
    ov->n_rows = total_g; ov->has_valid = 1u;
    ov->dict_id = 0u; ov->dict_cardinality = 0u; ov->state = DW_COL_READY; ov->col_gen++;
  }
  *out_groups = total_g;
  if (metrics) {
    float ms = 0.0f; cudaEventElapsedTime(&ms, e->ev_t0, e->ev_t1);
    metrics->arch_sm = (uint32_t)(e->sm_major * 10 + e->sm_minor);
    metrics->gpu_event_ms = (double)ms; metrics->rows_in = spec->n_rows; metrics->rows_out = total_g;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_op_tpch_query(DwEngine *e, const DwQuerySpec *spec,
                     uint64_t *out_rows, DwOpMetrics *metrics) {
  if (e == NULL || spec == NULL || out_rows == NULL ||
      spec->abi_version != DW_GPU_ABI_VERSION ||
      spec->struct_size != (uint32_t)sizeof(DwQuerySpec) ||
      dw_metrics_begin(metrics) != DW_OK) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cudaStream_t st = e->s_compute;
  if (spec->query_id == DW_QUERY_TPCH_Q6) {
    if (e->cfg.max_rows_per_slot < 1u) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_PLAN_INVALID; }
    if (spec->out_cap < 1u) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_OUT_CAPACITY; }
    int ok_o = dw_out_col_ok(e, spec->out_cols[0], 8u);
    if (ok_o != DW_OK) { pthread_mutex_unlock(&e->op_mu); return ok_o; }
    const uint32_t exp_dt[4] = {DW_TYPE_I32, DW_TYPE_F64, DW_TYPE_F64, DW_TYPE_F64};
    for (int i = 0; i < 4; ++i) {
      uint32_t ic = spec->in_cols[i];
      if (ic >= e->cfg.max_col_slots || ic == spec->out_cols[0] ||
          e->cols[ic].state != DW_COL_READY || e->cols[ic].n_rows < spec->n_rows ||
          e->cols[ic].dtype != exp_dt[i]) {
        pthread_mutex_unlock(&e->op_mu);
        return DW_ERR_INVALID_ARG;
      }
    }
    uint32_t grid = (e->sm_count * 2 <= (int)DW_PLAN_MAX_CTAS)
                        ? (uint32_t)(e->sm_count * 2) : DW_PLAN_MAX_CTAS;
    if (grid == 0u) grid = 1u;
    double *partials = (double *)dw_r4_ptr(e);
    double *out_rev = (double *)dw_col_data_ptr(e, spec->out_cols[0]);
    cudaError_t ce = cudaSuccess;
    for (int i = 0; i < 4 && ce == cudaSuccess; ++i)
      ce = dw_fence_wait_reader(st, &e->cols[spec->in_cols[i]].fence);
    if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->cols[spec->out_cols[0]].fence);
    if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t0, st);
    if (ce == cudaSuccess) {
      dw_tpch_q6_partials_kernel<<<grid, 256, 0, st>>>(
          (const int32_t *)dw_col_data_ptr(e, spec->in_cols[0]),
          e->cols[spec->in_cols[0]].has_valid ? dw_col_valid_ptr(e, spec->in_cols[0]) : nullptr,
          (const double *)dw_col_data_ptr(e, spec->in_cols[1]),
          e->cols[spec->in_cols[1]].has_valid ? dw_col_valid_ptr(e, spec->in_cols[1]) : nullptr,
          (const double *)dw_col_data_ptr(e, spec->in_cols[2]),
          e->cols[spec->in_cols[2]].has_valid ? dw_col_valid_ptr(e, spec->in_cols[2]) : nullptr,
          (const double *)dw_col_data_ptr(e, spec->in_cols[3]),
          e->cols[spec->in_cols[3]].has_valid ? dw_col_valid_ptr(e, spec->in_cols[3]) : nullptr,
          spec->n_rows, partials, 0);
      ce = cudaGetLastError();
    }
    if (ce == cudaSuccess) {
      dw_tpch_q6_finalize_kernel<<<1, 1, 0, st>>>(partials, grid, out_rev, 0);
      ce = cudaGetLastError();
    }
    if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t1, st);
    for (int i = 0; i < 4 && ce == cudaSuccess; ++i)
      ce = dw_fence_record_reader(st, &e->cols[spec->in_cols[i]].fence, 0);
    if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->cols[spec->out_cols[0]].fence);
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
    if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
    DwColMeta *oc = &e->cols[spec->out_cols[0]];
    oc->dtype = DW_TYPE_F64; oc->n_rows = 1u; oc->has_valid = 0u;
    oc->dict_id = 0u; oc->dict_cardinality = 0u; oc->state = DW_COL_READY; oc->col_gen++;
    *out_rows = 1u;
    if (metrics) {
      float ms = 0.0f; cudaEventElapsedTime(&ms, e->ev_t0, e->ev_t1);
      metrics->arch_sm = (uint32_t)(e->sm_major * 10 + e->sm_minor);
      metrics->gpu_event_ms = (double)ms; metrics->rows_in = spec->n_rows; metrics->rows_out = 1u;
    }
    pthread_mutex_unlock(&e->op_mu);
    return DW_OK;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_ERR_UNSUPPORTED;
}
