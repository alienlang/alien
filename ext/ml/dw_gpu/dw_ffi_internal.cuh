#ifndef DW_FFI_INTERNAL_CUH
#define DW_FFI_INTERNAL_CUH

#include "dw_engine_internal.cuh"

#define DW_FFI_MAX_SLOTS 64u

struct DwFfiSlot {
  DwEngine *eng;
  uint64_t gen;
  uint32_t refcount;
  uint32_t lease_copy_active;
  uint32_t lease_closing;
  uint32_t closing;
  uint64_t active_lease_token;
  uint64_t lease_written_bytes;
  int32_t leased_col_id;
};

extern pthread_mutex_t g_dw_reg_mu;
extern pthread_cond_t g_dw_reg_cv;
extern DwFfiSlot g_dw_slots[DW_FFI_MAX_SLOTS];

static inline DwFfiSlot *dw_ffi_lookup_locked(uint64_t h) {
  uint32_t idx = (uint32_t)(h & 0xFFu);
  uint64_t gen = h >> 8;
  if (idx >= DW_FFI_MAX_SLOTS || gen == 0u) return NULL;
  if (g_dw_slots[idx].eng == NULL || g_dw_slots[idx].gen != gen) return NULL;
  return &g_dw_slots[idx];
}

#endif /* DW_FFI_INTERNAL_CUH */
