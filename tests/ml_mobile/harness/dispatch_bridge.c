/* Minimal C11 ABI & tier-table bridge for Pure-Alien CPU dispatch tests (rt_dispatch_core.aln)
 * across hosted x86-64, freestanding AArch64, and freestanding Wasm32 (SIMD128 / Relaxed-SIMD). */
#define HX_TIER_IMPL
#include "harness_io.h"

const void *dt_scalar_tier(void) { return (const void *)&ampk_tier_scalar; }
int32_t dt_detect_feats(void) {
    ampk_cpu_features f = ampk_cpu_detect();
    return (f.dotprod ? 1 : 0) | (f.i8mm ? 2 : 0);
}
const void *dt_select_detected(void) { return (const void *)ampk_select_tier(ampk_cpu_detect()); }
/* CPU features for hwcap mask bit 0 = ASIMDDP, bit 1 = I8MM. */
static ampk_cpu_features dt_feats(int32_t mask) {
    return ampk_cpu_from_hwcap((mask & 1) ? AMPK_HWCAP_ASIMDDP : 0ul, (mask & 2) ? AMPK_HWCAP2_I8MM : 0ul);
}
const void *dt_select_forced(int32_t mask) { return (const void *)ampk_select_tier(dt_feats(mask)); }
/* Raw ampk_tier_supported probe for tier t (NULL allowed); the expected matrix lives in rt_dispatch_core.aln. */
int32_t dt_tier_supported(const void *t, int32_t mask) {
    return ampk_tier_supported((const ampk_tier *)t, dt_feats(mask)) ? 1 : 0;
}
#define DT_FN(f) ((void (*)(void))(f))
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
