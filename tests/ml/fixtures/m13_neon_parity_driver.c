/* tests/ml/fixtures/m13_neon_parity_driver.c -- Razor-thin C11 ABI bridge for m13_neon_parity_driver.aln.
 * Exports rt_neon_ops.h + rt_metal_ops.h wrappers (also exercised by AArch64 cross-compile + sdot asm check). */
#define _GNU_SOURCE
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <unistd.h>
#include "ext/ml/rt_neon_ops.h"
#include "ext/ml/rt_metal_ops.h"

int m13_is_aarch64(void) {
#if defined(__aarch64__)
    return 1;
#else
    return 0;
#endif
}
int m13_is_apple(void) {
#if defined(__APPLE__)
    return 1;
#else
    return 0;
#endif
}
int m13_has_dotprod(void) { return rt_neon_has_dotprod() ? 1 : 0; }
uint32_t m13_f32_bits(float f) { return rt_neon_f32_bits(f); }

void *m13_guard_alloc(size_t nb, void **base_out, size_t *len_out) {
    long ps = sysconf(_SC_PAGESIZE);
    size_t pg = ps > 0 ? (size_t)ps : 4096u;
    size_t dp = (nb + pg - 1u) / pg;
    if (dp == 0) dp = 1;
    size_t ml = (dp + 1u) * pg;
    void *b = mmap(NULL, ml, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (b == MAP_FAILED) return NULL;
    if (mprotect((uint8_t *)b + dp * pg, pg, PROT_NONE) != 0) { munmap(b, ml); return NULL; }
    *base_out = b; *len_out = ml;
    return (uint8_t *)b + dp * pg - nb;
}
void m13_guard_free(void *base, size_t len) { if (base) munmap(base, len); }

void m13_gemv_f32(const float *a, const float *b, float *y, int64_t n, int64_t k, int tb) { rt_neon_gemv_f32(a, b, y, n, k, tb != 0); }
void m13_gemm_f32(const float *a, const float *b, float *c, int64_t m, int64_t n, int64_t k, int ta, int tb) { rt_neon_gemm_f32(a, b, c, m, n, k, ta != 0, tb != 0); }
void m13_q8_0_gemm_f32(const float *a, const int8_t *w, const float *s, float *c, int64_t m, int64_t n, int64_t k) { rt_neon_q8_0_gemm_f32(a, w, s, c, m, n, k); }
void m13_q8_0_gemv_f32(const float *a, const int8_t *w, const float *s, float *y, int64_t n, int64_t k) { rt_neon_q8_0_gemv_f32(a, w, s, y, n, k); }
int32_t m13_sdot_i8_row(const int8_t *a, const int8_t *w, int64_t k) { return rt_neon_sdot_i8_row(a, w, k); }
int64_t m13_sdot_i8_row_i64(const int8_t *a, const int8_t *w, int64_t k) { return rt_neon_sdot_i8_row_i64(a, w, k); }
void m13_q8_sdot_gemm_f32(const int8_t *aq, const float *sa, const int8_t *w, const float *sw, float *c, int64_t m, int64_t n, int64_t k) { rt_neon_q8_sdot_gemm_f32(aq, sa, w, sw, c, m, n, k); }
void m13_q8_sdot_gemv_f32(const int8_t *aq, float sa, const int8_t *w, const float *sw, float *y, int64_t n, int64_t k) { rt_neon_q8_sdot_gemv_f32(aq, sa, w, sw, y, n, k); }
int m13_quant_row_q8(const float *in, int8_t *out, int64_t k, float *sc) { return rt_neon_quantize_row_q8_s8(in, out, k, sc) ? 1 : 0; }
void m13_q4_gemm_f32(const float *a, const uint8_t *w, const float *s, float *c, int64_t m, int64_t n, int64_t k, int64_t g) { rt_neon_q4_g32_gemm_f32(a, w, s, c, m, n, k, g); }
void m13_q4_gemv_f32(const float *a, const uint8_t *w, const float *s, float *y, int64_t n, int64_t k, int64_t g) { rt_neon_q4_g32_gemv_f32(a, w, s, y, n, k, g); }
void m13_q4_sdot_gemv_f32(const int8_t *aq, const float *as, const uint8_t *w, const float *ws, float *y, int64_t n, int64_t k) { rt_neon_q4_g32_sdot_gemv_f32(aq, as, w, ws, y, n, k); }
void m13_rmsnorm_f32(const float *x, const float *w, float *y, int64_t r, int64_t d, float eps) { rt_neon_rmsnorm_f32(x, w, y, r, d, eps); }
void m13_layernorm_f32(const float *x, const float *w, const float *b, float *y, int64_t r, int64_t d, float eps) { rt_neon_layernorm_f32(x, w, b, y, r, d, eps); }
void m13_softmax_f32(const float *x, float *y, int64_t r, int64_t d) { rt_neon_softmax_f32(x, y, r, d); }
void m13_silu_f32(const float *x, float *y, int64_t n) { rt_neon_silu_f32(x, y, n); }
void m13_silu_mul_f32(const float *a, const float *b, float *y, int64_t n) { rt_neon_silu_mul_f32(a, b, y, n); }
void m13_gelu_f32(const float *x, float *y, int64_t n) { rt_neon_gelu_f32(x, y, n); }
void m13_gelu_tanh_f32(const float *x, float *y, int64_t n) { rt_neon_gelu_tanh_f32(x, y, n); }
float m13_silu_sc(float x) { return rt_neon_silu_scalar_f32(x); }
float m13_gelu_sc(float x) { return rt_neon_gelu_scalar_f32(x); }
float m13_gelu_tanh_sc(float x) { return rt_neon_gelu_tanh_scalar_f32(x); }
void m13_rope_f32(const float *x, const float *c, const float *s, float *y, int64_t r, int64_t seq, int64_t d, int bwd) { rt_neon_rope_f32(x, c, s, y, r, seq, d, bwd != 0); }
void m13_rope_il_f32(const float *x, const float *c, const float *s, float *y, int64_t r, int64_t seq, int64_t d, int bwd) { rt_neon_rope_interleaved_f32(x, c, s, y, r, seq, d, bwd != 0); }
void m13_pa_dot4(const float *q, const float *k0, const float *k1, const float *k2, const float *k3, int64_t d, float *o4) { rt_neon_paged_attn_dot4_f32(q, k0, k1, k2, k3, d, &o4[0], &o4[1], &o4[2], &o4[3]); }
float m13_pa_dot(const float *q, const float *k, int64_t d) { return rt_neon_paged_attn_dot_f32(q, k, d); }
void m13_pa_head(const float *q, const float *kp, const float *vp, const int32_t *bt, int64_t nkv, int64_t kvh, int64_t bsz, int64_t d, int64_t kl, float sc, float *o) { rt_neon_paged_attn_head_f32(q, kp, vp, bt, nkv, kvh, bsz, d, kl, sc, o); }

const char *m13_metal_msl(void) { return rt_metal_msl_source(); }
int m13_metal_kcount(void) { return rt_metal_kernel_count(); }
const char *m13_metal_kname(int i) { return rt_metal_kernel_name(i); }
int m13_metal_avail(void) { return rt_metal_is_available() ? 1 : 0; }
int m13_metal_init(void **out, char *err, size_t esz) { return rt_metal_init((RtMetalCtx **)out, err, esz); }
void m13_metal_destroy(void *c) { rt_metal_destroy((RtMetalCtx *)c); }
int m13_metal_active(void *c) { return (int)rt_metal_active_handles((RtMetalCtx *)c); }
int m13_metal_alloc(void *c, size_t nb, uint64_t *h) { return rt_metal_alloc((RtMetalCtx *)c, nb, h); }
int m13_metal_free(void *c, uint64_t h) { return rt_metal_free((RtMetalCtx *)c, h); }
int m13_metal_upload(void *c, uint64_t h, const void *src, size_t nb) { return rt_metal_upload((RtMetalCtx *)c, h, src, nb); }
int m13_metal_download(void *c, uint64_t h, void *dst, size_t nb) { return rt_metal_download((RtMetalCtx *)c, h, dst, nb); }
int m13_metal_softmax(void *c, uint64_t x, uint64_t y, uint32_t r, uint32_t d) { return rt_metal_softmax_f32((RtMetalCtx *)c, x, y, r, d); }
const char *m13_metal_err(void *c) { return rt_metal_last_error((RtMetalCtx *)c); }
int m13_metal_stubs_check(void) {
    return (rt_metal_gemm_f32(NULL, 0, 0, 0, 1, 1, 1, false, false) == RT_METAL_ERR_UNAVAILABLE &&
            rt_metal_q8_0_gemv(NULL, 0, 0, 0, 0, 1, 1) == RT_METAL_ERR_UNAVAILABLE &&
            rt_metal_q4_g32_gemv(NULL, 0, 0, 0, 0, 1, 32, 32) == RT_METAL_ERR_UNAVAILABLE &&
            rt_metal_rmsnorm_f32(NULL, 0, 0, 0, 1, 1, 1e-5f) == RT_METAL_ERR_UNAVAILABLE &&
            rt_metal_rope_f32(NULL, 0, 0, 0, 0, 1, 1, 2, false) == RT_METAL_ERR_UNAVAILABLE &&
            rt_metal_softmax_f32(NULL, 0, 0, 1, 1) == RT_METAL_ERR_UNAVAILABLE &&
            rt_metal_causal_sdpa_f32(NULL, 0, 0, 0, 0, 1, 1, 1, 1, 1, 4, 0.5f, true) == RT_METAL_ERR_UNAVAILABLE &&
            rt_metal_swiglu_f32(NULL, 0, 0, 0, 1) == RT_METAL_ERR_UNAVAILABLE) ? 1 : 0;
}

#ifndef M13_ALN_ABI_ONLY
int main(void) {
#ifdef __ARM_FEATURE_DOTPROD
    execlp("./build/alien-run", "alien-run", "--lib-dir", "lib",
           "tests/ml/m13_aarch64_neon_metal_test.aln", "--", "--driver-only", "--dotprod", (char *)NULL);
#else
    execlp("./build/alien-run", "alien-run", "--lib-dir", "lib",
           "tests/ml/m13_aarch64_neon_metal_test.aln", "--", "--driver-only", (char *)NULL);
#endif
    perror("execlp alien-run");
    return 127;
}
#endif
