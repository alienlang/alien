#include "dw_ffi_internal.cuh"

pthread_mutex_t g_dw_reg_mu = PTHREAD_MUTEX_INITIALIZER;
pthread_cond_t g_dw_reg_cv = PTHREAD_COND_INITIALIZER;
DwFfiSlot g_dw_slots[DW_FFI_MAX_SLOTS];
static uint64_t g_next_gen = 1u;
static uint64_t g_next_tok = 1u;

int dw_ffi_engine_create(const DwConfig *cfg, uint64_t *out_handle) {
  if (cfg == NULL || out_handle == NULL) return DW_ERR_INVALID_ARG;
  *out_handle = 0u;
  DwEngine *eng = NULL;
  int rc = dw_engine_create(cfg, &eng);
  if (rc != DW_OK) return rc;
  pthread_mutex_lock(&g_dw_reg_mu);
  for (uint32_t i = 0u; i < DW_FFI_MAX_SLOTS; ++i) {
    if (g_dw_slots[i].eng == NULL && g_dw_slots[i].closing == 0u) {
      uint64_t gen = g_next_gen++;
      g_dw_slots[i].eng = eng;
      g_dw_slots[i].gen = gen;
      g_dw_slots[i].refcount = 0u;
      g_dw_slots[i].lease_copy_active = 0u;
      g_dw_slots[i].lease_closing = 0u;
      g_dw_slots[i].closing = 0u;
      g_dw_slots[i].active_lease_token = 0u;
      g_dw_slots[i].leased_col_id = -1;
      *out_handle = (gen << 8) | (uint64_t)(i & 0xFFu);
      pthread_mutex_unlock(&g_dw_reg_mu);
      return DW_OK;
    }
  }
  pthread_mutex_unlock(&g_dw_reg_mu);
  dw_engine_destroy(eng);
  return DW_ERR_OUT_CAPACITY;
}

int dw_ffi_engine_destroy(uint64_t handle) {
  pthread_mutex_lock(&g_dw_reg_mu);
  DwFfiSlot *s = dw_ffi_lookup_locked(handle);
  if (s == NULL || s->closing) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_INVALID_ARG;
  }
  s->closing = 1u;
  while (s->refcount > 0u || s->lease_copy_active > 0u || s->lease_closing > 0u) {
    pthread_cond_wait(&g_dw_reg_cv, &g_dw_reg_mu);
  }
  DwEngine *eng = s->eng;
  s->eng = NULL;
  s->gen++;
  s->active_lease_token = 0u;
  s->leased_col_id = -1;
  s->closing = 0u;
  pthread_cond_broadcast(&g_dw_reg_cv);
  pthread_mutex_unlock(&g_dw_reg_mu);
  dw_engine_destroy(eng);
  return DW_OK;
}

int dw_ffi_stage_acquire_lease(uint64_t handle, uint64_t *out_token) {
  if (out_token == NULL) return DW_ERR_INVALID_ARG;
  *out_token = 0u;
  pthread_mutex_lock(&g_dw_reg_mu);
  DwFfiSlot *s = dw_ffi_lookup_locked(handle);
  if (s == NULL || s->closing) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (s->active_lease_token != 0u || s->lease_closing) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_BUSY;
  }
  DwEngine *eng = s->eng;
  if (eng == NULL || dw_is_poisoned(eng) || dw_is_quarantined(eng)) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_POISONED;
  }
  uint64_t tok = g_next_tok++;
  s->active_lease_token = tok;
  s->leased_col_id = -1;
  s->lease_written_bytes = 0u;
  s->lease_copy_active = 1u;
  pthread_mutex_unlock(&g_dw_reg_mu);
  if (eng != NULL && eng->pinned_lease != NULL && eng->staging_bytes > 0u) {
    memset(eng->pinned_lease, 0, (size_t)eng->staging_bytes);
  }
  pthread_mutex_lock(&g_dw_reg_mu);
  s->lease_copy_active = 0u;
  pthread_cond_broadcast(&g_dw_reg_cv);
  *out_token = tok;
  pthread_mutex_unlock(&g_dw_reg_mu);
  return DW_OK;
}

int dw_ffi_stage_abort_lease(uint64_t handle, uint64_t token) {
  pthread_mutex_lock(&g_dw_reg_mu);
  DwFfiSlot *s = dw_ffi_lookup_locked(handle);
  if (s == NULL || s->closing || s->active_lease_token != token || token == 0u) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (s->lease_closing) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_BUSY;
  }
  s->lease_closing = 1u;
  s->refcount++;
  while (s->lease_copy_active > 0u) pthread_cond_wait(&g_dw_reg_cv, &g_dw_reg_mu);
  DwEngine *eng = s->eng;
  int32_t lcol = s->leased_col_id;
  pthread_mutex_unlock(&g_dw_reg_mu);
  if (eng != NULL && lcol >= 0 && (uint32_t)lcol < eng->cfg.max_col_slots) {
    pthread_mutex_lock(&eng->op_mu);
    DwColMeta *cm = &eng->cols[lcol];
    if (cm->state == DW_COL_UPLOADING && cm->owner_lease_token == token) {
      cm->state = DW_COL_EMPTY;
      cm->owner_lease_token = 0u;
      cm->n_rows = 0u;
      cm->dict_id = 0u;
      cm->dict_cardinality = 0u;
      cm->col_gen++;
    }
    pthread_mutex_unlock(&eng->op_mu);
  }
  pthread_mutex_lock(&g_dw_reg_mu);
  s->active_lease_token = 0u;
  s->leased_col_id = -1;
  s->lease_written_bytes = 0u;
  s->lease_closing = 0u;
  s->refcount--;
  pthread_cond_broadcast(&g_dw_reg_cv);
  pthread_mutex_unlock(&g_dw_reg_mu);
  return DW_OK;
}

int dw_ffi_stage_write(uint64_t handle, uint64_t token, uint64_t offset,
                       const uint8_t *src, uint64_t len) {
  if (src == NULL && len > 0u) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&g_dw_reg_mu);
  DwFfiSlot *s = dw_ffi_lookup_locked(handle);
  if (s == NULL || s->closing || s->active_lease_token != token || token == 0u) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (s->lease_closing || s->lease_copy_active) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_BUSY;
  }
  DwEngine *eng = s->eng;
  if (eng == NULL || dw_is_poisoned(eng) || dw_is_quarantined(eng)) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_POISONED;
  }
  if (offset > s->lease_written_bytes || offset > eng->staging_bytes ||
      len > eng->staging_bytes - offset) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_BOUNDS;
  }
  s->lease_copy_active = 1u;
  pthread_mutex_unlock(&g_dw_reg_mu);
  if (len > 0u) memcpy(eng->pinned_lease + offset, src, (size_t)len);
  pthread_mutex_lock(&g_dw_reg_mu);
  if (len > 0u && offset + len > s->lease_written_bytes) s->lease_written_bytes = offset + len;
  s->lease_copy_active = 0u;
  pthread_cond_broadcast(&g_dw_reg_cv);
  pthread_mutex_unlock(&g_dw_reg_mu);
  return DW_OK;
}

int dw_ffi_stage_read(uint64_t handle, uint64_t token, uint64_t offset,
                      uint8_t *dst, uint64_t len) {
  if (dst == NULL && len > 0u) return DW_ERR_INVALID_ARG;
  pthread_mutex_lock(&g_dw_reg_mu);
  DwFfiSlot *s = dw_ffi_lookup_locked(handle);
  if (s == NULL || s->closing || s->active_lease_token != token || token == 0u) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_INVALID_ARG;
  }
  if (s->lease_closing || s->lease_copy_active) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_BUSY;
  }
  DwEngine *eng = s->eng;
  if (eng == NULL || dw_is_poisoned(eng) || dw_is_quarantined(eng)) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_POISONED;
  }
  if (offset > s->lease_written_bytes || len > s->lease_written_bytes - offset ||
      offset > eng->staging_bytes || len > eng->staging_bytes - offset) {
    pthread_mutex_unlock(&g_dw_reg_mu);
    return DW_ERR_BOUNDS;
  }
  s->lease_copy_active = 1u;
  pthread_mutex_unlock(&g_dw_reg_mu);
  if (len > 0u) memcpy(dst, eng->pinned_lease + offset, (size_t)len);
  pthread_mutex_lock(&g_dw_reg_mu);
  s->lease_copy_active = 0u;
  pthread_cond_broadcast(&g_dw_reg_cv);
  pthread_mutex_unlock(&g_dw_reg_mu);
  return DW_OK;
}

/* Alien _aln FFI ABI:
 * - create_rel / acquire_lease: valid handle/token >= 1, error = -(int64_t)rc (< 0).
 * - destroy / abort / write / begin / commit / finalize: 0 on DW_OK, -(int64_t)rc (< 0) on error.
 * - read_i32: valid int32_t in [INT32_MIN, INT32_MAX], error = (int64_t)INT32_MIN - (int64_t)rc (< INT32_MIN). */
extern "C" {
int64_t dw_ffi_engine_create_rel_aln(int64_t dev_id, int64_t max_cols,
                                     int64_t max_rows, int64_t elem_bytes) {
  if (dev_id < 0 || dev_id > (int64_t)UINT32_MAX ||
      max_cols < 0 || max_cols > (int64_t)UINT32_MAX ||
      max_rows < 0 || max_rows > (int64_t)DW_MAX_ROWS ||
      elem_bytes < 0 || elem_bytes > 16) {
    return -(int64_t)DW_ERR_INVALID_ARG;
  }
  DwConfig cfg;
  memset(&cfg, 0, sizeof(cfg));
  cfg.abi_version = DW_GPU_ABI_VERSION;
  cfg.struct_size = (uint32_t)sizeof(DwConfig);
  cfg.device_id = (uint32_t)dev_id;
  cfg.max_col_slots = (uint32_t)max_cols;
  cfg.max_rows_per_slot = (uint64_t)max_rows;
  cfg.max_col_elem_bytes = (uint32_t)elem_bytes;
  cfg.max_hash_tables = 1u;
  cfg.max_hash_key_bytes = 8u;
  cfg.max_hash_partitions = 16u;
  cfg.max_groups = 1024u;
  cfg.max_build_rows[0] = 1024u;
  uint64_t h = 0u;
  int rc = dw_ffi_engine_create(&cfg, &h);
  return (rc == DW_OK) ? (int64_t)h : -(int64_t)rc;
}

int64_t dw_ffi_engine_destroy_aln(int64_t h) {
  if (h <= 0) return -(int64_t)DW_ERR_INVALID_ARG;
  int rc = dw_ffi_engine_destroy((uint64_t)h);
  return (rc == DW_OK) ? 0 : -(int64_t)rc;
}

int64_t dw_ffi_stage_acquire_lease_aln(int64_t h) {
  if (h <= 0) return -(int64_t)DW_ERR_INVALID_ARG;
  uint64_t tok = 0u;
  int rc = dw_ffi_stage_acquire_lease((uint64_t)h, &tok);
  return (rc == DW_OK) ? (int64_t)tok : -(int64_t)rc;
}

int64_t dw_ffi_stage_abort_lease_aln(int64_t h, int64_t tok) {
  if (h <= 0 || tok <= 0) return -(int64_t)DW_ERR_INVALID_ARG;
  int rc = dw_ffi_stage_abort_lease((uint64_t)h, (uint64_t)tok);
  return (rc == DW_OK) ? 0 : -(int64_t)rc;
}

int64_t dw_ffi_stage_write_i32_aln(int64_t h, int64_t tok, int64_t off, int64_t v) {
  if (h <= 0 || tok <= 0 || off < 0 || v < (int64_t)INT32_MIN || v > (int64_t)INT32_MAX) {
    return -(int64_t)DW_ERR_INVALID_ARG;
  }
  int32_t iv = (int32_t)v;
  int rc = dw_ffi_stage_write((uint64_t)h, (uint64_t)tok, (uint64_t)off,
                              (const uint8_t *)&iv, 4u);
  return (rc == DW_OK) ? 0 : -(int64_t)rc;
}

int64_t dw_ffi_stage_read_i32_aln(int64_t h, int64_t tok, int64_t off) {
  if (h <= 0 || tok <= 0 || off < 0) {
    return (int64_t)INT32_MIN - (int64_t)DW_ERR_INVALID_ARG;
  }
  int32_t iv = 0;
  int rc = dw_ffi_stage_read((uint64_t)h, (uint64_t)tok, (uint64_t)off,
                             (uint8_t *)&iv, 4u);
  return (rc == DW_OK) ? (int64_t)iv : ((int64_t)INT32_MIN - (int64_t)rc);
}
#ifdef DW_GPU_TEST_FAULT_INJECT
int dw_ffi_test_is_quarantined(uint64_t handle) {
  pthread_mutex_lock(&g_dw_reg_mu);
  DwFfiSlot *s = dw_ffi_lookup_locked(handle);
  int q = (s != NULL && s->eng != NULL) ? (int)dw_is_quarantined(s->eng) : -1;
  pthread_mutex_unlock(&g_dw_reg_mu);
  return q;
}
#endif
}
