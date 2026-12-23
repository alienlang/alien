/* Minimal C11 fenv/inline-math/tier bridge for Pure-Alien KHV1 bit-exact kernel harness
 * (rt_kernels_core.aln) across hosted x86-64, freestanding AArch64, and Wasm32. */
#include "fenv_hostile.h"
#include "harness_io.h"
#include "ampk_fenv.h"
#include "ampk_kernels.h"
#include "ampk_math.h"

static ampk_fenv_saved g_saved;

void *kh_guarded(uint32_t bytes);
void kh_guarded_free(void *ptr, uint32_t bytes);
uint32_t kh_ap_bytes(void);
void kh_ap_set(void *ap, uint32_t i, const uint8_t *p);
void kh_fenv_begin(int32_t hostile, void *regs32);
void kh_fenv_end(void *regs32);
int32_t kh_quant(const void *t, int32_t is256, const void *x, uint32_t k, void *out);
uint32_t kh_dot_qa(const void *t, int32_t tag, const void *w, const void *a, uint32_t nb);
uint32_t kh_dot_l3(const void *t, int32_t is_q6, const void *q, const void *h, const void *a, uint32_t nb);
void kh_dot_l12(const void *t, int32_t q4, int32_t is_l2, const void *w, const void *ws, const void *a,
                const void *ap, uint32_t m, uint32_t nb, void *out);
uint32_t kh_scalar_op(int32_t op, uint32_t a, uint32_t b);
uint32_t kh_dot_f32(const void *t, const void *x, const void *y, uint32_t n);
uint32_t kh_dot_f16(const void *w, const void *x, uint32_t n);
uint32_t kh_sum_op(int32_t op, const void *x, uint32_t a, uint32_t n);
void kh_arsc(void *x, const void *y, uint32_t a, uint32_t b, uint32_t n);
void kh_rope(const void *x, void *out, const void *c, const void *s, uint32_t hd, uint32_t mode);
int32_t kh_silu_row(const void *x, const void *y, void *out, uint32_t n);
int32_t kh_simd4_quad(const void *x, void *ev4, void *sv4);
int32_t kh_store_f16(const void *x, void *dst, uint32_t n);

void *kh_guarded(uint32_t bytes) { return hx_guarded(bytes); }
void kh_guarded_free(void *ptr, uint32_t bytes) { hx_guarded_free(ptr, bytes, 0); }
uint32_t kh_ap_bytes(void) { return (uint32_t)(16u * sizeof(const uint8_t *)); }
void kh_ap_set(void *ap, uint32_t i, const uint8_t *p) { ((const uint8_t **)ap)[i] = p; }
void kh_fenv_begin(int32_t hostile, void *regs32) {
    uint64_t *r = (uint64_t *)regs32;
#if !defined(HX_NO_FENV)
    if (hostile) hx_fenv_set(HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS);
#else
    (void)hostile;
#endif
    ampk_fenv_read(&r[0], &r[1]);
    ampk_fenv_enter(&g_saved);
}
void kh_fenv_end(void *regs32) {
    uint64_t *r = (uint64_t *)regs32;
    ampk_fenv_leave(&g_saved);
    ampk_fenv_read(&r[2], &r[3]);
#if !defined(HX_NO_FENV)
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
#endif
}
int32_t kh_quant(const void *t, int32_t is256, const void *x, uint32_t k, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    return is256 ? p->quant_a8_256((const float *)x, k, (uint8_t *)out) : p->quant_a8_32((const float *)x, k, (uint8_t *)out);
}
uint32_t kh_dot_qa(const void *t, int32_t tag, const void *w, const void *a, uint32_t nb) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (tag == 5) return ampk_f32_bits(p->dot_q8_0((const uint8_t *)w, (const uint8_t *)a, nb));
    if (tag == 6) return ampk_f32_bits(p->dot_q4_0((const uint8_t *)w, (const uint8_t *)a, nb));
    if (tag == 7) return ampk_f32_bits(p->dot_q4_k((const uint8_t *)w, (const uint8_t *)a, nb));
    return ampk_f32_bits(p->dot_q6_k((const uint8_t *)w, (const uint8_t *)a, nb));
}
uint32_t kh_dot_l3(const void *t, int32_t is_q6, const void *q, const void *h, const void *a, uint32_t nb) {
    const ampk_tier *p = (const ampk_tier *)t;
    return ampk_f32_bits(is_q6 ? p->dot_q6_k_l3((const uint8_t *)q, (const uint8_t *)h, (const uint8_t *)a, nb)
                               : p->dot_q4_k_l3((const uint8_t *)q, (const uint8_t *)h, (const uint8_t *)a, nb));
}
void kh_dot_l12(const void *t, int32_t q4, int32_t is_l2, const void *w, const void *ws, const void *a,
                const void *ap, uint32_t m, uint32_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (is_l2) {
        if (q4) {
            p->dot_q4_0_l2((const uint8_t *)w, (const uint8_t *)ws, (const uint8_t *const *)ap, m, nb, (float *)out);
        } else {
            p->dot_q8_0_l2((const uint8_t *)w, (const uint8_t *)ws, (const uint8_t *const *)ap, m, nb, (float *)out);
        }
    } else {
        if (q4) p->dot_q4_0_l1((const uint8_t *)w, (const uint8_t *)ws, (const uint8_t *)a, nb, (float *)out);
        else p->dot_q8_0_l1((const uint8_t *)w, (const uint8_t *)ws, (const uint8_t *)a, nb, (float *)out);
    }
}
uint32_t kh_scalar_op(int32_t op, uint32_t a, uint32_t b) {
    if (op == 0) return ampk_f32_bits(ampk_f16_to_f32((uint16_t)a));
    if (op == 1) return (uint32_t)ampk_f32_to_f16(ampk_bits_f32(a));
    if (op == 2) return ampk_f32_bits(ampk_fmax(ampk_bits_f32(a), ampk_bits_f32(b)));
    if (op == 3) return ampk_f32_bits(ampk_fmin(ampk_bits_f32(a), ampk_bits_f32(b)));
    if (op == 5) return ampk_f32_bits(ampk_exp_f32(ampk_bits_f32(a)));
    if (op == 6) return ampk_f32_bits(ampk_silu_f32(ampk_bits_f32(a)));
    return ampk_f32_bits(ampk_relu(ampk_bits_f32(a)));
}
uint32_t kh_dot_f32(const void *t, const void *x, const void *y, uint32_t n) {
    return ampk_f32_bits(((const ampk_tier *)t)->dot_f32((const float *)x, (const float *)y, n));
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
