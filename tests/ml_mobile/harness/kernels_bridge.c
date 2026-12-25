/* KHV1 observes the actual header-only math and SIMD operations, preserving binary32 words. */
#define HX_BRACKET_IMPL
#define HX_TIER_IMPL
#include "fenv_hostile.h"
#include "harness_io.h"
#include "ampk_math.h"

uint32_t kh_scalar_op(int32_t op, uint32_t a, uint32_t b) {
    if (op == 0) return ampk_f32_bits(ampk_f16_to_f32((uint16_t)a));
    if (op == 1) return (uint32_t)ampk_f32_to_f16(ampk_bits_f32(a));
    if (op == 2) return ampk_f32_bits(ampk_fmax(ampk_bits_f32(a), ampk_bits_f32(b)));
    if (op == 3) return ampk_f32_bits(ampk_fmin(ampk_bits_f32(a), ampk_bits_f32(b)));
    if (op == 5) return ampk_f32_bits(ampk_exp_f32(ampk_bits_f32(a)));
    if (op == 6) return ampk_f32_bits(ampk_silu_f32(ampk_bits_f32(a)));
    return ampk_f32_bits(ampk_relu(ampk_bits_f32(a)));
}
uint32_t kh_dot_f16(const void *w, const void *x, uint32_t n) {
    return ampk_f32_bits(ampk_dot_f16_f32((const uint8_t *)w, (const float *)x, n));
}
uint32_t kh_sum_op(int32_t op, const void *x, uint32_t a, uint32_t n) {
    if (op == 0) return ampk_f32_bits(ampk_sum_f32((const float *)x, n));
    if (op == 1) return ampk_f32_bits(ampk_sum_sq_f32((const float *)x, n));
    return ampk_f32_bits(ampk_sum_sq_diff_f32((const float *)x, ampk_bits_f32(a), n));
}
void kh_arsc(void *x, const void *y, uint32_t a, uint32_t b, uint32_t n) {
    ampk_attn_rescale_f32((float *)x, (const float *)y, ampk_bits_f32(a), ampk_bits_f32(b), n);
}
void kh_rope(const void *x, void *out, const void *c, const void *s, uint32_t hd, uint32_t mode) {
    ampk_rope_head_f32((const float *)x, (float *)out, (const float *)c, (const float *)s, hd, mode);
}
int32_t kh_silu_row(const void *x, const void *y, void *out, uint32_t n) {
    return ampk_silu_swiglu_row_f32((const float *)x, (const float *)y, (float *)out, n);
}
/* Raw SIMD observation for one quad: ampk_exp_f32x4 and ampk_silu_f32x4 of x[0..4) into ev4 and sv4. Returns 1
 * when this build has the 4-lane path, else 0; the per-lane scalar comparison lives in rt_kernels_core.aln. */
int32_t kh_simd4_quad(const void *x, void *ev4, void *sv4) {
#if defined(__aarch64__)
    vst1q_f32((float *)ev4, ampk_exp_f32x4(vld1q_f32((const float *)x)));
    vst1q_f32((float *)sv4, ampk_silu_f32x4(vld1q_f32((const float *)x)));
    return 1;
#elif defined(__wasm_simd128__)
    wasm_v128_store(ev4, ampk_exp_f32x4(wasm_v128_load(x)));
    wasm_v128_store(sv4, ampk_silu_f32x4(wasm_v128_load(x)));
    return 1;
#else
    (void)x; (void)ev4; (void)sv4;
    return 0;
#endif
}
int32_t kh_store_f16(const void *x, void *dst, uint32_t n) {
    return ampk_store_f16_row((const float *)x, (uint8_t *)dst, n);
}
