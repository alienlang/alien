/* Minimal C11 FENV/clock/Alien--lib bridge for Pure-Alien tests/ml_mobile/rt_w7_harness.aln
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 12 Wave 7). Keeps all hostile FPCR/MXCSR transitions
 * and tight C->--lib benchmark loops in C while all W7P1 parsing, inventory, and assertions run in Alien. */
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

#include "fenv_hostile.h"
#include "harness_io.h"
#include "ampk_fenv.h"
#include "ampk_kernels.h"

extern int alien_lib_init(void);
extern int alien_lib_shutdown(void);
extern float alien_q8_0_dot_row(const uint8_t *w, const uint8_t *a, int64_t nb);
extern float alien_q8_0_dot_row_nocopy(const uint8_t *w, const uint8_t *a, int64_t nb);
extern float alien_q8_0_dot_row_i32(const uint8_t *w, const uint8_t *a, int64_t nb);
extern int64_t alien_q8_0_max_nb_i32(void);
extern int64_t alien_q8_0_gemv(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb, float *out);
extern int64_t alien_q8_0_gemv_nocopy(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb, float *out);
extern int64_t alien_q8_0_noop(int64_t x);
extern int64_t alien_q8_0_copy_only(const uint8_t *w, const uint8_t *a, int64_t nb);
extern double alien_q8_0_bench_resident(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb,
                                        int64_t iters, int64_t mode);
extern int64_t alien_q8_0_bench_gemv_resident(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb,
                                              int64_t iters, float *out);

#if defined(AMPK_NOLIBC)
static void *g_tls_slots[16];
static unsigned g_tls_next = 0;
int pthread_key_create(unsigned *k, void (*dtor)(void *));
int pthread_key_delete(unsigned k);
void *pthread_getspecific(unsigned k);
int pthread_setspecific(unsigned k, const void *v);
int pthread_join(unsigned long t, void **ret);
int pthread_key_create(unsigned *k, void (*dtor)(void *)) {
    (void)dtor;
    if (g_tls_next >= 16u) return 11;
    *k = g_tls_next++;
    return 0;
}
int pthread_key_delete(unsigned k) { if (k < 16u) g_tls_slots[k] = 0; return 0; }
void *pthread_getspecific(unsigned k) { return k < 16u ? g_tls_slots[k] : 0; }
int pthread_setspecific(unsigned k, const void *v) {
    if (k >= 16u) return 22;
    g_tls_slots[k] = (void *)(uintptr_t)v;
    return 0;
}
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

int32_t w7b_init(void);
int32_t w7b_shut(void);
int32_t w7b_is_nolibc(void);
int32_t w7b_arch_kind(void);
const void *w7b_find_tier(const char *name);
const char *w7b_tier_name(const void *t);
int32_t w7b_tier_has_dot(const void *t);
int64_t w7b_read_file(const char *path, void *out_ptr8);
void w7b_copy_bytes(void *dst, const void *src, uint64_t n);
uint32_t w7b_dot_one(int32_t kind, const void *t, const void *w, const void *a, int64_t nb);
int64_t w7b_gemv(int32_t kind, const void *w, const void *a, int64_t m, int64_t nb, void *out);
void w7b_bracket_enter(int32_t hostile, void *out_regs32);
void w7b_bracket_leave(void *out_regs32);
void w7b_fenv_set(uint64_t mode);
void w7b_fenv_reset(void);
uint64_t w7b_bench_resident_bits(const void *w, const void *a, int64_t m, int64_t nb, int64_t iters, int64_t mode);
uint64_t w7b_bench_loop(int32_t kind, const void *t, const void *w, const void *a, uint64_t m, uint64_t nb,
                        uint64_t iters, void *out_f, void *out_sum8);

int32_t w7b_init(void) { return alien_lib_init(); }
int32_t w7b_shut(void) { return alien_lib_shutdown(); }
int32_t w7b_is_nolibc(void) {
#if defined(AMPK_NOLIBC)
    return 1;
#else
    return 0;
#endif
}
int32_t w7b_arch_kind(void) {
#if defined(__x86_64__)
    return 0;
#elif defined(__aarch64__)
    return 1;
#else
    return 2;
#endif
}
const void *w7b_find_tier(const char *name) { return (const void *)ampk_find_tier(name); }
const char *w7b_tier_name(const void *t) { return t && ((const ampk_tier *)t)->name ? ((const ampk_tier *)t)->name : ""; }
int32_t w7b_tier_has_dot(const void *t) { return (t && ((const ampk_tier *)t)->dot_q8_0 != 0) ? 1 : 0; }
int64_t w7b_read_file(const char *path, void *out_ptr8) {
    char *p = 0;
    long n = hx_read_file(path, &p);
    *(void **)out_ptr8 = (void *)p;
    return (int64_t)n;
}
void w7b_copy_bytes(void *dst, const void *src, uint64_t n) {
    uint8_t *d = (uint8_t *)dst; const uint8_t *s = (const uint8_t *)src;
    for (uint64_t i = 0; i < n; i++) d[i] = s[i];
}
uint32_t w7b_dot_one(int32_t kind, const void *t, const void *w, const void *a, int64_t nb) {
    const uint8_t *wb = (const uint8_t *)w, *ab = (const uint8_t *)a;
    if (kind == 0) return ampk_f32_bits(((const ampk_tier *)t)->dot_q8_0(wb, ab, (size_t)nb));
    if (kind == 1) return ampk_f32_bits(alien_q8_0_dot_row(wb, ab, nb));
    if (kind == 2) return ampk_f32_bits(alien_q8_0_dot_row_nocopy(wb, ab, nb));
    return ampk_f32_bits(alien_q8_0_dot_row_i32(wb, ab, nb));
}
int64_t w7b_gemv(int32_t kind, const void *w, const void *a, int64_t m, int64_t nb, void *out) {
    const uint8_t *wb = (const uint8_t *)w, *ab = (const uint8_t *)a;
    return kind == 0 ? alien_q8_0_gemv(wb, ab, m, nb, (float *)out)
                     : alien_q8_0_gemv_nocopy(wb, ab, m, nb, (float *)out);
}
/* Saved caller environment for the w7b_bracket_enter/leave halves. The full W7P1 parity suite (pack, GEMV
 * and ABI guards) runs between them; every kernel call is an out-of-line call into another translation unit. */
static ampk_fenv_saved g_brk_env;
void w7b_bracket_enter(int32_t hostile, void *out_regs32) {
    uint64_t *r = (uint64_t *)out_regs32;
#if !defined(HX_NO_FENV)
    if (hostile) hx_fenv_set(HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS);
#else
    (void)hostile;
#endif
    ampk_fenv_read(&r[0], &r[1]);
    ampk_fenv_enter(&g_brk_env);
}
void w7b_bracket_leave(void *out_regs32) {
    uint64_t *r = (uint64_t *)out_regs32;
    ampk_fenv_leave(&g_brk_env);
    ampk_fenv_read(&r[2], &r[3]);
#if !defined(HX_NO_FENV)
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
#endif
}
/* Unbracketed hostile mode for one full hostile-subset pack pass (rows + ABI guards), then contract reset. */
void w7b_fenv_set(uint64_t mode) {
#if !defined(HX_NO_FENV)
    hx_fenv_set(mode, 0);
#else
    (void)mode;
#endif
}
void w7b_fenv_reset(void) {
#if !defined(HX_NO_FENV)
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
#endif
}
uint64_t w7b_bench_resident_bits(const void *w, const void *a, int64_t m, int64_t nb, int64_t iters, int64_t mode) {
    return d2u(alien_q8_0_bench_resident((const uint8_t *)w, (const uint8_t *)a, m, nb, iters, mode));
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
