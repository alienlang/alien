#include "bench_dw_common.cuh"
#include "dw_hash_agg.cuh"
#include "dw_rel_fast.cuh"
#include "dw_tpch_fused.cuh"
#include "dw_vec_exact.cuh"
#include "dw_vec_fast.cuh"
#include "dw_radix_sort.cuh"
#include <cub/cub.cuh>
#include <thrust/iterator/counting_iterator.h>
#include <thrust/iterator/transform_iterator.h>

struct PredBetween {
  int32_t lo, hi;
  __device__ bool operator()(int32_t x) const { return x >= lo && x <= hi; }
};

int main() {
  cudaDeviceProp prop;
  BCHECK(cudaGetDeviceProperties(&prop, 0));
  std::printf("GATE_B_GPU: %s (sm_%d%d, SMs=%d, L2=%d MiB, Mem=%zu MiB)\n",
              prop.name, prop.major, prop.minor, prop.multiProcessorCount,
              prop.l2CacheSize / (1024 * 1024), prop.totalGlobalMem / (1024 * 1024));
  cudaStream_t st;
  BCHECK(cudaStreamCreate(&st));
  DwFlushBuf fl;
  const int B = 20, ITERS = 30;

  /* === R1: Filter/Scan 100M int32 rows (50% selectivity) vs CUB DeviceSelect::If === */
  {
    const uint64_t N = 100000000ULL;
    int32_t *d_in = nullptr;
    uint32_t *d_out = nullptr, *d_cub_out = nullptr, *d_num = nullptr, *d_ctr = nullptr;
    uint64_t *d_desc = nullptr;
    BCHECK(cudaMalloc(&d_in, N * 4u));
    BCHECK(cudaMalloc(&d_out, N * 4u));
    BCHECK(cudaMalloc(&d_cub_out, N * 4u));
    BCHECK(cudaMalloc(&d_num, 8u));
    uint32_t ntiles = (uint32_t)((N + 4095u) / 4096u);
    BCHECK(cudaMalloc(&d_ctr, 4u));
    BCHECK(cudaMalloc(&d_desc, (ntiles + 1u) * 8u));
    std::vector<int32_t> h_in(N);
    for (uint64_t i = 0; i < N; ++i) h_in[i] = (int32_t)((i * 2654435761u) % 100u);
    BCHECK(cudaMemcpy(d_in, h_in.data(), N * 4u, cudaMemcpyHostToDevice));
    size_t cub_tmp_sz = 0;
    thrust::counting_iterator<uint32_t> idx_it(0u);
    PredBetween pred{0, 49};
    auto flag_it = thrust::make_transform_iterator(d_in, pred);
    cub::DeviceSelect::Flagged(nullptr, cub_tmp_sz, idx_it, flag_it, d_cub_out, d_num, N, st);
    void *d_cub_tmp = nullptr;
    BCHECK(cudaMalloc(&d_cub_tmp, cub_tmp_sz));
    auto run_r1_a = [&]() {
      dw_filter_reset_kernel<<<(ntiles + 256u) / 256u, 256, 0, st>>>(d_ctr, d_desc, ntiles);
      dw_filter_fast_i32_lookback_kernel<<<ntiles, 256, 0, st>>>(
          d_in, N, 0, 49, ntiles, d_ctr, d_desc, d_out);
    };
    auto run_r1_b = [&]() {
      cub::DeviceSelect::Flagged(d_cub_tmp, cub_tmp_sz, idx_it, flag_it, d_cub_out, d_num, N, st);
    };
    /* Pre-timing exact count AND element-by-element output parity check! */
    run_r1_a(); run_r1_b(); BCHECK(cudaStreamSynchronize(st));
    uint64_t a_word = 0; uint32_t c_cnt = 0;
    BCHECK(cudaMemcpy(&a_word, &d_desc[ntiles - 1], 8u, cudaMemcpyDeviceToHost));
    uint64_t a_cnt = a_word & 0x3FFFFFFFFFFFFFFFULL;
    BCHECK(cudaMemcpy(&c_cnt, d_num, 4u, cudaMemcpyDeviceToHost));
    if (a_cnt != (uint64_t)c_cnt) { std::fprintf(stderr, "R1 MISMATCH %llu vs %u\n", (unsigned long long)a_cnt, c_cnt); std::exit(1); }
    std::vector<uint32_t> ha_idx(a_cnt), hc_idx(c_cnt);
    BCHECK(cudaMemcpy(ha_idx.data(), d_out, a_cnt * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hc_idx.data(), d_cub_out, c_cnt * 4u, cudaMemcpyDeviceToHost));
    for (uint64_t i = 0; i < a_cnt; ++i) {
      if (ha_idx[i] != hc_idx[i]) { std::fprintf(stderr, "R1 ELEM MISMATCH at %llu\n", (unsigned long long)i); std::exit(1); }
    }
    dw_run_abba_balanced("BENCH_ROW ", "R1_Filter_100M_50pct", "CUB_DeviceSelect", B, ITERS, 20260401u, fl, st, run_r1_a, run_r1_b);
    cudaFree(d_in); cudaFree(d_out); cudaFree(d_cub_out); cudaFree(d_num);
    cudaFree(d_ctr); cudaFree(d_desc); cudaFree(d_cub_tmp);
  }

  /* === R4: Hash Group-By 100M rows x 16 groups vs CUB Sort+ReduceByKey === */
  {
    const uint64_t N = 100000000ULL;
    const uint32_t G = 16u;
    uint32_t *d_k = nullptr, *d_ks = nullptr, *d_uk = nullptr, *d_nr = nullptr;
    double *d_v = nullptr, *d_vs = nullptr, *d_oa = nullptr, *d_oc = nullptr, *d_cs = nullptr;
    uint64_t *d_cc = nullptr, *d_ocnt = nullptr;
    BCHECK(cudaMalloc(&d_k, N * 4u)); BCHECK(cudaMalloc(&d_ks, N * 4u));
    BCHECK(cudaMalloc(&d_v, N * 8u)); BCHECK(cudaMalloc(&d_vs, N * 8u));
    BCHECK(cudaMalloc(&d_uk, G * 4u)); BCHECK(cudaMalloc(&d_nr, 4u));
    BCHECK(cudaMalloc(&d_oa, G * 8u)); BCHECK(cudaMalloc(&d_oc, G * 8u));
    BCHECK(cudaMalloc(&d_cs, 512u * G * 8u)); BCHECK(cudaMalloc(&d_cc, 512u * G * 8u));
    BCHECK(cudaMalloc(&d_ocnt, G * 8u));
    std::vector<uint32_t> hk(N); std::vector<double> hv(N);
    for (uint64_t i = 0; i < N; ++i) { hk[i] = (uint32_t)((i * 2654435761u) & 15u); hv[i] = 1.0; }
    BCHECK(cudaMemcpy(d_k, hk.data(), N * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_v, hv.data(), N * 8u, cudaMemcpyHostToDevice));
    size_t s_tmp = 0, r_tmp = 0;
    cub::DeviceRadixSort::SortPairs(nullptr, s_tmp, d_k, d_ks, d_v, d_vs, N, 0, 32, st);
    cub::DeviceReduce::ReduceByKey(nullptr, r_tmp, d_ks, d_uk, d_vs, d_oc, d_nr, cuda::std::plus<double>{}, N, st);
    size_t tmp_sz = std::max(s_tmp, r_tmp);
    void *d_tmp = nullptr;
    BCHECK(cudaMalloc(&d_tmp, tmp_sz));
    uint32_t grid_g = std::min((uint32_t)(prop.multiProcessorCount * 2), 512u);
    /* Verify exact per-group sum parity before timing */
    dw_agg_tier1_16g_f64_fast_kernel<<<grid_g, 256, 0, st>>>(d_k, d_v, N, d_cs, d_cc);
    dw_agg_tier1_finalize_kernel<<<1, G, 0, st>>>(d_cs, d_cc, grid_g, G, d_oa, d_ocnt);
    cub::DeviceRadixSort::SortPairs(d_tmp, s_tmp, d_k, d_ks, d_v, d_vs, N, 0, 32, st);
    cub::DeviceReduce::ReduceByKey(d_tmp, r_tmp, d_ks, d_uk, d_vs, d_oc, d_nr, cuda::std::plus<double>{}, N, st);
    BCHECK(cudaStreamSynchronize(st));
    double ha[16], hc[16];
    BCHECK(cudaMemcpy(ha, d_oa, 16 * 8, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hc, d_oc, 16 * 8, cudaMemcpyDeviceToHost));
    for (int g = 0; g < 16; ++g) {
      if (std::fabs(ha[g] - hc[g]) > 1e-6) { std::fprintf(stderr, "R4 parity fail g=%d\n", g); std::exit(1); }
    }

    dw_run_abba_balanced("BENCH_ROW ", "R4_GroupBy_100M_16g", "CUB_Sort+ReduceKey", B, ITERS, 20260402u, fl, st,
      [&]() {
        dw_agg_tier1_16g_f64_fast_kernel<<<grid_g, 256, 0, st>>>(d_k, d_v, N, d_cs, d_cc);
        dw_agg_tier1_finalize_kernel<<<1, G, 0, st>>>(d_cs, d_cc, grid_g, G, d_oa, d_ocnt);
      },
      [&]() {
        cub::DeviceRadixSort::SortPairs(d_tmp, s_tmp, d_k, d_ks, d_v, d_vs, N, 0, 32, st);
        cub::DeviceReduce::ReduceByKey(d_tmp, r_tmp, d_ks, d_uk, d_vs, d_oc, d_nr, cuda::std::plus<double>{}, N, st);
      });
    cudaFree(d_k); cudaFree(d_ks); cudaFree(d_v); cudaFree(d_vs);
    cudaFree(d_uk); cudaFree(d_nr); cudaFree(d_oa); cudaFree(d_oc);
    cudaFree(d_cs); cudaFree(d_cc); cudaFree(d_ocnt); cudaFree(d_tmp);
  }

  /* === R5: TPC-H Q6 60M rows vs CUB TransformReduce (matched ~14.6% selectivity!) === */
  {
    const uint64_t N = 60000000ULL;
    int32_t *d_sd = nullptr; double *d_disc = nullptr, *d_qty = nullptr, *d_ext = nullptr;
    double *d_part = nullptr, *d_out_a = nullptr, *d_out_c = nullptr;
    BCHECK(cudaMalloc(&d_sd, N * 4u)); BCHECK(cudaMalloc(&d_disc, N * 8u));
    BCHECK(cudaMalloc(&d_qty, N * 8u)); BCHECK(cudaMalloc(&d_ext, N * 8u));
    BCHECK(cudaMalloc(&d_part, 512u * 8u)); BCHECK(cudaMalloc(&d_out_a, 8u)); BCHECK(cudaMalloc(&d_out_c, 8u));
    std::vector<int32_t> hsd(N); std::vector<double> hdisc(N), hqty(N), hext(N);
    for (uint64_t i = 0; i < N; ++i) {
      hsd[i] = 8000 + (int32_t)(i % 2500u); /* ~14.6% in [8766, 9131) */
      hdisc[i] = 0.06; hqty[i] = 10.0; hext[i] = 100.0;
    }
    BCHECK(cudaMemcpy(d_sd, hsd.data(), N * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_disc, hdisc.data(), N * 8u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_qty, hqty.data(), N * 8u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_ext, hext.data(), N * 8u, cudaMemcpyHostToDevice));
    uint32_t grid_q = std::min((uint32_t)(prop.multiProcessorCount * 2), 512u);
    thrust::counting_iterator<uint64_t> q6_it(0u);
    auto q6_op = [d_sd, d_disc, d_qty, d_ext] __device__ (uint64_t r) -> double {
      int32_t s = d_sd[r];
      if (s < 8766 || s >= 9131) return 0.0;
      double d = d_disc[r];
      if (d < 0.05 || d > 0.07) return 0.0;
      if (d_qty[r] >= 24.0) return 0.0;
      return __dmul_rn(d_ext[r], d);
    };
    auto tr_it = thrust::make_transform_iterator(q6_it, q6_op);
    size_t tmp_sz = 0;
    cub::DeviceReduce::Sum(nullptr, tmp_sz, tr_it, d_out_c, N, st);
    void *d_tmp = nullptr; BCHECK(cudaMalloc(&d_tmp, tmp_sz));
    /* Parity verification before timing */
    dw_tpch_q6_fast_kernel<<<grid_q, 256, 0, st>>>(d_sd, d_disc, d_qty, d_ext, N, d_part);
    dw_tpch_q6_finalize_kernel<<<1, 1, 0, st>>>(d_part, grid_q, d_out_a, 0);
    cub::DeviceReduce::Sum(d_tmp, tmp_sz, tr_it, d_out_c, N, st);
    BCHECK(cudaStreamSynchronize(st));
    double va = 0.0, vc = 0.0;
    BCHECK(cudaMemcpy(&va, d_out_a, 8, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(&vc, d_out_c, 8, cudaMemcpyDeviceToHost));
    if (va <= 0.0 || std::fabs(va - vc) / vc > 1e-9) {
      std::fprintf(stderr, "R5 Q6 parity fail: alien=%.6f cub=%.6f\n", va, vc); std::exit(1);
    }
    dw_run_abba_balanced("BENCH_ROW ", "R5_TPCH_Q6_60M", "CUB_DeviceReduce", B, ITERS, 20260403u, fl, st,
      [&]() {
        dw_tpch_q6_fast_kernel<<<grid_q, 256, 0, st>>>(d_sd, d_disc, d_qty, d_ext, N, d_part);
        dw_tpch_q6_finalize_kernel<<<1, 1, 0, st>>>(d_part, grid_q, d_out_a, 0);
      },
      [&]() { cub::DeviceReduce::Sum(d_tmp, tmp_sz, tr_it, d_out_c, N, st); });
    cudaFree(d_sd); cudaFree(d_disc); cudaFree(d_qty); cudaFree(d_ext);
    cudaFree(d_part); cudaFree(d_out_a); cudaFree(d_out_c); cudaFree(d_tmp);
  }

  /* === V1: Exact Vector Top-K FP32 Q=1, N=1M, D=128, K=10 (full split-N + merge!) === */
  {
    const uint32_t N = 1000000u, D = 128u, Q = 1u, K = 10u, SPLIT = 512u;
    float *d_q = nullptr, *d_b = nullptr;
    DwCand *d_part = nullptr;
    float *d_od = nullptr; uint32_t *d_oi = nullptr;
    BCHECK(cudaMalloc(&d_q, Q * D * 4u));
    BCHECK(cudaMalloc(&d_b, (size_t)N * D * 4u));
    BCHECK(cudaMalloc(&d_part, Q * SPLIT * K * sizeof(DwCand)));
    BCHECK(cudaMalloc(&d_od, Q * K * 4u));
    BCHECK(cudaMalloc(&d_oi, Q * K * 4u));
    std::mt19937 vrng(42u); std::uniform_real_distribution<float> vdist(-1.0f, 1.0f);
    std::vector<float> hq(Q * D), hb((size_t)N * D);
    for (auto &x : hq) x = vdist(vrng);
    for (auto &x : hb) x = vdist(vrng);
    BCHECK(cudaMemcpy(d_q, hq.data(), Q * D * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_b, hb.data(), (size_t)N * D * 4u, cudaMemcpyHostToDevice));
    float *d_mat = nullptr, *d_mat_s = nullptr;
    uint32_t *d_id_in = nullptr, *d_id_out = nullptr;
    BCHECK(cudaMalloc(&d_mat, N * 4u)); BCHECK(cudaMalloc(&d_mat_s, N * 4u));
    BCHECK(cudaMalloc(&d_id_in, N * 4u)); BCHECK(cudaMalloc(&d_id_out, N * 4u));
    size_t s_tmp = 0;
    cub::DeviceRadixSort::SortPairs(nullptr, s_tmp, d_mat, d_mat_s, d_id_in, d_id_out, N, 0, 32, st);
    void *d_tmp = nullptr; BCHECK(cudaMalloc(&d_tmp, s_tmp));
    /* Parity verification before timing */
    dw_vec_exact_gemv_fp32_fast_kernel<<<dim3(Q, SPLIT), 256, 0, st>>>(d_q, d_b, N, Q, D, K, SPLIT, d_part);
    dw_vec_merge_partials_kernel<<<Q, 256, 0, st>>>(d_part, Q, SPLIT, K, K, DW_METRIC_L2, nullptr, d_od, d_oi, 0);
    dw_unfused_l2_dist_fp32_kernel<<<(N + 7u) / 8u, 256, 0, st>>>(d_q, d_b, N, D, d_mat, d_id_in);
    cub::DeviceRadixSort::SortPairs(d_tmp, s_tmp, d_mat, d_mat_s, d_id_in, d_id_out, N, 0, 32, st);
    BCHECK(cudaStreamSynchronize(st));
    uint32_t hi_a[10], hi_c[10]; float hd_a[10], hd_c[10];
    BCHECK(cudaMemcpy(hi_a, d_oi, K * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hi_c, d_id_out, K * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hd_a, d_od, K * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hd_c, d_mat_s, K * 4u, cudaMemcpyDeviceToHost));
    for (uint32_t i = 0; i < K; ++i) {
      float rel = std::fabs(hd_a[i] - hd_c[i]) / std::fmax(1.0f, std::fabs(hd_c[i]));
      if (hi_a[i] != hi_c[i] || !std::isfinite(hd_a[i]) || !std::isfinite(hd_c[i]) || rel > 1e-4f) {
        std::fprintf(stderr, "V1 FP32 parity fail at %u: id %u vs %u, score %.6f vs %.6f\n",
                     i, hi_a[i], hi_c[i], hd_a[i], hd_c[i]);
        std::exit(1);
      }
    }
    dw_run_abba_balanced("BENCH_ROW ", "V1_Exact_FP32_1Mx128_Q1", "Unfused_L2+CUBSort", B, ITERS, 20260404u, fl, st,
      [&]() {
        dw_vec_exact_gemv_fp32_fast_kernel<<<dim3(Q, SPLIT), 256, 0, st>>>(d_q, d_b, N, Q, D, K, SPLIT, d_part);
        dw_vec_merge_partials_kernel<<<Q, 256, 0, st>>>(d_part, Q, SPLIT, K, K, DW_METRIC_L2, nullptr, d_od, d_oi, 0);
      },
      [&]() {
        dw_unfused_l2_dist_fp32_kernel<<<(N + 7u) / 8u, 256, 0, st>>>(d_q, d_b, N, D, d_mat, d_id_in);
        cub::DeviceRadixSort::SortPairs(d_tmp, s_tmp, d_mat, d_mat_s, d_id_in, d_id_out, N, 0, 32, st);
      });
    cudaFree(d_q); cudaFree(d_b); cudaFree(d_part); cudaFree(d_od); cudaFree(d_oi);
    cudaFree(d_mat); cudaFree(d_mat_s); cudaFree(d_id_in); cudaFree(d_id_out); cudaFree(d_tmp);
  }

  /* === V1: Exact Vector Top-K FP16 TensorCore Q=1024, N=1M, D=128, K=10 (full split-N + merge!) === */
  {
    const uint32_t N = 1000000u, D = 128u, Q = 1024u, K = 10u, SPLIT = 32u;
    __half *d_q = nullptr, *d_b = nullptr;
    float *d_qn2 = nullptr, *d_bn2 = nullptr, *d_od = nullptr;
    uint32_t *d_oi = nullptr;
    DwCand *d_part = nullptr;
    BCHECK(cudaMalloc(&d_q, (size_t)Q * D * 2u)); BCHECK(cudaMalloc(&d_b, (size_t)N * D * 2u));
    BCHECK(cudaMalloc(&d_qn2, Q * 4u)); BCHECK(cudaMalloc(&d_bn2, N * 4u));
    BCHECK(cudaMalloc(&d_part, (size_t)Q * SPLIT * K * sizeof(DwCand)));
    BCHECK(cudaMalloc(&d_od, (size_t)Q * K * 4u)); BCHECK(cudaMalloc(&d_oi, (size_t)Q * K * 4u));
    std::mt19937 vrng(99u); std::uniform_real_distribution<float> vdist(-1.0f, 1.0f);
    std::vector<__half> hq((size_t)Q * D), hb((size_t)N * D);
    std::vector<float> qn2(Q, 0.0f), bn2(N, 0.0f);
    for (size_t i = 0; i < (size_t)Q * D; ++i) { __half h = __float2half(vdist(vrng)); hq[i] = h; float rf = __half2float(h); qn2[i / D] += rf * rf; }
    for (size_t i = 0; i < (size_t)N * D; ++i) { __half h = __float2half(vdist(vrng)); hb[i] = h; float rf = __half2float(h); bn2[i / D] += rf * rf; }
    BCHECK(cudaMemcpy(d_q, hq.data(), (size_t)Q * D * 2u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_b, hb.data(), (size_t)N * D * 2u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_qn2, qn2.data(), Q * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_bn2, bn2.data(), N * 4u, cudaMemcpyHostToDevice));
    const uint32_t DYN_SMEM = 65536u + 34816u + 20480u;
    BCHECK(cudaFuncSetAttribute(dw_vec_exact_wmma_fp16_fast_kernel,
                                cudaFuncAttributeMaxDynamicSharedMemorySize, DYN_SMEM));
    cudaEvent_t t0, t1; cudaEventCreate(&t0); cudaEventCreate(&t1);
    dim3 gr((Q + 127u) / 128u, SPLIT);
    for (int w = 0; w < 5; ++w) {
      dw_vec_exact_wmma_fp16_fast_kernel<<<gr, 256, DYN_SMEM, st>>>(d_q, d_qn2, d_b, d_bn2, N, Q, D, K, SPLIT, d_part);
      dw_vec_merge_partials_kernel<<<Q, 256, 0, st>>>(d_part, Q, SPLIT, K, K, DW_METRIC_L2, nullptr, d_od, d_oi, 0);
    }
    BCHECK(cudaStreamSynchronize(st));
    std::vector<float> ms(15);
    for (int i = 0; i < 15; ++i) {
      fl.flush(st); cudaEventRecord(t0, st);
      dw_vec_exact_wmma_fp16_fast_kernel<<<gr, 256, DYN_SMEM, st>>>(d_q, d_qn2, d_b, d_bn2, N, Q, D, K, SPLIT, d_part);
      dw_vec_merge_partials_kernel<<<Q, 256, 0, st>>>(d_part, Q, SPLIT, K, K, DW_METRIC_L2, nullptr, d_od, d_oi, 0);
      cudaEventRecord(t1, st); cudaEventSynchronize(t1); cudaEventElapsedTime(&ms[i], t0, t1);
    }
    double med = dw_median_vec(ms);
    double tflops = (2.0 * (double)Q * (double)N * (double)D) / (med * 1e9);
    std::printf("BENCH_SOLO| V1_Exact_FP16_1Mx128_Q1024 | Alien=%7.3f ms | %.1f eff TFLOPS (full WMMA+Merge!)\n", med, tflops);
    cudaEventDestroy(t0); cudaEventDestroy(t1);
    cudaFree(d_q); cudaFree(d_b); cudaFree(d_qn2); cudaFree(d_bn2);
    cudaFree(d_part); cudaFree(d_od); cudaFree(d_oi);
  }

  cudaStreamDestroy(st);
  std::printf("GATE_B_ABBA_CUB_COMPLETE\n");
  return 0;
}
