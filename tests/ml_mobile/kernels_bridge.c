/* Minimal C11 buffer/fenv/tier bridge for Pure-Alien KHV1 bit-exact kernel harness
 * (rt_kernels_core.aln) across hosted x86-64, freestanding AArch64, and Wasm32. */
#include "fenv_hostile.h"
#include "harness_io.h"
#include "ampk_fenv.h"
#include "ampk_kernels.h"
#include "ampk_math.h"

#define KH_MAX_FLOATS (1u << 16)
#define KH_MAX_BLOCKS (KH_MAX_FLOATS / 32u)
#define KH_MAX_KBLOCKS (KH_MAX_FLOATS / 256u)
#define KH_MAX_L2_M 16u
#define KH_MAX_L2_NB 32u
#define KH_GUARD_BYTES 64u

static float g_x_static[KH_MAX_FLOATS];
static float g_y_static[KH_MAX_FLOATS];
static float g_aux0[256];
static float g_aux1[256];
static float g_out_f[2080];
static uint8_t g_w_static[KH_MAX_BLOCKS * AMPK_Q8_0_BYTES];
static uint8_t g_a_static[KH_MAX_BLOCKS * AMPK_A8_32_BYTES];
static uint8_t g_wq3[KH_MAX_KBLOCKS * AMPK_Q6_K_Q_BYTES];
static uint8_t g_wh3[KH_MAX_KBLOCKS * AMPK_Q6_K_HDR_BYTES];
static uint8_t g_ws2[KH_MAX_L2_NB * 16u];
static uint8_t g_got[KH_MAX_BLOCKS * AMPK_A8_32_BYTES + KH_GUARD_BYTES];
static uint8_t g_want[KH_MAX_BLOCKS * AMPK_A8_32_BYTES];
static const uint8_t *g_ap[KH_MAX_L2_M];
static uint64_t g_regs[4];
static float *g_xb = g_x_static, *g_yb = g_y_static;
static uint8_t *g_wb = g_w_static, *g_ab = g_a_static;
static ampk_fenv_saved g_saved;

int32_t kh_init_bufs(void);
void *kh_buf(int32_t id);
int64_t kh_read_file(const char *path, void *out8);
void kh_memcpy(void *d, const void *s, uint32_t n);
void kh_set_ap(int32_t idx, const void *p);
const void *kh_find_tier(const char *name);
const char *kh_tier_name(const void *t);
void kh_fenv_begin(int32_t hostile);
void kh_fenv_end(void);
int32_t kh_quant(const void *t, int32_t is256, const void *x, uint32_t k, void *out);
uint32_t kh_dot_qa(const void *t, int32_t tag, const void *w, const void *a, uint32_t nb);
uint32_t kh_dot_l3(const void *t, int32_t is_q6, const void *q, const void *h, const void *a, uint32_t nb);
void kh_dot_l12(const void *t, int32_t q4, int32_t is_l2, const void *w, const void *ws, const void *a,
                uint32_t m, uint32_t nb, void *out);
uint32_t kh_scalar_op(int32_t op, uint32_t a, uint32_t b);
uint32_t kh_dot_f32(const void *t, const void *x, const void *y, uint32_t n);
uint32_t kh_dot_f16(const void *w, const void *x, uint32_t n);
uint32_t kh_sum_op(int32_t op, const void *x, uint32_t a, uint32_t n);
void kh_arsc(void *x, const void *y, uint32_t a, uint32_t b, uint32_t n);
void kh_rope(const void *x, void *out, const void *c, const void *s, uint32_t hd, uint32_t mode);
int32_t kh_silu_row(const void *x, const void *y, void *out, uint32_t n);
int32_t kh_simd4_quad(const void *x, void *ev4, void *sv4);
int32_t kh_store_f16(const void *x, void *dst, uint32_t n);

int32_t kh_init_bufs(void) {
    float *x = hx_guarded(sizeof g_x_static), *y = hx_guarded(sizeof g_y_static);
    uint8_t *w = hx_guarded(sizeof g_w_static), *a = hx_guarded(sizeof g_a_static);
    if (x && y && w && a) { g_xb = x; g_yb = y; g_wb = w; g_ab = a; return 1; }
#if defined(__wasm__)
    g_xb = g_x_static; g_yb = g_y_static; g_wb = g_w_static; g_ab = g_a_static;
    return 1;
#else
    return 0;
#endif
}
void *kh_buf(int32_t id) {
    switch (id) {
    case 0: return g_xb; case 1: return g_yb; case 2: return g_wb; case 3: return g_ab;
    case 4: return g_aux0; case 5: return g_aux1; case 6: return g_out_f; case 7: return g_wq3;
    case 8: return g_wh3; case 9: return g_ws2; case 10: return g_got; case 11: return g_want;
    case 12: return g_ap; case 13: return g_regs;
    default: return NULL;
    }
}
int64_t kh_read_file(const char *path, void *out8) {
    char *p = NULL; long n = hx_read_file(path, &p); *(void **)out8 = p; return (int64_t)n;
}
void kh_memcpy(void *d, const void *s, uint32_t n) { if (n > 0u) AMPK_MEMCPY(d, s, n); }
void kh_set_ap(int32_t idx, const void *p) { g_ap[idx] = (const uint8_t *)p; }
const void *kh_find_tier(const char *name) { return (const void *)ampk_find_tier(name); }
const char *kh_tier_name(const void *t) { return (t && ((const ampk_tier *)t)->name) ? ((const ampk_tier *)t)->name : ""; }
void kh_fenv_begin(int32_t hostile) {
#if !defined(HX_NO_FENV)
    if (hostile) hx_fenv_set(HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS);
#else
    (void)hostile;
#endif
    ampk_fenv_read(&g_regs[0], &g_regs[1]);
    ampk_fenv_enter(&g_saved);
}
void kh_fenv_end(void) {
    ampk_fenv_leave(&g_saved);
    ampk_fenv_read(&g_regs[2], &g_regs[3]);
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
                uint32_t m, uint32_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (is_l2) {
        if (q4) p->dot_q4_0_l2((const uint8_t *)w, (const uint8_t *)ws, g_ap, m, nb, (float *)out);
        else p->dot_q8_0_l2((const uint8_t *)w, (const uint8_t *)ws, g_ap, m, nb, (float *)out);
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
