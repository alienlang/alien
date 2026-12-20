#include "bench_dw_common.cuh"
#include "dw_vec_exact.cuh"
#include "dw_vec_fast.cuh"
#include <faiss/gpu/GpuIndexFlat.h>
#include <faiss/gpu/StandardGpuResources.h>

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

  /* V1 FP32 Q = 1 vs FAISS-GPU GpuIndexFlatL2 (exact ID + finite score parity, B=20 balanced, M=30, BCa CI) */
  {
    faiss::gpu::GpuIndexFlatConfig fc; fc.device = 0; fc.useFloat16 = false;
    faiss::gpu::GpuIndexFlatL2 fidx(&res, D, fc); fidx.add(N, hb.data());
    float *d_q = nullptr, *d_b = nullptr, *d_fd = nullptr, *d_ad = nullptr;
    faiss::idx_t *d_fi = nullptr; uint32_t *d_ai = nullptr; DwCand *d_part = nullptr;
    BCHECK(cudaMalloc(&d_q, D * 4u)); BCHECK(cudaMalloc(&d_b, (size_t)N * D * 4u));
    BCHECK(cudaMalloc(&d_fd, K * 4u)); BCHECK(cudaMalloc(&d_fi, K * sizeof(faiss::idx_t)));
    BCHECK(cudaMalloc(&d_ad, K * 4u)); BCHECK(cudaMalloc(&d_ai, K * 4u));
    BCHECK(cudaMalloc(&d_part, 512u * K * sizeof(DwCand)));
    BCHECK(cudaMemcpy(d_q, hq1024.data(), D * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_b, hb.data(), (size_t)N * D * 4u, cudaMemcpyHostToDevice));
    dw_vec_exact_gemv_fp32_fast_kernel<<<dim3(1, 512), 256, 0, st>>>(d_q, d_b, N, 1, D, K, 512, d_part);
    dw_vec_merge_partials_kernel<<<1, 256, 0, st>>>(d_part, 1, 512, K, K, DW_METRIC_L2, nullptr, d_ad, d_ai, 0);
    fidx.search(1, d_q, K, d_fd, d_fi);
    BCHECK(cudaStreamSynchronize(st));
    uint32_t ha[10]; faiss::idx_t hf[10]; float had[10], hfd[10];
    BCHECK(cudaMemcpy(ha, d_ai, K * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hf, d_fi, K * sizeof(faiss::idx_t), cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(had, d_ad, K * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hfd, d_fd, K * 4u, cudaMemcpyDeviceToHost));
    for (uint32_t i = 0; i < K; ++i) {
      float rel = std::fabs(had[i] - hfd[i]) / std::fmax(1.0f, std::fabs(hfd[i]));
      if ((faiss::idx_t)ha[i] != hf[i] || !std::isfinite(had[i]) || !std::isfinite(hfd[i]) || rel > 1e-4f) {
        std::fprintf(stderr, "FAISS FP32 parity fail at %u: id %u vs %lld, score %.6f vs %.6f\n",
                     i, ha[i], (long long)hf[i], had[i], hfd[i]);
        std::exit(1);
      }
    }
    dw_run_abba_balanced("FAISS_ABBA", "V1_Exact_FP32_1Mx128_Q1", "FAISS_FlatL2_FP32", 20, 30, 777u, fl, st,
      [&]() {
        dw_vec_exact_gemv_fp32_fast_kernel<<<dim3(1, 512), 256, 0, st>>>(d_q, d_b, N, 1, D, K, 512, d_part);
        dw_vec_merge_partials_kernel<<<1, 256, 0, st>>>(d_part, 1, 512, K, K, DW_METRIC_L2, nullptr, d_ad, d_ai, 0);
      },
      [&]() { fidx.search(1, d_q, K, d_fd, d_fi); });
    cudaFree(d_q); cudaFree(d_b); cudaFree(d_fd); cudaFree(d_fi); cudaFree(d_ad); cudaFree(d_ai); cudaFree(d_part);
  }

  /* V1 FP16 Q = 1024 vs FAISS-GPU GpuIndexFlatL2 (matched FP16 operands, recall-qualified, B=20 balanced, M=30, BCa CI) */
  {
    const uint32_t Q = 1024u, SPLIT = 32u;
    std::vector<__half> hb16((size_t)N * D), hq16((size_t)Q * D);
    std::vector<float> hb16_f32((size_t)N * D), hq16_f32((size_t)Q * D);
    std::vector<float> bn2(N, 0.0f), qn2(Q, 0.0f);
    for (size_t i = 0; i < (size_t)N * D; ++i) {
      __half h = __float2half(hb[i]); hb16[i] = h; float rf = __half2float(h); hb16_f32[i] = rf; bn2[i / D] += rf * rf;
    }
    for (size_t i = 0; i < (size_t)Q * D; ++i) {
      __half h = __float2half(hq1024[i]); hq16[i] = h; float rf = __half2float(h); hq16_f32[i] = rf; qn2[i / D] += rf * rf;
    }
    faiss::gpu::GpuIndexFlatConfig fc; fc.device = 0; fc.useFloat16 = true;
    faiss::gpu::GpuIndexFlatL2 fidx(&res, D, fc); fidx.add(N, hb16_f32.data());
    __half *d_q16 = nullptr, *d_b16 = nullptr;
    float *d_qn2 = nullptr, *d_bn2 = nullptr, *d_qf32 = nullptr, *d_fd = nullptr, *d_ad = nullptr;
    faiss::idx_t *d_fi = nullptr; uint32_t *d_ai = nullptr; DwCand *d_part = nullptr;
    BCHECK(cudaMalloc(&d_q16, (size_t)Q * D * 2u)); BCHECK(cudaMalloc(&d_b16, (size_t)N * D * 2u));
    BCHECK(cudaMalloc(&d_qn2, Q * 4u)); BCHECK(cudaMalloc(&d_bn2, N * 4u));
    BCHECK(cudaMalloc(&d_qf32, (size_t)Q * D * 4u));
    BCHECK(cudaMalloc(&d_fd, (size_t)Q * K * 4u)); BCHECK(cudaMalloc(&d_fi, (size_t)Q * K * sizeof(faiss::idx_t)));
    BCHECK(cudaMalloc(&d_ad, (size_t)Q * K * 4u)); BCHECK(cudaMalloc(&d_ai, (size_t)Q * K * 4u));
    BCHECK(cudaMalloc(&d_part, (size_t)Q * SPLIT * K * sizeof(DwCand)));
    BCHECK(cudaMemcpy(d_q16, hq16.data(), (size_t)Q * D * 2u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_b16, hb16.data(), (size_t)N * D * 2u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_qn2, qn2.data(), Q * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_bn2, bn2.data(), N * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_qf32, hq16_f32.data(), (size_t)Q * D * 4u, cudaMemcpyHostToDevice));
    const uint32_t DYN_SMEM = 65536u + 34816u + 20480u;
    BCHECK(cudaFuncSetAttribute(dw_vec_exact_wmma_fp16_fast_kernel,
                                cudaFuncAttributeMaxDynamicSharedMemorySize, DYN_SMEM));
    dim3 gr((Q + 127u) / 128u, SPLIT);
    dw_vec_exact_wmma_fp16_fast_kernel<<<gr, 256, DYN_SMEM, st>>>(d_q16, d_qn2, d_b16, d_bn2, N, Q, D, K, SPLIT, d_part);
    dw_vec_merge_partials_kernel<<<Q, 256, 0, st>>>(d_part, Q, SPLIT, K, K, DW_METRIC_L2, nullptr, d_ad, d_ai, 0);
    fidx.search(Q, d_qf32, K, d_fd, d_fi);
    BCHECK(cudaStreamSynchronize(st));
    std::vector<uint32_t> ha(Q * K); std::vector<faiss::idx_t> hf(Q * K);
    std::vector<float> had(Q * K), hfd(Q * K);
    BCHECK(cudaMemcpy(ha.data(), d_ai, Q * K * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hf.data(), d_fi, Q * K * sizeof(faiss::idx_t), cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(had.data(), d_ad, Q * K * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hfd.data(), d_fd, Q * K * 4u, cudaMemcpyDeviceToHost));
    uint64_t hits = 0;
    for (uint32_t q = 0; q < Q; ++q) {
      for (uint32_t i = 0; i < K; ++i) {
        uint32_t aid = ha[q * K + i];
        float ad = had[q * K + i];
        if (aid >= N || !std::isfinite(ad) || !std::isfinite(hfd[q * K + i])) {
          std::fprintf(stderr, "FAISS FP16 invalid ID/score at q=%u i=%u\n", q, i); std::exit(1);
        }
        for (uint32_t p = 0; p < i; ++p) {
          if (ha[q * K + p] == aid) {
            std::fprintf(stderr, "FAISS FP16 duplicate ID %u at q=%u\n", aid, q); std::exit(1);
          }
        }
        for (uint32_t j = 0; j < K; ++j) {
          if ((faiss::idx_t)aid == hf[q * K + j]) {
            float rel = std::fabs(ad - hfd[q * K + j]) / std::fmax(1.0f, std::fabs(hfd[q * K + j]));
            if (rel > 2e-2f) {
              std::fprintf(stderr, "FAISS FP16 score mismatch at q=%u id=%u: %.6f vs %.6f\n",
                           q, aid, ad, hfd[q * K + j]);
              std::exit(1);
            }
            hits++; break;
          }
        }
      }
    }
    double rec = (double)hits / (double)(Q * K);
    std::printf("FAISS_FP16_PARITY: Recall@10 = %.5f (matched FP16 operands)\n", rec);
    if (rec < 0.999) { std::fprintf(stderr, "FAISS FP16 recall too low: %.5f\n", rec); std::exit(1); }
    dw_run_abba_balanced("FAISS_ABBA", "V1_Exact_FP16_1Mx128_Q1024", "FAISS_FlatL2_FP16", 20, 30, 778u, fl, st,
      [&]() {
        dw_vec_exact_wmma_fp16_fast_kernel<<<gr, 256, DYN_SMEM, st>>>(d_q16, d_qn2, d_b16, d_bn2, N, Q, D, K, SPLIT, d_part);
        dw_vec_merge_partials_kernel<<<Q, 256, 0, st>>>(d_part, Q, SPLIT, K, K, DW_METRIC_L2, nullptr, d_ad, d_ai, 0);
      },
      [&]() { fidx.search(Q, d_qf32, K, d_fd, d_fi); });
    cudaFree(d_q16); cudaFree(d_b16); cudaFree(d_qn2); cudaFree(d_bn2);
    cudaFree(d_qf32); cudaFree(d_fd); cudaFree(d_fi); cudaFree(d_ad); cudaFree(d_ai); cudaFree(d_part);
  }
  cudaStreamDestroy(st);
  std::printf("FAISS_RIVAL_BENCH_COMPLETE\n");
  return 0;
}
