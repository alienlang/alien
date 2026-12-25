/* Minimal I/O and guard-page helpers for Pure-Alien ml_mobile harnesses across hosted POSIX
 * (harness_hosted.c), freestanding AArch64 (nolibc_start.c), and Wasm32 (harness_wasm.c). */
#ifndef HARNESS_IO_H
#define HARNESS_IO_H

#include <stddef.h>
#include <stdint.h>

#include "ampk_kernels.h"

/* Compile-time ABI pins for Pure-Alien guard/dispatch/w7 harnesses across x86-64, AArch64, and Wasm32. */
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
_Static_assert((UINTPTR_MAX == UINT64_MAX && sizeof(void *) == 8) ||
               (UINTPTR_MAX == UINT32_MAX && sizeof(void *) == 4), "unsupported pointer width");
#define HX_SLOT(f, i) (offsetof(ampk_tier, f) == (i) * sizeof(void *) && sizeof(((ampk_tier *)0)->f) == sizeof(void *))
_Static_assert(sizeof(ampk_tier) == 22 * sizeof(void *) && HX_SLOT(name, 0) &&
               HX_SLOT(quant_a8_32, 1) && HX_SLOT(quant_a8_256, 2) && HX_SLOT(dot_q8_0, 3) &&
               HX_SLOT(dot_q8_0_4r, 4) && HX_SLOT(dot_q4_0, 5) && HX_SLOT(dot_q8_0_l1, 6) &&
               HX_SLOT(dot_q8_0_l1_mt, 7) && HX_SLOT(dot_q4_0_l1, 8) && HX_SLOT(dot_q4_0_l1_mt, 9) &&
               HX_SLOT(dot_q8_0_l2, 10) && HX_SLOT(dot_q8_0_l2_rg, 11) && HX_SLOT(dot_q4_0_l2, 12) &&
               HX_SLOT(dot_q4_k, 13) && HX_SLOT(dot_q4_k_l3, 14) && HX_SLOT(dot_q4_k_mt, 15) &&
               HX_SLOT(dot_q6_k, 16) && HX_SLOT(dot_q6_k_l3, 17) && HX_SLOT(dot_q6_k_mt, 18) &&
               HX_SLOT(dot_q4_k_4r, 19) && HX_SLOT(dot_q6_k_4r, 20) && HX_SLOT(dot_f32, 21),
               "ampk_tier 22-slot LP64/ILP32 vtable ABI pin");
#undef HX_SLOT

/* Dual-module Wasm function indices belong to the C module. Keep these typed calls here
 * and pass binary32 results as words so even signaling NaNs cross the FFI unchanged. */
#ifdef HX_TIER_IMPL
int32_t hx_ptr_width(void) { return sizeof(void *); }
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

/* String length (freestanding, no <string.h>). */
static inline size_t hx_len(const char *s) {
    size_t n = 0;
    while (s[n]) n++;
    return n;
}

/* Write a NUL-terminated string to fd 1 (stdout) or 2 (stderr). */
void hx_puts(int fd, const char *s);

/* Fixed-width Alien ABI on every target, including Wasm32: read a whole static-buffer file, or return -1. */
int64_t hx_read_file(const char *path, char **out);

/* bytes accessible bytes ending flush against a trailing PROT_NONE guard page (or NULL if unsupported). */
void *hx_guarded(uint64_t bytes);

/* bytes accessible bytes starting flush after a leading PROT_NONE guard page (or NULL if unsupported). */
void *hx_guarded_lead(uint64_t bytes);

/* Allocate untyped workspace storage (mmap on hosted/AArch64; unused on wasm32). */
void *hx_alloc_untyped(size_t bytes);

/* Release a mapping acquired via hx_guarded (lead=0), hx_guarded_lead (lead=1), or hx_alloc_untyped (lead=0). */
void hx_guarded_free(void *ptr, uint64_t bytes, int lead);

/* Allocate a zeroed C-facing scratch buffer (independent heap redzones on hosted builds). */
void *hx_buf_alloc(uint32_t bytes);

/* Release a buffer acquired via hx_buf_alloc. */
void hx_buf_free(void *ptr, uint32_t bytes);

#endif /* HARNESS_IO_H */
