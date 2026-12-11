// bench/audio_rt/bench_rnnoise.cc -- Head-to-head W8b_neural_ns vs pinned upstream C xiph/rnnoise
// (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 2.2, amended Base section 10.3:
//  interleaved 3-round runs, warmup = 1,000, iters = 10,000, rounds = 3, canonical MXCSR = 0x1F80).

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <time.h>
#include <vector>

#if defined(__x86_64__)
#include <xmmintrin.h>
#endif

extern "C" {
#include "rnnoise.h"

uint32_t adsp_w8b_neural_ns_slab_bytes(void);
uint32_t adsp_w8b_neural_ns_slab_align(void);
int32_t adsp_w8b_neural_ns_init(void* slab, uint32_t rate);
int32_t adsp_w8b_neural_ns_process(void* slab, const float* const* ins, float* const* outs, uint32_t frames);
}

static void* alloc_slab(void) {
  size_t sz = (size_t)adsp_w8b_neural_ns_slab_bytes();
  size_t al = (size_t)adsp_w8b_neural_ns_slab_align();
  if (al < 64u) al = 64u;
  size_t r = ((sz + al - 1u) / al) * al;
  void* p = nullptr;
  if (r == 0u || posix_memalign(&p, al, r) != 0 || !p) {
    fprintf(stderr, "[FAIL] bench_rnnoise: failed to allocate %zu-byte slab (align %zu)\n", sz, al);
    return nullptr;
  }
  memset(p, 0, r);
  return p;
}

static double now_us(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1e6 + (double)ts.tv_nsec * 1e-3;
}

static uint32_t rng_next(uint32_t* s) {
  uint32_t x = *s;
  x ^= x << 13;
  x ^= x >> 17;
  x ^= x << 5;
  *s = x;
  return x;
}

struct Stats {
  double med, p99, max_v, iqr;
};

static Stats calc_stats(std::vector<double> v) {
  Stats s = {0.0, 0.0, 0.0, 0.0};
  size_t n = v.size();
  if (n == 0u) return s;
  std::sort(v.begin(), v.end());
  s.med = v[n / 2];
  s.p99 = v[(size_t)(n * 99 / 100)];
  s.max_v = v[n - 1];
  s.iqr = v[(n * 3) / 4] - v[n / 4];
  return s;
}

int main(void) {
#if defined(__x86_64__)
  _mm_setcsr(0x1F80u);
#endif
  const int kFrame = 480;
  const int kCorpusFrames = 100;
  const int kWarmup = 1000;
  const int kIters = 10000;
  const int kRounds = 3;

  std::vector<float> in_norm(kCorpusFrames * kFrame);
  std::vector<float> in_s16(kCorpusFrames * kFrame);
  uint32_t rng = 0x13579BDFu;
  for (int i = 0; i < kCorpusFrames * kFrame; i++) {
    double t = (double)i / 48000.0;
    double u = ((double)(rng_next(&rng) & 0xFFFFu) / 32768.0) - 1.0;
    double f0 = 140.0 + 30.0 * sin(6.283185307179586 * 1.3 * t);
    double sp = 0.20 * sin(6.283185307179586 * f0 * t) +
                0.14 * sin(6.283185307179586 * 2.0 * f0 * t) +
                0.08 * sin(6.283185307179586 * 3.0 * f0 * t);
    float x = (float)(sp + 0.08 * u);
    in_norm[i] = x;
    in_s16[i] = x * 32768.0f;
  }

  void* slab = alloc_slab();
  if (!slab) return 1;
  if (adsp_w8b_neural_ns_init(slab, 48000u) != 0) {
    fprintf(stderr, "[FAIL] bench_rnnoise: adsp_w8b_neural_ns_init failed\n");
    free(slab);
    return 1;
  }
  DenoiseState* rn = rnnoise_create(nullptr);
  if (!rn) {
    fprintf(stderr, "[FAIL] bench_rnnoise: rnnoise_create failed\n");
    free(slab);
    return 1;
  }

  float out_a[480], out_c[480];
  float* outs_a[1] = { out_a };
  volatile float sink = 0.0f;

  // Warmup both arms
  for (int i = 0; i < kWarmup; i++) {
    int off = (i % kCorpusFrames) * kFrame;
    const float* ins_a[1] = { &in_norm[off] };
    if (adsp_w8b_neural_ns_process(slab, ins_a, outs_a, (uint32_t)kFrame) != 0) {
      fprintf(stderr, "[FAIL] bench_rnnoise: warmup process failed\n");
      rnnoise_destroy(rn);
      free(slab);
      return 1;
    }
    rnnoise_process_frame(rn, out_c, &in_s16[off]);
  }

  std::vector<double> t_alien, t_c;
  t_alien.reserve(kRounds * kIters);
  t_c.reserve(kRounds * kIters);

  for (int r = 0; r < kRounds; r++) {
    for (int i = 0; i < kIters; i++) {
      int off = (i % kCorpusFrames) * kFrame;
      const float* ins_a[1] = { &in_norm[off] };
      double t0 = now_us();
      int32_t rc = adsp_w8b_neural_ns_process(slab, ins_a, outs_a, (uint32_t)kFrame);
      double t1 = now_us();
      if (rc != 0) {
        fprintf(stderr, "[FAIL] bench_rnnoise: timed process failed (%d)\n", rc);
        rnnoise_destroy(rn);
        free(slab);
        return 1;
      }
      t_alien.push_back(t1 - t0);
      sink += out_a[0];
    }
    for (int i = 0; i < kIters; i++) {
      int off = (i % kCorpusFrames) * kFrame;
      double t0 = now_us();
      rnnoise_process_frame(rn, out_c, &in_s16[off]);
      double t1 = now_us();
      t_c.push_back(t1 - t0);
      sink += out_c[0] * (1.0f / 32768.0f);
    }
  }

  Stats sa = calc_stats(t_alien);
  Stats sc = calc_stats(t_c);
  double a_med = sa.med > 1e-9 ? sa.med : 1e-9;
  double c_med = sc.med > 1e-9 ? sc.med : 1e-9;
  printf("BENCH_RNNOISE alien_us_med=%.2f alien_us_p99=%.2f alien_us_iqr=%.2f alien_rtf=%.1fx "
         "c_us_med=%.2f c_us_p99=%.2f c_us_iqr=%.2f c_rtf=%.1fx speedup=%.2fx slab_bytes=%u\n",
         sa.med, sa.p99, sa.iqr, 10000.0 / a_med,
         sc.med, sc.p99, sc.iqr, 10000.0 / c_med,
         sc.med / a_med, adsp_w8b_neural_ns_slab_bytes());

  (void)sink;
  rnnoise_destroy(rn);
  free(slab);
  return 0;
}
