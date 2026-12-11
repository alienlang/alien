// bench/audio_rt/bench_opus_ref.c -- Matched reference benchmark driver linking pinned upstream `libopus` 1.5.2
// (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md sections 3.2 and 8; amended Base section 10.3).
//
// Generates the deterministic 60-frame (1.2 s @ 48 kHz) speech+music corpus and `libopus`-encoded bitstreams
// into `--dir <work>` (default `/tmp/adsp_opus_p3_a5ea/bench_corpus`), then runs 3 interleaved warm rounds
// (default warmup=1000, iters=10000 frames) reporting median/p99/max us per 20 ms frame, RTF, and SNR.

#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "opus.h"

#define CORPUS_FRAMES 60
#define FRAME_SAMPLES 960

static double now_us(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1e6 + (double)ts.tv_nsec * 1e-3;
}

static int cmp_double(const void* a, const void* b) {
  double x = *(const double*)a, y = *(const double*)b;
  return (x < y) ? -1 : (x > y ? 1 : 0);
}

// Deterministic 48 kHz speech+music corpus sample matching `bench_opus.aln`.
static double corpus_sample(int idx, int ch, int voice) {
  double t = (double)idx / 48000.0;
  double env = 0.65 + 0.35 * sin(2.0 * M_PI * 2.5 * t);
  if (voice) {
    double f0 = 135.0 + 15.0 * sin(2.0 * M_PI * 1.5 * t);
    double v = 0.25 * sin(2.0 * M_PI * f0 * t) + 0.18 * sin(2.0 * M_PI * 2.0 * f0 * t) +
               0.12 * sin(2.0 * M_PI * 4.0 * f0 * t);
    return env * (ch == 0 ? v : 0.9 * v + 0.08 * sin(2.0 * M_PI * 420.0 * t));
  }
  double m0 = 0.22 * sin(2.0 * M_PI * 220.0 * t) + 0.17 * sin(2.0 * M_PI * 440.0 * t) +
              0.13 * sin(2.0 * M_PI * 880.0 * t) + 0.09 * sin(2.0 * M_PI * 2100.0 * t) +
              0.06 * sin(2.0 * M_PI * 5400.0 * t) + 0.03 * sin(2.0 * M_PI * 9800.0 * t);
  double m1 = 0.20 * sin(2.0 * M_PI * 277.18 * t) + 0.15 * sin(2.0 * M_PI * 554.37 * t) +
              0.11 * sin(2.0 * M_PI * 1320.0 * t) + 0.08 * sin(2.0 * M_PI * 3200.0 * t) +
              0.04 * sin(2.0 * M_PI * 7600.0 * t);
  return env * (ch == 0 ? m0 : m1);
}

static void bench_mode(const char* dir, const char* tag, int ch, int app, int sig, int br, int bw,
                       int voice, int warmup, int iters, int rounds) {
  int err = 0;
  OpusEncoder* enc = opus_encoder_create(48000, ch, app, &err);
  opus_encoder_ctl(enc, OPUS_SET_SIGNAL(sig));
  opus_encoder_ctl(enc, OPUS_SET_BITRATE(br));
  opus_encoder_ctl(enc, OPUS_SET_MAX_BANDWIDTH(bw));
  opus_encoder_ctl(enc, OPUS_SET_COMPLEXITY(5));
  opus_encoder_ctl(enc, OPUS_SET_VBR(0));
  int lookahead = 0;
  opus_encoder_ctl(enc, OPUS_GET_LOOKAHEAD(&lookahead));

  OpusDecoder* dec = opus_decoder_create(48000, ch, &err);

  float* pcm_in = (float*)calloc((size_t)CORPUS_FRAMES * FRAME_SAMPLES * ch, sizeof(float));
  float* pcm_out = (float*)calloc((size_t)CORPUS_FRAMES * FRAME_SAMPLES * ch, sizeof(float));
  unsigned char pkts[CORPUS_FRAMES][1276];
  int pkt_lens[CORPUS_FRAMES];

  for (int f = 0; f < CORPUS_FRAMES; f++) {
    for (int i = 0; i < FRAME_SAMPLES; i++) {
      for (int c = 0; c < ch; c++) {
        pcm_in[(f * FRAME_SAMPLES + i) * ch + c] = (float)corpus_sample(f * FRAME_SAMPLES + i, c, voice);
      }
    }
  }

  // Encode corpus & save reference bitstreams + reference int16 PCM for `bench_opus.aln` + `opus_compare`.
  char p_bin[512], p_s16[512], p_in16[512];
  snprintf(p_bin, sizeof(p_bin), "%s/%s.bin", dir, tag);
  snprintf(p_s16, sizeof(p_s16), "%s/%s_ref.s16", dir, tag);
  snprintf(p_in16, sizeof(p_in16), "%s/%s_in.s16", dir, tag);
  FILE* fb = fopen(p_bin, "wb");
  FILE* fs = fopen(p_s16, "wb");
  FILE* fi = fopen(p_in16, "wb");

  double sp = 0.0, ep = 0.0;
  for (int f = 0; f < CORPUS_FRAMES; f++) {
    pkt_lens[f] = opus_encode_float(enc, pcm_in + f * FRAME_SAMPLES * ch, FRAME_SAMPLES, pkts[f], 1276);
    int ns = opus_decode_float(dec, pkts[f], pkt_lens[f], pcm_out + f * FRAME_SAMPLES * ch, FRAME_SAMPLES, 0);
    if (pkt_lens[f] <= 0 || ns != FRAME_SAMPLES) {
      fprintf(stderr, "[FAIL] bench_opus_ref %s frame %d\n", tag, f);
      exit(1);
    }
    if (fb) {
      fwrite(&pkt_lens[f], 4, 1, fb);
      fwrite(pkts[f], 1, (size_t)pkt_lens[f], fb);
    }
    for (int i = 0; i < FRAME_SAMPLES; i++) {
      for (int c = 0; c < ch; c++) {
        double g = pcm_out[(f * FRAME_SAMPLES + i) * ch + c];
        int ref_idx = f * FRAME_SAMPLES + i - lookahead;
        double r = (ref_idx >= 0) ? corpus_sample(ref_idx, c, voice) : 0.0;
        if (f >= 4) {
          sp += r * r;
          ep += (r - g) * (r - g);
        }
        if (fs && fi && f >= 4) {
          int16_t sg = (int16_t)lrint(fmax(-32768.0, fmin(32767.0, g * 32768.0)));
          int16_t sr = (int16_t)lrint(fmax(-32768.0, fmin(32767.0, r * 32768.0)));
          fwrite(&sg, 2, 1, fs);
          fwrite(&sr, 2, 1, fi);
          if (ch == 1) {
            fwrite(&sg, 2, 1, fs);
            fwrite(&sr, 2, 1, fi);
          }
        }
      }
    }
  }
  if (fb) fclose(fb);
  if (fs) fclose(fs);
  if (fi) fclose(fi);
  double snr = 10.0 * log10((sp + 1e-18) / (ep + 1e-18));

  // Warmup + timed rounds (decode and encode).
  double* dec_ts = (double*)calloc((size_t)iters * rounds, sizeof(double));
  double* enc_ts = (double*)calloc((size_t)iters * rounds, sizeof(double));
  float tmp_out[FRAME_SAMPLES * 2];
  unsigned char tmp_pkt[1276];

  for (int i = 0; i < warmup; i++) {
    int f = i % CORPUS_FRAMES;
    (void)opus_decode_float(dec, pkts[f], pkt_lens[f], tmp_out, FRAME_SAMPLES, 0);
    (void)opus_encode_float(enc, pcm_in + f * FRAME_SAMPLES * ch, FRAME_SAMPLES, tmp_pkt, 1276);
  }
  for (int r = 0; r < rounds; r++) {
    for (int i = 0; i < iters; i++) {
      int f = i % CORPUS_FRAMES;
      double t0 = now_us();
      (void)opus_decode_float(dec, pkts[f], pkt_lens[f], tmp_out, FRAME_SAMPLES, 0);
      double t1 = now_us();
      dec_ts[r * iters + i] = t1 - t0;

      double t2 = now_us();
      (void)opus_encode_float(enc, pcm_in + f * FRAME_SAMPLES * ch, FRAME_SAMPLES, tmp_pkt, 1276);
      double t3 = now_us();
      enc_ts[r * iters + i] = t3 - t2;
    }
  }

  int tot = iters * rounds;
  qsort(dec_ts, (size_t)tot, sizeof(double), cmp_double);
  qsort(enc_ts, (size_t)tot, sizeof(double), cmp_double);
  double dec_med = dec_ts[tot / 2], dec_p99 = dec_ts[(int)(tot * 0.99)], dec_max = dec_ts[tot - 1];
  double enc_med = enc_ts[tot / 2], enc_p99 = enc_ts[(int)(tot * 0.99)], enc_max = enc_ts[tot - 1];

  printf("libopus 1.5.2 [%-10s] ch=%d br=%6d | DEC med=%6.2f us p99=%6.2f us (%.0fx RT) | "
         "ENC med=%6.2f us p99=%6.2f us (%.0fx RT) | SNR=%5.2f dB\n",
         tag, ch, br, dec_med, dec_p99, 20000.0 / dec_med, enc_med, enc_p99, 20000.0 / enc_med, snr);
  (void)dec_max;
  (void)enc_max;

  free(dec_ts);
  free(enc_ts);
  free(pcm_in);
  free(pcm_out);
  opus_encoder_destroy(enc);
  opus_decoder_destroy(dec);
}

int main(int argc, char** argv) {
  const char* dir = "/tmp/adsp_opus_p3_a5ea/bench_corpus";
  int warmup = 1000, iters = 10000, rounds = 3;
  for (int i = 1; i + 1 < argc; i += 2) {
    if (strcmp(argv[i], "--dir") == 0) dir = argv[i + 1];
    else if (strcmp(argv[i], "--warmup") == 0) warmup = atoi(argv[i + 1]);
    else if (strcmp(argv[i], "--iters") == 0) iters = atoi(argv[i + 1]);
    else if (strcmp(argv[i], "--rounds") == 0) rounds = atoi(argv[i + 1]);
  }
  printf("=== bench_opus_ref (libopus 1.5.2, complexity=5, warmup=%d iters=%d rounds=%d) ===\n",
         warmup, iters, rounds);
  bench_mode(dir, "celt64m", 1, OPUS_APPLICATION_AUDIO, OPUS_SIGNAL_MUSIC, 64000, OPUS_BANDWIDTH_FULLBAND, 0, warmup, iters, rounds);
  bench_mode(dir, "celt128s", 2, OPUS_APPLICATION_AUDIO, OPUS_SIGNAL_MUSIC, 128000, OPUS_BANDWIDTH_FULLBAND, 0, warmup, iters, rounds);
  bench_mode(dir, "silk16m", 1, OPUS_APPLICATION_VOIP, OPUS_SIGNAL_VOICE, 16000, OPUS_BANDWIDTH_WIDEBAND, 1, warmup, iters, rounds);
  bench_mode(dir, "hyb48m", 1, OPUS_APPLICATION_VOIP, OPUS_SIGNAL_VOICE, 48000, OPUS_BANDWIDTH_FULLBAND, 0, warmup, iters, rounds);
  return 0;
}
