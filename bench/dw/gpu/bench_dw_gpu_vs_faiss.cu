#include "bench_dw_common.cuh"
#include "alien_dw_gpu_cuda.h"
#include <cuda_fp16.h>
#include <faiss/gpu/GpuIndexFlat.h>
#include <faiss/gpu/StandardGpuResources.h>

#define DWCHK(call) do { int _rc = (call); if (_rc != DW_OK) { \
  std::fprintf(stderr, "DW ERR %d at %s:%d\n", _rc, __FILE__, __LINE__); std::exit(1); } } while (0)

static DwOpMetrics init_met() { DwOpMetrics m{}; m.abi_version = 1; m.struct_size = sizeof(m); return m; }

int main() {
  cudaDeviceProp prop; BCHECK(cudaGetDeviceProperties(&prop, 0));
  std::printf("FAISS_RIVAL_GPU: %s (sm_%d%d, Mem=%zu MiB)\n",
              prop.name, prop.major, prop.minor, prop.totalGlobalMem / (1024 * 1024));
  cudaStream_t st; BCHECK(cudaStreamCreate(&st));
  DwFlushBuf fl;

  const uint32_t N = 1000000u, D = 128u, K = 10u;
  std::vector<float> hb((size_t)N * D), hq1024((size_t)1024u * D);
  std::mt19937 rng(42u); std::uniform_real_distribution<float> dist(-1.0f, 1.0f);
  for (auto &x : hb) x = dist(rng);
  for (auto &x : hq1024) x = dist(rng);

  faiss::gpu::StandardGpuResources res; res.setDefaultStream(0, st);

  /* V1 FP32 Q = 1 via Pure-Alien C-ABI vs FAISS-GPU GpuIndexFlatL2 */
  {
    DwConfig cfg{}; cfg.abi_version = 1; cfg.struct_size = sizeof(cfg);
    cfg.max_col_slots = 1; cfg.max_rows_per_slot = 64; cfg.max_col_elem_bytes = 8;
    cfg.max_hash_tables = 1; cfg.max_hash_partitions = 16; cfg.max_hash_key_bytes = 4;
    cfg.max_groups = 16; cfg.max_build_rows[0] = 64; cfg.staging_bytes = 4096;
    cfg.vec_dtype = DW_TYPE_F32; cfg.max_vec_n = N; cfg.max_vec_d = D; cfg.max_queries = 1; cfg.max_k = K; cfg.max_r = K;
    DwEngine *eng = nullptr; DWCHK(dw_engine_create(&cfg, &eng));
    DWCHK(dw_vec_upload_base(eng, hb.data(), (uint64_t)N * D * 4u, N, D, D, DW_TYPE_F32, nullptr, 0));
    DWCHK(dw_vec_upload_queries(eng, hq1024.data(), (uint64_t)D * 4u, 1, D, D, DW_TYPE_F32, nullptr, 0));
    DwVecExactSpec es{}; es.abi_version = 1; es.struct_size = sizeof(es);
    es.n = N; es.q = 1; es.dim = D; es.k = K; es.metric = DW_METRIC_L2;
    faiss::gpu::GpuIndexFlatConfig fc; fc.device = 0; fc.useFloat16 = false;
    faiss::gpu::GpuIndexFlatL2 fidx(&res, D, fc); fidx.add(N, hb.data());
    float *d_q = nullptr, *d_fd = nullptr; faiss::idx_t *d_fi = nullptr;
    BCHECK(cudaMalloc(&d_q, D * 4u)); BCHECK(cudaMalloc(&d_fd, K * 4u)); BCHECK(cudaMalloc(&d_fi, K * sizeof(faiss::idx_t)));
    BCHECK(cudaMemcpy(d_q, hq1024.data(), D * 4u, cudaMemcpyHostToDevice));
    DWCHK(dw_vec_exact_search(eng, &es, nullptr));
    fidx.search(1, d_q, K, d_fd, d_fi); BCHECK(cudaStreamSynchronize(st));
    uint32_t ha[10]; faiss::idx_t hf[10]; float had[10], hfd[10];
    DWCHK(dw_vec_download_results(eng, had, K, ha, K, nullptr, nullptr));
    BCHECK(cudaMemcpy(hf, d_fi, K * sizeof(faiss::idx_t), cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hfd, d_fd, K * 4u, cudaMemcpyDeviceToHost));
    for (uint32_t i = 0; i < K; ++i) {
      float rel = std::fabs(had[i] - hfd[i]) / std::fmax(1.0f, std::fabs(hfd[i]));
      if ((faiss::idx_t)ha[i] != hf[i] || !std::isfinite(had[i]) || !std::isfinite(hfd[i]) || !(rel <= 1e-4f)) {
        std::fprintf(stderr, "FAISS FP32 parity fail at %u\n", i); std::exit(1);
      }
    }
    dw_run_abba_timed("FAISS_ABBA", "V1_Exact_FP32_1Mx128_Q1", "FAISS_FlatL2_FP32", 20, 30, 777u, fl, st,
      [&]() -> float { DwOpMetrics m = init_met(); DWCHK(dw_vec_exact_search(eng, &es, &m)); return (float)m.gpu_event_ms; },
      [&]() { fidx.search(1, d_q, K, d_fd, d_fi); });
    dw_engine_destroy(eng); cudaFree(d_q); cudaFree(d_fd); cudaFree(d_fi);
  }

  /* V1 FP16 Q = 1024 via Pure-Alien C-ABI vs FAISS-GPU GpuIndexFlatL2 */
  {
    const uint32_t Q = 1024u;
    std::vector<__half> hb16((size_t)N * D), hq16((size_t)Q * D);
    std::vector<float> hb16_f32((size_t)N * D), hq16_f32((size_t)Q * D);
    for (size_t i = 0; i < (size_t)N * D; ++i) { hb16[i] = __float2half(hb[i]); hb16_f32[i] = __half2float(hb16[i]); }
    for (size_t i = 0; i < (size_t)Q * D; ++i) { hq16[i] = __float2half(hq1024[i]); hq16_f32[i] = __half2float(hq16[i]); }
    DwConfig cfg{}; cfg.abi_version = 1; cfg.struct_size = sizeof(cfg);
    cfg.max_col_slots = 1; cfg.max_rows_per_slot = 64; cfg.max_col_elem_bytes = 8;
    cfg.max_hash_tables = 1; cfg.max_hash_partitions = 16; cfg.max_hash_key_bytes = 4;
    cfg.max_groups = 16; cfg.max_build_rows[0] = 64; cfg.staging_bytes = 4096;
    cfg.vec_dtype = DW_TYPE_F16; cfg.max_vec_n = N; cfg.max_vec_d = D; cfg.max_queries = Q; cfg.max_k = K; cfg.max_r = K;
    DwEngine *eng = nullptr; DWCHK(dw_engine_create(&cfg, &eng));
    DWCHK(dw_vec_upload_base(eng, hb16.data(), (uint64_t)N * D * 2u, N, D, D, DW_TYPE_F16, nullptr, 0));
    DWCHK(dw_vec_upload_queries(eng, hq16.data(), (uint64_t)Q * D * 2u, Q, D, D, DW_TYPE_F16, nullptr, 0));
    DwVecExactSpec es{}; es.abi_version = 1; es.struct_size = sizeof(es);
    es.n = N; es.q = Q; es.dim = D; es.k = K; es.metric = DW_METRIC_L2;
    faiss::gpu::GpuIndexFlatConfig fc; fc.device = 0; fc.useFloat16 = true;
    faiss::gpu::GpuIndexFlatL2 fidx(&res, D, fc); fidx.add(N, hb16_f32.data());
    float *d_qf32 = nullptr, *d_fd = nullptr; faiss::idx_t *d_fi = nullptr;
    BCHECK(cudaMalloc(&d_qf32, (size_t)Q * D * 4u)); BCHECK(cudaMalloc(&d_fd, (size_t)Q * K * 4u));
    BCHECK(cudaMalloc(&d_fi, (size_t)Q * K * sizeof(faiss::idx_t)));
    BCHECK(cudaMemcpy(d_qf32, hq16_f32.data(), (size_t)Q * D * 4u, cudaMemcpyHostToDevice));
    DWCHK(dw_vec_exact_search(eng, &es, nullptr));
    fidx.search(Q, d_qf32, K, d_fd, d_fi); BCHECK(cudaStreamSynchronize(st));
    std::vector<uint32_t> ha(Q * K); std::vector<float> had(Q * K), hfd(Q * K);
    std::vector<faiss::idx_t> hf(Q * K);
    DWCHK(dw_vec_download_results(eng, had.data(), Q * K, ha.data(), Q * K, nullptr, nullptr));
    BCHECK(cudaMemcpy(hf.data(), d_fi, Q * K * sizeof(faiss::idx_t), cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hfd.data(), d_fd, Q * K * 4u, cudaMemcpyDeviceToHost));
    uint64_t hits = 0;
    for (uint32_t q = 0; q < Q; ++q) {
      for (uint32_t i = 0; i < K; ++i) {
        uint32_t aid = ha[q * K + i]; float ad = had[q * K + i];
        if (aid >= N || !std::isfinite(ad) || !std::isfinite(hfd[q * K + i])) {
          std::fprintf(stderr, "FAISS FP16 invalid ID/score at q=%u i=%u\n", q, i); std::exit(1);
        }
        for (uint32_t p = 0; p < i; ++p)
          if (ha[q * K + p] == aid) { std::fprintf(stderr, "FAISS FP16 dup ID %u at q=%u\n", aid, q); std::exit(1); }
        for (uint32_t j = 0; j < K; ++j)
          if ((faiss::idx_t)aid == hf[q * K + j]) {
            float rel = std::fabs(ad - hfd[q * K + j]) / std::fmax(1.0f, std::fabs(hfd[q * K + j]));
            if (rel > 2e-2f) { std::fprintf(stderr, "FAISS FP16 score mismatch q=%u id=%u\n", q, aid); std::exit(1); }
            hits++; break;
          }
      }
    }
    double rec = (double)hits / (double)(Q * K);
    if (rec < 0.999) { std::fprintf(stderr, "FAISS FP16 recall too low: %.5f\n", rec); std::exit(1); }
    dw_run_abba_timed("FAISS_ABBA", "V1_Exact_FP16_1Mx128_Q1024", "FAISS_FlatL2_FP16", 20, 30, 778u, fl, st,
      [&]() -> float { DwOpMetrics m = init_met(); DWCHK(dw_vec_exact_search(eng, &es, &m)); return (float)m.gpu_event_ms; },
      [&]() { fidx.search(Q, d_qf32, K, d_fd, d_fi); });
    dw_engine_destroy(eng); cudaFree(d_qf32); cudaFree(d_fd); cudaFree(d_fi);
  }
  cudaStreamDestroy(st);
  std::printf("FAISS_RIVAL_BENCH_COMPLETE\n");
  return 0;
}
