#include "dw_engine_internal.cuh"
#include "dw_par_scan.cuh"
#include "dw_hash_join.cuh"
#include "dw_radix_sort.cuh"

extern "C" void dw_warmup_join(cudaStream_t st) {
  dw_warmup_par_scan(st);
  dw_hash_init_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, 4, 1);
  dw_join_build_p1_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, DW_TYPE_I32, 4, 16, 0, 0, nullptr, nullptr, nullptr, nullptr, 1);
  dw_join_build_csr_kernel<<<1, 256, 0, st>>>(nullptr, 0, nullptr, nullptr, 1);
  dw_join_prep_det_radix_kernel<<<1, 256, 0, st>>>(nullptr, 0, nullptr, nullptr, 1);
  dw_join_copy_det_csr_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, nullptr, 1);
  dw_radix_tile_hist_8b_kernel<<<1, 256, 0, st>>>(nullptr, 0, 0, nullptr, 1);
  dw_radix_scan_8b_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, 1);
  dw_radix_scatter_8b_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, nullptr, nullptr, nullptr, 0, 0, 1);
  dw_join_probe_count_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, DW_TYPE_I32, 4, 16, 0, 0, nullptr, nullptr, nullptr, 1);
  dw_join_probe_emit_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, DW_TYPE_I32, 4, 16, 0, 0, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 1);
}

static int dw_join_out_ok(DwEngine *e, uint32_t col) {
  if (col >= e->cfg.max_col_slots) return DW_ERR_INVALID_ARG;
  if (e->cfg.max_col_elem_bytes < 4u) return DW_ERR_PLAN_INVALID;
  if (e->cols[col].state == DW_COL_UPLOADING || e->cols[col].owner_lease_token != 0u) {
    return DW_ERR_BUSY;
  }
  return DW_OK;
}

int dw_op_hash_join_build(DwEngine *e, const DwJoinBuildSpec *spec,
                          DwOpMetrics *metrics) {
  if (e == NULL || spec == NULL || spec->abi_version != DW_GPU_ABI_VERSION ||
      spec->struct_size != (uint32_t)sizeof(DwJoinBuildSpec) ||
      !dw_is_bool_u32(spec->unique_keys) || dw_metrics_begin(metrics) != DW_OK) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  uint32_t t = spec->table_slot, cid = spec->build_key_col;
  if (t >= e->cfg.max_hash_tables || cid >= e->cfg.max_col_slots ||
      e->cols[cid].state != DW_COL_READY ||
      spec->n_build > e->cols[cid].n_rows) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (e->cfg.max_build_rows[t] == 0u || e->plan.bucket_slots[t] == 0u ||
      spec->n_build > e->cfg.max_build_rows[t]) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_PLAN_INVALID;
  }
  uint32_t kdt = e->cols[cid].dtype;
  uint32_t kb = dw_dtype_bytes(kdt);
  if (kb != e->cfg.max_hash_key_bytes) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cudaStream_t st = e->s_compute;
  DwHashMeta *hm = &e->hashes[t];
  hm->valid = 0u;
  hm->hash_gen++;
  cudaError_t ce = dw_fence_wait_reader(st, &e->cols[cid].fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &hm->fence);

  uint64_t cap = 16u;
  dw_next_pow2_u64(dw_max_u64(16u, 2u * spec->n_build), &cap);
  uint64_t slots_tot = e->plan.bucket_slots[t];
  if (cap + 1u > slots_tot) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_PLAN_INVALID; }
  uint8_t *r1 = dw_r1_ptr(e) + hm->off_in_r1;
  uint64_t a_k = 0u, a_c = 0u, a_o = 0u;
  dw_align256(slots_tot * kb, &a_k);
  dw_align256(slots_tot * 4u, &a_c);
  dw_align256(slots_tot * 4u, &a_o);
  uint8_t *b_keys = r1;
  uint32_t *b_cnts = (uint32_t *)(r1 + a_k);
  uint32_t *b_offs = (uint32_t *)(r1 + a_k + a_c);
  uint32_t *csr = (uint32_t *)(r1 + a_k + a_c + a_o);
  uint32_t *row_slots = (uint32_t *)dw_r4_ptr(e);
  uint64_t rs_al = 0u;
  dw_align256(spec->n_build * 4u + 256u, &rs_al);
  uint32_t *cursors = (uint32_t *)(dw_r4_ptr(e) + rs_al);

  if (ce == cudaSuccess) ce = cudaMemsetAsync(&dw_r3_ptr(e)->device_err_word, 0, 4u, st);
  uint32_t n_b = (uint32_t)(cap + 1u);
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t0, st);
  if (ce == cudaSuccess) {
    dw_hash_init_kernel<<<(n_b + 255u) / 256u, 256, 0, st>>>(b_keys, b_cnts, n_b, kb, 0);
    ce = cudaGetLastError();
  }
  if (ce == cudaSuccess && spec->n_build > 0u) {
    uint32_t gb = (uint32_t)((spec->n_build + 255u) / 256u);
    dw_join_build_p1_kernel<<<gb, 256, 0, st>>>(
        dw_col_data_ptr(e, cid),
        e->cols[cid].has_valid ? dw_col_valid_ptr(e, cid) : nullptr,
        spec->n_build, kdt, kb, cap, e->hash_seed, spec->unique_keys,
        b_keys, b_cnts, row_slots, dw_r3_ptr(e), 0);
    ce = cudaGetLastError();
    if (ce == cudaSuccess) {
      ce = dw_par_scan_launch(b_cnts, b_offs, cursors, n_b, 1u, nullptr,
                              (uint8_t *)dw_r3_ptr(e), st);
    }
    if (ce == cudaSuccess && (spec->exec_flags & DW_FLAG_DETERMINISTIC) != 0u &&
        spec->unique_keys == 0u) {
      /* O(N) GPU-parallel stable 4-pass 8-bit radix grouping of (slot_id, row_id) in R4 sz_join_work! */
      uint64_t nb = spec->n_build;
      uint32_t n_tiles = (uint32_t)((nb + DW_PLAN_SORT_TILE_MIN - 1u) / DW_PLAN_SORT_TILE_MIN);
      uint64_t off_s = 0u, ak = 0u, av = 0u, ah = 0u;
      dw_align256(nb * 4u + 256u, &off_s);
      dw_align256(nb * 8u, &ak); dw_align256(nb * 4u, &av);
      dw_align256((uint64_t)n_tiles * 256u * 4u, &ah);
      uint8_t *sb = dw_r4_ptr(e) + off_s;
      uint64_t *k0 = (uint64_t *)sb, *k1 = (uint64_t *)(sb + ak);
      uint32_t *v0 = (uint32_t *)(sb + 2u * ak), *v1 = (uint32_t *)(sb + 2u * ak + av);
      uint32_t *th = (uint32_t *)(sb + 2u * ak + 2u * av);
      uint64_t *to = (uint64_t *)(sb + 2u * ak + 2u * av + ah);
      dw_join_prep_det_radix_kernel<<<gb, 256, 0, st>>>(row_slots, nb, k0, v0, 0);
      ce = cudaGetLastError();
      for (uint32_t pass = 0u; pass < 4u && ce == cudaSuccess; ++pass) {
        uint64_t *kin = (pass & 1u) ? k1 : k0, *kout = (pass & 1u) ? k0 : k1;
        uint32_t *vin = (pass & 1u) ? v1 : v0, *vout = (pass & 1u) ? v0 : v1;
        dw_radix_tile_hist_8b_kernel<<<n_tiles, 256, 0, st>>>(kin, nb, pass * 8u, th, 0);
        if ((ce = cudaGetLastError()) != cudaSuccess) break;
        dw_radix_scan_8b_kernel<<<1, 256, 0, st>>>(th, to, n_tiles, 0);
        if ((ce = cudaGetLastError()) != cudaSuccess) break;
        dw_radix_scatter_8b_kernel<<<n_tiles, 256, 0, st>>>(kin, vin, kout, vout, to, nb, pass * 8u, 0);
        ce = cudaGetLastError();
      }
      if (ce == cudaSuccess) {
        dw_join_copy_det_csr_kernel<<<gb, 256, 0, st>>>(k0, v0, nb, csr, 0);
        ce = cudaGetLastError();
      }
    } else if (ce == cudaSuccess) {
      dw_join_build_csr_kernel<<<gb, 256, 0, st>>>(row_slots, spec->n_build, cursors, csr, 0);
      ce = cudaGetLastError();
    }
  }
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t1, st);
  uint32_t dev_err = 0u;
  if (ce == cudaSuccess) ce = cudaMemcpyAsync(e->pinned_out[0], &dw_r3_ptr(e)->device_err_word, 4u, cudaMemcpyDeviceToHost, st);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->cols[cid].fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &hm->fence);
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  dev_err = *(const uint32_t *)e->pinned_out[0];
  if (dev_err != 0u) {
    (void)cudaMemsetAsync(&dw_r3_ptr(e)->device_err_word, 0, 4u, st);
    pthread_mutex_unlock(&e->op_mu);
    return (int)dev_err;
  }
  hm->valid = 1u;
  hm->unique_keys = spec->unique_keys;
  hm->deterministic_csr = ((spec->exec_flags & DW_FLAG_DETERMINISTIC) != 0u ||
                           spec->unique_keys != 0u) ? 1u : 0u;
  hm->key_dtype = kdt;
  hm->build_col_id = cid;
  hm->n_build = spec->n_build;
  hm->cap_a = cap;
  hm->bound_build_col_gen = e->cols[cid].col_gen;
  hm->build_dict_id = e->cols[cid].dict_id;
  if (metrics) {
    float ms = 0.0f; cudaEventElapsedTime(&ms, e->ev_t0, e->ev_t1);
    metrics->arch_sm = (uint32_t)(e->sm_major * 10 + e->sm_minor);
    metrics->gpu_event_ms = (double)ms; metrics->rows_in = spec->n_build;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_op_hash_join_probe(DwEngine *e, const DwJoinProbeSpec *spec,
                          uint64_t *out_matches, DwOpMetrics *metrics) {
  if (e == NULL || spec == NULL || out_matches == NULL ||
      spec->abi_version != DW_GPU_ABI_VERSION ||
      spec->struct_size != (uint32_t)sizeof(DwJoinProbeSpec) ||
      spec->join_mode > DW_JOIN_LEFT_ANTI || dw_metrics_begin(metrics) != DW_OK) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  uint32_t t = spec->table_slot, pc = spec->probe_key_col;
  uint32_t op_c = spec->out_probe_row_col, ob_c = spec->out_build_row_col;
  bool has_b_out = (spec->join_mode == DW_JOIN_INNER || spec->join_mode == DW_JOIN_LEFT_OUTER);
  int op_rc = dw_join_out_ok(e, op_c);
  if (op_rc != DW_OK) { pthread_mutex_unlock(&e->op_mu); return op_rc; }
  if (has_b_out) {
    int ob_rc = dw_join_out_ok(e, ob_c);
    if (ob_rc != DW_OK) { pthread_mutex_unlock(&e->op_mu); return ob_rc; }
  }
  if (t >= e->cfg.max_hash_tables || !e->hashes[t].valid ||
      e->hashes[t].bound_build_col_gen != e->cols[e->hashes[t].build_col_id].col_gen ||
      pc >= e->cfg.max_col_slots || e->cols[pc].state != DW_COL_READY ||
      spec->n_probe > e->cols[pc].n_rows ||
      e->cols[pc].dtype != e->hashes[t].key_dtype ||
      dw_validate_join_dicts(e->cols[pc].dict_id, e->hashes[t].build_dict_id) != DW_OK ||
      ((spec->exec_flags & DW_FLAG_DETERMINISTIC) != 0u && !e->hashes[t].deterministic_csr &&
       (spec->join_mode == DW_JOIN_INNER || spec->join_mode == DW_JOIN_LEFT_OUTER)) ||
      op_c == pc || (has_b_out && (ob_c == pc || ob_c == op_c))) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cudaStream_t st = e->s_compute;
  DwHashMeta *hm = &e->hashes[t];
  cudaError_t ce = dw_fence_wait_reader(st, &hm->fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_reader(st, &e->cols[pc].fence);
  if (ce == cudaSuccess) ce = dw_fence_wait_writer(st, &e->cols[op_c].fence);
  if (ce == cudaSuccess && has_b_out) ce = dw_fence_wait_writer(st, &e->cols[ob_c].fence);

  uint32_t kb = dw_dtype_bytes(hm->key_dtype);
  uint64_t slots_tot = e->plan.bucket_slots[t];
  uint8_t *r1 = dw_r1_ptr(e) + hm->off_in_r1;
  uint64_t a_k = 0u, a_c = 0u, a_o = 0u;
  dw_align256(slots_tot * kb, &a_k);
  dw_align256(slots_tot * 4u, &a_c);
  dw_align256(slots_tot * 4u, &a_o);
  uint8_t *b_keys = r1;
  uint32_t *b_cnts = (uint32_t *)(r1 + a_k);
  uint32_t *b_offs = (uint32_t *)(r1 + a_k + a_c);
  uint32_t *csr = (uint32_t *)(r1 + a_k + a_c + a_o);
  uint32_t *mcnt = (uint32_t *)dw_r4_ptr(e);
  uint64_t mc_al = 0u;
  dw_align256((spec->n_probe + 1u) * 4u, &mc_al);
  uint64_t *o_off = (uint64_t *)(dw_r4_ptr(e) + mc_al);

  uint64_t eff_cap = (spec->out_cap < e->cfg.max_rows_per_slot)
                         ? spec->out_cap : e->cfg.max_rows_per_slot;
  if (ce == cudaSuccess) ce = cudaMemsetAsync(&dw_r3_ptr(e)->device_err_word, 0, 4u, st);
  uint64_t total = 0u;
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t0, st);
  if (ce == cudaSuccess && spec->n_probe > 0u) {
    uint32_t gp = (uint32_t)((spec->n_probe + 255u) / 256u);
    dw_join_probe_count_kernel<<<gp, 256, 0, st>>>(
        dw_col_data_ptr(e, pc),
        e->cols[pc].has_valid ? dw_col_valid_ptr(e, pc) : nullptr,
        spec->n_probe, hm->key_dtype, kb, hm->cap_a, e->hash_seed, spec->join_mode,
        b_keys, b_cnts, mcnt, 0);
    ce = cudaGetLastError();
    if (ce == cudaSuccess) {
      ce = dw_par_scan_launch(mcnt, o_off, nullptr, spec->n_probe, 2u,
                              &o_off[spec->n_probe], (uint8_t *)dw_r3_ptr(e), st);
    }
    if (ce == cudaSuccess) {
      dw_scan_cap_check_kernel<<<1, 1, 0, st>>>(&o_off[spec->n_probe], eff_cap, dw_r3_ptr(e), 0);
      ce = cudaGetLastError();
    }
    uint32_t dev_err = 0u;
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(e->pinned_out[0], &o_off[spec->n_probe], 8u, cudaMemcpyDeviceToHost, st);
    if (ce == cudaSuccess) ce = cudaMemcpyAsync(e->pinned_out[0] + 8u, &dw_r3_ptr(e)->device_err_word, 4u, cudaMemcpyDeviceToHost, st);
    if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
    if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
    total = *(const uint64_t *)e->pinned_out[0];
    dev_err = *(const uint32_t *)(e->pinned_out[0] + 8u);
    if (dev_err != 0u) {
      (void)cudaMemsetAsync(&dw_r3_ptr(e)->device_err_word, 0, 4u, st);
      *out_matches = total;
      pthread_mutex_unlock(&e->op_mu);
      return (int)dev_err;
    }
    uint32_t *ob_val = nullptr;
    if (spec->join_mode == DW_JOIN_LEFT_OUTER && total > 0u) {
      ob_val = dw_col_valid_ptr(e, ob_c);
      uint64_t vb_sz = ((total + 31u) / 32u) * 4u + 64u;
      ce = cudaMemsetAsync(ob_val, 0, (size_t)vb_sz, st);
    }
    if (ce == cudaSuccess) {
      dw_join_probe_emit_kernel<<<gp, 256, 0, st>>>(
          dw_col_data_ptr(e, pc),
          e->cols[pc].has_valid ? dw_col_valid_ptr(e, pc) : nullptr,
          spec->n_probe, hm->key_dtype, kb, hm->cap_a, e->hash_seed, spec->join_mode,
          b_keys, b_cnts, b_offs, csr, o_off,
          (uint32_t *)dw_col_data_ptr(e, op_c),
          has_b_out ? (uint32_t *)dw_col_data_ptr(e, ob_c) : nullptr, ob_val, 0);
      ce = cudaGetLastError();
    }
  }
  if (metrics && ce == cudaSuccess) ce = cudaEventRecord(e->ev_t1, st);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &hm->fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_reader(st, &e->cols[pc].fence, 0);
  if (ce == cudaSuccess) ce = dw_fence_record_writer(st, &e->cols[op_c].fence);
  if (ce == cudaSuccess && has_b_out) ce = dw_fence_record_writer(st, &e->cols[ob_c].fence);
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(st);
  if (ce != cudaSuccess) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  e->cols[op_c].dtype = DW_TYPE_U32; e->cols[op_c].n_rows = total;
  e->cols[op_c].has_valid = 0u; e->cols[op_c].dict_id = 0u; e->cols[op_c].dict_cardinality = 0u;
  e->cols[op_c].state = DW_COL_READY; e->cols[op_c].col_gen++;
  if (has_b_out) {
    e->cols[ob_c].dtype = DW_TYPE_U32; e->cols[ob_c].n_rows = total;
    e->cols[ob_c].has_valid = (spec->join_mode == DW_JOIN_LEFT_OUTER) ? 1u : 0u;
    e->cols[ob_c].dict_id = 0u; e->cols[ob_c].dict_cardinality = 0u;
    e->cols[ob_c].state = DW_COL_READY; e->cols[ob_c].col_gen++;
  }
  *out_matches = total;
  if (metrics) {
    float ms = 0.0f; cudaEventElapsedTime(&ms, e->ev_t0, e->ev_t1);
    metrics->arch_sm = (uint32_t)(e->sm_major * 10 + e->sm_minor);
    metrics->gpu_event_ms = (double)ms; metrics->rows_in = spec->n_probe; metrics->rows_out = total;
  }
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}
