/* Minimal C11 ABI & tier-table bridge for Pure-Alien CPU dispatch tests (rt_dispatch_core.aln)
 * across hosted x86-64, freestanding AArch64, and freestanding Wasm32 (SIMD128 / Relaxed-SIMD). */
#include "harness_io.h"
#include "ampk_kernels.h"

static _Alignas(16) uint8_t g_dt_arena[2u << 20];
static size_t g_dt_top = 0u;

void *dt_alloc(uint32_t bytes);
void dt_set_ptr(void *ap, int32_t idx, const void *p);
int32_t dt_target_kind(void);
int32_t dt_detect_feats(void);
const void *dt_select_detected(void);
const void *dt_select_forced(int32_t mask);
const void *dt_find_tier(const char *name);
const void *dt_scalar_tier(void);
const char *dt_tier_name(const void *t);
int32_t dt_has_op(const void *t, int32_t op);
int32_t dt_tier_supported(const void *t, int32_t mask);
uint64_t dt_tier_slot(const void *t, int32_t slot);
int32_t dt_sym_count(void);
const char *dt_sym_name(int32_t i);
uint64_t dt_sym_addr(int32_t i);
int32_t dt_quant(const void *t, int32_t is256, const void *x, uint32_t k, void *out);
uint32_t dt_dot1(const void *t, int32_t op, const void *a, const void *b, uint32_t n);
uint32_t dt_dot_l3(const void *t, int32_t is_q6, const void *q, const void *h, const void *a, uint32_t nb);
void dt_dot_l1(const void *t, int32_t is_q4, const void *q, const void *s, const void *a, uint32_t nb, void *out);
void dt_dot_mt(const void *t, int32_t op, const void *q, const void *s, const void *ap, uint32_t m, uint32_t nb, void *out);
void dt_dot_q8_4r(const void *t, const void *w, uint32_t rs, const void *a, uint32_t nb, void *out);
void dt_dot_q8_l2_rg(const void *t, const void *q, const void *s, uint32_t qrg, uint32_t srg, uint32_t nrg,
                     const void *ap, uint32_t m, uint32_t nb, void *out);
void dt_dot_qk_mt(const void *t, int32_t is_q6, const void *h, uint32_t hs, const void *q, uint32_t qs,
                  const void *ap, uint32_t m, uint32_t nb, void *out);
void dt_dot_qk_4r(const void *t, int32_t is_q6, const void *h, uint32_t hs, uint32_t hrs, const void *q, uint32_t qs,
                  uint32_t qrs, uint32_t nrg, const void *ap, uint32_t m, uint32_t nb, void *out);

void *dt_alloc(uint32_t bytes) {
    size_t n = ((size_t)bytes + 15u) & ~(size_t)15u;
    if (n > sizeof(g_dt_arena) - g_dt_top) return NULL;
    void *p = g_dt_arena + g_dt_top;
    g_dt_top += n;
    return p;
}
void dt_set_ptr(void *ap, int32_t idx, const void *p) { ((const void **)ap)[idx] = p; }
int32_t dt_target_kind(void) {
#if defined(__aarch64__)
    return 1;
#elif defined(__wasm_simd128__) && (defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD))
    return 3;
#elif defined(__wasm_simd128__)
    return 2;
#else
    return 0;
#endif
}
int32_t dt_detect_feats(void) {
    ampk_cpu_features f = ampk_cpu_detect();
    return (f.dotprod ? 1 : 0) | (f.i8mm ? 2 : 0);
}
const void *dt_select_detected(void) { return (const void *)ampk_select_tier(ampk_cpu_detect()); }
const void *dt_select_forced(int32_t mask) {
    unsigned long h1 = (mask & 1) ? AMPK_HWCAP_ASIMDDP : 0ul;
    unsigned long h2 = (mask & 2) ? AMPK_HWCAP2_I8MM : 0ul;
    return (const void *)ampk_select_tier(ampk_cpu_from_hwcap(h1, h2));
}
const void *dt_find_tier(const char *name) { return (const void *)ampk_find_tier(name); }
const void *dt_scalar_tier(void) { return (const void *)&ampk_tier_scalar; }
const char *dt_tier_name(const void *t) { return (t && ((const ampk_tier *)t)->name) ? ((const ampk_tier *)t)->name : "(none)"; }
int32_t dt_has_op(const void *t, int32_t op) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (!p) return 0;
    if (op == 0) return p->dot_q8_0_l2_rg != NULL;
    if (op == 1) return p->dot_q8_0_4r != NULL;
    if (op == 2) return p->dot_q4_k_4r != NULL;
    if (op == 3) return p->dot_q6_k_4r != NULL;
    return 0;
}
/* Raw ampk_tier_supported probe for tier t (NULL allowed) under hwcap mask bit 0 = ASIMDDP, bit 1 = I8MM; the
 * expected feature matrix lives in rt_dispatch_core.aln. */
int32_t dt_tier_supported(const void *t, int32_t mask) {
    unsigned long h1 = (mask & 1) ? AMPK_HWCAP_ASIMDDP : 0ul;
    unsigned long h2 = (mask & 2) ? AMPK_HWCAP2_I8MM : 0ul;
    return ampk_tier_supported((const ampk_tier *)t, ampk_cpu_from_hwcap(h1, h2)) ? 1 : 0;
}
#define DT_FN(f) ((void (*)(void))(f))
#define DT_U(f) ((uint64_t)(uintptr_t)DT_FN(f))
/* Raw vtable probe: the address of tier slot 0..20 in ampk_tier field order (0 when NULL or out of range). */
uint64_t dt_tier_slot(const void *t, int32_t slot) {
    const ampk_tier *p = (const ampk_tier *)t;
    switch (slot) {
    case 0: return DT_U(p->quant_a8_32);     case 1: return DT_U(p->quant_a8_256);    case 2: return DT_U(p->dot_q8_0);
    case 3: return DT_U(p->dot_q8_0_4r);     case 4: return DT_U(p->dot_q4_0);        case 5: return DT_U(p->dot_q8_0_l1);
    case 6: return DT_U(p->dot_q8_0_l1_mt);  case 7: return DT_U(p->dot_q4_0_l1);     case 8: return DT_U(p->dot_q4_0_l1_mt);
    case 9: return DT_U(p->dot_q8_0_l2);     case 10: return DT_U(p->dot_q8_0_l2_rg); case 11: return DT_U(p->dot_q4_0_l2);
    case 12: return DT_U(p->dot_q4_k);       case 13: return DT_U(p->dot_q4_k_l3);    case 14: return DT_U(p->dot_q4_k_mt);
    case 15: return DT_U(p->dot_q6_k);       case 16: return DT_U(p->dot_q6_k_l3);    case 17: return DT_U(p->dot_q6_k_mt);
    case 18: return DT_U(p->dot_q4_k_4r);    case 19: return DT_U(p->dot_q6_k_4r);    case 20: return DT_U(p->dot_f32);
    default: return 0u;
    }
}
/* Symbol table (name, address) of every kernel compiled into this build, so rt_dispatch_core.aln resolves the
 * expected function of each tier slot by name; the expected tables themselves live in Alien. */
typedef struct { const char *name; void (*fn)(void); } dt_sym;
#define DT_S(f) {#f, DT_FN(f)}
#define DT_S_COMMON(sfx) DT_S(ampk_quant_a8_32_##sfx), DT_S(ampk_quant_a8_256_##sfx), DT_S(ampk_dot_f32_##sfx)
#define DT_S_Q(sfx) DT_S(ampk_dot_q8_0_a8_32_##sfx), DT_S(ampk_dot_q4_0_a8_32_##sfx), \
    DT_S(ampk_dot_q8_0_l1_a8_32_##sfx), DT_S(ampk_dot_q8_0_l1_mt_a8_32_##sfx), DT_S(ampk_dot_q4_0_l1_a8_32_##sfx), \
    DT_S(ampk_dot_q4_0_l1_mt_a8_32_##sfx), DT_S(ampk_dot_q8_0_l2_a8_32_##sfx), DT_S(ampk_dot_q4_0_l2_a8_32_##sfx), \
    DT_S(ampk_dot_q4_k_a8_256_##sfx), DT_S(ampk_dot_q4_k_l3_a8_256_##sfx), DT_S(ampk_dot_q4_k_mt_a8_256_##sfx), \
    DT_S(ampk_dot_q6_k_a8_256_##sfx), DT_S(ampk_dot_q6_k_l3_a8_256_##sfx), DT_S(ampk_dot_q6_k_mt_a8_256_##sfx)
#define DT_S_4R(sfx) DT_S(ampk_dot_q4_k_4r_a8_256_##sfx), DT_S(ampk_dot_q6_k_4r_a8_256_##sfx)
static const dt_sym g_dt_syms[] = {
    DT_S_COMMON(scalar), DT_S_Q(scalar),
#if defined(__aarch64__)
    DT_S_COMMON(neon), DT_S_Q(neon), DT_S_Q(dotprod), DT_S(ampk_dot_q8_0_4r_a8_32_dotprod), DT_S_4R(dotprod),
    DT_S(ampk_dot_q8_0_l2_a8_32_i8mm), DT_S(ampk_dot_q8_0_l2_rg_a8_32_i8mm), DT_S(ampk_dot_q4_0_l2_a8_32_i8mm), DT_S_4R(i8mm),
#elif defined(__wasm_simd128__)
    DT_S_COMMON(wasm), DT_S_Q(wasm), DT_S(ampk_dot_q8_0_4r_a8_32_wasm), DT_S(ampk_dot_q8_0_l2_rg_a8_32_wasm), DT_S_4R(wasm),
#if defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD)
    DT_S(ampk_dot_q4_0_a8_32_wasm_relaxed), DT_S(ampk_dot_q4_0_l1_a8_32_wasm_relaxed),
    DT_S(ampk_dot_q4_0_l1_mt_a8_32_wasm_relaxed), DT_S(ampk_dot_q4_0_l2_a8_32_wasm_relaxed),
    DT_S(ampk_dot_q4_k_a8_256_wasm_relaxed), DT_S(ampk_dot_q4_k_l3_a8_256_wasm_relaxed),
    DT_S(ampk_dot_q4_k_mt_a8_256_wasm_relaxed), DT_S(ampk_dot_q6_k_a8_256_wasm_relaxed),
    DT_S(ampk_dot_q6_k_l3_a8_256_wasm_relaxed), DT_S(ampk_dot_q6_k_mt_a8_256_wasm_relaxed), DT_S_4R(wasm_relaxed),
#endif
#endif
};
int32_t dt_sym_count(void) { return (int32_t)(sizeof g_dt_syms / sizeof g_dt_syms[0]); }
const char *dt_sym_name(int32_t i) { return (i >= 0 && i < dt_sym_count()) ? g_dt_syms[i].name : ""; }
uint64_t dt_sym_addr(int32_t i) { return (i >= 0 && i < dt_sym_count()) ? (uint64_t)(uintptr_t)g_dt_syms[i].fn : 0u; }
int32_t dt_quant(const void *t, int32_t is256, const void *x, uint32_t k, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    return is256 ? p->quant_a8_256((const float *)x, k, (uint8_t *)out) : p->quant_a8_32((const float *)x, k, (uint8_t *)out);
}
uint32_t dt_dot1(const void *t, int32_t op, const void *a, const void *b, uint32_t n) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (op == 0) return ampk_f32_bits(p->dot_f32((const float *)a, (const float *)b, n));
    if (op == 1) return ampk_f32_bits(p->dot_q8_0((const uint8_t *)a, (const uint8_t *)b, n));
    if (op == 2) return ampk_f32_bits(p->dot_q4_0((const uint8_t *)a, (const uint8_t *)b, n));
    if (op == 3) return ampk_f32_bits(p->dot_q4_k((const uint8_t *)a, (const uint8_t *)b, n));
    return ampk_f32_bits(p->dot_q6_k((const uint8_t *)a, (const uint8_t *)b, n));
}
uint32_t dt_dot_l3(const void *t, int32_t is_q6, const void *q, const void *h, const void *a, uint32_t nb) {
    const ampk_tier *p = (const ampk_tier *)t;
    return ampk_f32_bits(is_q6 ? p->dot_q6_k_l3((const uint8_t *)q, (const uint8_t *)h, (const uint8_t *)a, nb)
                               : p->dot_q4_k_l3((const uint8_t *)q, (const uint8_t *)h, (const uint8_t *)a, nb));
}
void dt_dot_l1(const void *t, int32_t is_q4, const void *q, const void *s, const void *a, uint32_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t;
    if (is_q4) p->dot_q4_0_l1((const uint8_t *)q, (const uint8_t *)s, (const uint8_t *)a, nb, (float *)out);
    else p->dot_q8_0_l1((const uint8_t *)q, (const uint8_t *)s, (const uint8_t *)a, nb, (float *)out);
}
void dt_dot_mt(const void *t, int32_t op, const void *q, const void *s, const void *ap, uint32_t m, uint32_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t; const uint8_t *const *a = (const uint8_t *const *)ap;
    if (op == 0) p->dot_q8_0_l1_mt((const uint8_t *)q, (const uint8_t *)s, a, m, nb, (float *)out);
    else if (op == 1) p->dot_q4_0_l1_mt((const uint8_t *)q, (const uint8_t *)s, a, m, nb, (float *)out);
    else if (op == 2) p->dot_q8_0_l2((const uint8_t *)q, (const uint8_t *)s, a, m, nb, (float *)out);
    else p->dot_q4_0_l2((const uint8_t *)q, (const uint8_t *)s, a, m, nb, (float *)out);
}
void dt_dot_q8_4r(const void *t, const void *w, uint32_t rs, const void *a, uint32_t nb, void *out) {
    ((const ampk_tier *)t)->dot_q8_0_4r((const uint8_t *)w, rs, (const uint8_t *)a, nb, (float *)out);
}
void dt_dot_q8_l2_rg(const void *t, const void *q, const void *s, uint32_t qrg, uint32_t srg, uint32_t nrg,
                     const void *ap, uint32_t m, uint32_t nb, void *out) {
    ((const ampk_tier *)t)->dot_q8_0_l2_rg((const uint8_t *)q, (const uint8_t *)s, qrg, srg, nrg, (const uint8_t *const *)ap, m, nb, (float *)out);
}
void dt_dot_qk_mt(const void *t, int32_t is_q6, const void *h, uint32_t hs, const void *q, uint32_t qs,
                  const void *ap, uint32_t m, uint32_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t; const uint8_t *const *a = (const uint8_t *const *)ap;
    if (is_q6) p->dot_q6_k_mt((const uint8_t *)h, hs, (const uint8_t *)q, qs, a, m, nb, (float *)out);
    else p->dot_q4_k_mt((const uint8_t *)h, hs, (const uint8_t *)q, qs, a, m, nb, (float *)out);
}
void dt_dot_qk_4r(const void *t, int32_t is_q6, const void *h, uint32_t hs, uint32_t hrs, const void *q, uint32_t qs,
                  uint32_t qrs, uint32_t nrg, const void *ap, uint32_t m, uint32_t nb, void *out) {
    const ampk_tier *p = (const ampk_tier *)t; const uint8_t *const *a = (const uint8_t *const *)ap;
    if (is_q6) p->dot_q6_k_4r((const uint8_t *)h, hs, hrs, (const uint8_t *)q, qs, qrs, nrg, a, m, nb, (float *)out);
    else p->dot_q4_k_4r((const uint8_t *)h, hs, hrs, (const uint8_t *)q, qs, qrs, nrg, a, m, nb, (float *)out);
}
