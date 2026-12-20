/*
 * ag_mel_stft.cuh -- Fused GPU Audio Frontend (Whisper-large-v3 128-bin Slaney Mel).
 * Exact periodic Hann window (N=400), exact 400-pt rFFT (201 bins), exact int64
 * 200-sample single-reflection boundary map, single-chunk 2-kernel pipeline, and
 * two-pass bounded-memory long-form Pass 1 (global max) + Pass 2 (windowed Mel).
 */
#ifndef AG_MEL_STFT_CUH
#define AG_MEL_STFT_CUH

#include "ag_internal.cuh"
#include <cmath>

/* Exact Slaney Hz <-> Mel conversion matching HF transformers.audio_utils.mel_filter_bank */
static inline double ag_hz_to_mel_slaney(double f) {
  const double min_log_hz = 1000.0;
  const double min_log_mel = 15.0;
  const double logstep = 27.0 / std::log(6.4);
  if (f >= min_log_hz) return min_log_mel + std::log(f / min_log_hz) * logstep;
  return 3.0 * f / 200.0;
}

static inline double ag_mel_to_hz_slaney(double m) {
  const double min_log_hz = 1000.0;
  const double min_log_mel = 15.0;
  const double logstep = std::log(6.4) / 27.0;
  if (m >= min_log_mel) return min_log_hz * std::exp(logstep * (m - min_log_mel));
  return 200.0 * m / 3.0;
}

/* Populate Hann window [400], DFT cos/sin [201*400], and Slaney Mel [128*201] into host_stage and copy to A_persist */
static inline cudaError_t ag_init_mel_tables(AgEngine* eng) {
  const double pi = 3.14159265358979323846;
  float* h_hann = reinterpret_cast<float*>(eng->host_stage);
  float* h_cos = h_hann + 512;
  float* h_sin = h_cos + 201 * 400;
  float* h_mel = h_sin + 201 * 400;

  for (int n = 0; n < 400; ++n) {
    h_hann[n] = (float)(0.5 * (1.0 - std::cos(2.0 * pi * (double)n / 400.0)));
  }
  for (int k = 0; k < 201; ++k) {
    for (int n = 0; n < 400; ++n) {
      double ang = 2.0 * pi * (double)(k * n) / 400.0;
      h_cos[k * 400 + n] = (float)std::cos(ang);
      h_sin[k * 400 + n] = (float)std::sin(ang);
    }
  }
  /* 128 Slaney-normalized triangular filters over 201 FFT bins [0..8000 Hz] */
  double fft_freqs[201];
  for (int k = 0; k < 201; ++k) fft_freqs[k] = 8000.0 * (double)k / 200.0;
  double mel_min = ag_hz_to_mel_slaney(0.0);
  double mel_max = ag_hz_to_mel_slaney(8000.0);
  double f_pts[130];
  for (int m = 0; m < 130; ++m) {
    double ml = mel_min + (mel_max - mel_min) * (double)m / 129.0;
    f_pts[m] = ag_mel_to_hz_slaney(ml);
  }
  for (int m = 0; m < 128; ++m) {
    double f_lo = f_pts[m], f_mid = f_pts[m + 1], f_hi = f_pts[m + 2];
    double enorm = 2.0 / (f_hi - f_lo);
    for (int k = 0; k < 201; ++k) {
      double f = fft_freqs[k];
      double down = (f - f_lo) / (f_mid - f_lo);
      double up = (f_hi - f) / (f_hi - f_mid);
      double w = (down < up ? down : up);
      if (w < 0.0) w = 0.0;
      h_mel[m * 201 + k] = (float)(w * enorm);
    }
  }

  eng->dma_state = AG_DMA_IN_FLIGHT;
  cudaError_t ce = cudaMemcpyAsync(eng->p.hann_win, h_hann, 400 * 4, cudaMemcpyHostToDevice, eng->stream);
  if (ce != cudaSuccess) return ce;
  ce = cudaMemcpyAsync(eng->p.dft_cos, h_cos, 201 * 400 * 4, cudaMemcpyHostToDevice, eng->stream);
  if (ce != cudaSuccess) return ce;
  ce = cudaMemcpyAsync(eng->p.dft_sin, h_sin, 201 * 400 * 4, cudaMemcpyHostToDevice, eng->stream);
  if (ce != cudaSuccess) return ce;
  ce = cudaMemcpyAsync(eng->p.mel_fb, h_mel, 128 * 201 * 4, cudaMemcpyHostToDevice, eng->stream);
  return ce;
}

/* Exact single-reflection index for signed i in [-200, total-1+200] (requires total >= 201) */
__device__ __forceinline__ int64_t ag_reflect_idx(int64_t i, int64_t total) {
  if (i < 0) return -i;
  if (i >= total) return 2LL * (total - 1LL) - i;
  return i;
}

/*
 * Kernel 1 (Single-Chunk & Long-Form Unified):
 * Computes 201-bin power spectrum -> 128-bin log10 Mel for one frame per CTA.
 * Grid: (num_frames, batch_mb), Block: 256 threads.
 * Uses shared memory x_win[400] + pow_spec[201] (2.4 KiB SMEM, ultra-high occupancy).
 */
__global__ void ag_stft_mel_log10_kernel(
    const float* __restrict__ pcm,
    const float* __restrict__ hann,
    const float* __restrict__ dft_cos,
    const float* __restrict__ dft_sin,
    const float* __restrict__ mel_fb,
    float* __restrict__ log_mel_out, /* [B_mb, 128, num_frames] or nullptr in Pass 1 */
    float* __restrict__ item_max_out,/* [B_mb] atomicMax over log_mel */
    int32_t* __restrict__ item_fault,/* [B_total] */
    int64_t total_samples,
    int64_t chunk_origin,
    int32_t left_halo,
    int32_t buf_stride_samples,      /* 480000 for single-chunk, 0 for B=1 long-form */
    int32_t num_frames,
    int32_t item_base,
    int32_t out_frame_stride) {
  __shared__ float s_x[400];
  __shared__ float s_pow[201];
  __shared__ int s_nonfin;

  const int f = blockIdx.x;
  const int bm = blockIdx.y;
  const int tid = threadIdx.x;
  if (f >= num_frames) return;
  if (tid == 0) s_nonfin = 0;
  __syncthreads();

  const float* src = pcm + (int64_t)bm * (int64_t)buf_stride_samples;
  const int64_t frame_center = chunk_origin + (int64_t)f * 160LL;
  const int64_t buf_origin = chunk_origin - (int64_t)left_halo;

  /* 1. Load 400 windowed samples with exact int64 reflect padding & finite/range check */
  for (int n = tid; n < 400; n += blockDim.x) {
    int64_t gi = ag_reflect_idx(frame_center + (int64_t)n - 200LL, total_samples);
    float v = src[gi - buf_origin];
    if (!isfinite(v) || fabsf(v) > 1.0e6f) {
      atomicExch(&s_nonfin, 1);
      v = 0.0f;
    }
    s_x[n] = v * hann[n];
  }
  __syncthreads();

  /* 2. Exact 201-bin rFFT magnitude-squared (1 thread per bin k=0..200) */
  if (tid < 201) {
    float re = 0.0f, im = 0.0f;
    const float* ck = dft_cos + tid * 400;
    const float* sk = dft_sin + tid * 400;
    #pragma unroll 4
    for (int n = 0; n < 400; ++n) {
      float xn = s_x[n];
      re = fmaf(xn, ck[n], re);
      im = fmaf(-xn, sk[n], im);
    }
    float p = re * re + im * im;
    if (!isfinite(p)) {
      atomicExch(&s_nonfin, 1);
      p = 0.0f;
    }
    s_pow[tid] = p;
  }
  __syncthreads();

  /* 3. 128-bin Slaney Mel filterbank + log10(max(val, 1e-10)) + block max */
  float my_max = -1.0e30f;
  if (tid < 128) {
    const float* fm = mel_fb + tid * 201;
    float acc = 0.0f;
    for (int k = 0; k < 201; ++k) acc = fmaf(fm[k], s_pow[k], acc);
    float lg = -10.0f;
    if (!isfinite(acc)) {
      atomicExch(&s_nonfin, 1);
    } else {
      lg = log10f(fmaxf(acc, 1.0e-10f));
      if (!isfinite(lg)) {
        atomicExch(&s_nonfin, 1);
        lg = -10.0f;
      }
    }
    if (log_mel_out != nullptr) {
      log_mel_out[((int64_t)bm * 128LL + (int64_t)tid) * (int64_t)out_frame_stride + f] = lg;
    }
    my_max = lg;
  }
  /* Warp + block max across threads 0..127 */
  for (int off = 16; off > 0; off >>= 1) {
    my_max = fmaxf(my_max, __shfl_down_sync(0xffffffffu, my_max, off));
  }
  __shared__ float s_wmax[4];
  if ((tid & 31) == 0 && tid < 128) s_wmax[tid >> 5] = my_max;
  __syncthreads();
  if (tid == 0) {
    if (s_nonfin) atomicExch(&item_fault[item_base + bm], 1);
    float bmax = fmaxf(fmaxf(s_wmax[0], s_wmax[1]), fmaxf(s_wmax[2], s_wmax[3]));
    /* IEEE-754 float atomicMax for arbitrary signed floats */
    int* addr = reinterpret_cast<int*>(&item_max_out[bm]);
    int old = *addr, assumed;
    do {
      assumed = old;
      float cur = __int_as_float(assumed);
      if (cur >= bmax) break;
      old = atomicCAS(addr, assumed, __float_as_int(bmax));
    } while (assumed != old);
  }
}

/*
 * Kernel 2: Clamp (max(x, m_max - 8.0) + 4.0) / 4.0, cast to FP16 into H0 [B, 128, 3000],
 * and right-pad partial long-form windows [valid_frames..3000) with exact 0.0.
 */
__global__ void ag_mel_norm_f16_kernel(
    const float* __restrict__ log_mel, /* [B_mb, 128, valid_frames] */
    const float* __restrict__ m_max,   /* [B_mb] (or nullptr if use_scalar_m) */
    float scalar_m_global,
    bool use_scalar_m,
    half* __restrict__ out_h0,         /* [B_total, 128, 3000] */
    int32_t item_base,
    int32_t b_mb,
    int32_t valid_frames) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t total = (int64_t)b_mb * 128LL * 3000LL;
  if (idx >= total) return;
  const int f = (int)(idx % 3000LL);
  const int64_t rem = idx / 3000LL;
  const int m = (int)(rem % 128LL);
  const int bm = (int)(rem / 128LL);
  half h = __float2half_rn(0.0f);
  if (f < valid_frames) {
    float mm = use_scalar_m ? scalar_m_global : m_max[bm];
    float v = log_mel[((int64_t)bm * 128LL + m) * (int64_t)valid_frames + f];
    float normed = (fmaxf(v, mm - 8.0f) + 4.0f) * 0.25f;
    h = __float2half_rn(normed);
  }
  out_h0[((int64_t)(item_base + bm) * 128LL + m) * 3000LL + f] = h;
}

__global__ void ag_init_f32_array_kernel(float* dst, float val, int n) {
  int i = blockIdx.x * blockDim.x + threadIdx.x;
  if (i < n) dst[i] = val;
}

#endif /* AG_MEL_STFT_CUH */
