#include "dw_ffi_internal.cuh"

#ifdef DW_GPU_TEST_FAULT_INJECT
extern int g_dw_inject_fail_fence;
extern int g_dw_inject_fail_sync;
extern int g_dw_drain_sync_calls;
#endif

int dw_ffi_stage_begin_col(uint64_t handle, uint64_t token, uint32_t col_id,
                           uint64_t total_rows, uint32_t dtype,
                           uint32_t has_valid_mask) {
  if (!dw_is_bool_u32(has_valid_mask)) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&g_dw_reg_mu);
  DwFfiSlot *s = dw_ffi_lookup_locked(handle);
  if (s == NULL || s->closing || s->active_lease_token != token || token == 0u) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (s->lease_closing || s->leased_col_id != -1) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_BUSY;
  }
  s->lease_closing = 1u;
  while (s->lease_copy_active > 0u) pthread_cond_wait(&g_dw_reg_cv, &g_dw_reg_mu);
  DwEngine *eng = s->eng;
  pthread_mutex_unlock(&g_dw_reg_mu);

  int rc = DW_OK;
  pthread_mutex_lock(&eng->op_mu);
  uint32_t eb = dw_dtype_bytes(dtype);
  if (dw_is_poisoned(eng) || dw_is_quarantined(eng)) {
    rc = DW_ERR_POISONED;
  } else if (col_id >= eng->cfg.max_col_slots || eb == 0u ||
             eb > eng->cfg.max_col_elem_bytes ||
             total_rows > eng->cfg.max_rows_per_slot) {
    rc = DW_ERR_INVALID_ARG;
  } else if (eng->cols[col_id].state == DW_COL_UPLOADING) {
    rc = DW_ERR_BUSY;
  } else {
    DwColMeta *cm = &eng->cols[col_id];
    cm->state = DW_COL_UPLOADING;
    cm->col_gen++;
    cm->owner_lease_token = token;
    cm->tx_start_gen = cm->col_gen;
    cm->tx_total_rows = total_rows;
    cm->tx_dtype = dtype;
    cm->tx_has_valid = has_valid_mask;
    cm->next_data_row = 0u;
    cm->next_valid_row = 0u;
  }
  pthread_mutex_unlock(&eng->op_mu);

  pthread_mutex_lock(&g_dw_reg_mu);
  if (rc == DW_OK) s->leased_col_id = (int32_t)col_id;
  s->lease_closing = 0u;
  pthread_cond_broadcast(&g_dw_reg_cv);
  pthread_mutex_unlock(&g_dw_reg_mu);
  return rc;
}

int dw_ffi_stage_commit_chunk(uint64_t handle, uint64_t token, uint32_t col_id,
                              uint64_t row_offset, uint64_t chunk_rows,
                              uint32_t is_valid_mask) {
  if (!dw_is_bool_u32(is_valid_mask)) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&g_dw_reg_mu);
  DwFfiSlot *s = dw_ffi_lookup_locked(handle);
  if (s == NULL || s->closing || s->active_lease_token != token || token == 0u) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (s->lease_closing) { pthread_mutex_unlock(&g_dw_reg_mu); return DW_ERR_BUSY; }
  s->lease_closing = 1u;
  while (s->lease_copy_active > 0u) pthread_cond_wait(&g_dw_reg_cv, &g_dw_reg_mu);
  DwEngine *eng = s->eng;
  uint64_t avail_written = s->lease_written_bytes;
  pthread_mutex_unlock(&g_dw_reg_mu);

  int rc = DW_OK;
  pthread_mutex_lock(&eng->op_mu);
  if (dw_is_poisoned(eng) || dw_is_quarantined(eng)) {
    rc = DW_ERR_POISONED;
  } else if (col_id >= eng->cfg.max_col_slots) {
    rc = DW_ERR_INVALID_ARG;
  } else {
    DwColMeta *cm = &eng->cols[col_id];
    if (cm->state != DW_COL_UPLOADING || cm->owner_lease_token != token ||
        cm->col_gen != cm->tx_start_gen) {
      rc = DW_ERR_INVALID_ARG;
    } else if (!is_valid_mask) {
      uint32_t eb = dw_dtype_bytes(cm->tx_dtype);
      uint64_t bytes = 0u;
      if (row_offset != cm->next_data_row ||
          chunk_rows > cm->tx_total_rows - row_offset ||
          !dw_u64_mul(chunk_rows, (uint64_t)eb, &bytes) ||
          bytes > eng->staging_bytes || bytes > avail_written) {
        rc = DW_ERR_INVALID_ARG;
      } else {
        DwDeviceGuard g(eng->device_id);
        int dma_enq = 0;
        cudaError_t ce = g.ok ? dw_fence_wait_writer(eng->s_h2d, &cm->fence) : cudaErrorInvalidDevice;
        if (ce == cudaSuccess && bytes > 0u) {
          ce = cudaMemcpyAsync(dw_col_data_ptr(eng, col_id) + row_offset * (uint64_t)eb,
                               eng->pinned_lease, (size_t)bytes,
                               cudaMemcpyHostToDevice, eng->s_h2d);
          if (ce == cudaSuccess) dma_enq = 1;
        }
        if (ce == cudaSuccess) {
          ce = dw_fence_record_writer(eng->s_h2d, &cm->fence);
#ifdef DW_GPU_TEST_FAULT_INJECT
          if (g_dw_inject_fail_fence) ce = cudaErrorUnknown;
#endif
        }
        if (ce == cudaSuccess || dma_enq) {
          cudaError_t se = cudaStreamSynchronize(eng->s_h2d);
#ifdef DW_GPU_TEST_FAULT_INJECT
          g_dw_drain_sync_calls++;
          if (g_dw_inject_fail_sync) se = cudaErrorUnknown;
#endif
          if (se != cudaSuccess && dma_enq) dw_set_quarantined(eng);
          if (ce == cudaSuccess) ce = se;
        }
        rc = dw_check_cuda(eng, ce);
        if (rc == DW_OK) cm->next_data_row += chunk_rows;
      }
    } else {
      if (!cm->tx_has_valid || (row_offset & 31u) != 0u ||
          row_offset != cm->next_valid_row ||
          chunk_rows > cm->tx_total_rows - row_offset ||
          ((row_offset + chunk_rows) < cm->tx_total_rows && (chunk_rows & 31u) != 0u)) {
        rc = DW_ERR_INVALID_ARG;
      } else {
        uint64_t wb = ((chunk_rows + 31u) / 32u) * 4u;
        if (wb > eng->staging_bytes || wb > avail_written) {
          rc = DW_ERR_INVALID_ARG;
        } else {
          DwDeviceGuard g(eng->device_id);
          int dma_enq = 0;
          cudaError_t ce = g.ok ? dw_fence_wait_writer(eng->s_h2d, &cm->fence) : cudaErrorInvalidDevice;
          if (ce == cudaSuccess && wb > 0u) {
            ce = cudaMemcpyAsync(dw_col_valid_ptr(eng, col_id) + (row_offset >> 5),
                                 eng->pinned_lease, (size_t)wb,
                                 cudaMemcpyHostToDevice, eng->s_h2d);
            if (ce == cudaSuccess) dma_enq = 1;
          }
          if (ce == cudaSuccess) ce = dw_fence_record_writer(eng->s_h2d, &cm->fence);
          if (ce == cudaSuccess || dma_enq) {
            cudaError_t se = cudaStreamSynchronize(eng->s_h2d);
            if (se != cudaSuccess && dma_enq) dw_set_quarantined(eng);
            if (ce == cudaSuccess) ce = se;
          }
          rc = dw_check_cuda(eng, ce);
          if (rc == DW_OK) cm->next_valid_row += chunk_rows;
        }
      }
    }
  }
  pthread_mutex_unlock(&eng->op_mu);

  pthread_mutex_lock(&g_dw_reg_mu);
  s->lease_closing = 0u;
  pthread_cond_broadcast(&g_dw_reg_cv);
  pthread_mutex_unlock(&g_dw_reg_mu);
  return rc;
}

int dw_ffi_stage_finalize_col(uint64_t handle, uint64_t token, uint32_t col_id) {
  pthread_mutex_lock(&g_dw_reg_mu);
  DwFfiSlot *s = dw_ffi_lookup_locked(handle);
  if (s == NULL || s->closing || s->active_lease_token != token || token == 0u) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (s->lease_closing) { pthread_mutex_unlock(&g_dw_reg_mu); return DW_ERR_BUSY; }
  s->lease_closing = 1u;
  while (s->lease_copy_active > 0u) pthread_cond_wait(&g_dw_reg_cv, &g_dw_reg_mu);
  DwEngine *eng = s->eng;
  pthread_mutex_unlock(&g_dw_reg_mu);

  int rc = DW_OK;
  pthread_mutex_lock(&eng->op_mu);
  if (dw_is_poisoned(eng) || dw_is_quarantined(eng)) {
    rc = DW_ERR_POISONED;
  } else if (col_id >= eng->cfg.max_col_slots) {
    rc = DW_ERR_INVALID_ARG;
  } else {
    DwColMeta *cm = &eng->cols[col_id];
    if (cm->state != DW_COL_UPLOADING || cm->owner_lease_token != token ||
        cm->col_gen != cm->tx_start_gen) {
      rc = DW_ERR_INVALID_ARG;
    } else if (cm->next_data_row != cm->tx_total_rows ||
               (cm->tx_has_valid && cm->next_valid_row != cm->tx_total_rows)) {
      rc = DW_ERR_INVALID_ARG;
    } else {
      DwDeviceGuard g(eng->device_id);
      int lease_dma_enq = 0;
      uint32_t eb = dw_dtype_bytes(cm->tx_dtype);
      uint64_t d_end = cm->tx_total_rows * (uint64_t)eb;
      cudaError_t ce = g.ok ? dw_fence_wait_writer(eng->s_h2d, &cm->fence) : cudaErrorInvalidDevice;
      if (ce == cudaSuccess) {
        ce = cudaMemsetAsync(dw_col_data_ptr(eng, col_id) + d_end, 0, 64u, eng->s_h2d);
      }
      if (ce == cudaSuccess && cm->tx_has_valid && cm->tx_total_rows > 0u) {
        uint64_t v_end = ((cm->tx_total_rows + 31u) / 32u) * 4u;
        if ((cm->tx_total_rows & 31u) != 0u) {
          uint32_t *vp = dw_col_valid_ptr(eng, col_id) + (cm->tx_total_rows >> 5);
          uint32_t *pw = (uint32_t *)eng->pinned_lease;
          ce = cudaMemcpyAsync(pw, vp, 4u, cudaMemcpyDeviceToHost, eng->s_h2d);
          if (ce == cudaSuccess) {
            lease_dma_enq = 1;
            ce = cudaStreamSynchronize(eng->s_h2d);
            if (ce != cudaSuccess) dw_set_quarantined(eng);
          }
          if (ce == cudaSuccess) {
            *pw &= (1u << (cm->tx_total_rows & 31u)) - 1u;
            ce = cudaMemcpyAsync(vp, pw, 4u, cudaMemcpyHostToDevice, eng->s_h2d);
            if (ce == cudaSuccess) lease_dma_enq = 1;
          }
        }
        if (ce == cudaSuccess) {
          ce = cudaMemsetAsync((uint8_t *)dw_col_valid_ptr(eng, col_id) + v_end, 0, 64u, eng->s_h2d);
        }
      }
      if (ce == cudaSuccess) ce = dw_fence_record_writer(eng->s_h2d, &cm->fence);
      {
        cudaError_t se = cudaStreamSynchronize(eng->s_h2d);
        if (se != cudaSuccess && lease_dma_enq) dw_set_quarantined(eng);
        if (ce == cudaSuccess) ce = se;
      }
      rc = dw_check_cuda(eng, ce);
      if (rc == DW_OK) {
        cm->dtype = cm->tx_dtype;
        cm->n_rows = cm->tx_total_rows;
        cm->has_valid = cm->tx_has_valid;
        cm->dict_id = 0u;
        cm->dict_cardinality = 0u;
        cm->is_sorted_dict = 0u;
        cm->owner_lease_token = 0u;
        cm->state = DW_COL_READY;
        cm->col_gen++;
      }
    }
  }
  pthread_mutex_unlock(&eng->op_mu);

  pthread_mutex_lock(&g_dw_reg_mu);
  if (rc == DW_OK) { s->active_lease_token = 0u; s->leased_col_id = -1; s->lease_written_bytes = 0u; }
  s->lease_closing = 0u;
  pthread_cond_broadcast(&g_dw_reg_cv);
  pthread_mutex_unlock(&g_dw_reg_mu);
  return rc;
}

extern "C" {
int64_t dw_ffi_stage_begin_col_aln(int64_t h, int64_t tok, int64_t col_id,
                                   int64_t total_rows, int64_t dtype, int64_t has_v) {
  if (h <= 0 || tok <= 0 || col_id < 0 || col_id > (int64_t)UINT32_MAX ||
      total_rows < 0 || total_rows > (int64_t)DW_MAX_ROWS ||
      dtype < 0 || dtype > (int64_t)UINT32_MAX || (has_v != 0 && has_v != 1)) {
    return -(int64_t)DW_ERR_INVALID_ARG;
  }
  int rc = dw_ffi_stage_begin_col((uint64_t)h, (uint64_t)tok, (uint32_t)col_id,
                                  (uint64_t)total_rows, (uint32_t)dtype, (uint32_t)has_v);
  return (rc == DW_OK) ? 0 : -(int64_t)rc;
}

int64_t dw_ffi_stage_commit_chunk_aln(int64_t h, int64_t tok, int64_t col_id,
                                      int64_t row_off, int64_t chunk_rows, int64_t is_v) {
  if (h <= 0 || tok <= 0 || col_id < 0 || col_id > (int64_t)UINT32_MAX ||
      row_off < 0 || chunk_rows < 0 || (is_v != 0 && is_v != 1)) {
    return -(int64_t)DW_ERR_INVALID_ARG;
  }
  int rc = dw_ffi_stage_commit_chunk((uint64_t)h, (uint64_t)tok, (uint32_t)col_id,
                                     (uint64_t)row_off, (uint64_t)chunk_rows, (uint32_t)is_v);
  return (rc == DW_OK) ? 0 : -(int64_t)rc;
}

int64_t dw_ffi_stage_finalize_col_aln(int64_t h, int64_t tok, int64_t col_id) {
  if (h <= 0 || tok <= 0 || col_id < 0 || col_id > (int64_t)UINT32_MAX) {
    return -(int64_t)DW_ERR_INVALID_ARG;
  }
  int rc = dw_ffi_stage_finalize_col((uint64_t)h, (uint64_t)tok, (uint32_t)col_id);
  return (rc == DW_OK) ? 0 : -(int64_t)rc;
}
}
