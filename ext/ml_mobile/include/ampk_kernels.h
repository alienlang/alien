/* AMPK CPU kernel entry points shared by every tier (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.4,
 * 5.5 and 8). Bit-identical across tiers; requires contract FP env (FPCR==0 / MXCSR==0x1F80). */
#ifndef AMPK_KERNELS_H
#define AMPK_KERNELS_H

#include <stddef.h>
#include <stdint.h>
#include "ampk_numerics.h"

/* Function types of the tier table. Native-width results match Alien-S usize and Wasm call_indirect signatures.
 * For quantization entry points, input and output buffers must not overlap. */
typedef size_t ampk_quant_a8_32_fn(const float *x, size_t k, uint8_t *out);
typedef float ampk_dot_qa8_fn(const uint8_t *w, const uint8_t *a, size_t nb);
typedef void ampk_dot_q8_0_4r_fn(const uint8_t *w, size_t rs, const uint8_t *a, size_t nb, float out[4]);
typedef size_t ampk_dot_qa8_l1_fn(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]);
typedef size_t ampk_dot_qa8_l1_mt_fn(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a, size_t m, size_t nb, float *out);
typedef void ampk_dot_qa8_l2_rg_fn(const uint8_t *wq, const uint8_t *ws, size_t qrg, size_t srg, size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *out);
typedef float ampk_dot_qa8_l3_fn(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb);
typedef size_t ampk_dot_qk_mt_fn(const uint8_t *hdr, size_t hs, const uint8_t *qs, size_t qst, const uint8_t *const *a, size_t m, size_t nb, float *out);
typedef void ampk_dot_qk_4r_fn(const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs, size_t qst, size_t qrs, size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *out);
typedef float ampk_dot_f32_fn(const float *x, const float *y, size_t n);

typedef struct {
    const char *name; ampk_quant_a8_32_fn *quant_a8_32, *quant_a8_256;
    ampk_dot_qa8_fn *dot_q8_0; ampk_dot_q8_0_4r_fn *dot_q8_0_4r; ampk_dot_qa8_fn *dot_q4_0;
    ampk_dot_qa8_l1_fn *dot_q8_0_l1; ampk_dot_qa8_l1_mt_fn *dot_q8_0_l1_mt;
    ampk_dot_qa8_l1_fn *dot_q4_0_l1; ampk_dot_qa8_l1_mt_fn *dot_q4_0_l1_mt;
    ampk_dot_qa8_l1_mt_fn *dot_q8_0_l2; ampk_dot_qa8_l2_rg_fn *dot_q8_0_l2_rg; ampk_dot_qa8_l1_mt_fn *dot_q4_0_l2;
    ampk_dot_qa8_fn *dot_q4_k; ampk_dot_qa8_l3_fn *dot_q4_k_l3; ampk_dot_qk_mt_fn *dot_q4_k_mt;
    ampk_dot_qa8_fn *dot_q6_k; ampk_dot_qa8_l3_fn *dot_q6_k_l3; ampk_dot_qk_mt_fn *dot_q6_k_mt;
    ampk_dot_qk_4r_fn *dot_q4_k_4r, *dot_q6_k_4r; ampk_dot_f32_fn *dot_f32;
} ampk_tier;

/* Tier tables, and the kernels that a table borrows from another object. A tier keeps its other kernels static. */
extern const ampk_tier ampk_tier_scalar, ampk_tier_neon, ampk_tier_dotprod, ampk_tier_i8mm, ampk_tier_wasm, ampk_tier_wasm_relaxed;
#define AMPK_DECL_Q(Q, S) ampk_dot_qa8_fn ampk_dot_##Q##_a8_32_##S; ampk_dot_qa8_l1_fn ampk_dot_##Q##_l1_a8_32_##S; \
    ampk_dot_qa8_l1_mt_fn ampk_dot_##Q##_l1_mt_a8_32_##S, ampk_dot_##Q##_l2_a8_32_##S
#define AMPK_DECL_QK(Q, S) ampk_dot_qa8_fn ampk_dot_##Q##_a8_256_##S; ampk_dot_qa8_l3_fn ampk_dot_##Q##_l3_a8_256_##S; ampk_dot_qk_mt_fn ampk_dot_##Q##_mt_a8_256_##S
AMPK_DECL_Q(q8_0, scalar); AMPK_DECL_Q(q4_0, scalar); AMPK_DECL_QK(q4_k, scalar); AMPK_DECL_QK(q6_k, scalar);
AMPK_DECL_Q(q8_0, dotprod); AMPK_DECL_Q(q4_0, dotprod); AMPK_DECL_QK(q4_k, dotprod); AMPK_DECL_QK(q6_k, dotprod); AMPK_DECL_Q(q8_0, wasm);
#undef AMPK_DECL_Q
#undef AMPK_DECL_QK
ampk_quant_a8_32_fn ampk_quant_a8_32_scalar, ampk_quant_a8_256_scalar, ampk_quant_a8_32_neon, ampk_quant_a8_256_neon, ampk_quant_a8_32_wasm, ampk_quant_a8_256_wasm;
ampk_dot_f32_fn ampk_dot_f32_scalar, ampk_dot_f32_neon, ampk_dot_f32_wasm;
ampk_dot_q8_0_4r_fn ampk_dot_q8_0_4r_a8_32_dotprod, ampk_dot_q8_0_4r_a8_32_wasm;
ampk_dot_qa8_l2_rg_fn ampk_dot_q8_0_l2_rg_a8_32_wasm;
ampk_dot_qk_4r_fn ampk_dot_q4_k_4r_a8_256_dotprod, ampk_dot_q6_k_4r_a8_256_dotprod;

#define AMPK_TIER_INIT(NM, QF, Q8, Q84R, Q4, Q8L2, Q8RG, Q4L2, QK, Q4K4R, Q6K4R) { \
    NM, ampk_quant_a8_32_##QF, ampk_quant_a8_256_##QF, ampk_dot_q8_0_a8_32_##Q8, Q84R, ampk_dot_q4_0_a8_32_##Q4, \
    ampk_dot_q8_0_l1_a8_32_##Q8, ampk_dot_q8_0_l1_mt_a8_32_##Q8, ampk_dot_q4_0_l1_a8_32_##Q4, ampk_dot_q4_0_l1_mt_a8_32_##Q4, \
    Q8L2, Q8RG, Q4L2, ampk_dot_q4_k_a8_256_##QK, ampk_dot_q4_k_l3_a8_256_##QK, ampk_dot_q4_k_mt_a8_256_##QK, \
    ampk_dot_q6_k_a8_256_##QK, ampk_dot_q6_k_l3_a8_256_##QK, ampk_dot_q6_k_mt_a8_256_##QK, Q4K4R, Q6K4R, ampk_dot_f32_##QF }

#define AMPK_DEF_QUANT_A8(ATTR, FN, SCAN, Q32, F16, NOUNR) \
    ATTR int FN(int is_256, const float *x, size_t k, uint8_t *out) { \
        size_t ne = is_256 ? 256u : 32u, nb = is_256 ? AMPK_A8_256_BYTES : AMPK_A8_32_BYTES; \
        if (k % ne != 0u) return AMPK_ERR_ARG; \
        for (size_t b = 0u; b < k / ne; b++) { \
            const float *xb = x + b * ne; uint8_t *blk = out + b * nb; uint32_t ab = 0u; \
            if (!SCAN(xb, ne, &ab)) return AMPK_ERR_NONFINITE; \
            float amax = ampk_bits_f32(ab); \
            if (is_256) { \
                if (ab > AMPK_A8_256_MAX_BITS) return AMPK_ERR_RANGE; \
                if (ab < AMPK_A8_256_MIN_BITS) { AMPK_MEMSET(blk, 0, AMPK_A8_256_BYTES); continue; } \
                float id = 127.0f / amax; ampk_store_u32(blk, ampk_f32_bits(amax / 127.0f)); \
                NOUNR for (int g = 0; g < 8; g++) ampk_store_u16(blk + 4 + g * 2, (uint16_t)(int16_t)Q32(xb + g * 32, id, blk + 20 + g * 32)); \
            } else { \
                uint16_t h = F16(amax / 127.0f); if (h == 0x7C00u) return AMPK_ERR_RANGE; \
                if (h == 0u) { AMPK_MEMSET(blk, 0, AMPK_A8_32_BYTES); continue; } \
                ampk_store_u16(blk, h); ampk_store_u16(blk + 2, (uint16_t)(int16_t)Q32(xb, 127.0f / amax, blk + 4)); \
            } \
        } \
        return AMPK_OK; \
    }

#if defined(__wasm__)
static __attribute__((noinline, unused)) void ampk_zero_f32(float *out, size_t n) { for (size_t i = 0u; i < n; i++) out[i] = 0.0f; }
#else
static inline __attribute__((always_inline)) void ampk_zero_f32(float *out, size_t n) { for (size_t i = 0u; i < n; i++) out[i] = 0.0f; }
#endif
static inline uint64_t ampk_q4k_unpack1_u64(int is_mn, const uint8_t *sc12) {
    uint32_t u = ampk_load_u32(sc12 + (is_mn ? 4u : 0u)), u2 = ampk_load_u32(sc12 + 8u);
    return (uint64_t)(u & 0x3F3F3F3Fu) | ((uint64_t)(((is_mn ? (u2 >> 4) : u2) & 0x0F0F0F0Fu) | ((u >> 2) & 0x30303030u)) << 32);
}

typedef struct { unsigned dotprod, i8mm; } ampk_cpu_features;
#define AMPK_HWCAP_ASIMDDP (1ul << 20)
#define AMPK_HWCAP2_I8MM (1ul << 13)
const ampk_tier *ampk_find_tier(const char *name); const ampk_tier *ampk_select_tier(ampk_cpu_features f);
ampk_cpu_features ampk_cpu_from_hwcap(unsigned long hwcap, unsigned long hwcap2); ampk_cpu_features ampk_cpu_detect(void);
int ampk_tier_supported(const ampk_tier *t, ampk_cpu_features f);
#endif /* AMPK_KERNELS_H */
