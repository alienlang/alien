/* AMPK CPU kernel entry points shared by every tier (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.4,
 * 5.5 and 8). Results are bit-identical across tiers. Precondition: contract FP env active (FPCR==0
 * on AArch64, MXCSR==0x1F80 on x86-64) via ampk_fenv_call; AArch64 fcvtl requires AHP==0, DN==0. */
#ifndef AMPK_KERNELS_H
#define AMPK_KERNELS_H

#include <stddef.h>
#include <stdint.h>

#include "ampk_numerics.h"

typedef int (*ampk_quant_a8_32_fn)(const float *x, size_t k, uint8_t *out);
typedef int (*ampk_quant_a8_256_fn)(const float *x, size_t k, uint8_t *out);
typedef float (*ampk_dot_qa8_fn)(const uint8_t *w, const uint8_t *a, size_t nb);
typedef void (*ampk_dot_q8_0_4r_fn)(const uint8_t *w, size_t w_row_stride, const uint8_t *a, size_t nb, float out[4]);
typedef void (*ampk_dot_qa8_l1_fn)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]);
typedef void (*ampk_dot_qa8_l1_mt_fn)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                      size_t m, size_t nb, float *out);
typedef void (*ampk_dot_qa8_l2_fn)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                   size_t m, size_t nb, float *out);
typedef void (*ampk_dot_qa8_l2_rg_fn)(const uint8_t *wq, const uint8_t *ws,
                                      size_t q_rg_bytes, size_t s_rg_bytes, size_t n_rg,
                                      const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out);
typedef float (*ampk_dot_qa8_l3_fn)(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb);
typedef void (*ampk_dot_qk_mt_fn)(const uint8_t *hdr, size_t h_stride, const uint8_t *qs, size_t q_stride,
                                  const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out);
typedef void (*ampk_dot_qk_4r_fn)(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                  const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                                  const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out);
typedef float (*ampk_dot_f32_fn)(const float *x, const float *y, size_t n);

typedef struct {
    const char *name;
    ampk_quant_a8_32_fn quant_a8_32;
    ampk_quant_a8_256_fn quant_a8_256;
    ampk_dot_qa8_fn dot_q8_0;
    ampk_dot_q8_0_4r_fn dot_q8_0_4r;
    ampk_dot_qa8_fn dot_q4_0;
    ampk_dot_qa8_l1_fn dot_q8_0_l1;
    ampk_dot_qa8_l1_mt_fn dot_q8_0_l1_mt;
    ampk_dot_qa8_l1_fn dot_q4_0_l1;
    ampk_dot_qa8_l1_mt_fn dot_q4_0_l1_mt;
    ampk_dot_qa8_l2_fn dot_q8_0_l2;
    ampk_dot_qa8_l2_rg_fn dot_q8_0_l2_rg;
    ampk_dot_qa8_l2_fn dot_q4_0_l2;
    ampk_dot_qa8_fn dot_q4_k;
    ampk_dot_qa8_l3_fn dot_q4_k_l3;
    ampk_dot_qk_mt_fn dot_q4_k_mt;
    ampk_dot_qa8_fn dot_q6_k;
    ampk_dot_qa8_l3_fn dot_q6_k_l3;
    ampk_dot_qk_mt_fn dot_q6_k_mt;
    ampk_dot_qk_4r_fn dot_q4_k_4r;
    ampk_dot_qk_4r_fn dot_q6_k_4r;
    ampk_dot_f32_fn dot_f32;
} ampk_tier;

#define AMPK_DECL_QUANT_F32(S)                                                                            \
    int ampk_quant_a8_32_##S(const float *x, size_t k, uint8_t *out);                                     \
    int ampk_quant_a8_256_##S(const float *x, size_t k, uint8_t *out);                                    \
    float ampk_dot_f32_##S(const float *x, const float *y, size_t n)

#define AMPK_DECL_Q_GROUP(Q, S)                                                                           \
    float ampk_dot_##Q##_a8_32_##S(const uint8_t *w, const uint8_t *a, size_t nb);                        \
    void ampk_dot_##Q##_l1_a8_32_##S(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb,   \
                                     float out[4]);                                                       \
    void ampk_dot_##Q##_l1_mt_a8_32_##S(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a,    \
                                        size_t m, size_t nb, float *out);                                 \
    void ampk_dot_##Q##_l2_a8_32_##S(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a,       \
                                     size_t m, size_t nb, float *out)

#define AMPK_DECL_QK_ONE(Q, S)                                                                            \
    float ampk_dot_##Q##_a8_256_##S(const uint8_t *w, const uint8_t *a, size_t nb);                       \
    float ampk_dot_##Q##_l3_a8_256_##S(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb);\
    void ampk_dot_##Q##_mt_a8_256_##S(const uint8_t *hdr, size_t hs, const uint8_t *qs, size_t qs_,       \
                                      const uint8_t *const *a, size_t m, size_t nb, float *out)

#define AMPK_DECL_QK_4R(S)                                                                                \
    void ampk_dot_q4_k_4r_a8_256_##S(const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs,        \
                                     size_t qst, size_t qrs, size_t n_rg, const uint8_t *const *a,        \
                                     size_t m, size_t nb, float *out);                                    \
    void ampk_dot_q6_k_4r_a8_256_##S(const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs,        \
                                     size_t qst, size_t qrs, size_t n_rg, const uint8_t *const *a,        \
                                     size_t m, size_t nb, float *out)

#define AMPK_DECL_Q8_4R(S)                                                                                \
    void ampk_dot_q8_0_4r_a8_32_##S(const uint8_t *w, size_t rs, const uint8_t *a, size_t nb, float out[4])

#define AMPK_DECL_Q8_L2_RG(S)                                                                             \
    void ampk_dot_q8_0_l2_rg_a8_32_##S(const uint8_t *wq, const uint8_t *ws, size_t qrg, size_t srg,      \
                                       size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *out)

#define AMPK_DECL_BASE(S)                                                                                 \
    AMPK_DECL_QUANT_F32(S); AMPK_DECL_Q_GROUP(q8_0, S); AMPK_DECL_Q_GROUP(q4_0, S);                       \
    AMPK_DECL_QK_ONE(q4_k, S); AMPK_DECL_QK_ONE(q6_k, S)

extern const ampk_tier ampk_tier_scalar;
AMPK_DECL_BASE(scalar);

#if defined(__aarch64__)
extern const ampk_tier ampk_tier_neon, ampk_tier_dotprod, ampk_tier_i8mm;
AMPK_DECL_BASE(neon);
AMPK_DECL_Q_GROUP(q8_0, dotprod);
AMPK_DECL_Q8_4R(dotprod);
AMPK_DECL_Q_GROUP(q4_0, dotprod);
AMPK_DECL_QK_ONE(q4_k, dotprod);
AMPK_DECL_QK_ONE(q6_k, dotprod);
AMPK_DECL_QK_4R(dotprod);
void ampk_dot_q8_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out);
AMPK_DECL_Q8_L2_RG(i8mm);
void ampk_dot_q4_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out);
AMPK_DECL_QK_4R(i8mm);
#endif

#if defined(__wasm_simd128__)
extern const ampk_tier ampk_tier_wasm;
AMPK_DECL_BASE(wasm);
AMPK_DECL_Q8_4R(wasm);
AMPK_DECL_Q8_L2_RG(wasm);
AMPK_DECL_QK_4R(wasm);
#if defined(__wasm_relaxed_simd__) || defined(AMPK_WASM_RELAXED_BUILD)
extern const ampk_tier ampk_tier_wasm_relaxed;
AMPK_DECL_Q_GROUP(q4_0, wasm_relaxed);
AMPK_DECL_QK_ONE(q4_k, wasm_relaxed);
AMPK_DECL_QK_ONE(q6_k, wasm_relaxed);
AMPK_DECL_QK_4R(wasm_relaxed);
#endif
#endif

#undef AMPK_DECL_QUANT_F32
#undef AMPK_DECL_Q_GROUP
#undef AMPK_DECL_QK_ONE
#undef AMPK_DECL_QK_4R
#undef AMPK_DECL_Q8_4R
#undef AMPK_DECL_Q8_L2_RG
#undef AMPK_DECL_BASE

const ampk_tier *ampk_find_tier(const char *name);

typedef struct {
    unsigned dotprod;
    unsigned i8mm;
} ampk_cpu_features;

#define AMPK_AT_HWCAP 16ul
#define AMPK_AT_HWCAP2 26ul
#define AMPK_HWCAP_ASIMDDP (1ul << 20)
#define AMPK_HWCAP2_I8MM (1ul << 13)

ampk_cpu_features ampk_cpu_from_hwcap(unsigned long hwcap, unsigned long hwcap2);
ampk_cpu_features ampk_cpu_detect(void);
const ampk_tier *ampk_select_tier(ampk_cpu_features f);
int ampk_tier_supported(const ampk_tier *t, ampk_cpu_features f);

#endif /* AMPK_KERNELS_H */
