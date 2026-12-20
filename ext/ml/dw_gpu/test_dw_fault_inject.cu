#include "alien_dw_gpu_cuda.h"
#include <cuda_runtime.h>
#include <cstdio>
#include <cstdlib>
#include <cstring>

extern "C" int dw_ffi_test_is_quarantined(uint64_t handle);

int g_dw_inject_fail_fence = 0;
int g_dw_inject_fail_sync = 0;
int g_dw_drain_sync_calls = 0;
int g_dw_inject_fail_dev_sel = 0;
int g_dw_inject_fail_dev_sync = 0;
int g_dw_freed_pinned_lease = 0;
int g_dw_freed_pinned_io = 0;

#define FI_CHK(c) do { if (!(c)) { \
  std::fprintf(stderr, "FAULT_INJECT_FAIL at %s:%d: %s\n", __FILE__, __LINE__, #c); \
  std::exit(1); } } while (0)

static void reset_hooks(void) {
  g_dw_inject_fail_fence = 0; g_dw_inject_fail_sync = 0; g_dw_drain_sync_calls = 0;
  g_dw_inject_fail_dev_sel = 0; g_dw_inject_fail_dev_sync = 0;
  g_dw_freed_pinned_lease = 0; g_dw_freed_pinned_io = 0;
}

static uint64_t mk_eng(void) {
  DwConfig cfg; std::memset(&cfg, 0, sizeof(cfg));
  cfg.abi_version = DW_GPU_ABI_VERSION; cfg.struct_size = (uint32_t)sizeof(cfg);
  cfg.max_col_slots = 4u; cfg.max_rows_per_slot = 64u; cfg.max_col_elem_bytes = 4u;
  cfg.max_hash_tables = 1u; cfg.max_hash_partitions = 16u; cfg.max_hash_key_bytes = 4u;
  cfg.max_groups = 16u; cfg.max_build_rows[0] = 64u;
  uint64_t h = 0u;
  int rc = dw_ffi_engine_create(&cfg, &h);
  if (rc != DW_OK || h == 0u) {
    std::fprintf(stderr, "mk_eng failed: rc=%d cuda=%d (%s) h=%llu\n",
                 rc, (int)cudaGetLastError(), cudaGetErrorString(cudaGetLastError()),
                 (unsigned long long)h);
    std::exit(1);
  }
  return h;
}

int main(void) {
  uint8_t val[4] = {42u, 0u, 0u, 0u}, rd[4] = {0u};

  /* Case 1: Late fence failure after real cudaMemcpyAsync MUST drain stream, poison engine, reject staging, and free pinned buffers on valid dev+dev_sync */
  reset_hooks();
  uint64_t h1 = mk_eng(), t1 = 0u;
  FI_CHK(dw_ffi_stage_acquire_lease(h1, &t1) == DW_OK);
  FI_CHK(dw_ffi_stage_write(h1, t1, 0u, val, 4u) == DW_OK);
  FI_CHK(dw_ffi_stage_begin_col(h1, t1, 0u, 1u, DW_TYPE_I32, 0u) == DW_OK);
  g_dw_inject_fail_fence = 1;
  FI_CHK(dw_ffi_stage_commit_chunk(h1, t1, 0u, 0u, 1u, 0u) == DW_ERR_CUDA);
  FI_CHK(g_dw_drain_sync_calls == 1 && dw_ffi_test_is_quarantined(h1) == 0);
  FI_CHK(dw_ffi_stage_write(h1, t1, 0u, val, 4u) == DW_ERR_POISONED);
  FI_CHK(dw_ffi_stage_read(h1, t1, 0u, rd, 4u) == DW_ERR_POISONED);
  FI_CHK(dw_ffi_engine_destroy(h1) == DW_OK);
  FI_CHK(g_dw_freed_pinned_lease == 1 && g_dw_freed_pinned_io == 4);

  /* Case 2: Drain sync failure + device selection failure during destroy MUST quarantine & NOT free pinned_lease or pinned_in/out! */
  reset_hooks();
  uint64_t h2 = mk_eng(), t2 = 0u;
  FI_CHK(dw_ffi_stage_acquire_lease(h2, &t2) == DW_OK);
  FI_CHK(dw_ffi_stage_write(h2, t2, 0u, val, 4u) == DW_OK);
  FI_CHK(dw_ffi_stage_begin_col(h2, t2, 0u, 1u, DW_TYPE_I32, 0u) == DW_OK);
  g_dw_inject_fail_sync = 1;
  FI_CHK(dw_ffi_stage_commit_chunk(h2, t2, 0u, 0u, 1u, 0u) == DW_ERR_CUDA);
  FI_CHK(g_dw_drain_sync_calls == 1 && dw_ffi_test_is_quarantined(h2) == 1);
  FI_CHK(dw_ffi_stage_write(h2, t2, 0u, val, 4u) == DW_ERR_POISONED);
  FI_CHK(dw_ffi_stage_commit_chunk(h2, t2, 0u, 0u, 1u, 0u) == DW_ERR_POISONED);
  g_dw_inject_fail_dev_sel = 1;
  FI_CHK(dw_ffi_engine_destroy(h2) == DW_OK);
  FI_CHK(g_dw_freed_pinned_lease == 0 && g_dw_freed_pinned_io == 0);

  /* Case 3: Drain sync failure + device sync failure during destroy MUST NOT free pinned_lease or pinned_in/out! */
  reset_hooks();
  uint64_t h3 = mk_eng(), t3 = 0u;
  FI_CHK(dw_ffi_stage_acquire_lease(h3, &t3) == DW_OK);
  FI_CHK(dw_ffi_stage_write(h3, t3, 0u, val, 4u) == DW_OK);
  FI_CHK(dw_ffi_stage_begin_col(h3, t3, 0u, 1u, DW_TYPE_I32, 0u) == DW_OK);
  g_dw_inject_fail_sync = 1;
  FI_CHK(dw_ffi_stage_commit_chunk(h3, t3, 0u, 0u, 1u, 0u) == DW_ERR_CUDA);
  FI_CHK(g_dw_drain_sync_calls == 1 && dw_ffi_test_is_quarantined(h3) == 1);
  g_dw_inject_fail_dev_sync = 1;
  FI_CHK(dw_ffi_engine_destroy(h3) == DW_OK);
  FI_CHK(g_dw_freed_pinned_lease == 0 && g_dw_freed_pinned_io == 0);

  std::printf("FAULT_INJECT_ALL_3_PRODUCTION_PATHS_PASS\n");
  return 0;
}
