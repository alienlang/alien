// bench/audio_rt/bench_aec3.cc -- Head-to-head W9 Dual-Filter PFDAF AEC vs pinned WebRTC 1.3 AEC3
// (docs/ALIEN-AUDIO-DSP-DESIGN.md section 10.4).
//
// Evaluates both cancellers on identical 16 kHz speech-like modulated excitation (syllabic 3.5 Hz
// harmonic voice + fricative bursts) with a 16 ms + 24 ms room echo path and concurrent near-end
// speech double-talk, followed by interleaved warm timing rounds normalized to 10 ms audio frames.

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <time.h>
#include <vector>

#include "modules/audio_processing/include/audio_processing.h"

extern "C" {
uint32_t adsp_w9_aec_16k_slab_bytes(void);
uint32_t adsp_w9_aec_16k_slab_align(void);
int32_t adsp_w9_aec_16k_init(void* slab, uint32_t rate);
int32_t adsp_w9_aec_16k_process(void* slab, const float* const* ins, float* const* outs, uint32_t frames);
}

static void* alloc_slab(void) {
  size_t sz = (size_t)adsp_w9_aec_16k_slab_bytes();
  size_t al = (size_t)adsp_w9_aec_16k_slab_align();
  if (al < 64u) al = 64u;
  size_t r = ((sz + al - 1u) / al) * al;
  void* p = nullptr;
  if (r == 0u || posix_memalign(&p, al, r) != 0 || !p) {
    fprintf(stderr, "[FAIL] bench_aec3: failed to allocate %zu-byte slab (align %zu)\n", sz, al);
    return nullptr;
  }
  memset(p, 0, r);
  return p;
}

#define CHECK_ZERO(expr, msg)                                                           \
  do {                                                                                  \
    int _rc = (int)(expr);                                                              \
    if (_rc != 0) {                                                                     \
      fprintf(stderr, "[FAIL] bench_aec3: %s returned %d\n", (msg), _rc);               \
      return 1;                                                                         \
    }                                                                                   \
  } while (0)

static uint32_t rng_next(uint32_t* s) {
  uint32_t x = *s;
  x ^= x << 13;
  x ^= x >> 17;
  x ^= x << 5;
  *s = x;
  return x;
}

static double now_us(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1e6 + (double)ts.tv_nsec * 1e-3;
}

static webrtc::AudioProcessing* make_aec3(void) {
  auto* apm = webrtc::AudioProcessingBuilder().Create();
  if (!apm) {
    fprintf(stderr, "[FAIL] bench_aec3: AudioProcessingBuilder::Create() returned null\n");
    return nullptr;
  }
  webrtc::AudioProcessing::Config cfg;
  cfg.echo_canceller.enabled = true;
  cfg.echo_canceller.mobile_mode = false;
  cfg.high_pass_filter.enabled = false;
  cfg.noise_suppression.enabled = false;
  cfg.gain_controller1.enabled = false;
  cfg.gain_controller2.enabled = false;
  apm->ApplyConfig(cfg);
  return apm;
}

int main(void) {
  const int kSr = 16000;
  const int kTotal = 600 * 160;  // 6.0 s = 600 x 10 ms = 750 x 8 ms (128 fr)
  std::vector<float> far_s(kTotal), near_s(kTotal, 0.0f), mic_far(kTotal), mic_dt(kTotal);

  uint32_t rng = 987654321u;
  for (int k = 0; k < kTotal; k++) {
    double u1 = ((double)(rng_next(&rng) & 0xFFFFu) / 32768.0) - 1.0;
    double u2 = ((double)(rng_next(&rng) & 0xFFFFu) / 32768.0) - 1.0;
    double t = (double)k / (double)kSr;
    double syl = 0.5 * (1.0 + sin(6.283185307179586 * 3.5 * t));
    double env = (syl > 0.25) ? (syl * syl) : 0.02;
    double f0 = 135.0 + 35.0 * sin(6.283185307179586 * 1.1 * t);
    double v = 0.22 * sin(6.283185307179586 * f0 * t) +
               0.16 * sin(6.283185307179586 * 2.0 * f0 * t) +
               0.12 * sin(6.283185307179586 * 3.0 * f0 * t) + 0.18 * u1;
    far_s[k] = (float)(env * v);
    if (k >= 400 * 160 && k < 560 * 160) {
      double nenv = 0.5 * (1.0 + sin(6.283185307179586 * 4.2 * t + 1.0));
      near_s[k] = (float)((0.3 + 0.7 * nenv) *
                          (0.28 * sin(6.283185307179586 * 590.0 * t) +
                           0.16 * sin(6.283185307179586 * 1310.0 * t) + 0.08 * u2));
    }
    float echo = (k >= 256 ? 0.55f * far_s[k - 256] : 0.0f) +
                 (k >= 384 ? -0.18f * far_s[k - 384] : 0.0f);
    mic_far[k] = echo;
    mic_dt[k] = echo + near_s[k];
  }

  void* slab = alloc_slab();
  if (!slab) return 1;

  // Shared sudden delay-shift stimulus (256 -> 512 samples = 16 ms -> 32 ms at t = 2.8 s) for matched ShiftERLE.
  std::vector<float> mic_sh(kTotal, 0.0f);
  for (int k = 0; k < kTotal; k++) {
    int d = (k < 350 * 128) ? 256 : 512;
    mic_sh[k] = (k >= d ? 0.55f * far_s[k - d] : 0.0f) + (k >= d + 128 ? -0.18f * far_s[k - d - 128] : 0.0f);
  }

  // 1. Quality: Alien Dual-Filter W9 PFDAF (128-frame = 8 ms block, latency = 128 samples)
  double alien_erle = 0.0, alien_dt = 0.0, alien_shift_erle = 0.0;
  {
    const int N = 128;
    float val[N], spk[N], snd[N];
    for (int i = 0; i < N; i++) val[i] = 1.0f;
    CHECK_ZERO(adsp_w9_aec_16k_init(slab, kSr), "adsp_w9_aec_16k_init(far)");
    double pm = 0.0, ps = 0.0;
    for (int b = 0; b < kTotal / N; b++) {
      const float* ins[3] = {mic_far.data() + b * N, far_s.data() + b * N, val};
      float* outs[2] = {spk, snd};
      CHECK_ZERO(adsp_w9_aec_16k_process(slab, ins, outs, N), "adsp_w9_aec_16k_process(far)");
      if (b * N >= 200 * 160 && b * N < 400 * 160) {
        for (int i = 0; i < N; i++) {
          pm += (double)mic_far[b * N + i] * (double)mic_far[b * N + i];
          ps += (double)snd[i] * (double)snd[i];
        }
      }
    }
    alien_erle = 10.0 * log10(pm / (ps + 1e-12));

    // Sudden delay-shift (256 -> 512 samples = 16 ms -> 32 ms at t = 2.8 s) real-speech ShiftERLE
    CHECK_ZERO(adsp_w9_aec_16k_init(slab, kSr), "adsp_w9_aec_16k_init(shift)");
    double pms = 0.0, pss = 0.0;
    for (int b = 0; b < kTotal / N; b++) {
      const float* ins[3] = {mic_sh.data() + b * N, far_s.data() + b * N, val};
      float* outs[2] = {spk, snd};
      CHECK_ZERO(adsp_w9_aec_16k_process(slab, ins, outs, N), "adsp_w9_aec_16k_process(shift)");
      if (b >= 537) {
        for (int i = 0; i < N; i++) {
          pms += (double)mic_sh[b * N + i] * (double)mic_sh[b * N + i];
          pss += (double)snd[i] * (double)snd[i];
        }
      }
    }
    alien_shift_erle = 10.0 * log10(pms / (pss + 1e-12));

    CHECK_ZERO(adsp_w9_aec_16k_init(slab, kSr), "adsp_w9_aec_16k_init(dt)");
    std::vector<float> y(kTotal, 0.0f);
    for (int b = 0; b < kTotal / N; b++) {
      const float* ins[3] = {mic_dt.data() + b * N, far_s.data() + b * N, val};
      float* outs[2] = {spk, snd};
      CHECK_ZERO(adsp_w9_aec_16k_process(slab, ins, outs, N), "adsp_w9_aec_16k_process(dt)");
      memcpy(y.data() + b * N, snd, N * sizeof(float));
    }
    double dot = 0.0, sn = 0.0, en = 0.0;
    for (int k = 410 * 160; k < 555 * 160; k++) {
      double s = near_s[k - N], yy = y[k];
      dot += s * yy;
      sn += s * s;
    }
    double a = dot / (sn + 1e-12);
    for (int k = 410 * 160; k < 555 * 160; k++) {
      double e = (double)y[k] - a * (double)near_s[k - N];
      en += e * e;
    }
    alien_dt = 10.0 * log10((a * a * sn) / (en + 1e-12));
  }

  // 2. Quality: Upstream WebRTC 1.3 AEC3 (160-frame = 10 ms block; search lag 0..160 generously)
  double aec3_erle = 0.0, aec3_shift_erle = 0.0, aec3_dt = -1e9;
  int aec3_lag = 0;
  {
    const int F = 160;
    webrtc::StreamConfig sc(kSr, 1);
    float rbuf[F], cbuf[F];
    const float* rptr[1] = {rbuf};
    const float* cptr[1] = {cbuf};
    float* r_out[1] = {rbuf};
    float* c_out[1] = {cbuf};

    auto* apm = make_aec3();
    if (!apm) { free(slab); return 1; }
    double pm = 0.0, ps = 0.0;
    for (int f = 0; f < 600; f++) {
      memcpy(rbuf, far_s.data() + f * F, F * sizeof(float));
      memcpy(cbuf, mic_far.data() + f * F, F * sizeof(float));
      CHECK_ZERO(apm->ProcessReverseStream(rptr, sc, sc, r_out), "apm->ProcessReverseStream(far)");
      CHECK_ZERO(apm->set_stream_delay_ms(0), "apm->set_stream_delay_ms(far)");
      CHECK_ZERO(apm->ProcessStream(cptr, sc, sc, c_out), "apm->ProcessStream(far)");
      if (f >= 200 && f < 400) {
        for (int i = 0; i < F; i++) {
          pm += (double)mic_far[f * F + i] * (double)mic_far[f * F + i];
          ps += (double)cbuf[i] * (double)cbuf[i];
        }
      }
    }
    aec3_erle = 10.0 * log10(pm / (ps + 1e-12));
    delete apm;

    apm = make_aec3();
    if (!apm) { free(slab); return 1; }
    double pms = 0.0, pss = 0.0;
    for (int f = 0; f < 600; f++) {
      memcpy(rbuf, far_s.data() + f * F, F * sizeof(float));
      memcpy(cbuf, mic_sh.data() + f * F, F * sizeof(float));
      CHECK_ZERO(apm->ProcessReverseStream(rptr, sc, sc, r_out), "apm->ProcessReverseStream(shift)");
      CHECK_ZERO(apm->set_stream_delay_ms(0), "apm->set_stream_delay_ms(shift)");
      CHECK_ZERO(apm->ProcessStream(cptr, sc, sc, c_out), "apm->ProcessStream(shift)");
      if (f >= 430) {
        for (int i = 0; i < F; i++) {
          pms += (double)mic_sh[f * F + i] * (double)mic_sh[f * F + i];
          pss += (double)cbuf[i] * (double)cbuf[i];
        }
      }
    }
    aec3_shift_erle = 10.0 * log10(pms / (pss + 1e-12));
    delete apm;

    apm = make_aec3();
    if (!apm) { free(slab); return 1; }
    std::vector<float> y(kTotal, 0.0f);
    for (int f = 0; f < 600; f++) {
      memcpy(rbuf, far_s.data() + f * F, F * sizeof(float));
      memcpy(cbuf, mic_dt.data() + f * F, F * sizeof(float));
      CHECK_ZERO(apm->ProcessReverseStream(rptr, sc, sc, r_out), "apm->ProcessReverseStream(dt)");
      CHECK_ZERO(apm->set_stream_delay_ms(0), "apm->set_stream_delay_ms(dt)");
      CHECK_ZERO(apm->ProcessStream(cptr, sc, sc, c_out), "apm->ProcessStream(dt)");
      memcpy(y.data() + f * F, cbuf, F * sizeof(float));
    }
    delete apm;
    for (int lag = 0; lag <= 160; lag++) {
      double dot = 0.0, sn = 0.0, en = 0.0;
      for (int k = 410 * 160; k < 555 * 160; k++) {
        double s = near_s[k - lag], yy = y[k];
        dot += s * yy;
        sn += s * s;
      }
      double a = dot / (sn + 1e-12);
      for (int k = 410 * 160; k < 555 * 160; k++) {
        double e = (double)y[k] - a * (double)near_s[k - lag];
        en += e * e;
      }
      double sisdr = 10.0 * log10((a * a * sn) / (en + 1e-12));
      if (sisdr > aec3_dt) {
        aec3_dt = sisdr;
        aec3_lag = lag;
      }
    }
  }

  // 3. Interleaved timing (11 rounds, median per 10 ms audio)
  const int kRounds = 11;
  const int kAudioMs = 2000;  // 2.0 s per round = 250 x 8 ms Alien blocks = 200 x 10 ms AEC3 blocks
  std::vector<double> t_alien, t_aec3;
  volatile double sink = 0.0;
  float val[128], spk[128], snd[128];
  for (int i = 0; i < 128; i++) val[i] = 1.0f;
  auto* apm_t = make_aec3();
  if (!apm_t) { free(slab); return 1; }
  webrtc::StreamConfig sc(kSr, 1);
  float rbuf[160], cbuf[160];
  const float* rptr[1] = {rbuf};
  const float* cptr[1] = {cbuf};
  float* r_out[1] = {rbuf};
  float* c_out[1] = {cbuf};

  CHECK_ZERO(adsp_w9_aec_16k_init(slab, kSr), "adsp_w9_aec_16k_init(bench)");
  for (int r = 0; r < kRounds; r++) {
    double t0 = now_us();
    for (int b = 0; b < 250; b++) {
      const float* ins[3] = {mic_far.data() + b * 128, far_s.data() + b * 128, val};
      float* outs[2] = {spk, snd};
      CHECK_ZERO(adsp_w9_aec_16k_process(slab, ins, outs, 128), "adsp_w9_aec_16k_process(bench)");
      sink += snd[0];
    }
    double dt_a = (now_us() - t0) / 200.0;  // us per 10 ms audio (200 x 10 ms = 2.0 s)
    t_alien.push_back(dt_a);

    double t1 = now_us();
    for (int f = 0; f < 200; f++) {
      memcpy(rbuf, far_s.data() + f * 160, 160 * sizeof(float));
      memcpy(cbuf, mic_far.data() + f * 160, 160 * sizeof(float));
      CHECK_ZERO(apm_t->ProcessReverseStream(rptr, sc, sc, r_out), "apm->ProcessReverseStream(bench)");
      CHECK_ZERO(apm_t->set_stream_delay_ms(0), "apm->set_stream_delay_ms(bench)");
      CHECK_ZERO(apm_t->ProcessStream(cptr, sc, sc, c_out), "apm->ProcessStream(bench)");
      sink += cbuf[0];
    }
    double dt_w = (now_us() - t1) / 200.0;
    t_aec3.push_back(dt_w);
  }
  delete apm_t;
  free(slab);

  std::sort(t_alien.begin(), t_alien.end());
  std::sort(t_aec3.begin(), t_aec3.end());
  double med_a_10ms = t_alien[kRounds / 2];
  double med_a_8ms = med_a_10ms * 0.8;
  double med_w_10ms = t_aec3[kRounds / 2];

  printf("{\n");
  printf("  \"alien_w9_speech_erle_db\": %.2f,\n", alien_erle);
  printf("  \"alien_w9_speech_shift_erle_db\": %.2f,\n", alien_shift_erle);
  printf("  \"alien_w9_speech_dt_sisdr_db\": %.2f,\n", alien_dt);
  printf("  \"webrtc_aec3_speech_erle_db\": %.2f,\n", aec3_erle);
  printf("  \"webrtc_aec3_speech_shift_erle_db\": %.2f,\n", aec3_shift_erle);
  printf("  \"webrtc_aec3_speech_dt_sisdr_db\": %.2f,\n", aec3_dt);
  printf("  \"webrtc_aec3_dt_lag_samples\": %d,\n", aec3_lag);
  printf("  \"alien_w9_c11_us_per_8ms\": %.2f,\n", med_a_8ms);
  printf("  \"alien_w9_c11_us_per_10ms\": %.2f,\n", med_a_10ms);
  printf("  \"webrtc_aec3_us_per_10ms\": %.2f,\n", med_w_10ms);
  printf("  \"alien_vs_aec3_speedup_x\": %.2f\n", med_w_10ms / med_a_10ms);
  printf("}\n");
  (void)kAudioMs;
  (void)sink;
  return 0;
}
