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
#if UINTPTR_MAX == UINT64_MAX
_Static_assert(sizeof(ampk_tier) == 176u && offsetof(ampk_tier, name) == 0u &&
               offsetof(ampk_tier, quant_a8_32) == 8u && offsetof(ampk_tier, quant_a8_256) == 16u &&
               offsetof(ampk_tier, dot_q8_0) == 24u && offsetof(ampk_tier, dot_q8_0_4r) == 32u &&
               offsetof(ampk_tier, dot_q4_0) == 40u && offsetof(ampk_tier, dot_q8_0_l1) == 48u &&
               offsetof(ampk_tier, dot_q8_0_l1_mt) == 56u && offsetof(ampk_tier, dot_q4_0_l1) == 64u &&
               offsetof(ampk_tier, dot_q4_0_l1_mt) == 72u && offsetof(ampk_tier, dot_q8_0_l2) == 80u &&
               offsetof(ampk_tier, dot_q8_0_l2_rg) == 88u && offsetof(ampk_tier, dot_q4_0_l2) == 96u &&
               offsetof(ampk_tier, dot_q4_k) == 104u && offsetof(ampk_tier, dot_q4_k_l3) == 112u &&
               offsetof(ampk_tier, dot_q4_k_mt) == 120u && offsetof(ampk_tier, dot_q6_k) == 128u &&
               offsetof(ampk_tier, dot_q6_k_l3) == 136u && offsetof(ampk_tier, dot_q6_k_mt) == 144u &&
               offsetof(ampk_tier, dot_q4_k_4r) == 152u && offsetof(ampk_tier, dot_q6_k_4r) == 160u &&
               offsetof(ampk_tier, dot_f32) == 168u,
               "ampk_tier 22-slot LP64 vtable ABI pin");
#elif UINTPTR_MAX == UINT32_MAX
_Static_assert(sizeof(ampk_tier) == 88u && offsetof(ampk_tier, name) == 0u &&
               offsetof(ampk_tier, quant_a8_32) == 4u && offsetof(ampk_tier, quant_a8_256) == 8u &&
               offsetof(ampk_tier, dot_q8_0) == 12u && offsetof(ampk_tier, dot_q8_0_4r) == 16u &&
               offsetof(ampk_tier, dot_q4_0) == 20u && offsetof(ampk_tier, dot_q8_0_l1) == 24u &&
               offsetof(ampk_tier, dot_q8_0_l1_mt) == 28u && offsetof(ampk_tier, dot_q4_0_l1) == 32u &&
               offsetof(ampk_tier, dot_q4_0_l1_mt) == 36u && offsetof(ampk_tier, dot_q8_0_l2) == 40u &&
               offsetof(ampk_tier, dot_q8_0_l2_rg) == 44u && offsetof(ampk_tier, dot_q4_0_l2) == 48u &&
               offsetof(ampk_tier, dot_q4_k) == 52u && offsetof(ampk_tier, dot_q4_k_l3) == 56u &&
               offsetof(ampk_tier, dot_q4_k_mt) == 60u && offsetof(ampk_tier, dot_q6_k) == 64u &&
               offsetof(ampk_tier, dot_q6_k_l3) == 68u && offsetof(ampk_tier, dot_q6_k_mt) == 72u &&
               offsetof(ampk_tier, dot_q4_k_4r) == 76u && offsetof(ampk_tier, dot_q6_k_4r) == 80u &&
               offsetof(ampk_tier, dot_f32) == 84u,
               "ampk_tier 22-slot ILP32 vtable ABI pin");
#else
#error "Unsupported pointer width for ampk_tier ABI pin"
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
