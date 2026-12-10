/* bench/audio_rt/bench_juce.cc -- original Alien benchmark harness for the JUCE 8.0.6 product-cohort
 * comparator (not derived from JUCE sources; docs/ALIEN-AUDIO-DSP-DESIGN.md sections 10.1-10.3 and 11).
 * Times shipped JUCE `juce_dsp` and `juce_audio_basics` processors with static settings at 48 kHz / 128 frames:
 *   - W1: stereo 8-section `juce::dsp::IIR::Filter<float>` cascade
 *   - W2: 16 parallel `juce::dsp::StateVariableTPTFilter<float>` bank
 *   - W3: 64-voice synth (`juce::ADSR` + PolyBLEP saw + `juce::dsp::StateVariableTPTFilter<float>`)
 *   - W5: stereo `juce::dsp::Reverb`
 *   - W6: stereo `juce::dsp::Compressor<float>` + `juce::dsp::Limiter<float>`
 * Comparator sources are fetched locally via `fetch_juce.aln` and never committed or redistributed. */
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <vector>

#include <juce_audio_basics/juce_audio_basics.h>
#include <juce_dsp/juce_dsp.h>

static double now_ns() {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return static_cast<double>(ts.tv_sec) * 1e9 + static_cast<double>(ts.tv_nsec);
}

static int cmp_double(const void *a, const void *b) {
  double da = *static_cast<const double *>(a), db = *static_cast<const double *>(b);
  return (da < db) ? -1 : ((da > db) ? 1 : 0);
}

static void fill_signal(float *in0, float *in1) {
  for (uint32_t i = 0; i < 128u; i++) {
    in0[i] = static_cast<float>((static_cast<double>((i * 5u + 1u) % 16u) - 7.5) * 0.1);
    in1[i] = static_cast<float>((static_cast<double>((i * 7u + 3u) % 16u) - 7.5) * 0.1);
  }
}

static void print_row(const char *w, uint32_t calls, uint32_t warm, uint32_t batch,
                      std::vector<double> &s, double rms, int first) {
  std::qsort(s.data(), s.size(), sizeof(double), cmp_double);
  double med = s[s.size() / 2u];
  double p99 = s[static_cast<size_t>(static_cast<double>(s.size() - 1u) * 0.99)];
  double mx = s.back();
  double rtf = (med > 0.0) ? ((128.0 / 48000.0 * 1e6) / med) : 0.0;
  std::printf("%s    {\"workload\":\"%s\",\"arm\":\"juce_8_0_6\",\"cohort\":\"product_library\","
              "\"boundary\":\"library_process_static\",\"calls_per_round\":%u,\"warmup_calls\":%u,"
              "\"batch_size\":%u,\"us_median\":%.4f,\"batch_us_p99\":%.4f,\"batch_us_max\":%.4f,"
              "\"rtf\":%.1f,\"out_rms\":%.6f}",
              first ? "" : ",\n", w, calls, warm, batch, med, p99, mx, rtf, rms);
}

/* Standard 2-point PolyBLEP residual matching the oscillator formula in bench/audio_rt/cpp_matched.cc (M4). */
static inline float polyblep(float t, float dt) {
  if (t < dt) { float u = t / dt; return u + u - u * u - 1.0f; }
  if (t > 1.0f - dt) { float u = (t - 1.0f) / dt; return u * u + u + u + 1.0f; }
  return 0.0f;
}

int main(int argc, char **argv) {
  uint32_t iters = 15000u, warmup = 2000u, rounds = 3u;
  for (int i = 1; i < argc; i++) {
    char *ep = nullptr;
    if (std::strcmp(argv[i], "--iters") == 0 && i + 1 < argc) {
      unsigned long v = std::strtoul(argv[++i], &ep, 10);
      if (!ep || *ep != '\0' || v < 100ul || v > 10000000ul) { std::fprintf(stderr, "[FAIL] invalid --iters\n"); return 2; }
      iters = static_cast<uint32_t>(v);
    } else if (std::strcmp(argv[i], "--warmup") == 0 && i + 1 < argc) {
      unsigned long v = std::strtoul(argv[++i], &ep, 10);
      if (!ep || *ep != '\0' || v > 1000000ul) { std::fprintf(stderr, "[FAIL] invalid --warmup\n"); return 2; }
      warmup = static_cast<uint32_t>(v);
    } else if (std::strcmp(argv[i], "--rounds") == 0 && i + 1 < argc) {
      unsigned long v = std::strtoul(argv[++i], &ep, 10);
      if (!ep || *ep != '\0' || v < 1ul || v > 20ul) { std::fprintf(stderr, "[FAIL] invalid --rounds\n"); return 2; }
      rounds = static_cast<uint32_t>(v);
    } else {
      std::fprintf(stderr, "[FAIL] unknown argument: %s\n", argv[i]);
      return 2;
    }
  }
  uint32_t batch = (iters < 1000u) ? 10u : 64u;
  if (batch > iters) batch = iters;
  uint32_t n_blocks = iters / batch;
  if (n_blocks < 1u) n_blocks = 1u;
  uint32_t total = n_blocks * rounds;
  std::vector<double> samples(total);

  alignas(64) float in0[128], in1[128];
  fill_signal(in0, in1);

  juce::dsp::ProcessSpec spec2{48000.0, 128u, 2u};
  juce::dsp::ProcessSpec spec1{48000.0, 128u, 1u};

  const char *fft_engine =
#if JUCE_DSP_USE_VDSP_FOR_FFT || defined(__APPLE__)
      "Apple Accelerate vDSP";
#else
      "JUCE fallback FFT";
#endif

  std::printf("{\n  \"comparator\": \"JUCE\",\n  \"juce_version\": \"%d.%d.%d\",\n  \"fft_engine\": \"%s\",\n"
              "  \"frames_per_call\": 128,\n  \"sample_rate\": 48000,\n  \"rounds\": %u,\n  \"results\": [\n",
              JUCE_MAJOR_VERSION, JUCE_MINOR_VERSION, JUCE_BUILDNUMBER, fft_engine, rounds);

  int first = 1;
  uint32_t std_calls = n_blocks * batch;

  /* ---- W1: stereo 8-section juce::dsp::IIR::Filter cascade ---- */
  {
    auto coeffs = juce::dsp::IIR::Coefficients<float>::makeLowPass(48000.0, 2000.0f);
    juce::dsp::IIR::Filter<float> fltL[8], fltR[8];
    for (int s = 0; s < 8; s++) {
      fltL[s].coefficients = coeffs; fltL[s].prepare(spec1);
      fltR[s].coefficients = coeffs; fltR[s].prepare(spec1);
    }
    juce::AudioBuffer<float> buf(2, 128);
    auto run_w1 = [&]() {
      std::memcpy(buf.getWritePointer(0), in0, 128u * sizeof(float));
      std::memcpy(buf.getWritePointer(1), in1, 128u * sizeof(float));
      juce::dsp::AudioBlock<float> blk(buf);
      auto bL = blk.getSingleChannelBlock(0);
      auto bR = blk.getSingleChannelBlock(1);
      for (int s = 0; s < 8; s++) {
        juce::dsp::ProcessContextReplacing<float> cL(bL);
        juce::dsp::ProcessContextReplacing<float> cR(bR);
        fltL[s].process(cL);
        fltR[s].process(cR);
      }
    };
    for (uint32_t w = 0; w < warmup; w++) run_w1();
    for (uint32_t r = 0; r < rounds; r++) {
      for (uint32_t b = 0; b < n_blocks; b++) {
        double t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) run_w1();
        samples[r * n_blocks + b] = (now_ns() - t0) / (1000.0 * static_cast<double>(batch));
      }
    }
    double e = 0.0;
    for (int i = 0; i < 128; i++) { float v = buf.getSample(0, i); e += static_cast<double>(v) * v; }
    print_row("W1_biquad8", std_calls, warmup, batch, samples, std::sqrt(e / 128.0), first); first = 0;
  }

  /* ---- W2: 16 parallel juce::dsp::StateVariableTPTFilter bank ---- */
  {
    juce::dsp::StateVariableTPTFilter<float> svfs[16];
    const float scales[16] = {0.25f, 0.3125f, 0.375f, 0.4375f, 0.5f, 0.5625f, 0.625f, 0.6875f,
                              0.75f, 0.875f, 1.0f, 1.125f, 1.25f, 1.5f, 1.75f, 2.0f};
    for (int i = 0; i < 16; i++) {
      svfs[i].prepare(spec1);
      svfs[i].setType(juce::dsp::StateVariableTPTFilterType::lowpass);
      svfs[i].setCutoffFrequency(1200.0f * scales[i]);
      svfs[i].setResonance(0.70710678f);
    }
    alignas(64) float out0[128];
    auto run_w2 = [&]() {
      for (uint32_t f = 0; f < 128u; f++) {
        float acc = 0.0f, x = in0[f];
        for (int i = 0; i < 16; i++) acc += svfs[i].processSample(0, x);
        out0[f] = acc;
      }
    };
    for (uint32_t w = 0; w < warmup; w++) run_w2();
    for (uint32_t r = 0; r < rounds; r++) {
      for (uint32_t b = 0; b < n_blocks; b++) {
        double t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) run_w2();
        samples[r * n_blocks + b] = (now_ns() - t0) / (1000.0 * static_cast<double>(batch));
      }
    }
    double e = 0.0;
    for (int i = 0; i < 128; i++) e += static_cast<double>(out0[i]) * out0[i];
    print_row("W2_svf16", std_calls, warmup, batch, samples, std::sqrt(e / 128.0), first);
  }

  /* ---- W3: 64-voice synth (PolyBLEP saw + juce::dsp::StateVariableTPTFilter + juce::ADSR) ---- */
  {
    uint32_t w3_batch = batch / 4u; if (w3_batch < 2u) w3_batch = 2u;
    uint32_t w3_warm = warmup / 4u;
    uint32_t w3_calls = n_blocks * w3_batch;
    float phase[64], dt[64];
    juce::dsp::StateVariableTPTFilter<float> vflt[64];
    juce::ADSR vadsr[64];
    juce::ADSR::Parameters ap{0.002f, 0.05f, 0.7f, 0.05f};
    for (int i = 0; i < 64; i++) {
      phase[i] = static_cast<float>(i) / 64.0f;
      int oct = i / 16;
      double om = (oct == 0) ? 0.5 : ((oct == 1) ? 1.0 : ((oct == 2) ? 2.0 : 4.0));
      dt[i] = static_cast<float>(0.00229167 * om * (1.0 + (i % 16) * 0.0615) * (1.0 + i * 0.00037));
      vflt[i].prepare(spec1);
      vflt[i].setType(juce::dsp::StateVariableTPTFilterType::lowpass);
      vflt[i].setCutoffFrequency(3600.0f);
      vflt[i].setResonance(0.8f);
      vadsr[i].setSampleRate(48000.0);
      vadsr[i].setParameters(ap);
      vadsr[i].noteOn();
    }
    alignas(64) float oL[128], oR[128];
    const float norm = 2.0f / 64.0f;
    auto run_w3 = [&]() {
      for (uint32_t f = 0; f < 128u; f++) {
        float accL = 0.0f, accR = 0.0f;
        for (int v = 0; v < 64; v++) {
          float p = phase[v], d = dt[v];
          float saw = (2.0f * p - 1.0f) - polyblep(p, d);
          p += d; if (p >= 1.0f) p -= 1.0f; phase[v] = p;
          float y = vflt[v].processSample(0, saw) * vadsr[v].getNextSample();
          if ((v & 1) == 0) accL += y; else accR += y;
        }
        oL[f] = accL * norm; oR[f] = accR * norm;
      }
    };
    for (uint32_t w = 0; w < w3_warm; w++) run_w3();
    for (uint32_t r = 0; r < rounds; r++) {
      for (uint32_t b = 0; b < n_blocks; b++) {
        double t0 = now_ns();
        for (uint32_t k = 0; k < w3_batch; k++) run_w3();
        samples[r * n_blocks + b] = (now_ns() - t0) / (1000.0 * static_cast<double>(w3_batch));
      }
    }
    double e = 0.0;
    for (int i = 0; i < 128; i++) e += static_cast<double>(oL[i]) * oL[i];
    print_row("W3_synth64", w3_calls, w3_warm, w3_batch, samples, std::sqrt(e / 128.0), first);
  }

  /* ---- W5: stereo juce::dsp::Reverb ---- */
  {
    juce::dsp::Reverb rev;
    rev.prepare(spec2);
    juce::AudioBuffer<float> buf(2, 128);
    auto run_w5 = [&]() {
      std::memcpy(buf.getWritePointer(0), in0, 128u * sizeof(float));
      std::memcpy(buf.getWritePointer(1), in1, 128u * sizeof(float));
      juce::dsp::AudioBlock<float> blk(buf);
      juce::dsp::ProcessContextReplacing<float> ctx(blk);
      rev.process(ctx);
    };
    for (uint32_t w = 0; w < warmup; w++) run_w5();
    for (uint32_t r = 0; r < rounds; r++) {
      for (uint32_t b = 0; b < n_blocks; b++) {
        double t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) run_w5();
        samples[r * n_blocks + b] = (now_ns() - t0) / (1000.0 * static_cast<double>(batch));
      }
    }
    double e = 0.0;
    for (int i = 0; i < 128; i++) { float v = buf.getSample(0, i); e += static_cast<double>(v) * v; }
    print_row("W5_reverb", std_calls, warmup, batch, samples, std::sqrt(e / 128.0), first);
  }

  /* ---- W6: stereo juce::dsp::Compressor + juce::dsp::Limiter ---- */
  {
    juce::dsp::Compressor<float> comp;
    juce::dsp::Limiter<float> lim;
    comp.prepare(spec2); comp.setThreshold(-12.0f); comp.setRatio(4.0f); comp.setAttack(5.0f); comp.setRelease(50.0f);
    lim.prepare(spec2); lim.setThreshold(-0.5f); lim.setRelease(50.0f);
    juce::AudioBuffer<float> buf(2, 128);
    auto run_w6 = [&]() {
      std::memcpy(buf.getWritePointer(0), in0, 128u * sizeof(float));
      std::memcpy(buf.getWritePointer(1), in1, 128u * sizeof(float));
      juce::dsp::AudioBlock<float> blk(buf);
      juce::dsp::ProcessContextReplacing<float> ctx(blk);
      comp.process(ctx);
      lim.process(ctx);
    };
    for (uint32_t w = 0; w < warmup; w++) run_w6();
    for (uint32_t r = 0; r < rounds; r++) {
      for (uint32_t b = 0; b < n_blocks; b++) {
        double t0 = now_ns();
        for (uint32_t k = 0; k < batch; k++) run_w6();
        samples[r * n_blocks + b] = (now_ns() - t0) / (1000.0 * static_cast<double>(batch));
      }
    }
    double e = 0.0;
    for (int i = 0; i < 128; i++) { float v = buf.getSample(0, i); e += static_cast<double>(v) * v; }
    print_row("W6_comp_lim", std_calls, warmup, batch, samples, std::sqrt(e / 128.0), first);
  }

  std::printf("\n  ]\n}\n");
  return 0;
}
