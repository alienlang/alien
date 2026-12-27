/* Typed tier calls and memset/memcmp adapters for the Pure-Alien ml_mobile harnesses on hosted POSIX, freestanding
 * AArch64 (nolibc_start.c) and Wasm32 (harness_wasm.c). Their I/O is rt_io.aln and rt_out.aln. */
#ifndef HARNESS_IO_H
#define HARNESS_IO_H

#include <stddef.h>
#include <stdint.h>

#include "ampk_kernels.h"

/* Alien calls the integer and void kernels itself, except in native UBSan builds. There it takes
 * these typed calls, so the sanitizer checks the type of the implementation behind each slot and
 * not just its declaration. Binary32 results always cross as words, which keeps signaling NaNs
 * intact. The Wasm32 host supplies its own hx_fn_base; natively a slot already holds an address. */
#ifndef __has_feature
#define __has_feature(x) 0
#endif
#ifdef HX_TIER_IMPL
int32_t hx_ptr_width(void) { return sizeof(void *); }
uint32_t hx_fn_base(void) { return 0; }
int32_t hx_typed_calls(void) { return __has_feature(undefined_behavior_sanitizer); }
int32_t hx_quant(ampk_quant_a8_32_fn f, const float *x, uint32_t k, uint8_t *out) { return f(x, k, out); }
uint32_t hx_dot_f32(ampk_dot_f32_fn f, const float *x, const float *y, uint32_t n) { return ampk_f32_bits(f(x, y, n)); }
uint32_t hx_dot_qa(ampk_dot_qa8_fn f, const uint8_t *w, const uint8_t *a, uint32_t n) { return ampk_f32_bits(f(w, a, n)); }
uint32_t hx_dot_l3(ampk_dot_qa8_l3_fn f, const uint8_t *q, const uint8_t *h, const uint8_t *a, uint32_t n) {
    return ampk_f32_bits(f(q, h, a, n));
}
void hx_dot_l1(ampk_dot_qa8_l1_fn f, const uint8_t *q, const uint8_t *s, const uint8_t *a, uint32_t n, float *out) {
    f(q, s, a, n, out);
}
void hx_dot_mt(ampk_dot_qa8_l1_mt_fn f, const uint8_t *q, const uint8_t *s, const uint8_t *const *a,
               uint32_t m, uint32_t n, float *out) { f(q, s, a, m, n, out); }
#endif

/* The compiler may emit libc calls even with -ffreestanding. memcpy and memmove have
 * pointer-width ABIs; only the two int boundaries need adapters for Typed Alien-S. */
#ifdef HX_FREESTANDING_IMPL
extern void *hx_fill(uint8_t *, int64_t, size_t);
extern int64_t hx_compare(const uint8_t *, const uint8_t *, size_t);
void *memset(void *d, int v, size_t n) { return hx_fill(d, v, n); }
int memcmp(const void *a, const void *b, size_t n) { return (int)hx_compare(a, b, n); }
#endif

#endif /* HARNESS_IO_H */
