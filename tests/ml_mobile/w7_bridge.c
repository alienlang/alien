/* Minimal C11 FENV/clock/Alien--lib bridge for Pure-Alien tests/ml_mobile/rt_w7_harness.aln
 * (Section 12 Wave 7). Benchmark loops measure C->--lib calls, not Alien FFI overhead. */
#if !defined(AMPK_NOLIBC)
#define _POSIX_C_SOURCE 200809L
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#else
#include <stddef.h>
#include <stdint.h>
#endif

#define HX_BRACKET_IMPL
#include "fenv_hostile.h"
#include "harness_io.h"
#include "ampk_fenv.h"
#include "ampk_kernels.h"

extern int alien_lib_init(void);
extern int alien_lib_shutdown(void);
extern float alien_q8_0_dot_row(const uint8_t *w, const uint8_t *a, int64_t nb);
extern float alien_q8_0_dot_row_nocopy(const uint8_t *w, const uint8_t *a, int64_t nb);
extern float alien_q8_0_dot_row_i32(const uint8_t *w, const uint8_t *a, int64_t nb);
extern int64_t alien_q8_0_gemv(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb, float *out);
extern int64_t alien_q8_0_gemv_nocopy(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb, float *out);
extern int64_t alien_q8_0_noop(int64_t x);
extern int64_t alien_q8_0_copy_only(const uint8_t *w, const uint8_t *a, int64_t nb);
extern double alien_q8_0_bench_resident(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb,
                                        int64_t iters, int64_t mode);
extern int64_t alien_q8_0_bench_gemv_resident(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb,
                                              int64_t iters, float *out);

#if defined(AMPK_NOLIBC)
extern int64_t hx_key_create(uint32_t *);
extern int64_t hx_key_set(int64_t, void *);
extern void *hx_key_get(int64_t);
int pthread_key_create(unsigned *k, void (*dtor)(void *)) { (void)dtor; return (int)hx_key_create(k); }
int pthread_key_delete(unsigned k) { hx_key_set(k, 0); return 0; }
void *pthread_getspecific(unsigned k) { return hx_key_get(k); }
int pthread_setspecific(unsigned k, const void *v) { return (int)hx_key_set(k, (void *)(uintptr_t)v); }
int pthread_join(unsigned long t, void **ret) { (void)t; if (ret) *ret = 0; return 0; }
typedef struct { long tv_sec, tv_nsec; } w7_timespec;
static uint64_t now_ns(void) {
    w7_timespec ts = {0, 0};
    register long x8 __asm__("x8") = 113;
    register long x0 __asm__("x0") = 1;
    register long x1 __asm__("x1") = (long)&ts;
    __asm__ __volatile__("svc #0" : "+r"(x0) : "r"(x8), "r"(x1) : "memory");
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
#else
static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
#endif

static uint64_t d2u(double d) { uint64_t u = 0; AMPK_MEMCPY(&u, &d, 8); return u; }

int32_t w7b_lib_ctrl(int32_t op) { return op ? alien_lib_shutdown() : alien_lib_init(); }
/* Bits 0..1 = arch (0=x64, 1=a64, 2=other), bit 2 = AMPK_NOLIBC. */
int32_t w7b_arch_flags(void) {
    int32_t f =
#if defined(__x86_64__)
        0
#elif defined(__aarch64__)
        1
#else
        2
#endif
        ;
#if defined(AMPK_NOLIBC)
    f |= 4;
#endif
    return f;
}
uint32_t w7b_dot_one(int32_t kind, const void *t, const void *w, const void *a, int64_t nb) {
    const uint8_t *wb = (const uint8_t *)w, *ab = (const uint8_t *)a;
    if (kind == 0) return ampk_f32_bits(((const ampk_tier *)t)->dot_q8_0(wb, ab, (size_t)nb));
    if (kind == 1) return ampk_f32_bits(alien_q8_0_dot_row(wb, ab, nb));
    if (kind == 2) return ampk_f32_bits(alien_q8_0_dot_row_nocopy(wb, ab, nb));
    return ampk_f32_bits(alien_q8_0_dot_row_i32(wb, ab, nb));
}
uint64_t w7b_bench_loop(int32_t kind, const void *t, const void *w, const void *a, uint64_t m, uint64_t nb,
                        uint64_t iters, void *out_f, void *out_sum8) {
    const ampk_tier *tr = (const ampk_tier *)t;
    const uint8_t *wb = (const uint8_t *)w, *ab = (const uint8_t *)a;
    float *of = (float *)out_f;
    size_t rb = (size_t)nb * AMPK_Q8_0_BYTES;
    volatile int64_t isink = 0;
    volatile double dsink = 0.0;
    int64_t rc = 0;
    double d = 0.0;
    uint64_t t0 = now_ns();
    if (kind == 0) { for (uint64_t i = 0; i < iters; i++) rc += alien_q8_0_noop((int64_t)i); isink = rc; }
    else if (kind == 1) { for (uint64_t i = 0; i < iters; i++) rc += alien_q8_0_copy_only(wb + (i % m) * rb, ab, (int64_t)nb); isink = rc; }
    else if (kind == 2) { for (uint64_t i = 0; i < iters; i++) d += (double)tr->dot_q8_0(wb + (i % m) * rb, ab, (size_t)nb); dsink = d; }
    else if (kind == 3) { d = alien_q8_0_bench_resident(wb, ab, (int64_t)m, (int64_t)nb, (int64_t)iters, 0); dsink = d; }
    else if (kind == 4) { d = alien_q8_0_bench_resident(wb, ab, (int64_t)m, (int64_t)nb, (int64_t)iters, 1); dsink = d; }
    else if (kind == 5) { for (uint64_t i = 0; i < iters; i++) d += (double)alien_q8_0_dot_row(wb + (i % m) * rb, ab, (int64_t)nb); dsink = d; }
    else if (kind == 6) { for (uint64_t i = 0; i < iters; i++) d += (double)alien_q8_0_dot_row_nocopy(wb + (i % m) * rb, ab, (int64_t)nb); dsink = d; }
    else if (kind == 7) { for (uint64_t it = 0; it < iters; it++) for (size_t r = 0; r < (size_t)m; r++) of[r] = tr->dot_q8_0(wb + r * rb, ab, (size_t)nb); }
    else if (kind == 8) { rc = alien_q8_0_bench_gemv_resident(wb, ab, (int64_t)m, (int64_t)nb, (int64_t)iters, of); }
    else if (kind == 9) { for (uint64_t it = 0; it < iters; it++) rc |= alien_q8_0_gemv(wb, ab, (int64_t)m, (int64_t)nb, of); }
    else if (kind == 10) { for (uint64_t it = 0; it < iters; it++) rc |= alien_q8_0_gemv_nocopy(wb, ab, (int64_t)m, (int64_t)nb, of); }
    uint64_t dt = now_ns() - t0;
    (void)isink; (void)dsink;
    if (out_sum8) *(uint64_t *)out_sum8 = (kind >= 2 && kind <= 6) ? d2u(d) : (uint64_t)rc;
    return dt;
}
