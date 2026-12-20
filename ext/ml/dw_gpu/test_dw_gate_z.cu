#include "alien_dw_gpu_cuda.h"
#include <cuda.h>
#include <cupti.h>
#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dlfcn.h>

#define GZ_CHECK(cond)                                                          \
  do {                                                                          \
    if (!(cond)) {                                                              \
      std::fprintf(stderr, "GATE_Z_FAIL at %s:%d: %s\n", __FILE__, __LINE__,    \
                   #cond);                                                      \
      std::exit(1);                                                             \
    }                                                                           \
  } while (0)

static std::atomic<int> g_cupti_armed{0};
static std::atomic<uint64_t> g_cupti_alloc_cbs{0};
static std::atomic<uint64_t> g_cupti_mem2_recs{0};
static std::atomic<uint64_t> g_cupti_parse_errs{0};
static std::atomic<uint64_t> g_cupti_buf_errs{0};

static constexpr size_t GZ_BUF_SIZE = 512 * 1024;
static constexpr int GZ_NUM_BUFS = 8;
alignas(16) static uint8_t g_cupti_bufs[GZ_NUM_BUFS][GZ_BUF_SIZE];
static std::atomic<int> g_buf_in_use[GZ_NUM_BUFS];

static void CUPTIAPI gz_buf_req(uint8_t** b, size_t* s, size_t* m) {
  for (int i = 0; i < GZ_NUM_BUFS; ++i) {
    int expected = 0;
    if (g_buf_in_use[i].compare_exchange_strong(expected, 1)) {
      *b = g_cupti_bufs[i];
      *s = GZ_BUF_SIZE;
      *m = 0;
      return;
    }
  }
  g_cupti_buf_errs.fetch_add(1);
  *b = nullptr;
  *s = 0;
  *m = 0;
}

static void CUPTIAPI gz_buf_done(CUcontext, uint32_t, uint8_t* b, size_t, size_t vsz) {
  CUpti_Activity* rec = nullptr;
  CUptiResult st = CUPTI_SUCCESS;
  while ((st = cuptiActivityGetNextRecord(b, vsz, &rec)) == CUPTI_SUCCESS) {
    if (rec->kind == CUPTI_ACTIVITY_KIND_MEMORY2 && g_cupti_armed.load()) {
      auto* m2 = reinterpret_cast<CUpti_ActivityMemory2*>(rec);
      if (m2->memoryOperationType == CUPTI_ACTIVITY_MEMORY_OPERATION_TYPE_ALLOCATION) {
        g_cupti_mem2_recs.fetch_add(1);
      }
    }
  }
  if (st != CUPTI_ERROR_MAX_LIMIT_REACHED) {
    g_cupti_parse_errs.fetch_add(1);
  }
  for (int i = 0; i < GZ_NUM_BUFS; ++i) {
    if (b == g_cupti_bufs[i]) { g_buf_in_use[i].store(0); break; }
  }
}

static void CUPTIAPI gz_cb(void*, CUpti_CallbackDomain dom, CUpti_CallbackId id,
                           const void* data) {
  if (!g_cupti_armed.load()) return;
  auto* info = reinterpret_cast<const CUpti_CallbackData*>(data);
  if (info->callbackSite != CUPTI_API_ENTER) return;
  if (dom == CUPTI_CB_DOMAIN_RUNTIME_API) {
    if (id == CUPTI_RUNTIME_TRACE_CBID_cudaMalloc_v3020 ||
        id == CUPTI_RUNTIME_TRACE_CBID_cudaMallocAsync_v11020 ||
        id == CUPTI_RUNTIME_TRACE_CBID_cudaHostAlloc_v3020 ||
        id == CUPTI_RUNTIME_TRACE_CBID_cudaMallocHost_v3020 ||
        id == CUPTI_RUNTIME_TRACE_CBID_cudaMallocManaged_v6000) {
      g_cupti_alloc_cbs.fetch_add(1);
    }
  } else if (dom == CUPTI_CB_DOMAIN_DRIVER_API) {
    if (id == CUPTI_DRIVER_TRACE_CBID_cuMemAlloc_v2 ||
        id == CUPTI_DRIVER_TRACE_CBID_cuMemAllocAsync ||
        id == CUPTI_DRIVER_TRACE_CBID_cuMemAllocHost_v2 ||
        id == CUPTI_DRIVER_TRACE_CBID_cuMemCreate) {
      g_cupti_alloc_cbs.fetch_add(1);
    }
  }
}

int main() {
  typedef void (*arm_fn_t)(int);
  typedef uint64_t (*cnt_fn_t)(void);
  auto arm = reinterpret_cast<arm_fn_t>(dlsym(RTLD_DEFAULT, "ag_gatez_arm"));
  auto host_cnt = reinterpret_cast<cnt_fn_t>(dlsym(RTLD_DEFAULT, "ag_gatez_host_allocs"));
  auto cuda_cnt = reinterpret_cast<cnt_fn_t>(dlsym(RTLD_DEFAULT, "ag_gatez_cuda_allocs"));
  GZ_CHECK(arm && host_cnt && cuda_cnt);

  GZ_CHECK(cudaFree(0) == cudaSuccess);
  CUpti_SubscriberHandle sub;
  GZ_CHECK(cuptiSubscribe(&sub, gz_cb, nullptr) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiEnableDomain(1, sub, CUPTI_CB_DOMAIN_RUNTIME_API) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiEnableDomain(1, sub, CUPTI_CB_DOMAIN_DRIVER_API) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiActivityRegisterCallbacks(gz_buf_req, gz_buf_done) == CUPTI_SUCCESS);
  GZ_CHECK(cuptiActivityEnable(CUPTI_ACTIVITY_KIND_MEMORY2) == CUPTI_SUCCESS);

  /* Independent positive controls: isolate Layer 1 host malloc BEFORE Layer 1/2 CUDA checks! */
  arm(1);
  typedef void* (*malloc_fn_t)(size_t);
  auto dyn_malloc = reinterpret_cast<malloc_fn_t>(dlsym(RTLD_DEFAULT, "malloc"));
  void* volatile probe_h = dyn_malloc(64);
  if (probe_h) std::memset(probe_h, 0xA5, 64);
  arm(0);
  uint64_t pos_h = host_cnt();
  std::free(probe_h);
  GZ_CHECK(pos_h >= 1);

  g_cupti_alloc_cbs.store(0);
  g_cupti_mem2_recs.store(0);
  g_cupti_armed.store(1);
  arm(1);
  CUdeviceptr probe_cu = 0;
  GZ_CHECK(cuMemAlloc(&probe_cu, 4096) == CUDA_SUCCESS);
  void* probe_d = nullptr;
  GZ_CHECK(cudaMalloc(&probe_d, 4096) == cudaSuccess);
  GZ_CHECK(cuptiActivityFlushAll(CUPTI_ACTIVITY_FLAG_FLUSH_FORCED) == CUPTI_SUCCESS);
  size_t pos_drop = 0;
  GZ_CHECK(cuptiActivityGetNumDroppedRecords(nullptr, 0, &pos_drop) == CUPTI_SUCCESS);
  GZ_CHECK(pos_drop == 0);
  arm(0);
  g_cupti_armed.store(0);
  uint64_t pos_c = cuda_cnt();
  uint64_t pos_cb = g_cupti_alloc_cbs.load(), pos_m2 = g_cupti_mem2_recs.load();
  std::printf("[GATE_Z] Positive control: L1_host_isolated=%llu L1_cuda=%llu | L2_cb=%llu L2_mem2=%llu\n",
              (unsigned long long)pos_h, (unsigned long long)pos_c,
              (unsigned long long)pos_cb, (unsigned long long)pos_m2);
  GZ_CHECK(pos_c >= 1);
  GZ_CHECK(pos_cb >= 1);
  GZ_CHECK(pos_m2 >= 1);
  cuMemFree(probe_cu);
  cudaFree(probe_d);

  /* Create engine & upload static test inputs BEFORE arming Gate Z */
  DwConfig cfg;
  std::memset(&cfg, 0, sizeof(cfg));
  cfg.abi_version = DW_GPU_ABI_VERSION;
  cfg.struct_size = (uint32_t)sizeof(DwConfig);
  cfg.max_col_slots = 12u;
  cfg.max_rows_per_slot = 16384u;
  cfg.max_col_elem_bytes = 8u;
  cfg.max_hash_tables = 2u;
  cfg.max_hash_partitions = 16u;
  cfg.max_hash_key_bytes = 4u;
  cfg.max_groups = 1024u;
  cfg.max_build_rows[0] = 4096u;
  cfg.vec_dtype = DW_TYPE_F32;
  cfg.max_vec_n = 1024u;
  cfg.max_vec_d = 64u;
  cfg.max_queries = 16u;
  cfg.max_k = 10u;
  cfg.max_r = 16u;
  cfg.max_nlist = 4u;
  cfg.max_m_sub = 8u;
  cfg.max_graph_deg = 32u;
  cfg.max_graph_visited_cap = 128u;
  cfg.max_itopk = 32u;
  cfg.max_search_width = 2u;
  cfg.staging_bytes = 256u * 1024u;

  DwEngine* eng = nullptr;
  GZ_CHECK(dw_engine_create(&cfg, &eng) == DW_OK);
  static uint32_t h_keys[8192];
  static int32_t h_sd[8192];
  static double h_disc[8192], h_qty[8192], h_ext[8192];
  static float h_base[256 * 64], h_qry[8 * 64], h_cents[4 * 64], h_cbs[256 * 64];
  static uint32_t h_adj[256 * 32], h_offs[5] = {0, 32, 64, 96, 128}, h_lens[4] = {1, 1, 1, 1}, h_pids[128];
  static uint8_t h_codes[128 * 8];
  for (uint32_t i = 0; i < 8192; ++i) {
    h_keys[i] = (i * 2654435761u) & 1023u;
    h_sd[i] = 8766 + (int32_t)(i % 500u);
    h_disc[i] = 0.06; h_qty[i] = 10.0; h_ext[i] = 100.0;
  }
  for (uint32_t i = 0; i < 256 * 64; ++i) h_base[i] = (float)(i % 31) * 0.1f;
  for (uint32_t i = 0; i < 8 * 64; ++i) h_qry[i] = (float)(i % 29) * 0.1f;
  for (uint32_t i = 0; i < 256; ++i)
    for (uint32_t d = 0; d < 32; ++d) h_adj[i * 32 + d] = (i + d + 1u) % 256u;
  for (uint32_t i = 0; i < 128; ++i) h_pids[i] = DW_NULL_ROW;
  for (uint32_t c = 0; c < 4; ++c) h_pids[c * 32] = c;
  GZ_CHECK(dw_col_upload(eng, 0u, h_keys, sizeof(h_keys), nullptr, 0, 8192, DW_TYPE_U32) == DW_OK);
  GZ_CHECK(dw_col_upload(eng, 7u, h_sd, sizeof(h_sd), nullptr, 0, 8192, DW_TYPE_I32) == DW_OK);
  GZ_CHECK(dw_col_upload(eng, 8u, h_disc, sizeof(h_disc), nullptr, 0, 8192, DW_TYPE_F64) == DW_OK);
  GZ_CHECK(dw_col_upload(eng, 9u, h_qty, sizeof(h_qty), nullptr, 0, 8192, DW_TYPE_F64) == DW_OK);
  GZ_CHECK(dw_col_upload(eng, 10u, h_ext, sizeof(h_ext), nullptr, 0, 8192, DW_TYPE_F64) == DW_OK);
  GZ_CHECK(dw_vec_upload_base(eng, h_base, sizeof(h_base), 256, 64, 64, DW_TYPE_F32, nullptr, 0) == DW_OK);
  GZ_CHECK(dw_vec_upload_queries(eng, h_qry, sizeof(h_qry), 8, 64, 64, DW_TYPE_F32, nullptr, 0) == DW_OK);
  GZ_CHECK(dw_vec_ivfpq_load_prebuilt(eng, 4, 8, DW_METRIC_L2, 0, DW_IVF_DIRECT,
      h_cents, 256, h_cbs, 256 * 64, h_offs, 5, h_lens, 4, h_codes, 128 * 8, h_pids, 128) == DW_OK);
  GZ_CHECK(dw_vec_graph_load(eng, 32, 0, 0, 0, 0, h_adj, 256 * 32,
      nullptr, 0, nullptr, 0, nullptr, 0, nullptr, 0, nullptr, 0) == DW_OK);
  GZ_CHECK(cuptiActivityFlushAll(CUPTI_ACTIVITY_FLAG_FLUSH_FORCED) == CUPTI_SUCCESS);
  GZ_CHECK(g_cupti_parse_errs.load() == 0 && g_cupti_buf_errs.load() == 0);

  /* ARM GATE Z: cold first execution + steady-state replays across ALL operator families + failure paths! */
  g_cupti_alloc_cbs.store(0);
  g_cupti_mem2_recs.store(0);
  g_cupti_armed.store(1);
  arm(1);

  DwFilterSpec fs{}; fs.abi_version = DW_GPU_ABI_VERSION; fs.struct_size = sizeof(fs);
  fs.n_preds = 1; fs.out_idx_col = 1; fs.col_ids[0] = 0; fs.op_codes[0] = DW_PRED_LT;
  fs.n_rows = 8192; fs.out_cap = 8192; fs.u_lo[0] = 512;
  DwSortSpec ss{}; ss.abi_version = DW_GPU_ABI_VERSION; ss.struct_size = sizeof(ss);
  ss.in_key_col = 0; ss.out_key_col = 2; ss.n_rows = 8192;
  DwJoinBuildSpec jbs{}; jbs.abi_version = DW_GPU_ABI_VERSION; jbs.struct_size = sizeof(jbs);
  jbs.table_slot = 0; jbs.build_key_col = 0; jbs.n_build = 1024;
  DwJoinProbeSpec jps{}; jps.abi_version = DW_GPU_ABI_VERSION; jps.struct_size = sizeof(jps);
  jps.table_slot = 0; jps.probe_key_col = 0; jps.out_probe_row_col = 3; jps.out_build_row_col = 4;
  jps.join_mode = DW_JOIN_INNER; jps.n_probe = 1024; jps.out_cap = 8192;
  DwAggSpec as{}; as.abi_version = DW_GPU_ABI_VERSION; as.struct_size = sizeof(as);
  as.key_col = 0; as.out_key_col = 5; as.n_aggs = 1; as.out_val_cols[0] = 6;
  as.agg_ops[0] = DW_AGG_COUNT_STAR; as.n_rows = 8192; as.out_cap = 1024;
  DwQuerySpec qs{}; qs.abi_version = DW_GPU_ABI_VERSION; qs.struct_size = sizeof(qs);
  qs.query_id = DW_QUERY_TPCH_Q6; qs.in_cols[0] = 7; qs.in_cols[1] = 8;
  qs.in_cols[2] = 9; qs.in_cols[3] = 10; qs.out_cols[0] = 11; qs.n_rows = 8192; qs.out_cap = 1;
  DwVecExactSpec es{}; es.abi_version = DW_GPU_ABI_VERSION; es.struct_size = sizeof(es);
  es.n = 256; es.q = 8; es.dim = 64; es.k = 10; es.metric = DW_METRIC_L2;
  DwIvfPqSearchSpec is{}; is.abi_version = DW_GPU_ABI_VERSION; is.struct_size = sizeof(is);
  is.n = 256; is.q = 8; is.dim = 64; is.k = 4; is.r = 4; is.nprobe = 4; is.metric = DW_METRIC_L2;
  DwGraphSearchSpec gs{}; gs.abi_version = DW_GPU_ABI_VERSION; gs.struct_size = sizeof(gs);
  gs.n = 256; gs.q = 8; gs.dim = 64; gs.k = 10; gs.itopk = 32; gs.search_width = 2;
  gs.max_steps = 8; gs.metric = DW_METRIC_L2;

  uint64_t cnt = 0;
  for (int rep = 0; rep < 10; ++rep) {
    GZ_CHECK(dw_op_filter_scan(eng, &fs, &cnt, nullptr) == DW_OK);
    GZ_CHECK(dw_op_radix_sort(eng, &ss, nullptr) == DW_OK);
    GZ_CHECK(dw_op_hash_join_build(eng, &jbs, nullptr) == DW_OK);
    GZ_CHECK(dw_op_hash_join_probe(eng, &jps, &cnt, nullptr) == DW_OK);
    GZ_CHECK(dw_op_hash_groupby(eng, &as, &cnt, nullptr) == DW_OK);
    GZ_CHECK(dw_op_tpch_query(eng, &qs, &cnt, nullptr) == DW_OK);
    GZ_CHECK(dw_vec_exact_search(eng, &es, nullptr) == DW_OK);
    GZ_CHECK(dw_vec_ivfpq_search(eng, &is, nullptr) == DW_OK);
    GZ_CHECK(dw_vec_graph_search(eng, &gs, nullptr) == DW_OK);
  }
  /* Failure path while armed: out_cap=1 filter rejection MUST allocate 0 bytes! */
  DwFilterSpec bad_fs = fs; bad_fs.out_cap = 1;
  GZ_CHECK(dw_op_filter_scan(eng, &bad_fs, &cnt, nullptr) == DW_ERR_OUT_CAPACITY);
  arm(0); /* Disarm L1 host hook BEFORE CUPTI's own flush allocates internal bookkeeping */
  GZ_CHECK(cuptiActivityFlushAll(CUPTI_ACTIVITY_FLAG_FLUSH_FORCED) == CUPTI_SUCCESS);
  size_t run_drop = 0;
  GZ_CHECK(cuptiActivityGetNumDroppedRecords(nullptr, 0, &run_drop) == CUPTI_SUCCESS);
  GZ_CHECK(run_drop == 0);
  g_cupti_armed.store(0);

  uint64_t h_al = host_cnt(), c_al = cuda_cnt();
  uint64_t cup_cb = g_cupti_alloc_cbs.load(), cup_m2 = g_cupti_mem2_recs.load();
  std::printf("GATE_Z: host_allocs=%llu cuda_allocs=%llu cupti_cbs=%llu cupti_mem2=%llu\n",
              (unsigned long long)h_al, (unsigned long long)c_al,
              (unsigned long long)cup_cb, (unsigned long long)cup_m2);
  GZ_CHECK(h_al == 0);
  GZ_CHECK(c_al == 0);
  GZ_CHECK(cup_cb == 0);
  GZ_CHECK(cup_m2 == 0);
  GZ_CHECK(g_cupti_parse_errs.load() == 0);
  GZ_CHECK(g_cupti_buf_errs.load() == 0);

  dw_engine_destroy(eng);
  cuptiUnsubscribe(sub);
  std::printf("GATE_Z_ZERO_ALLOC_CERTIFIED_PASS\n");
  return 0;
}
