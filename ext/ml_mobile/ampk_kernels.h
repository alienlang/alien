/* AMPK CPU kernel entry points shared by every tier (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.4,
 * 5.5 and 8). Each tier provides the same functions with a tier suffix; the results are bit-identical
 * across tiers for every successful call. */
#ifndef AMPK_KERNELS_H
#define AMPK_KERNELS_H

#include <stddef.h>
#include <stdint.h>

#include "ampk_numerics.h"

/* Quantize k binary32 activations to k / 32 A8_32 blocks (Section 5.4), block by block in order.
 * Returns AMPK_OK, or the status of the first failing block: AMPK_ERR_NONFINITE (a NaN or infinite
 * input) or AMPK_ERR_RANGE (scale overflow); AMPK_ERR_ARG when k is not a multiple of 32. On an
 * error the output is unspecified. */
typedef int (*ampk_quant_a8_32_fn)(const float *x, size_t k, uint8_t *out);

/* Dot product of one row of nb Q8_0 (or Q4_0) blocks with nb A8_32 blocks (Section 5.5). */
typedef float (*ampk_dot_qa8_fn)(const uint8_t *w, const uint8_t *a, size_t nb);

/* Layout-1 (R=4, C=Bq) 4-row group dot product of Q8_0 or XOR-0x88 Q4_0 with nb A8_32 blocks
 * (Sections 4.3, 5.5 and 8.1). wq points to row group g's quant data, ws to its FP16 scale array. */
typedef void (*ampk_dot_qa8_l1_fn)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]);

/* Dot product of two binary32 vectors of length n with the eight-partial rule (Section 5.5). */
typedef float (*ampk_dot_f32_fn)(const float *x, const float *y, size_t n);

int ampk_quant_a8_32_scalar(const float *x, size_t k, uint8_t *out);
float ampk_dot_q8_0_a8_32_scalar(const uint8_t *w, const uint8_t *a, size_t nb);
float ampk_dot_q4_0_a8_32_scalar(const uint8_t *w, const uint8_t *a, size_t nb);
void ampk_dot_q8_0_l1_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]);
void ampk_dot_q4_0_l1_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]);
float ampk_dot_f32_scalar(const float *x, const float *y, size_t n);

/* One CPU tier: its name and its kernel entry points (Section 8 dispatch picks one per process). */
typedef struct {
    const char *name;
    ampk_quant_a8_32_fn quant_a8_32;
    ampk_dot_qa8_fn dot_q8_0;
    ampk_dot_qa8_fn dot_q4_0;
    ampk_dot_qa8_l1_fn dot_q8_0_l1;
    ampk_dot_qa8_l1_fn dot_q4_0_l1;
    ampk_dot_f32_fn dot_f32;
} ampk_tier;

extern const ampk_tier ampk_tier_scalar;
#if defined(__aarch64__)
extern const ampk_tier ampk_tier_neon;
extern const ampk_tier ampk_tier_dotprod;

int ampk_quant_a8_32_neon(const float *x, size_t k, uint8_t *out);
float ampk_dot_q8_0_a8_32_neon(const uint8_t *w, const uint8_t *a, size_t nb);
float ampk_dot_q4_0_a8_32_neon(const uint8_t *w, const uint8_t *a, size_t nb);
void ampk_dot_q8_0_l1_a8_32_neon(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]);
void ampk_dot_q4_0_l1_a8_32_neon(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]);
float ampk_dot_f32_neon(const float *x, const float *y, size_t n);
int ampk_quant_a8_32_dotprod(const float *x, size_t k, uint8_t *out);
float ampk_dot_q8_0_a8_32_dotprod(const uint8_t *w, const uint8_t *a, size_t nb);
float ampk_dot_q4_0_a8_32_dotprod(const uint8_t *w, const uint8_t *a, size_t nb);
void ampk_dot_q8_0_l1_a8_32_dotprod(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]);
void ampk_dot_q4_0_l1_a8_32_dotprod(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]);
float ampk_dot_f32_dotprod(const float *x, const float *y, size_t n);
#endif

/* The compiled-in tier with this name, or a null pointer (ampk_tiers.c). */
const ampk_tier *ampk_find_tier(const char *name);

/* CPU features that dispatch checks (ampk_cpu.c). */
typedef struct {
    unsigned dotprod;
    unsigned i8mm;
} ampk_cpu_features;

/* Linux and Android auxiliary-vector keys and bits (AT_HWCAP, AT_HWCAP2, HWCAP_ASIMDDP, HWCAP2_I8MM). */
#define AMPK_AT_HWCAP 16ul
#define AMPK_AT_HWCAP2 26ul
#define AMPK_HWCAP_ASIMDDP (1ul << 20)
#define AMPK_HWCAP2_I8MM (1ul << 13)

/* The features in a Linux hwcap pair. */
ampk_cpu_features ampk_cpu_from_hwcap(unsigned long hwcap, unsigned long hwcap2);

/* The running CPU's features: getauxval on Linux and Android, sysctlbyname on Apple, none elsewhere. */
ampk_cpu_features ampk_cpu_detect(void);

/* The best tier whose every required feature f reports (scalar off AArch64). */
const ampk_tier *ampk_select_tier(ampk_cpu_features f);

#endif /* AMPK_KERNELS_H */
