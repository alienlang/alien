#ifndef DW_ARCH_COMMON_CUH
#define DW_ARCH_COMMON_CUH

#include "dw_arena_manifest.h"
#include <cuda_bf16.h>
#include <cuda_fp16.h>
#include <cuda_runtime.h>
#include <float.h>

#define DW_STATUS_INVALID 0u
#define DW_STATUS_AGGREGATE 1u
#define DW_STATUS_PREFIX 2u

__device__ __forceinline__ uint32_t dw_ld_acquire_u32(const uint32_t *p) {
  uint32_t v = 0;
  asm volatile("ld.acquire.gpu.global.u32 %0, [%1];" : "=r"(v) : "l"(p) : "memory");
  return v;
}

__device__ __forceinline__ void dw_st_release_u32(uint32_t *p, uint32_t v) {
  asm volatile("st.release.gpu.global.u32 [%0], %1;" :: "l"(p), "r"(v) : "memory");
}

__device__ __forceinline__ uint64_t dw_mix64(uint64_t k, uint64_t seed) {
  uint64_t x = k ^ seed;
  x ^= x >> 33;
  x *= 0xff51afd7ed558ccdULL;
  x ^= x >> 33;
  x *= 0xc4ceb9fe1a85ec53ULL;
  x ^= x >> 33;
  return x;
}

__device__ __forceinline__ uint64_t dw_mix64_local(uint64_t k, uint64_t seed) {
  uint64_t x = (k ^ (seed * 0x9e3779b97f4a7c15ULL)) + 0xbf58476d1ce4e5b9ULL;
  x = (x ^ (x >> 30)) * 0xbf58476d1ce4e5b9ULL;
  x = (x ^ (x >> 27)) * 0x94d049bb133111ebULL;
  return x ^ (x >> 31);
}

__device__ __forceinline__ uint32_t dw_enc_f32_ieee(uint32_t b) {
  return (b & 0x80000000u) ? ~b : (b ^ 0x80000000u);
}

__device__ __forceinline__ uint32_t dw_dec_f32_ieee(uint32_t e) {
  return (e & 0x80000000u) ? (e ^ 0x80000000u) : ~e;
}

__device__ __forceinline__ uint32_t dw_canon_f32_bits(uint32_t b) {
  if ((b & 0x7FFFFFFFu) == 0u) return 0u;
  if ((b & 0x7F800000u) == 0x7F800000u && (b & 0x007FFFFFu) != 0u) {
    return 0x7FC00000u;
  }
  return b;
}

__device__ __forceinline__ uint32_t dw_enc_f32_sql(uint32_t b) {
  return dw_enc_f32_ieee(dw_canon_f32_bits(b));
}

__device__ __forceinline__ uint64_t dw_enc_f64_ieee(uint64_t b) {
  return (b & 0x8000000000000000ULL) ? ~b : (b ^ 0x8000000000000000ULL);
}

__device__ __forceinline__ uint64_t dw_dec_f64_ieee(uint64_t e) {
  return (e & 0x8000000000000000ULL) ? (e ^ 0x8000000000000000ULL) : ~e;
}

__device__ __forceinline__ uint64_t dw_canon_f64_bits(uint64_t b) {
  if ((b & 0x7FFFFFFFFFFFFFFFULL) == 0ULL) return 0ULL;
  if ((b & 0x7FF0000000000000ULL) == 0x7FF0000000000000ULL &&
      (b & 0x000FFFFFFFFFFFFFULL) != 0ULL) {
    return 0x7FF8000000000000ULL;
  }
  return b;
}

__device__ __forceinline__ uint64_t dw_enc_f64_sql(uint64_t b) {
  return dw_enc_f64_ieee(dw_canon_f64_bits(b));
}

__device__ __forceinline__ void dw_atomic_add_i128_i64(
    unsigned long long *lo, long long *hi, int64_t v) {
  unsigned long long uv = (unsigned long long)v;
  unsigned long long old_lo = atomicAdd(lo, uv);
  long long carry = 0;
  if (v >= 0) {
    if (old_lo + uv < old_lo) carry = 1;
  } else {
    if (old_lo + uv > old_lo) carry = -1;
  }
  if (carry != 0) atomicAdd((unsigned long long *)hi, (unsigned long long)carry);
}

__device__ __forceinline__ void dw_atomic_merge_i128(
    unsigned long long *dst_lo, long long *dst_hi,
    unsigned long long src_lo, long long src_hi) {
  unsigned long long old_lo = atomicAdd(dst_lo, src_lo);
  unsigned long long c = (old_lo + src_lo < old_lo) ? 1ULL : 0ULL;
  atomicAdd((unsigned long long *)dst_hi, (unsigned long long)src_hi + c);
}

__device__ __forceinline__ float dw_fp8_e4m3_to_f32(uint8_t x) {
  uint32_t s = (uint32_t)(x >> 7);
  uint32_t e = (uint32_t)((x >> 3) & 0xFu);
  uint32_t m = (uint32_t)(x & 0x7u);
  if (e == 15u && m == 7u) return __uint_as_float(0x7FC00000u);
  float val = 0.0f;
  if (e == 0u) {
    val = ldexpf((float)m, -9);
  } else {
    val = ldexpf(1.0f + (float)m * 0.125f, (int)e - 7);
  }
  return s ? -val : val;
}

__device__ __forceinline__ float dw_load_vec_elem_f32(
    const uint8_t *base, uint64_t idx, uint32_t vec_dtype) {
  switch (vec_dtype) {
    case DW_TYPE_F32:
      return ((const float *)base)[idx];
    case DW_TYPE_F16:
      return __half2float(((const __half *)base)[idx]);
    case DW_TYPE_BF16:
      return __bfloat162float(((const __nv_bfloat16 *)base)[idx]);
    case DW_TYPE_I8:
      return (float)(((const int8_t *)base)[idx]);
    case DW_TYPE_FP8_E4M3:
      return dw_fp8_e4m3_to_f32(base[idx]);
    default:
      return 0.0f;
  }
}

/* Complete 5-rank strict total comparator on (float score, uint32_t id) */
struct DwCand {
  float score;
  uint32_t id;
};

__device__ __host__ __forceinline__ uint32_t dw_cand_rank(
    float s, uint32_t id, uint32_t metric) {
  if (id == DW_NULL_ROW) return 4u;
  if (isnan(s)) return 3u;
  if (metric == DW_METRIC_L2) {
    if (isinf(s)) return (s < 0.0f) ? 0u : 2u;
    return 1u;
  } else {
    if (isinf(s)) return (s > 0.0f) ? 0u : 2u;
    return 1u;
  }
}

__device__ __host__ __forceinline__ bool dw_cand_better(
    DwCand a, DwCand b, uint32_t metric) {
  uint32_t ra = dw_cand_rank(a.score, a.id, metric);
  uint32_t rb = dw_cand_rank(b.score, b.id, metric);
  if (ra != rb) return ra < rb;
  if (ra == 1u) {
    float sa = (a.score == 0.0f) ? 0.0f : a.score;
    float sb = (b.score == 0.0f) ? 0.0f : b.score;
    if (sa != sb) return (metric == DW_METRIC_L2) ? (sa < sb) : (sa > sb);
  }
  return a.id < b.id;
}

__device__ __host__ __forceinline__ float dw_worst_score(uint32_t metric) {
  return (metric == DW_METRIC_L2) ? INFINITY : -INFINITY;
}

__device__ __forceinline__ float dw_warp_sum_f32(float v) {
  v += __shfl_down_sync(0xFFFFFFFFu, v, 16);
  v += __shfl_down_sync(0xFFFFFFFFu, v, 8);
  v += __shfl_down_sync(0xFFFFFFFFu, v, 4);
  v += __shfl_down_sync(0xFFFFFFFFu, v, 2);
  v += __shfl_down_sync(0xFFFFFFFFu, v, 1);
  return v;
}

__device__ __forceinline__ double dw_warp_sum_f64(double v) {
  v += __shfl_down_sync(0xFFFFFFFFu, v, 16);
  v += __shfl_down_sync(0xFFFFFFFFu, v, 8);
  v += __shfl_down_sync(0xFFFFFFFFu, v, 4);
  v += __shfl_down_sync(0xFFFFFFFFu, v, 2);
  v += __shfl_down_sync(0xFFFFFFFFu, v, 1);
  return v;
}

/* Compute exact norm (f32) and norm2 (f64) on device for uploaded vectors */
static __global__ void dw_compute_vec_norms_kernel(
    const uint8_t *vecs, const float *scales, float *out_norm,
    double *out_norm2, uint32_t n_vecs, uint32_t dim, uint32_t d_pad,
    uint32_t vec_dtype, int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint32_t row = blockIdx.x * (blockDim.x >> 5) + (threadIdx.x >> 5);
  uint32_t lane = threadIdx.x & 31u;
  if (row >= n_vecs) return;
  uint64_t base = (uint64_t)row * (uint64_t)d_pad;
  if (vec_dtype == DW_TYPE_F32) {
    /* Canonical 32-lane strided fmaf + warp binary tree for native FP32 */
    float acc = 0.0f;
    const float *fv = (const float *)vecs;
    for (uint32_t i = lane; i < d_pad; i += 32u) {
      float x = (i < dim) ? fv[base + i] : 0.0f;
      acc = fmaf(x, x, acc);
    }
    float s = dw_warp_sum_f32(acc);
    if (lane == 0u) {
      out_norm[row] = sqrtf(s);
      out_norm2[row] = (double)s;
    }
  } else {
    double sc = (double)scales[row];
    double acc = 0.0;
    for (uint32_t i = lane; i < dim; i += 32u) {
      double x = sc * (double)dw_load_vec_elem_f32(vecs, base + i, vec_dtype);
      acc += x * x;
    }
    double s = dw_warp_sum_f64(acc);
    if (lane == 0u) {
      out_norm2[row] = s;
      out_norm[row] = (float)sqrt(s);
    }
  }
}

#endif /* DW_ARCH_COMMON_CUH */
