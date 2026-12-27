/* AArch64 primitives and static-function entries that the Pure-Alien E2E binaries rt_runtime_a64.aln,
 * rt_speech_a64.aln and rt_vision_a64.aln cannot express themselves. rt_a64_common.aln maps, binds and loads the
 * model. Linked with nolibc_start.c under qemu-aarch64. */
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_meta_tail.h"
#include "ampk_rt_internal.h"

#if !defined(__aarch64__)
#error "mlm_a64_bridge.c needs AArch64"
#endif

const void *a64_tier_canon(int32_t kind);
int a64_validate_meta_tail(const uint8_t *tail, uint64_t n, uint32_t vocab, uint32_t kind, ampk_err *err);
int a64_validate_loaded_sections(ampk_model *m, uint8_t *r1, uint64_t meta_end, ampk_err *err);

const void *a64_tier_canon(int32_t kind) {
    const ampk_tier *const tiers[4] = {&ampk_tier_scalar, &ampk_tier_neon, &ampk_tier_dotprod, &ampk_tier_i8mm};
    return (kind >= 0 && kind < 4) ? (const void *)tiers[kind] : NULL;
}

/* The hosted loader's validators are static functions in ampk_meta_tail.h, so Alien cannot link to them. */
int a64_validate_meta_tail(const uint8_t *tail, uint64_t n, uint32_t vocab, uint32_t kind, ampk_err *err) {
    return ampk_validate_meta_tail(tail, n, vocab, kind, err);
}
int a64_validate_loaded_sections(ampk_model *m, uint8_t *r1, uint64_t meta_end, ampk_err *err) {
    return ampk_validate_loaded_sections(m, r1, meta_end, err);
}

uint32_t a64_dot_f16_f32(const void *w, const void *x, uint64_t n);
uint32_t a64_expdiff_f32(uint32_t a, uint32_t b);
uint32_t a64_dot_f16_f32(const void *w, const void *x, uint64_t n) {
    return ampk_f32_bits(ampk_dot_f16_f32((const uint8_t *)w, (const float *)x, (size_t)n));
}
uint32_t a64_expdiff_f32(uint32_t a, uint32_t b) {
    return ampk_f32_bits(ampk_expdiff_f32(ampk_bits_f32(a), ampk_bits_f32(b)));
}
