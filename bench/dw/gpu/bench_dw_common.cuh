#ifndef BENCH_DW_COMMON_CUH
#define BENCH_DW_COMMON_CUH

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <random>
#include <vector>
#include <cuda_runtime.h>

#define BCHECK(x) do { cudaError_t _e = (x); if (_e != cudaSuccess) { \
  std::fprintf(stderr, "CUDA ERR %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); std::exit(1); } } while (0)

struct DwFlushBuf {
  uint32_t *ptr;
  size_t n;
  DwFlushBuf() { n = 64u * 1024u * 1024u; BCHECK(cudaMalloc(&ptr, n * 4u)); }
  ~DwFlushBuf() { cudaFree(ptr); }
  void flush(cudaStream_t st) { BCHECK(cudaMemsetAsync(ptr, 0x5A, n * 4u, st)); }
};

static inline double dw_median_vec(std::vector<float> &v) {
  std::sort(v.begin(), v.end());
  size_t n = v.size();
  return (n & 1u) ? (double)v[n / 2] : 0.5 * ((double)v[n / 2 - 1] + (double)v[n / 2]);
}

static inline double dw_norm_cdf(double x) {
  return 0.5 * std::erfc(-x * 0.7071067811865475244);
}

static inline double dw_norm_inv_cdf(double p) {
  if (p <= 1e-12) return -7.0;
  if (p >= 1.0 - 1e-12) return 7.0;
  double lo = -8.0, hi = 8.0;
  for (int i = 0; i < 60; ++i) {
    double mid = 0.5 * (lo + hi);
    if (dw_norm_cdf(mid) < p) lo = mid; else hi = mid;
  }
  return 0.5 * (lo + hi);
}

static inline void dw_bca_ci95_gmean(const std::vector<double> &log_r, std::mt19937 &rng,
                                     double *out_gmean, double *out_lo, double *out_hi) {
  int n = (int)log_r.size();
  double mean = 0.0;
  for (double x : log_r) mean += x;
  mean /= (double)n;
  *out_gmean = std::exp(mean);
  const int NB = 4000;
  std::vector<double> boot(NB);
  int less = 0;
  for (int b = 0; b < NB; ++b) {
    double s = 0.0;
    for (int i = 0; i < n; ++i) s += log_r[rng() % n];
    double m = s / (double)n;
    boot[b] = m;
    if (m < mean) less++;
  }
  std::sort(boot.begin(), boot.end());
  double z0 = dw_norm_inv_cdf(std::max(1.0 / (NB + 1.0),
              std::min(1.0 - 1.0 / (NB + 1.0), (double)less / (double)NB)));
  std::vector<double> jk(n);
  double jk_m = 0.0;
  for (int i = 0; i < n; ++i) { jk[i] = (mean * n - log_r[i]) / (double)(n - 1); jk_m += jk[i]; }
  jk_m /= (double)n;
  double num = 0.0, den = 0.0;
  for (int i = 0; i < n; ++i) { double d = jk_m - jk[i]; num += d * d * d; den += d * d; }
  double acc = (den > 1e-18) ? (num / (6.0 * std::pow(den, 1.5))) : 0.0;
  auto adj = [&](double za) {
    double denom = 1.0 - acc * (z0 + za);
    double z = (std::fabs(denom) > 1e-9) ? (z0 + (z0 + za) / denom) : za;
    double q = std::max(0.0, std::min(1.0, dw_norm_cdf(z)));
    int idx = std::max(0, std::min(NB - 1, (int)std::floor(q * (NB - 1))));
    return std::exp(boot[idx]);
  };
  *out_lo = adj(-1.959963984540054);
  *out_hi = adj(1.959963984540054);
}

/* Balanced ABBA/BAAB with synchronized L2 flush and matched per-side GPU-event timing
 * (fn_a returns its own stream's GPU-event ms, e.g. DwOpMetrics::gpu_event_ms; fn_b runs on st). */
template <typename FnA, typename FnB>
static void dw_run_abba_timed(const char *tag, const char *label, const char *rival,
                              int blocks, int iters, uint32_t seed, DwFlushBuf &fl,
                              cudaStream_t st, FnA fn_a, FnB fn_b) {
  cudaEvent_t t0, t1;
  BCHECK(cudaEventCreate(&t0));
  BCHECK(cudaEventCreate(&t1));
  for (int w = 0; w < 10; ++w) { (void)fn_a(); fn_b(); }
  BCHECK(cudaStreamSynchronize(st));
  std::mt19937 rng(seed);
  std::vector<int> sched(blocks, 0);
  for (int i = 0; i < blocks / 2; ++i) sched[i] = 1;
  std::shuffle(sched.begin(), sched.end(), rng);
  std::vector<double> log_ratios, a_meds, b_meds;
  auto meas_a = [&]() {
    std::vector<float> ms(iters);
    for (int i = 0; i < iters; ++i) {
      fl.flush(st); BCHECK(cudaStreamSynchronize(st)); ms[i] = fn_a();
      if (!std::isfinite(ms[i]) || ms[i] <= 0.0f) { std::fprintf(stderr, "ABBA invalid A timing: %g\n", ms[i]); std::exit(1); }
    }
    return dw_median_vec(ms);
  };
  auto meas_b = [&]() {
    std::vector<float> ms(iters);
    for (int i = 0; i < iters; ++i) {
      fl.flush(st); BCHECK(cudaStreamSynchronize(st));
      BCHECK(cudaEventRecord(t0, st)); fn_b(); BCHECK(cudaGetLastError()); BCHECK(cudaEventRecord(t1, st));
      BCHECK(cudaEventSynchronize(t1)); BCHECK(cudaEventElapsedTime(&ms[i], t0, t1));
      if (!std::isfinite(ms[i]) || ms[i] <= 0.0f) { std::fprintf(stderr, "ABBA invalid B timing: %g\n", ms[i]); std::exit(1); }
    }
    return dw_median_vec(ms);
  };
  for (int b = 0; b < blocks; ++b) {
    double a1, a2, b1, b2;
    if (sched[b] == 0) { a1 = meas_a(); b1 = meas_b(); b2 = meas_b(); a2 = meas_a(); }
    else               { b1 = meas_b(); a1 = meas_a(); a2 = meas_a(); b2 = meas_b(); }
    a_meds.push_back(0.5 * (a1 + a2)); b_meds.push_back(0.5 * (b1 + b2));
    log_ratios.push_back(std::log((b1 + b2) / (a1 + a2)));
  }
  double a_avg = 0.0, b_avg = 0.0, gmean = 1.0, ci_lo = 1.0, ci_hi = 1.0;
  for (int b = 0; b < blocks; ++b) { a_avg += a_meds[b]; b_avg += b_meds[b]; }
  a_avg /= blocks; b_avg /= blocks;
  dw_bca_ci95_gmean(log_ratios, rng, &gmean, &ci_lo, &ci_hi);
  std::printf("%s| %-26s | vs %-18s | Alien=%7.3f ms | Rival=%7.3f ms | Speedup=%6.2fx [95%%BCa %.2fx..%.2fx] | %s\n",
              tag, label, rival, a_avg, b_avg, gmean, ci_lo, ci_hi,
              (ci_lo > 1.000) ? "BEATS_RIVAL_CI95" : "TUNING_WIP");
  std::fflush(stdout);
  cudaEventDestroy(t0); cudaEventDestroy(t1);
}

#endif /* BENCH_DW_COMMON_CUH */
