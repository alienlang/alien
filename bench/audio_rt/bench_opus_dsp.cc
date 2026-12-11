// bench/audio_rt/bench_opus_dsp.cc -- Direct C-ABI hot-kernel benchmark comparing audited ADSP IR
// SIMD128 Opus kernels (`lib/audio_rt/opus_dsp_kernels.aln`) head-to-head against pinned upstream
// `libopus` 1.5.2 internal DSP routines (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md sections 3.2 and 8).
//
// Benchmarks:
//   1. `adsp_opus_celt_imdct_960` vs `libopus` `clt_mdct_backward` (960-pt CELT 20 ms IMDCT)
//   2. `adsp_opus_celt_mdct_960`  vs `libopus` `clt_mdct_forward`  (960-pt CELT 20 ms MDCT)
//   3. `adsp_opus_pitch_xcorr`    vs `libopus` `celt_pitch_xcorr`  (128 lags x 128 len pitch xcorr)
//   4. `adsp_opus_silk_resamp_{8,12,16}_to_48k` vs `libopus` `silk_resampler` (10 ms -> 480 samples)

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <time.h>
#include <vector>

#if defined(__x86_64__) || defined(_M_X64)
#include <xmmintrin.h>
#endif

extern "C" {
// Audited ADSP IR kernel ABI declarations (linked from direct x86-64 AVX2 ELF or C11 objects).
#define DECL_ADSP(name)                                                                           \
  uint32_t name##_slab_bytes(void);                                                               \
  uint32_t name##_slab_align(void);                                                               \
  int32_t name##_init(void* slab, uint32_t rate);                                                 \
  int32_t name##_process(void* slab, const float* const* ins, float* const* outs, uint32_t frames)

DECL_ADSP(adsp_opus_celt_imdct_960);
DECL_ADSP(adsp_opus_celt_mdct_960);
DECL_ADSP(adsp_opus_pitch_xcorr);
DECL_ADSP(adsp_opus_silk_resamp_8_to_48k);
DECL_ADSP(adsp_opus_silk_resamp_12_to_48k);
DECL_ADSP(adsp_opus_silk_resamp_16_to_48k);

// Upstream `libopus` 1.5.2 internal DSP headers (BSD-3-Clause, staged out-of-tree).
#include "celt/arch.h"
#include "celt/mdct.h"
#include "celt/modes.h"
#include "celt/pitch.h"
#include "silk/resampler_structs.h"
#include "silk/SigProc_FIX.h"
}

static double now_us(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1e6 + (double)ts.tv_nsec * 1e-3;
}

static void* alloc_slab(uint32_t sz, uint32_t al) {
  if (al < 64u) al = 64u;
  size_t r = ((size_t)sz + al - 1u) / al * al;
  void* p = nullptr;
  if (posix_memalign(&p, al, r) != 0 || !p) {
    fprintf(stderr, "[FAIL] bench_opus_dsp: slab alloc failed (%u B)\n", sz);
    exit(1);
  }
  memset(p, 0, r);
  return p;
}

static double median_of(std::vector<double>& v) {
  std::sort(v.begin(), v.end());
  return v[v.size() / 2];
}

static double p99_of(std::vector<double>& v) {
  std::sort(v.begin(), v.end());
  return v[(size_t)(v.size() * 0.99)];
}

int main(int argc, char** argv) {
  int warmup = 1000, iters = 10000, rounds = 3;
  for (int i = 1; i + 1 < argc; i += 2) {
    if (strcmp(argv[i], "--warmup") == 0) warmup = atoi(argv[i + 1]);
    else if (strcmp(argv[i], "--iters") == 0) iters = atoi(argv[i + 1]);
    else if (strcmp(argv[i], "--rounds") == 0) rounds = atoi(argv[i + 1]);
  }
#if defined(__x86_64__) || defined(_M_X64)
  _mm_setcsr(0x1F80u);
#endif

  int err = 0;
  const OpusCustomMode* mode = opus_custom_mode_create(48000, 960, &err);
  if (!mode || err != 0) {
    fprintf(stderr, "[FAIL] opus_custom_mode_create err=%d\n", err);
    return 1;
  }

  printf("=== bench_opus_dsp (ADSP IR SIMD vs libopus 1.5.2 internal DSP, warmup=%d iters=%d rounds=%d) ===\n",
         warmup, iters, rounds);

  // 1. CELT IMDCT 960
  {
    void* slab = alloc_slab(adsp_opus_celt_imdct_960_slab_bytes(), adsp_opus_celt_imdct_960_slab_align());
    adsp_opus_celt_imdct_960_init(slab, 48000);
    alignas(32) float in[960], out_a[960], out_r[960 + 120];
    for (int i = 0; i < 960; i++) in[i] = 0.25f * sinf(0.05f * i);
    const float* ins[1] = {in};
    float* outs[1] = {out_a};
    std::vector<double> ta, tr;
    ta.reserve((size_t)iters * rounds);
    tr.reserve((size_t)iters * rounds);
    for (int i = 0; i < warmup; i++) {
      adsp_opus_celt_imdct_960_process(slab, ins, outs, 960);
      clt_mdct_backward(&mode->mdct, in, out_r, mode->window, 120, 0, 1, 0);
    }
    for (int r = 0; r < rounds; r++) {
      for (int i = 0; i < iters; i++) {
        double t0 = now_us();
        adsp_opus_celt_imdct_960_process(slab, ins, outs, 960);
        double t1 = now_us();
        clt_mdct_backward(&mode->mdct, in, out_r, mode->window, 120, 0, 1, 0);
        double t2 = now_us();
        ta.push_back(t1 - t0);
        tr.push_back(t2 - t1);
      }
    }
    double ma = median_of(ta), mr = median_of(tr);
    printf("  celt_imdct_960  | ADSP med=%5.2f us p99=%5.2f us | libopus med=%5.2f us p99=%5.2f us | ratio=%.2fx\n",
           ma, p99_of(ta), mr, p99_of(tr), mr / ma);
    free(slab);
  }

  // 2. CELT MDCT 960
  {
    void* slab = alloc_slab(adsp_opus_celt_mdct_960_slab_bytes(), adsp_opus_celt_mdct_960_slab_align());
    adsp_opus_celt_mdct_960_init(slab, 48000);
    alignas(32) float in[960 + 120], out_a[960], out_r[960];
    for (int i = 0; i < 1080; i++) in[i] = 0.25f * sinf(0.05f * i);
    const float* ins[1] = {in};
    float* outs[1] = {out_a};
    std::vector<double> ta, tr;
    ta.reserve((size_t)iters * rounds);
    tr.reserve((size_t)iters * rounds);
    for (int i = 0; i < warmup; i++) {
      adsp_opus_celt_mdct_960_process(slab, ins, outs, 960);
      clt_mdct_forward(&mode->mdct, in, out_r, mode->window, 120, 0, 1, 0);
    }
    for (int r = 0; r < rounds; r++) {
      for (int i = 0; i < iters; i++) {
        double t0 = now_us();
        adsp_opus_celt_mdct_960_process(slab, ins, outs, 960);
        double t1 = now_us();
        clt_mdct_forward(&mode->mdct, in, out_r, mode->window, 120, 0, 1, 0);
        double t2 = now_us();
        ta.push_back(t1 - t0);
        tr.push_back(t2 - t1);
      }
    }
    double ma = median_of(ta), mr = median_of(tr);
    printf("  celt_mdct_960   | ADSP med=%5.2f us p99=%5.2f us | libopus med=%5.2f us p99=%5.2f us | ratio=%.2fx\n",
           ma, p99_of(ta), mr, p99_of(tr), mr / ma);
    free(slab);
  }

  // 3. Pitch Xcorr (128 lags x 128 len)
  {
    void* slab = alloc_slab(adsp_opus_pitch_xcorr_slab_bytes(), adsp_opus_pitch_xcorr_slab_align());
    adsp_opus_pitch_xcorr_init(slab, 48000);
    alignas(32) float x[256], y[256], out_a[256], out_r[128];
    for (int i = 0; i < 256; i++) {
      x[i] = 0.3f * sinf(0.09f * i);
      y[i] = 0.3f * cosf(0.07f * i);
    }
    const float* ins[2] = {x, y};
    float* outs[1] = {out_a};
    std::vector<double> ta, tr;
    ta.reserve((size_t)iters * rounds);
    tr.reserve((size_t)iters * rounds);
    for (int i = 0; i < warmup; i++) {
      adsp_opus_pitch_xcorr_process(slab, ins, outs, 256);
      celt_pitch_xcorr(x, y, out_r, 128, 128, 0);
    }
    for (int r = 0; r < rounds; r++) {
      for (int i = 0; i < iters; i++) {
        double t0 = now_us();
        adsp_opus_pitch_xcorr_process(slab, ins, outs, 256);
        double t1 = now_us();
        celt_pitch_xcorr(x, y, out_r, 128, 128, 0);
        double t2 = now_us();
        ta.push_back(t1 - t0);
        tr.push_back(t2 - t1);
      }
    }
    double ma = median_of(ta), mr = median_of(tr);
    printf("  pitch_xcorr     | ADSP med=%5.2f us p99=%5.2f us | libopus med=%5.2f us p99=%5.2f us | ratio=%.2fx\n",
           ma, p99_of(ta), mr, p99_of(tr), mr / ma);
    free(slab);
  }

  // 4. SILK Resamplers (8/12/16 -> 48 kHz, 10 ms -> 480 out)
  struct ResampCase {
    const char* name;
    int fs_in;
    uint32_t (*sz)(void);
    uint32_t (*al)(void);
    int32_t (*init)(void*, uint32_t);
    int32_t (*proc)(void*, const float* const*, float* const*, uint32_t);
  } rcases[3] = {
      {"silk_resamp_8k ", 8000, adsp_opus_silk_resamp_8_to_48k_slab_bytes, adsp_opus_silk_resamp_8_to_48k_slab_align,
       adsp_opus_silk_resamp_8_to_48k_init, adsp_opus_silk_resamp_8_to_48k_process},
      {"silk_resamp_12k", 12000, adsp_opus_silk_resamp_12_to_48k_slab_bytes, adsp_opus_silk_resamp_12_to_48k_slab_align,
       adsp_opus_silk_resamp_12_to_48k_init, adsp_opus_silk_resamp_12_to_48k_process},
      {"silk_resamp_16k", 16000, adsp_opus_silk_resamp_16_to_48k_slab_bytes, adsp_opus_silk_resamp_16_to_48k_slab_align,
       adsp_opus_silk_resamp_16_to_48k_init, adsp_opus_silk_resamp_16_to_48k_process},
  };
  for (int c = 0; c < 3; c++) {
    void* slab = alloc_slab(rcases[c].sz(), rcases[c].al());
    rcases[c].init(slab, 48000);
    silk_resampler_state_struct rs;
    silk_resampler_init(&rs, rcases[c].fs_in, 48000, 0);
    alignas(32) float in_f[480], out_a[480];
    int16_t in_s[160], out_s[480];
    int in_n = rcases[c].fs_in / 100;
    for (int i = 0; i < 480; i++) in_f[i] = 0.4f * sinf(0.11f * i);
    for (int i = 0; i < in_n; i++) in_s[i] = (int16_t)(in_f[i] * 32767.0f);
    const float* ins[1] = {in_f};
    float* outs[1] = {out_a};
    std::vector<double> ta, tr;
    ta.reserve((size_t)iters * rounds);
    tr.reserve((size_t)iters * rounds);
    for (int i = 0; i < warmup; i++) {
      rcases[c].proc(slab, ins, outs, 480);
      silk_resampler(&rs, out_s, in_s, in_n);
    }
    for (int r = 0; r < rounds; r++) {
      for (int i = 0; i < iters; i++) {
        double t0 = now_us();
        rcases[c].proc(slab, ins, outs, 480);
        double t1 = now_us();
        silk_resampler(&rs, out_s, in_s, in_n);
        double t2 = now_us();
        ta.push_back(t1 - t0);
        tr.push_back(t2 - t1);
      }
    }
    double ma = median_of(ta), mr = median_of(tr);
    printf("  %s | ADSP med=%5.2f us p99=%5.2f us | libopus med=%5.2f us p99=%5.2f us | ratio=%.2fx\n",
           rcases[c].name, ma, p99_of(ta), mr, p99_of(tr), mr / ma);
    free(slab);
  }
  return 0;
}
