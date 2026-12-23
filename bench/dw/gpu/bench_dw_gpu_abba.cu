#include "bench_dw_common.cuh"
#include "alien_dw_gpu_cuda.h"
#include <cub/cub.cuh>
#include <thrust/iterator/counting_iterator.h>
#include <thrust/iterator/transform_iterator.h>

#define DWCHK(call) do { int _rc = (call); if (_rc != DW_OK) { \
  std::fprintf(stderr, "DW ERR %d at %s:%d\n", _rc, __FILE__, __LINE__); std::exit(1); } } while (0)

struct PredBetween {
  int32_t lo, hi;
  __device__ bool operator()(int32_t x) const { return x >= lo && x <= hi; }
};

__global__ void bench_unfused_l2_fp32_kernel(
    const float *q, const float *b, uint32_t N, uint32_t D, float *out_d, uint32_t *out_i) {
  uint32_t r = blockIdx.x * 8u + (threadIdx.x >> 5), lane = threadIdx.x & 31u;
  if (r >= N) return;
  float acc = 0.0f;
  for (uint32_t d = lane; d < D; d += 32u) { float diff = q[d] - b[(size_t)r * D + d]; acc += diff * diff; }
  for (int off = 16; off > 0; off >>= 1) acc += __shfl_down_sync(0xffffffffu, acc, off);
  if (lane == 0u) { out_d[r] = acc; out_i[r] = r; }
}

static DwOpMetrics init_met() { DwOpMetrics m{}; m.abi_version = 1; m.struct_size = sizeof(m); return m; }

int main() {
  cudaDeviceProp prop;
  BCHECK(cudaGetDeviceProperties(&prop, 0));
  std::printf("GATE_B_GPU: %s (sm_%d%d, SMs=%d, L2=%d MiB, Mem=%zu MiB)\n",
              prop.name, prop.major, prop.minor, prop.multiProcessorCount,
              prop.l2CacheSize / (1024 * 1024), prop.totalGlobalMem / (1024 * 1024));
  cudaStream_t st; BCHECK(cudaStreamCreate(&st));
  DwFlushBuf fl;
  const int B = 20, ITERS = 30;

  /* === R1: Filter/Scan 100M int32 rows (50% selectivity) via Pure-Alien C-ABI vs CUB === */
  {
    const uint64_t N = 100000000ULL;
    DwConfig cfg{}; cfg.abi_version = 1; cfg.struct_size = sizeof(cfg);
    cfg.max_col_slots = 4; cfg.max_rows_per_slot = (uint32_t)N; cfg.max_col_elem_bytes = 8;
    cfg.max_hash_tables = 1; cfg.max_hash_partitions = 16; cfg.max_hash_key_bytes = 4;
    cfg.max_groups = 64; cfg.max_build_rows[0] = 64; cfg.staging_bytes = 4096;
    DwEngine *eng = nullptr; DWCHK(dw_engine_create(&cfg, &eng));
    std::vector<int32_t> h_in(N);
    for (uint64_t i = 0; i < N; ++i) h_in[i] = (int32_t)((i * 2654435761u) % 100u);
    DWCHK(dw_col_upload(eng, 0, h_in.data(), N * 4u, nullptr, 0, N, DW_TYPE_I32));
    DwFilterSpec fs{}; fs.abi_version = 1; fs.struct_size = sizeof(fs);
    fs.n_preds = 1; fs.out_idx_col = 1; fs.flags = DW_FLAG_ENABLE_LOOKBACK;
    fs.col_ids[0] = 0; fs.op_codes[0] = DW_PRED_BETWEEN; fs.n_rows = N; fs.out_cap = N;
    fs.u_lo[0] = 0; fs.u_hi[0] = 49;
    int32_t *d_in = nullptr; uint32_t *d_cub_out = nullptr, *d_num = nullptr;
    BCHECK(cudaMalloc(&d_in, N * 4u)); BCHECK(cudaMalloc(&d_cub_out, N * 4u)); BCHECK(cudaMalloc(&d_num, 8u));
    BCHECK(cudaMemcpy(d_in, h_in.data(), N * 4u, cudaMemcpyHostToDevice));
    size_t cub_tmp_sz = 0; thrust::counting_iterator<uint32_t> idx_it(0u);
    auto flag_it = thrust::make_transform_iterator(d_in, PredBetween{0, 49});
    BCHECK(cub::DeviceSelect::Flagged(nullptr, cub_tmp_sz, idx_it, flag_it, d_cub_out, d_num, N, st));
    void *d_cub_tmp = nullptr; BCHECK(cudaMalloc(&d_cub_tmp, cub_tmp_sz));
    uint64_t a_cnt = 0; uint32_t c_cnt = 0;
    DWCHK(dw_op_filter_scan(eng, &fs, &a_cnt, nullptr));
    BCHECK(cub::DeviceSelect::Flagged(d_cub_tmp, cub_tmp_sz, idx_it, flag_it, d_cub_out, d_num, N, st));
    BCHECK(cudaStreamSynchronize(st)); BCHECK(cudaMemcpy(&c_cnt, d_num, 4u, cudaMemcpyDeviceToHost));
    if (a_cnt != (uint64_t)c_cnt) { std::fprintf(stderr, "R1 count mismatch %llu vs %u\n", (unsigned long long)a_cnt, c_cnt); std::exit(1); }
    std::vector<uint32_t> ha_out(a_cnt), hc_out(a_cnt);
    DWCHK(dw_col_download(eng, 1, ha_out.data(), a_cnt * 4u, nullptr, 0, nullptr, nullptr));
    BCHECK(cudaMemcpy(hc_out.data(), d_cub_out, a_cnt * 4u, cudaMemcpyDeviceToHost));
    for (uint64_t i = 0; i < a_cnt; ++i)
      if (ha_out[i] != hc_out[i]) { std::fprintf(stderr, "R1 ordered parity fail at %llu\n", (unsigned long long)i); std::exit(1); }
    dw_run_abba_timed("BENCH_ROW ", "R1_Filter_100M_50pct", "CUB_DeviceSelect", B, ITERS, 20260401u, fl, st,
      [&]() -> float { DwOpMetrics m = init_met(); DWCHK(dw_op_filter_scan(eng, &fs, &a_cnt, &m)); return (float)m.gpu_event_ms; },
      [&]() { BCHECK(cub::DeviceSelect::Flagged(d_cub_tmp, cub_tmp_sz, idx_it, flag_it, d_cub_out, d_num, N, st)); });
    dw_engine_destroy(eng); cudaFree(d_in); cudaFree(d_cub_out); cudaFree(d_num); cudaFree(d_cub_tmp);
  }

  /* === R4: Hash Group-By 100M rows x 16 groups via Pure-Alien C-ABI vs CUB === */
  {
    const uint64_t N = 100000000ULL; const uint32_t G = 16u;
    DwConfig cfg{}; cfg.abi_version = 1; cfg.struct_size = sizeof(cfg);
    cfg.max_col_slots = 4; cfg.max_rows_per_slot = (uint32_t)N; cfg.max_col_elem_bytes = 8;
    cfg.max_hash_tables = 1; cfg.max_hash_partitions = 16; cfg.max_hash_key_bytes = 4;
    cfg.max_groups = 64; cfg.max_build_rows[0] = 64; cfg.staging_bytes = 4096;
    DwEngine *eng = nullptr; DWCHK(dw_engine_create(&cfg, &eng));
    std::vector<uint32_t> hk(N); std::vector<double> hv(N, 1.0);
    for (uint64_t i = 0; i < N; ++i) hk[i] = (uint32_t)((i * 2654435761u) & 15u);
    DWCHK(dw_col_upload(eng, 0, hk.data(), N * 4u, nullptr, 0, N, DW_TYPE_U32));
    DWCHK(dw_col_upload(eng, 1, hv.data(), N * 8u, nullptr, 0, N, DW_TYPE_F64));
    DwAggSpec ag{}; ag.abi_version = 1; ag.struct_size = sizeof(ag);
    ag.key_col = 0; ag.out_key_col = 2; ag.n_aggs = 1; ag.val_cols[0] = 1;
    ag.out_val_cols[0] = 3; ag.agg_ops[0] = DW_AGG_SUM; ag.n_rows = N; ag.out_cap = 64;
    uint32_t *d_k = nullptr, *d_ks = nullptr, *d_uk = nullptr, *d_nr = nullptr;
    double *d_v = nullptr, *d_vs = nullptr, *d_oc = nullptr;
    BCHECK(cudaMalloc(&d_k, N * 4u)); BCHECK(cudaMalloc(&d_ks, N * 4u));
    BCHECK(cudaMalloc(&d_v, N * 8u)); BCHECK(cudaMalloc(&d_vs, N * 8u));
    BCHECK(cudaMalloc(&d_uk, G * 4u)); BCHECK(cudaMalloc(&d_nr, 4u)); BCHECK(cudaMalloc(&d_oc, G * 8u));
    BCHECK(cudaMemcpy(d_k, hk.data(), N * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_v, hv.data(), N * 8u, cudaMemcpyHostToDevice));
    size_t s_tmp = 0, r_tmp = 0;
    BCHECK(cub::DeviceRadixSort::SortPairs(nullptr, s_tmp, d_k, d_ks, d_v, d_vs, N, 0, 32, st));
    BCHECK(cub::DeviceReduce::ReduceByKey(nullptr, r_tmp, d_ks, d_uk, d_vs, d_oc, d_nr, cuda::std::plus<double>{}, N, st));
    void *d_tmp = nullptr; BCHECK(cudaMalloc(&d_tmp, std::max(s_tmp, r_tmp)));
    uint64_t og = 0; uint32_t cg = 0;
    DWCHK(dw_op_hash_groupby(eng, &ag, &og, nullptr));
    BCHECK(cub::DeviceRadixSort::SortPairs(d_tmp, s_tmp, d_k, d_ks, d_v, d_vs, N, 0, 32, st));
    BCHECK(cub::DeviceReduce::ReduceByKey(d_tmp, r_tmp, d_ks, d_uk, d_vs, d_oc, d_nr, cuda::std::plus<double>{}, N, st));
    BCHECK(cudaStreamSynchronize(st)); BCHECK(cudaMemcpy(&cg, d_nr, 4u, cudaMemcpyDeviceToHost));
    if (og != G || cg != G) { std::fprintf(stderr, "R4 groups mismatch %llu vs %u\n", (unsigned long long)og, cg); std::exit(1); }
    uint32_t hak[16], hck[16], vm_a = 0u, vm_k = 0u; uint64_t nr_k = 0, nr_s = 0;
    double has[16], hcs[16], map_a[16] = {}, map_c[16] = {};
    bool seen_a[16] = {}, seen_c[16] = {};
    DWCHK(dw_col_download(eng, 2, hak, G * 4u, &vm_k, 4u, &nr_k, nullptr));
    DWCHK(dw_col_download(eng, 3, has, G * 8u, &vm_a, 4u, &nr_s, nullptr));
    BCHECK(cudaMemcpy(hck, d_uk, G * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hcs, d_oc, G * 8u, cudaMemcpyDeviceToHost));
    if (nr_k != G || nr_s != G || (vm_k & 0xFFFFu) != 0xFFFFu || (vm_a & 0xFFFFu) != 0xFFFFu) {
      std::fprintf(stderr, "R4 row/valid fail nr=%llu/%llu vm=0x%x/0x%x\n",
                   (unsigned long long)nr_k, (unsigned long long)nr_s, vm_k, vm_a); std::exit(1);
    }
    for (uint32_t i = 0; i < G; ++i) {
      if (hak[i] >= G || seen_a[hak[i]] || !std::isfinite(has[i]) || hck[i] >= G || seen_c[hck[i]] || !std::isfinite(hcs[i])) {
        std::fprintf(stderr, "R4 key/finite fail i=%u ak=%u ck=%u\n", i, hak[i], hck[i]); std::exit(1);
      }
      seen_a[hak[i]] = true; map_a[hak[i]] = has[i];
      seen_c[hck[i]] = true; map_c[hck[i]] = hcs[i];
    }
    for (uint32_t g = 0; g < G; ++g)
      if (!seen_a[g] || !seen_c[g] || !(std::fabs(map_a[g] - map_c[g]) <= 1e-6)) {
        std::fprintf(stderr, "R4 sum parity fail g=%u\n", g); std::exit(1);
      }
    dw_run_abba_timed("BENCH_ROW ", "R4_GroupBy_100M_16g", "CUB_Sort+ReduceKey", B, ITERS, 20260402u, fl, st,
      [&]() -> float { DwOpMetrics m = init_met(); DWCHK(dw_op_hash_groupby(eng, &ag, &og, &m)); return (float)m.gpu_event_ms; },
      [&]() {
        BCHECK(cub::DeviceRadixSort::SortPairs(d_tmp, s_tmp, d_k, d_ks, d_v, d_vs, N, 0, 32, st));
        BCHECK(cub::DeviceReduce::ReduceByKey(d_tmp, r_tmp, d_ks, d_uk, d_vs, d_oc, d_nr, cuda::std::plus<double>{}, N, st));
      });
    dw_engine_destroy(eng); cudaFree(d_k); cudaFree(d_ks); cudaFree(d_v); cudaFree(d_vs);
    cudaFree(d_uk); cudaFree(d_nr); cudaFree(d_oc); cudaFree(d_tmp);
  }

  /* === R5: TPC-H Q6 60M rows via Pure-Alien C-ABI vs CUB TransformReduce === */
  {
    const uint64_t N = 60000000ULL;
    DwConfig cfg{}; cfg.abi_version = 1; cfg.struct_size = sizeof(cfg);
    cfg.max_col_slots = 6; cfg.max_rows_per_slot = (uint32_t)N; cfg.max_col_elem_bytes = 8;
    cfg.max_hash_tables = 1; cfg.max_hash_partitions = 16; cfg.max_hash_key_bytes = 4;
    cfg.max_groups = 64; cfg.max_build_rows[0] = 64; cfg.staging_bytes = 4096;
    DwEngine *eng = nullptr; DWCHK(dw_engine_create(&cfg, &eng));
    std::vector<int32_t> hsd(N); std::vector<double> hdisc(N, 0.06), hqty(N, 10.0), hext(N, 100.0);
    for (uint64_t i = 0; i < N; ++i) hsd[i] = 8000 + (int32_t)(i % 2500u);
    DWCHK(dw_col_upload(eng, 0, hsd.data(), N * 4u, nullptr, 0, N, DW_TYPE_I32));
    DWCHK(dw_col_upload(eng, 1, hdisc.data(), N * 8u, nullptr, 0, N, DW_TYPE_F64));
    DWCHK(dw_col_upload(eng, 2, hqty.data(), N * 8u, nullptr, 0, N, DW_TYPE_F64));
    DWCHK(dw_col_upload(eng, 3, hext.data(), N * 8u, nullptr, 0, N, DW_TYPE_F64));
    DwQuerySpec qs{}; qs.abi_version = 1; qs.struct_size = sizeof(qs); qs.query_id = DW_QUERY_TPCH_Q6;
    qs.in_cols[0] = 0; qs.in_cols[1] = 1; qs.in_cols[2] = 2; qs.in_cols[3] = 3;
    qs.out_cols[0] = 4; qs.n_rows = N; qs.out_cap = 1;
    int32_t *d_sd = nullptr; double *d_disc = nullptr, *d_qty = nullptr, *d_ext = nullptr, *d_out_c = nullptr;
    BCHECK(cudaMalloc(&d_sd, N * 4u)); BCHECK(cudaMalloc(&d_disc, N * 8u));
    BCHECK(cudaMalloc(&d_qty, N * 8u)); BCHECK(cudaMalloc(&d_ext, N * 8u)); BCHECK(cudaMalloc(&d_out_c, 8u));
    BCHECK(cudaMemcpy(d_sd, hsd.data(), N * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_disc, hdisc.data(), N * 8u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_qty, hqty.data(), N * 8u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_ext, hext.data(), N * 8u, cudaMemcpyHostToDevice));
    thrust::counting_iterator<uint64_t> q6_it(0u);
    auto q6_op = [d_sd, d_disc, d_qty, d_ext] __device__ (uint64_t r) -> double {
      int32_t s = d_sd[r]; double d = d_disc[r];
      return (s >= 8766 && s < 9131 && d >= 0.05 && d <= 0.07 && d_qty[r] < 24.0) ? __dmul_rn(d_ext[r], d) : 0.0;
    };
    auto tr_it = thrust::make_transform_iterator(q6_it, q6_op);
    size_t tmp_sz = 0; BCHECK(cub::DeviceReduce::Sum(nullptr, tmp_sz, tr_it, d_out_c, N, st));
    void *d_tmp = nullptr; BCHECK(cudaMalloc(&d_tmp, tmp_sz));
    uint64_t orw = 0, qnr = 0; double va = 0.0, vc = 0.0;
    DWCHK(dw_op_tpch_query(eng, &qs, &orw, nullptr));
    DWCHK(dw_col_download(eng, 4, &va, 8, nullptr, 0u, &qnr, nullptr));
    BCHECK(cub::DeviceReduce::Sum(d_tmp, tmp_sz, tr_it, d_out_c, N, st));
    BCHECK(cudaStreamSynchronize(st)); BCHECK(cudaMemcpy(&vc, d_out_c, 8, cudaMemcpyDeviceToHost));
    if (orw != 1 || qnr != 1 || !std::isfinite(va) || !std::isfinite(vc) ||
        !(va > 0.0) || !(vc > 0.0) || !(std::fabs(va - vc) / vc <= 1e-9)) {
      std::fprintf(stderr, "R5 parity fail %.6f vs %.6f\n", va, vc); std::exit(1);
    }
    dw_run_abba_timed("BENCH_ROW ", "R5_TPCH_Q6_60M", "CUB_DeviceReduce", B, ITERS, 20260403u, fl, st,
      [&]() -> float { DwOpMetrics m = init_met(); DWCHK(dw_op_tpch_query(eng, &qs, &orw, &m)); return (float)m.gpu_event_ms; },
      [&]() { BCHECK(cub::DeviceReduce::Sum(d_tmp, tmp_sz, tr_it, d_out_c, N, st)); });
    dw_engine_destroy(eng);
    cudaFree(d_sd); cudaFree(d_disc); cudaFree(d_qty); cudaFree(d_ext); cudaFree(d_out_c); cudaFree(d_tmp);
  }

  /* === V1: Exact Vector Top-K FP32 Q=1, N=1M, D=128, K=10 via Pure-Alien C-ABI vs Unfused L2+CUBSort === */
  {
    const uint32_t N = 1000000u, D = 128u, Q = 1u, K = 10u;
    DwConfig cfg{}; cfg.abi_version = 1; cfg.struct_size = sizeof(cfg);
    cfg.max_col_slots = 1; cfg.max_rows_per_slot = 64; cfg.max_col_elem_bytes = 8;
    cfg.max_hash_tables = 1; cfg.max_hash_partitions = 16; cfg.max_hash_key_bytes = 4;
    cfg.max_groups = 16; cfg.max_build_rows[0] = 64; cfg.staging_bytes = 4096;
    cfg.vec_dtype = DW_TYPE_F32; cfg.max_vec_n = N; cfg.max_vec_d = D; cfg.max_queries = Q; cfg.max_k = K; cfg.max_r = K;
    DwEngine *eng = nullptr; DWCHK(dw_engine_create(&cfg, &eng));
    std::mt19937 vrng(42u); std::uniform_real_distribution<float> vdist(-1.0f, 1.0f);
    std::vector<float> hq(Q * D), hb((size_t)N * D);
    for (auto &x : hq) x = vdist(vrng);
    for (auto &x : hb) x = vdist(vrng);
    DWCHK(dw_vec_upload_base(eng, hb.data(), (uint64_t)N * D * 4u, N, D, D, DW_TYPE_F32, nullptr, 0));
    DWCHK(dw_vec_upload_queries(eng, hq.data(), (uint64_t)Q * D * 4u, Q, D, D, DW_TYPE_F32, nullptr, 0));
    DwVecExactSpec es{}; es.abi_version = 1; es.struct_size = sizeof(es);
    es.n = N; es.q = Q; es.dim = D; es.k = K; es.metric = DW_METRIC_L2;
    float *d_q = nullptr, *d_b = nullptr, *d_mat = nullptr, *d_mat_s = nullptr;
    uint32_t *d_id_in = nullptr, *d_id_out = nullptr;
    BCHECK(cudaMalloc(&d_q, D * 4u)); BCHECK(cudaMalloc(&d_b, (size_t)N * D * 4u));
    BCHECK(cudaMalloc(&d_mat, N * 4u)); BCHECK(cudaMalloc(&d_mat_s, N * 4u));
    BCHECK(cudaMalloc(&d_id_in, N * 4u)); BCHECK(cudaMalloc(&d_id_out, N * 4u));
    BCHECK(cudaMemcpy(d_q, hq.data(), D * 4u, cudaMemcpyHostToDevice));
    BCHECK(cudaMemcpy(d_b, hb.data(), (size_t)N * D * 4u, cudaMemcpyHostToDevice));
    size_t s_tmp = 0; BCHECK(cub::DeviceRadixSort::SortPairs(nullptr, s_tmp, d_mat, d_mat_s, d_id_in, d_id_out, N, 0, 32, st));
    void *d_tmp = nullptr; BCHECK(cudaMalloc(&d_tmp, s_tmp));
    DWCHK(dw_vec_exact_search(eng, &es, nullptr));
    bench_unfused_l2_fp32_kernel<<<(N + 7u) / 8u, 256, 0, st>>>(d_q, d_b, N, D, d_mat, d_id_in);
    BCHECK(cudaGetLastError());
    BCHECK(cub::DeviceRadixSort::SortPairs(d_tmp, s_tmp, d_mat, d_mat_s, d_id_in, d_id_out, N, 0, 32, st));
    BCHECK(cudaStreamSynchronize(st));
    uint32_t hi_a[10], hi_c[10]; float hd_a[10], hd_c[10];
    DWCHK(dw_vec_download_results(eng, hd_a, K, hi_a, K, nullptr, nullptr));
    BCHECK(cudaMemcpy(hi_c, d_id_out, K * 4u, cudaMemcpyDeviceToHost));
    BCHECK(cudaMemcpy(hd_c, d_mat_s, K * 4u, cudaMemcpyDeviceToHost));
    for (uint32_t i = 0; i < K; ++i) {
      float rel = std::fabs(hd_a[i] - hd_c[i]) / std::fmax(1.0f, std::fabs(hd_c[i]));
      if (hi_a[i] != hi_c[i] || !std::isfinite(hd_a[i]) || !std::isfinite(hd_c[i]) || !(rel <= 1e-4f)) {
        std::fprintf(stderr, "V1 FP32 parity fail at %u\n", i); std::exit(1);
      }
    }
    dw_run_abba_timed("BENCH_ROW ", "V1_Exact_FP32_1Mx128_Q1", "Unfused_L2+CUBSort", B, ITERS, 20260404u, fl, st,
      [&]() -> float { DwOpMetrics m = init_met(); DWCHK(dw_vec_exact_search(eng, &es, &m)); return (float)m.gpu_event_ms; },
      [&]() {
        bench_unfused_l2_fp32_kernel<<<(N + 7u) / 8u, 256, 0, st>>>(d_q, d_b, N, D, d_mat, d_id_in);
        BCHECK(cudaGetLastError());
        BCHECK(cub::DeviceRadixSort::SortPairs(d_tmp, s_tmp, d_mat, d_mat_s, d_id_in, d_id_out, N, 0, 32, st));
      });
    dw_engine_destroy(eng); cudaFree(d_q); cudaFree(d_b); cudaFree(d_mat);
    cudaFree(d_mat_s); cudaFree(d_id_in); cudaFree(d_id_out); cudaFree(d_tmp);
  }
  cudaStreamDestroy(st);
  std::printf("GATE_B_ABBA_CUB_COMPLETE\n");
  return 0;
}
