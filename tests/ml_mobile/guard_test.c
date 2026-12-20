/* Minimal C ABI tier-function-pointer bridge for Pure-Alien guard-page tests (rt_guard_test.aln).
 * Pins ampk_kernels.h block-byte constants and exposes indirect ampk_tier kernel calls plus the
 * deliberate guard-page SIGSEGV canary so all test logic runs in compiled Alien on x86-64 and AArch64. */
#include "harness_io.h"

#include "ampk_kernels.h"

_Static_assert(AMPK_OK == 0, "AMPK_OK changed");
_Static_assert(AMPK_A8_32_BYTES == 36u, "AMPK_A8_32_BYTES changed");
_Static_assert(AMPK_A8_256_BYTES == 276u, "AMPK_A8_256_BYTES changed");
_Static_assert(AMPK_Q8_0_BYTES == 34u, "AMPK_Q8_0_BYTES changed");
_Static_assert(AMPK_Q4_0_BYTES == 18u, "AMPK_Q4_0_BYTES changed");
_Static_assert(AMPK_Q4_K_BYTES == 144u, "AMPK_Q4_K_BYTES changed");
_Static_assert(AMPK_Q4_K_HDR_BYTES == 16u, "AMPK_Q4_K_HDR_BYTES changed");
_Static_assert(AMPK_Q4_K_Q_BYTES == 128u, "AMPK_Q4_K_Q_BYTES changed");
_Static_assert(AMPK_Q6_K_BYTES == 210u, "AMPK_Q6_K_BYTES changed");
_Static_assert(AMPK_Q6_K_HDR_BYTES == 18u, "AMPK_Q6_K_HDR_BYTES changed");
_Static_assert(AMPK_Q6_K_Q_BYTES == 192u, "AMPK_Q6_K_Q_BYTES changed");

/* Explicit prototypes for Pure-Alien FFI calls (rt_guard_common.aln). */
const void *gt_find_tier(const char *name);
const void *gt_scalar_tier(void);
const char *gt_tier_name(const void *t);
int32_t gt_tier_valid(const void *t);
int32_t gt_has_op(const void *t, int32_t op);
uint32_t gt_f32_to_f16(uint32_t bits);
int32_t gt_canary(void);
int32_t gt_quant_a8_32(const void *t, const void *x, uint64_t k, void *out);
int32_t gt_quant_a8_256(const void *t, const void *x, uint64_t k, void *out);
uint32_t gt_dot1(const void *t, int32_t op, const void *a, const void *b, uint64_t n);
uint32_t gt_dot_l3(const void *t, int32_t is_q6, const void *q, const void *h, const void *a, uint64_t nb);
void gt_dot_l1(const void *t, int32_t is_q4, const void *q, const void *s, const void *a, uint64_t nb, void *out);
void gt_dot_mt(const void *t, int32_t op, const void *q, const void *s, const void *ap, uint64_t m, uint64_t nb,
               void *out);
void gt_dot_q8_4r(const void *t, const void *w, uint64_t rs, const void *a, uint64_t nb, void *out);
void gt_dot_q8_l2_rg(const void *t, const void *q, const void *s, uint64_t qrg, uint64_t srg, uint64_t nrg,
                     const void *ap, uint64_t m, uint64_t nb, void *out);
void gt_dot_qk_mt(const void *t, int32_t is_q6, const void *h, uint64_t hs, const void *q, uint64_t qs,
                  const void *ap, uint64_t m, uint64_t nb, void *out);
void gt_dot_qk_4r(const void *t, int32_t is_q6, const void *h, uint64_t hs, uint64_t hrs, const void *q, uint64_t qs,
                  uint64_t qrs, uint64_t nrg, const void *ap, uint64_t m, uint64_t nb, void *out);

const void *gt_find_tier(const char *name) { return (const void *)ampk_find_tier(name); }
const void *gt_scalar_tier(void) { return (const void *)&ampk_tier_scalar; }
const char *gt_tier_name(const void *t) { return t ? ((const ampk_tier *)t)->name : ""; }

int32_t gt_tier_valid(const void *t) {
    const ampk_tier *p = (const ampk_tier *)t;
    return (p && p->name && p->name[0] != '\0' && p->quant_a8_32 && p->quant_a8_256 && p->dot_f32 && p->dot_q8_0 &&
            p->dot_q4_0 && p->dot_q4_k && p->dot_q6_k && p->dot_q4_k_l3 && p->dot_q6_k_l3 && p->dot_q8_0_l1 &&
            p->dot_q4_0_l1 && p->dot_q8_0_l1_mt && p->dot_q4_0_l1_mt && p->dot_q8_0_l2 && p->dot_q4_0_l2 &&
            p->dot_q4_k_mt && p->dot_q6_k_mt)
               ? 1
               : 0;
}

int32_t gt_has_op(const void *t, int32_t op) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (!p) return 0;
    if (op == 0) return p->dot_q4_k_4r != 0 ? 1 : 0;
    if (op == 1) return p->dot_q6_k_4r != 0 ? 1 : 0;
    if (op == 2) return p->dot_q8_0_l2_rg != 0 ? 1 : 0;
    if (op == 3) return p->dot_q8_0_4r != 0 ? 1 : 0;
    return 0;
}

uint32_t gt_f32_to_f16(uint32_t bits) { return (uint32_t)ampk_f32_to_f16(ampk_bits_f32(bits)); }

int32_t gt_canary(void) {
    volatile float *x = (volatile float *)hx_guarded(4u);
    if (x == 0) { hx_puts(2, "[FAIL] guard canary: no guard page could be set up\n"); return 3; }
    x[0] = 1.0f;
    hx_puts(1, "guard canary armed\n");
    float past = x[1];
    hx_puts(1, past == 0.0f ? "guard canary read zero\n" : "guard canary read a value\n");
    return 0;
}

int32_t gt_quant_a8_32(const void *t, const void *x, uint64_t k, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    return (p && p->quant_a8_32) ? (int32_t)p->quant_a8_32((const float *)x, (size_t)k, (uint8_t *)out) : -1;
}

int32_t gt_quant_a8_256(const void *t, const void *x, uint64_t k, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    return (p && p->quant_a8_256) ? (int32_t)p->quant_a8_256((const float *)x, (size_t)k, (uint8_t *)out) : -1;
}

uint32_t gt_dot1(const void *t, int32_t op, const void *a, const void *b, uint64_t n) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (!p) return 0x7FC00000u;
    if (op == 0 && p->dot_f32) return ampk_f32_bits(p->dot_f32((const float *)a, (const float *)b, (size_t)n));
    if (op == 1 && p->dot_q8_0) return ampk_f32_bits(p->dot_q8_0((const uint8_t *)a, (const uint8_t *)b, (size_t)n));
    if (op == 2 && p->dot_q4_0) return ampk_f32_bits(p->dot_q4_0((const uint8_t *)a, (const uint8_t *)b, (size_t)n));
    if (op == 3 && p->dot_q4_k) return ampk_f32_bits(p->dot_q4_k((const uint8_t *)a, (const uint8_t *)b, (size_t)n));
    if (op == 4 && p->dot_q6_k) return ampk_f32_bits(p->dot_q6_k((const uint8_t *)a, (const uint8_t *)b, (size_t)n));
    return 0x7FC00000u;
}

uint32_t gt_dot_l3(const void *t, int32_t is_q6, const void *q, const void *h, const void *a, uint64_t nb) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (!p) return 0x7FC00000u;
    if (is_q6 && p->dot_q6_k_l3) {
        return ampk_f32_bits(p->dot_q6_k_l3((const uint8_t *)q, (const uint8_t *)h, (const uint8_t *)a, (size_t)nb));
    }
    if (!is_q6 && p->dot_q4_k_l3) {
        return ampk_f32_bits(p->dot_q4_k_l3((const uint8_t *)q, (const uint8_t *)h, (const uint8_t *)a, (size_t)nb));
    }
    return 0x7FC00000u;
}

void gt_dot_l1(const void *t, int32_t is_q4, const void *q, const void *s, const void *a, uint64_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (!p) return;
    if (is_q4) { if (p->dot_q4_0_l1) p->dot_q4_0_l1((const uint8_t *)q, (const uint8_t *)s, (const uint8_t *)a, (size_t)nb, (float *)out); }
    else { if (p->dot_q8_0_l1) p->dot_q8_0_l1((const uint8_t *)q, (const uint8_t *)s, (const uint8_t *)a, (size_t)nb, (float *)out); }
}

void gt_dot_mt(const void *t, int32_t op, const void *q, const void *s, const void *ap, uint64_t m, uint64_t nb,
               void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (!p) return;
    const uint8_t *const *aps = (const uint8_t *const *)ap;
    if (op == 0 && p->dot_q8_0_l1_mt) p->dot_q8_0_l1_mt((const uint8_t *)q, (const uint8_t *)s, aps, (size_t)m, (size_t)nb, (float *)out);
    else if (op == 1 && p->dot_q4_0_l1_mt) p->dot_q4_0_l1_mt((const uint8_t *)q, (const uint8_t *)s, aps, (size_t)m, (size_t)nb, (float *)out);
    else if (op == 2 && p->dot_q8_0_l2) p->dot_q8_0_l2((const uint8_t *)q, (const uint8_t *)s, aps, (size_t)m, (size_t)nb, (float *)out);
    else if (op == 3 && p->dot_q4_0_l2) p->dot_q4_0_l2((const uint8_t *)q, (const uint8_t *)s, aps, (size_t)m, (size_t)nb, (float *)out);
}

void gt_dot_q8_4r(const void *t, const void *w, uint64_t rs, const void *a, uint64_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (p && p->dot_q8_0_4r) p->dot_q8_0_4r((const uint8_t *)w, (size_t)rs, (const uint8_t *)a, (size_t)nb, (float *)out);
}

void gt_dot_q8_l2_rg(const void *t, const void *q, const void *s, uint64_t qrg, uint64_t srg, uint64_t nrg,
                     const void *ap, uint64_t m, uint64_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (p && p->dot_q8_0_l2_rg) {
        p->dot_q8_0_l2_rg((const uint8_t *)q, (const uint8_t *)s, (size_t)qrg, (size_t)srg, (size_t)nrg,
                          (const uint8_t *const *)ap, (size_t)m, (size_t)nb, (float *)out);
    }
}

void gt_dot_qk_mt(const void *t, int32_t is_q6, const void *h, uint64_t hs, const void *q, uint64_t qs,
                  const void *ap, uint64_t m, uint64_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (!p) return;
    const uint8_t *const *aps = (const uint8_t *const *)ap;
    if (is_q6) { if (p->dot_q6_k_mt) p->dot_q6_k_mt((const uint8_t *)h, (size_t)hs, (const uint8_t *)q, (size_t)qs, aps, (size_t)m, (size_t)nb, (float *)out); }
    else { if (p->dot_q4_k_mt) p->dot_q4_k_mt((const uint8_t *)h, (size_t)hs, (const uint8_t *)q, (size_t)qs, aps, (size_t)m, (size_t)nb, (float *)out); }
}

void gt_dot_qk_4r(const void *t, int32_t is_q6, const void *h, uint64_t hs, uint64_t hrs, const void *q, uint64_t qs,
                  uint64_t qrs, uint64_t nrg, const void *ap, uint64_t m, uint64_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (!p) return;
    const uint8_t *const *aps = (const uint8_t *const *)ap;
    if (is_q6 && p->dot_q6_k_4r) {
        p->dot_q6_k_4r((const uint8_t *)h, (size_t)hs, (size_t)hrs, (const uint8_t *)q, (size_t)qs, (size_t)qrs,
                       (size_t)nrg, aps, (size_t)m, (size_t)nb, (float *)out);
    } else if (!is_q6 && p->dot_q4_k_4r) {
        p->dot_q4_k_4r((const uint8_t *)h, (size_t)hs, (size_t)hrs, (const uint8_t *)q, (size_t)qs, (size_t)qrs,
                       (size_t)nrg, aps, (size_t)m, (size_t)nb, (float *)out);
    }
}
