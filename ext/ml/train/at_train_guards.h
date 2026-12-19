#ifndef ALIEN_TRAIN_GUARDS_H
#define ALIEN_TRAIN_GUARDS_H

/* Shared C11 / C++17 / CUDA production guards included directly by at_flash_attn.cuh,
 * at_engine_ffi.cuh, at_engine.cu, and host whitebox tests (zero hand-copied mirrors). */

#include <math.h>
#include <stdint.h>
#include <string.h>

#ifdef __CUDACC__
#define AT_HD_INLINE static __host__ __device__ __forceinline__
#else
#define AT_HD_INLINE static inline
#endif

#define AT_FFI_MAX_HANDLES 64

AT_HD_INLINE float at_fa_qnan_f32(void) {
#ifdef __CUDA_ARCH__
    return __int_as_float(0x7fc00000);
#else
    uint32_t u = 0x7fc00000u;
    float f = 0.0f;
    memcpy(&f, &u, sizeof(f));
    return f;
#endif
}

/* Propagates NaN (never silently drops NaN in favor of a finite or -INFINITY peer). */
AT_HD_INLINE float at_fa_fmax_nan(float a, float b) {
    return (a >= b || isnan(a)) ? a : b;
}

AT_HD_INLINE float at_fa_exp_shifted(float x) {
#ifdef __CUDA_ARCH__
    float r;
    asm("ex2.approx.ftz.f32 %0, %1;" : "=f"(r) : "f"(x * 1.4426950408889634f));
    return r;
#else
    return expf(x);
#endif
}

/* Online softmax tile state advance: returns alpha rescale factor and updates *m_io and *has_out.
 * Empty masked-out tile (-INFINITY) makes zero state advance; NaN and +Inf propagate. */
AT_HD_INLINE float at_fa_tile_advance(float tile_m, float *m_io, int *has_out) {
    const float old_m = *m_io;
    const int has = (tile_m != -INFINITY) ? 1 : 0;
    const float new_m = has ? at_fa_fmax_nan(old_m, tile_m) : old_m;
    const float alpha = (has && old_m != -INFINITY) ? at_fa_exp_shifted(old_m - new_m)
                                                    : (has ? 0.0f : 1.0f);
    *m_io = new_m;
    *has_out = has;
    return alpha;
}

/* Per-element unnormalized softmax weight p = exp(score - row_m) for non-masked scores. */
AT_HD_INLINE float at_fa_score_prob(int has, float score, float row_m) {
    return (has && score != -INFINITY) ? at_fa_exp_shifted(score - row_m) : 0.0f;
}

/* Row normalization factor 1/l: non-finite l (NaN/+Inf) maps to qNaN, never 0.0f. */
AT_HD_INLINE float at_fa_inv_l(float l_val) {
    return (!isfinite(l_val)) ? at_fa_qnan_f32() : ((l_val > 0.0f) ? (1.0f / l_val) : 0.0f);
}

/* Row log-sum-exp denominator log(l): non-finite l (NaN/+Inf) maps to qNaN, never 0.0f. */
AT_HD_INLINE float at_fa_log_l(float l_val) {
    return (!isfinite(l_val)) ? at_fa_qnan_f32() : ((l_val > 0.0f) ? logf(l_val) : 0.0f);
}

/* Overflow-safe 64-bit grid computation for k_fa2_bwd_preprocess. */
AT_HD_INLINE uint32_t at_fa2_bwd_prep_grid(int B, int n_h, int T, int Dh) {
    const uint64_t total_rows = (uint64_t)B * (uint64_t)n_h * (uint64_t)T;
    const uint64_t heads_per_cta = (Dh == 64) ? 16ULL : 8ULL;
    return (uint32_t)((total_rows + heads_per_cta - 1ULL) / heads_per_cta);
}

/* Encodes an FFI engine slot index and generation into a positive 48-bit handle. */
AT_HD_INLINE int64_t at_ffi_encode_handle(int idx, uint32_t gen) {
    return (int64_t)(((uint64_t)gen << 16) | (uint64_t)(idx & 0xffff));
}

/* Decodes an FFI engine handle, rejecting non-positive handles and non-zero high 16 bits. */
AT_HD_INLINE int at_ffi_decode_handle(int64_t h, int *out_idx, uint32_t *out_gen) {
    if (h <= 0) return 0;
    uint64_t u = (uint64_t)h;
    if ((u >> 48) != 0ULL) return 0;
    int idx = (int)(u & 0xffffULL);
    uint32_t gen = (uint32_t)(u >> 16);
    if (idx < 0 || idx >= AT_FFI_MAX_HANDLES || gen == 0u) return 0;
    *out_idx = idx;
    *out_gen = gen;
    return 1;
}

/* Normalizes 64-bit sync_after to 0/1 without 64-to-32 truncation (e.g. (1LL << 32) -> 1). */
AT_HD_INLINE int32_t at_ffi_norm_sync_after(int64_t sync_after) {
    return (sync_after != 0) ? 1 : 0;
}

/* Validates double learning rate before float narrowing (rejects NaN, +/-Inf, and -1e-50). */
AT_HD_INLINE int at_ffi_valid_lr_f64(double lr) {
    return (isfinite(lr) && lr >= 0.0) ? 1 : 0;
}

/* Returns 1 iff device bind succeeded, engine is not poisoned, and both H2D & compute stream
 * synchronizations succeeded; otherwise 0 (caller must quarantine active host/device allocations). */
AT_HD_INLINE int at_engine_destroy_sync_ok(int dev_ok, int was_poisoned, int h2d_sync_ok, int compute_sync_ok) {
    return (dev_ok && !was_poisoned && h2d_sync_ok && compute_sync_ok) ? 1 : 0;
}

#endif /* ALIEN_TRAIN_GUARDS_H */
