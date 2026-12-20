#include "dw_engine_internal.cuh"

int dw_col_upload(DwEngine *e, uint32_t col_id, const void *data,
                  uint64_t data_bytes, const uint32_t *valid_words,
                  uint64_t valid_bytes, uint64_t n_rows, uint32_t dtype) {
  if (e == NULL || col_id >= e->cfg.max_col_slots) return DW_ERR_INVALID_ARG;
  uint32_t eb = dw_dtype_bytes(dtype);
  if (eb == 0u || eb > e->cfg.max_col_elem_bytes ||
      n_rows > e->cfg.max_rows_per_slot) {
    return DW_ERR_INVALID_ARG;
  }
  if (n_rows > 0u && (data == NULL || data_bytes < n_rows * (uint64_t)eb)) {
    return DW_ERR_INVALID_ARG;
  }
  uint64_t v_need = ((n_rows + 31u) / 32u) * 4u;
  if (valid_words != NULL && valid_bytes < v_need) return DW_ERR_INVALID_ARG;

  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  DwColMeta *cm = &e->cols[col_id];
  if (cm->state == DW_COL_UPLOADING || cm->owner_lease_token != 0u) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_BUSY;
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cm->state = DW_COL_EMPTY;
  cm->dict_id = 0u;
  cm->is_sorted_dict = 0u;
  cm->dict_cardinality = 0u;
  cm->col_gen++;
  cudaError_t ce = dw_fence_wait_writer(e->s_h2d, &cm->fence);
  uint8_t *dst_d = dw_col_data_ptr(e, col_id);
  uint32_t *dst_v = dw_col_valid_ptr(e, col_id);
  uint64_t copy_d = n_rows * (uint64_t)eb;
  int dma_enq = 0;
  if (ce == cudaSuccess && copy_d > 0u) {
    ce = cudaMemcpyAsync(dst_d, data, (size_t)copy_d, cudaMemcpyHostToDevice, e->s_h2d);
    if (ce == cudaSuccess) dma_enq = 1;
  }
  if (ce == cudaSuccess) {
    ce = cudaMemsetAsync(dst_d + copy_d, 0, 64u, e->s_h2d);
  }
  uint32_t has_v = 0u;
  if (ce == cudaSuccess && valid_words != NULL && v_need > 0u) {
    ce = cudaMemcpyAsync(dst_v, valid_words, (size_t)v_need, cudaMemcpyHostToDevice, e->s_h2d);
    if (ce == cudaSuccess) dma_enq = 1;
    if (ce == cudaSuccess && (n_rows & 31u) != 0u) {
      uint32_t *pw = (uint32_t *)e->pinned_in[0];
      *pw = valid_words[(n_rows >> 5)] & ((1u << (n_rows & 31u)) - 1u);
      ce = cudaMemcpyAsync(dst_v + (n_rows >> 5), pw, 4u, cudaMemcpyHostToDevice, e->s_h2d);
    }
    if (ce == cudaSuccess) {
      ce = cudaMemsetAsync((uint8_t *)dst_v + v_need, 0, 64u, e->s_h2d);
    }
    has_v = 1u;
  }
  if (ce == cudaSuccess) ce = dw_fence_record_writer(e->s_h2d, &cm->fence);
  if (ce == cudaSuccess || dma_enq) {
    cudaError_t se = cudaStreamSynchronize(e->s_h2d);
    if (ce == cudaSuccess) ce = se;
  }
  if (ce != cudaSuccess) {
    e->poisoned = 1;
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_CUDA;
  }
  cm->has_valid = has_v;
  cm->dtype = dtype;
  cm->n_rows = n_rows;
  cm->state = DW_COL_READY;
  cm->col_gen++;
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_col_download(DwEngine *e, uint32_t col_id, void *out_data,
                    uint64_t data_cap, uint32_t *out_valid, uint64_t valid_cap,
                    uint64_t *out_n_rows, uint32_t *out_dtype) {
  if (e == NULL || col_id >= e->cfg.max_col_slots) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  DwColMeta *cm = &e->cols[col_id];
  if (cm->state != DW_COL_READY) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  uint32_t eb = dw_dtype_bytes(cm->dtype);
  uint64_t d_need = cm->n_rows * (uint64_t)eb;
  uint64_t v_need = ((cm->n_rows + 31u) / 32u) * 4u;
  if (d_need > 0u && (out_data == NULL || data_cap < d_need)) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_OUT_CAPACITY;
  }
  if (cm->has_valid && out_valid != NULL && valid_cap < v_need) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_OUT_CAPACITY;
  }
  DwDeviceGuard g(e->device_id);
  if (!g.ok) { e->poisoned = 1; pthread_mutex_unlock(&e->op_mu); return DW_ERR_CUDA; }
  cudaError_t ce = dw_fence_wait_reader(e->s_d2h, &cm->fence);
  int dma_enq = 0;
  if (ce == cudaSuccess && d_need > 0u) {
    ce = cudaMemcpyAsync(out_data, dw_col_data_ptr(e, col_id), (size_t)d_need,
                         cudaMemcpyDeviceToHost, e->s_d2h);
    if (ce == cudaSuccess) dma_enq = 1;
  }
  if (ce == cudaSuccess && cm->has_valid && out_valid != NULL && v_need > 0u) {
    ce = cudaMemcpyAsync(out_valid, dw_col_valid_ptr(e, col_id), (size_t)v_need,
                         cudaMemcpyDeviceToHost, e->s_d2h);
    if (ce == cudaSuccess) dma_enq = 1;
  }
  if (ce == cudaSuccess) ce = dw_fence_record_reader(e->s_d2h, &cm->fence, 1);
  if (ce == cudaSuccess || dma_enq) {
    cudaError_t se = cudaStreamSynchronize(e->s_d2h);
    if (ce == cudaSuccess) ce = se;
  }
  int rc = dw_check_cuda(e, ce);
  if (rc == DW_OK) {
    if (out_n_rows) *out_n_rows = cm->n_rows;
    if (out_dtype) *out_dtype = cm->dtype;
  }
  pthread_mutex_unlock(&e->op_mu);
  return rc;
}

int dw_col_set_dict_meta(DwEngine *e, uint32_t col_id, uint64_t dict_id,
                         uint32_t is_sorted_dict, uint32_t dict_cardinality) {
  if (e == NULL || col_id >= e->cfg.max_col_slots ||
      !dw_is_bool_u32(is_sorted_dict) ||
      (dict_id != 0u && dict_cardinality == 0u)) {
    return DW_ERR_INVALID_ARG;
  }
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  DwColMeta *cm = &e->cols[col_id];
  if (cm->state == DW_COL_UPLOADING || cm->owner_lease_token != 0u) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_BUSY;
  }
  if (dict_id != 0u && cm->state == DW_COL_READY && cm->dtype != DW_TYPE_U32) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_INVALID_ARG;
  }
  cm->dict_id = dict_id;
  cm->is_sorted_dict = is_sorted_dict;
  cm->dict_cardinality = dict_cardinality;
  cm->col_gen++;
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}

int dw_col_clear(DwEngine *e, uint32_t col_id) {
  if (e == NULL || col_id >= e->cfg.max_col_slots) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&e->op_mu);
  if (e->poisoned) { pthread_mutex_unlock(&e->op_mu); return DW_ERR_POISONED; }
  DwColMeta *cm = &e->cols[col_id];
  if (cm->state == DW_COL_UPLOADING || cm->owner_lease_token != 0u) {
    pthread_mutex_unlock(&e->op_mu);
    return DW_ERR_BUSY;
  }
  cm->state = DW_COL_EMPTY;
  cm->n_rows = 0u;
  cm->has_valid = 0u;
  cm->dict_id = 0u;
  cm->is_sorted_dict = 0u;
  cm->dict_cardinality = 0u;
  cm->col_gen++;
  pthread_mutex_unlock(&e->op_mu);
  return DW_OK;
}
