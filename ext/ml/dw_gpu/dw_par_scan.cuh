#ifndef DW_PAR_SCAN_CUH
#define DW_PAR_SCAN_CUH

#include "dw_arch_common.cuh"

/* Wave-chunked 2-level parallel exclusive prefix scan (128 CTAs x 256 threads = 32768 elems/wave).
 * Scratch lives inside R3 reserved tail [512..2047] (carry at +512, 128 block sums at +1024),
 * so it NEVER aliases DwCtrlBlock [0..63] or any R4 scratch buffer. */
#define DW_SCAN_WAVE_BLKS 128u
#define DW_SCAN_WAVE_ELEMS (DW_SCAN_WAVE_BLKS * 256u)

static __device__ __forceinline__ uint64_t dw_blk_excl_scan_256(uint64_t val,
                                                                uint64_t *s_buf,
                                                                uint64_t *out_tot) {
  uint32_t tid = threadIdx.x;
  s_buf[tid] = val;
  __syncthreads();
  for (uint32_t off = 1u; off < 256u; off <<= 1) {
    uint64_t v = (tid >= off) ? s_buf[tid - off] : 0ULL;
    __syncthreads();
    s_buf[tid] += v;
    __syncthreads();
  }
  if (out_tot != nullptr) *out_tot = s_buf[255];
  return (tid == 0u) ? 0ULL : s_buf[tid - 1u];
}

/* Mode 0: u64 -> u64; Mode 1: u32 -> u32 (dual-write out2); Mode 2: u32 -> u64 */
static __global__ void dw_wave_scan_local_kernel(
    const void *in_arr, void *out_arr, uint64_t base, uint64_t n, uint32_t mode,
    uint64_t *blk_sums, int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint64_t s_buf[256];
  uint64_t idx = base + (uint64_t)blockIdx.x * 256u + (uint64_t)threadIdx.x;
  uint64_t v = 0ULL;
  if (idx < n) {
    v = (mode == 0u) ? ((const uint64_t *)in_arr)[idx]
                     : (uint64_t)((const uint32_t *)in_arr)[idx];
  }
  uint64_t tot = 0ULL;
  uint64_t ex = dw_blk_excl_scan_256(v, s_buf, &tot);
  if (idx < n) {
    if (mode == 1u) ((uint32_t *)out_arr)[idx] = (uint32_t)ex;
    else ((uint64_t *)out_arr)[idx] = ex;
  }
  if (threadIdx.x == 0u) blk_sums[blockIdx.x] = tot;
}

static __global__ void dw_wave_scan_blks_kernel(uint64_t *blk_sums, uint32_t n_blks,
                                                uint64_t *carry, uint64_t *final_tot_opt,
                                                uint32_t is_last_wave,
                                                int early_exit_warmup) {
  if (early_exit_warmup) return;
  __shared__ uint64_t s_buf[256];
  __shared__ uint64_t s_c0;
  uint32_t tid = threadIdx.x;
  if (tid == 0u) s_c0 = *carry;
  uint64_t v = (tid < n_blks) ? blk_sums[tid] : 0ULL;
  uint64_t tot = 0ULL;
  uint64_t ex = dw_blk_excl_scan_256(v, s_buf, &tot);
  uint64_t c0 = s_c0;
  if (tid < n_blks) blk_sums[tid] = c0 + ex;
  __syncthreads();
  if (tid == 0u) {
    uint64_t next_c = c0 + tot;
    *carry = next_c;
    if (is_last_wave && final_tot_opt != nullptr) *final_tot_opt = next_c;
  }
}

static __global__ void dw_wave_scan_add_kernel(void *out_arr, void *out2_opt,
                                               uint64_t base, uint64_t n,
                                               uint32_t mode, const uint64_t *blk_sums,
                                               int early_exit_warmup) {
  if (early_exit_warmup) return;
  uint64_t idx = base + (uint64_t)blockIdx.x * 256u + (uint64_t)threadIdx.x;
  if (idx >= n) return;
  uint64_t add = blk_sums[blockIdx.x];
  if (mode == 1u) {
    uint32_t val = ((uint32_t *)out_arr)[idx] + (uint32_t)add;
    ((uint32_t *)out_arr)[idx] = val;
    if (out2_opt != nullptr) ((uint32_t *)out2_opt)[idx] = val;
  } else {
    ((uint64_t *)out_arr)[idx] += add;
  }
}

static __global__ void dw_scan_cap_check_kernel(const uint64_t *total_ptr,
                                                uint64_t out_cap,
                                                DwCtrlBlock *ctrl,
                                                int early_exit_warmup) {
  if (early_exit_warmup) return;
  if (blockIdx.x == 0u && threadIdx.x == 0u) {
    uint64_t tot = *total_ptr;
    if (tot > out_cap) {
      ctrl->device_required_cap = tot;
      ctrl->device_err_word = (uint32_t)DW_ERR_OUT_CAPACITY;
    }
  }
}

static inline cudaError_t dw_par_scan_launch(
    const void *in_arr, void *out_arr, void *out2_opt, uint64_t n,
    uint32_t mode, uint64_t *final_tot_opt, uint8_t *r3_base, cudaStream_t st) {
  uint64_t *carry = (uint64_t *)(r3_base + 512u);
  uint64_t *blk_sums = (uint64_t *)(r3_base + 1024u);
  cudaError_t ce = cudaMemsetAsync(carry, 0, 8u, st);
  if (ce != cudaSuccess) return ce;
  if (n == 0u) {
    if (final_tot_opt != nullptr) ce = cudaMemsetAsync(final_tot_opt, 0, 8u, st);
    return ce;
  }
  for (uint64_t base = 0u; base < n && ce == cudaSuccess; base += DW_SCAN_WAVE_ELEMS) {
    uint64_t rem = n - base;
    uint64_t chunk = (rem < DW_SCAN_WAVE_ELEMS) ? rem : DW_SCAN_WAVE_ELEMS;
    uint32_t n_blks = (uint32_t)((chunk + 255u) / 256u);
    uint32_t is_last = (base + chunk >= n) ? 1u : 0u;
    dw_wave_scan_local_kernel<<<n_blks, 256, 0, st>>>(
        in_arr, out_arr, base, n, mode, blk_sums, 0);
    ce = cudaGetLastError();
    if (ce == cudaSuccess) {
      dw_wave_scan_blks_kernel<<<1, 256, 0, st>>>(
          blk_sums, n_blks, carry, final_tot_opt, is_last, 0);
      ce = cudaGetLastError();
    }
    if (ce == cudaSuccess) {
      dw_wave_scan_add_kernel<<<n_blks, 256, 0, st>>>(
          out_arr, out2_opt, base, n, mode, blk_sums, 0);
      ce = cudaGetLastError();
    }
  }
  return ce;
}

static inline void dw_warmup_par_scan(cudaStream_t st) {
  dw_wave_scan_local_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, 0, 0, nullptr, 1);
  dw_wave_scan_blks_kernel<<<1, 256, 0, st>>>(nullptr, 0, nullptr, nullptr, 0, 1);
  dw_wave_scan_add_kernel<<<1, 256, 0, st>>>(nullptr, nullptr, 0, 0, 0, nullptr, 1);
  dw_scan_cap_check_kernel<<<1, 1, 0, st>>>(nullptr, 0, nullptr, 1);
}

#endif /* DW_PAR_SCAN_CUH */
