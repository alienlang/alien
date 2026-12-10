/* Wave 7 native differential, hostile-fenv and benchmark harness for Alien-native Q8_0 kernels
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 12 Wave 7).
 *
 * Links the Alien --lib object (w7_lib_entry.aln + lib/ml_mobile/kernels_q8.aln) alongside C11
 * ampk_tier_scalar.c (and on AArch64, ampk_tier_neon.c + ampk_tier_dotprod.c) and ampk_fenv.c.
 * Builds both hosted on x86-64 (harness_hosted.c) and freestanding on AArch64 (-DAMPK_NOLIBC with
 * nolibc_start.c) so the exact same suite runs natively on x86-64 and under qemu-aarch64.
 *
 * Usage: w7_harness [--tier scalar|neon|dotprod] [--hostile] [--bench] */
#if !defined(AMPK_NOLIBC)
#define _POSIX_C_SOURCE 200809L
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#else
#include <stddef.h>
#include <stdint.h>
extern int memcmp(const void *a, const void *b, size_t n);
#endif

#include "fenv_hostile.h"
#include "harness_io.h"

#include "ampk_fenv.h"
#include "ampk_kernels.h"

/* Alien --lib lifecycle and Wave 7 Q8_0 kernel exports (tests/ml_mobile/w7_lib_entry.aln). */
extern int alien_lib_init(void);
extern int alien_lib_shutdown(void);
extern float alien_q8_0_dot_row(const uint8_t *w, const uint8_t *a, int64_t nb);
extern float alien_q8_0_dot_row_nocopy(const uint8_t *w, const uint8_t *a, int64_t nb);
extern float alien_q8_0_dot_row_i32(const uint8_t *w, const uint8_t *a, int64_t nb);
extern int64_t alien_q8_0_gemv(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb, float *out);
extern int64_t alien_q8_0_gemv_nocopy(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb, float *out);
extern int64_t alien_q8_0_noop(int64_t x);
extern int64_t alien_q8_0_copy_only(const uint8_t *w, const uint8_t *a, int64_t nb);
extern float alien_q8_0_bench_resident(const uint8_t *w, const uint8_t *a, int64_t nb, int64_t iters, int64_t mode);
extern int64_t alien_q8_0_bench_gemv_resident(const uint8_t *w, const uint8_t *a, int64_t m, int64_t nb,
                                              int64_t iters, float *out);

#if defined(AMPK_NOLIBC)
/* Minimal single-threaded pthread/TLS stubs and monotonic clock for freestanding AArch64 --lib runs. */
static uintptr_t g_stack_top = 0;
static void *g_tls_slots[16];
static unsigned g_tls_next = 0;

unsigned long pthread_self(void);
int pthread_getattr_np(unsigned long t, void *a);
int pthread_attr_getstack(void *a, void **addr, size_t *sz);
int pthread_attr_destroy(void *a);
int pthread_key_create(unsigned *k, void (*dtor)(void *));
int pthread_key_delete(unsigned k);
void *pthread_getspecific(unsigned k);
int pthread_setspecific(unsigned k, const void *v);
int pthread_join(unsigned long t, void **ret);

unsigned long pthread_self(void) { return 1ul; }
int pthread_getattr_np(unsigned long t, void *a) {
    (void)t;
    (void)a;
    return 0;
}
int pthread_attr_getstack(void *a, void **addr, size_t *sz) {
    (void)a;
    *sz = 4ul << 20;
    *addr = (void *)(g_stack_top - *sz);
    return 0;
}
int pthread_attr_destroy(void *a) {
    (void)a;
    return 0;
}
int pthread_key_create(unsigned *k, void (*dtor)(void *)) {
    (void)dtor;
    if (g_tls_next >= 16u) return 11;
    *k = g_tls_next++;
    return 0;
}
int pthread_key_delete(unsigned k) {
    if (k < 16u) g_tls_slots[k] = 0;
    return 0;
}
void *pthread_getspecific(unsigned k) { return k < 16u ? g_tls_slots[k] : 0; }
int pthread_setspecific(unsigned k, const void *v) {
    if (k >= 16u) return 22;
    g_tls_slots[k] = (void *)(uintptr_t)v;
    return 0;
}
int pthread_join(unsigned long t, void **ret) {
    (void)t;
    if (ret) *ret = 0;
    return 0;
}

typedef struct {
    long tv_sec;
    long tv_nsec;
} w7_timespec;

static uint64_t hx_now_ns(void) {
    w7_timespec ts = {0, 0};
    register long x8 __asm__("x8") = 113; /* SYS_clock_gettime on aarch64 */
    register long x0 __asm__("x0") = 1;   /* CLOCK_MONOTONIC */
    register long x1 __asm__("x1") = (long)&ts;
    __asm__ __volatile__("svc #0" : "+r"(x0) : "r"(x8), "r"(x1) : "memory");
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
#else
static uint64_t hx_now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
#endif

#define W7_MAX_ROWS 64u
#define W7_MAX_NB 64u
#define W7_W_CAP (W7_MAX_ROWS * W7_MAX_NB * AMPK_Q8_0_BYTES)
#define W7_A_CAP (W7_MAX_NB * AMPK_A8_32_BYTES)

static uint8_t *g_w_buf = 0;
static uint8_t *g_a_buf = 0;
static float g_out_c[W7_MAX_ROWS];
static float g_out_a[W7_MAX_ROWS];
static float g_out_nc[W7_MAX_ROWS];

/* Deterministic xorshift32 PRNG. */
static uint32_t xs32(uint32_t *st) {
    uint32_t x = *st;
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    *st = x;
    return x;
}

/* Fill one Q8_0 block (34 bytes: LE f16 scale + 32 signed i8 quants). */
static void fill_q8_block(uint8_t *dst, uint16_t d_bits, const int8_t qs[32]) {
    ampk_store_u16(dst, d_bits);
    for (int j = 0; j < 32; j++) dst[2 + j] = (uint8_t)qs[j];
}

/* Fill one A8_32 block (36 bytes: LE f16 scale + LE i16 sum + 32 signed i8 quants). */
static void fill_a8_block(uint8_t *dst, uint16_t d_bits, const int8_t qs[32]) {
    int32_t s = 0;
    for (int j = 0; j < 32; j++) {
        dst[4 + j] = (uint8_t)qs[j];
        s += (int32_t)qs[j];
    }
    ampk_store_u16(dst, d_bits);
    ampk_store_u16(dst + 2, (uint16_t)(int16_t)s);
}

/* Choose a finite f16 bit pattern covering zero, -0, subnormals, normals, negatives, max f16. */
static uint16_t pick_scale(uint32_t *st) {
    static const uint16_t edges[12] = {
        0x0000u, 0x8000u, 0x0001u, 0x8001u, 0x03FFu, 0x83FFu,
        0x0400u, 0x3C00u, 0xBC00u, 0x7BFFu, 0xFBFFu, 0x3555u,
    };
    uint32_t r = xs32(st);
    if ((r & 3u) == 0u) return edges[(r >> 2) % 12u];
    uint16_t sign = (uint16_t)((r & 0x8000u));
    uint16_t exp = (uint16_t)(1u + ((r >> 16) % 29u));
    uint16_t man = (uint16_t)(r & 0x03FFu);
    return (uint16_t)(sign | (exp << 10) | man);
}

/* Fill nb random Q8_0 blocks (for m rows) and nb A8_32 blocks at the guarded end of g_w_buf / g_a_buf. */
static void fill_random_gemv(uint32_t *st, size_t m, size_t nb, uint8_t **w_out, uint8_t **a_out) {
    size_t wbytes = m * nb * AMPK_Q8_0_BYTES;
    size_t abytes = nb * AMPK_A8_32_BYTES;
    uint8_t *w = g_w_buf + (W7_W_CAP - wbytes);
    uint8_t *a = g_a_buf + (W7_A_CAP - abytes);
    int8_t qs[32];
    for (size_t b = 0; b < nb; b++) {
        uint16_t da = pick_scale(st);
        for (int j = 0; j < 32; j++) {
            int32_t v = (int32_t)(xs32(st) % 255u) - 127;
            qs[j] = (int8_t)v;
        }
        fill_a8_block(a + b * AMPK_A8_32_BYTES, da, qs);
    }
    for (size_t r = 0; r < m; r++) {
        for (size_t b = 0; b < nb; b++) {
            uint16_t dw = pick_scale(st);
            for (int j = 0; j < 32; j++) {
                qs[j] = (int8_t)(uint8_t)(xs32(st) & 0xFFu);
            }
            fill_q8_block(w + (r * nb + b) * AMPK_Q8_0_BYTES, dw, qs);
        }
    }
    *w_out = w;
    *a_out = a;
}

/* Report one binary32 bit mismatch; returns 1. */
static long report_u32_diff(const char *label, uint32_t got, uint32_t want) {
    hx_puts(2, "[FAIL] ");
    hx_puts(2, label);
    hx_puts(2, ": got=0x");
    hx_put_hex32(2, got);
    hx_puts(2, " want=0x");
    hx_put_hex32(2, want);
    hx_puts(2, "\n");
    return 1;
}

/* Check all three single-row Alien variants against C11 ref_fn using strict memcmp on binary32 bits. */
static long check_dot_row(const char *label, ampk_dot_qa8_fn ref_fn, const uint8_t *w, const uint8_t *a,
                          size_t nb, long *checks) {
    long fails = 0;
    float want = ref_fn(w, a, nb);
    float g_copy = alien_q8_0_dot_row(w, a, (int64_t)nb);
    float g_nc = alien_q8_0_dot_row_nocopy(w, a, (int64_t)nb);
    float g_i32 = alien_q8_0_dot_row_i32(w, a, (int64_t)nb);
    *checks += 3;
    if (memcmp(&g_copy, &want, sizeof(float)) != 0)
        fails += report_u32_diff(label, ampk_f32_bits(g_copy), ampk_f32_bits(want));
    if (memcmp(&g_nc, &want, sizeof(float)) != 0)
        fails += report_u32_diff(label, ampk_f32_bits(g_nc), ampk_f32_bits(want));
    if (memcmp(&g_i32, &want, sizeof(float)) != 0)
        fails += report_u32_diff(label, ampk_f32_bits(g_i32), ampk_f32_bits(want));
    return fails;
}

/* Check multi-row GEMV (both arena-copy and zero-copy) via memcmp against C11 ref_fn. */
static long check_gemv(const char *label, ampk_dot_qa8_fn ref_fn, const uint8_t *w, const uint8_t *a,
                       size_t m, size_t nb, long *checks) {
    long fails = 0;
    for (size_t r = 0; r < m; r++) {
        g_out_c[r] = ref_fn(w + r * nb * AMPK_Q8_0_BYTES, a, nb);
    }
    int64_t rc1 = alien_q8_0_gemv(w, a, (int64_t)m, (int64_t)nb, g_out_a);
    int64_t rc2 = alien_q8_0_gemv_nocopy(w, a, (int64_t)m, (int64_t)nb, g_out_nc);
    *checks += (long)(2u * m);
    if (rc1 != 0 || rc2 != 0) {
        hx_puts(2, "[FAIL] ");
        hx_puts(2, label);
        hx_puts(2, ": non-zero gemv status\n");
        return 1;
    }
    if (memcmp(g_out_a, g_out_c, m * sizeof(float)) != 0) {
        for (size_t r = 0; r < m; r++) {
            if (memcmp(&g_out_a[r], &g_out_c[r], sizeof(float)) != 0) {
                fails += report_u32_diff(label, ampk_f32_bits(g_out_a[r]), ampk_f32_bits(g_out_c[r]));
                break;
            }
        }
    }
    if (memcmp(g_out_nc, g_out_c, m * sizeof(float)) != 0) {
        for (size_t r = 0; r < m; r++) {
            if (memcmp(&g_out_nc[r], &g_out_c[r], sizeof(float)) != 0) {
                fails += report_u32_diff(label, ampk_f32_bits(g_out_nc[r]), ampk_f32_bits(g_out_c[r]));
                break;
            }
        }
    }
    return fails;
}

/* Run handcrafted edge cases: zero, -0, saturation (-128/+127), subnormals, max f16, negative scales, ties. */
static long run_edge_cases(ampk_dot_qa8_fn ref_fn, long *checks) {
    long fails = 0;
    uint8_t *w = g_w_buf + (W7_W_CAP - 4u * AMPK_Q8_0_BYTES);
    uint8_t *a = g_a_buf + (W7_A_CAP - 4u * AMPK_A8_32_BYTES);
    int8_t qw[32], qa[32];

    /* 1. All zero + negative-zero scales (verifies +0.0f sign bit). */
    for (int j = 0; j < 32; j++) {
        qw[j] = 0;
        qa[j] = 0;
    }
    fill_q8_block(w, 0x0000u, qw);
    fill_a8_block(a, 0x8000u, qa);
    fails += check_dot_row("edge_zero", ref_fn, w, a, 1, checks);

    /* 2. Saturation extremes: w=-128, a=127 -> isum=-520192; w=-128, a=-128 -> isum=+524288; max f16 65504. */
    for (int j = 0; j < 32; j++) {
        qw[j] = -128;
        qa[j] = 127;
    }
    fill_q8_block(w, 0x7BFFu, qw);
    fill_a8_block(a, 0x7BFFu, qa);
    fails += check_dot_row("edge_sat_neg128_pos127_maxf16", ref_fn, w, a, 1, checks);

    for (int j = 0; j < 32; j++) qa[j] = -128;
    fill_q8_block(w, 0xFBFFu, qw);
    fill_a8_block(a, 0x7BFFu, qa);
    fails += check_dot_row("edge_sat_neg128_neg128_negmaxf16", ref_fn, w, a, 1, checks);

    /* 3. Smallest subnormal f16 scales (0x0001 = 2^-24, 0x8001 = -2^-24) and largest subnormal (0x03FF). */
    for (int j = 0; j < 32; j++) {
        qw[j] = (int8_t)((j & 1) ? 127 : -128);
        qa[j] = (int8_t)((j & 1) ? -127 : 127);
    }
    fill_q8_block(w, 0x0001u, qw);
    fill_a8_block(a, 0x0001u, qa);
    fails += check_dot_row("edge_subnormal_min", ref_fn, w, a, 1, checks);
    fill_q8_block(w, 0x83FFu, qw);
    fill_a8_block(a, 0x03FFu, qa);
    fails += check_dot_row("edge_subnormal_max_neg", ref_fn, w, a, 1, checks);

    /* 4. Two-accumulator parity and rounding-midpoint tie stress across 4 blocks. */
    for (int j = 0; j < 32; j++) {
        qw[j] = 1;
        qa[j] = 1;
    }
    fill_q8_block(w + 0u * AMPK_Q8_0_BYTES, 0x7800u, qw); /* large even acc0 */
    fill_a8_block(a + 0u * AMPK_A8_32_BYTES, 0x3C00u, qa);
    fill_q8_block(w + 1u * AMPK_Q8_0_BYTES, 0xBC00u, qw); /* small negative odd acc1 */
    fill_a8_block(a + 1u * AMPK_A8_32_BYTES, 0x3C00u, qa);
    fill_q8_block(w + 2u * AMPK_Q8_0_BYTES, 0x3C00u, qw); /* +32 added to large acc0 (tie/rounding test) */
    fill_a8_block(a + 2u * AMPK_A8_32_BYTES, 0x0001u, qa);
    fill_q8_block(w + 3u * AMPK_Q8_0_BYTES, 0xF800u, qw); /* large negative cancelling acc0 on final sum */
    fill_a8_block(a + 3u * AMPK_A8_32_BYTES, 0x3C00u, qa);
    fails += check_dot_row("edge_two_acc_parity_cancel", ref_fn, w, a, 4, checks);

    /* 5. Boundary / ABI error & overflow-wraparound checks: nb=0 returns +0.0f, m=0 returns 0,
     * null out returns -1, oversized m*nb or m>33554432 returns -1 cleanly without wraparound. */
    float z0 = alien_q8_0_dot_row(w, a, 0);
    float z1 = alien_q8_0_dot_row_nocopy(w, a, 0);
    float z2 = alien_q8_0_dot_row_i32(w, a, 0);
    *checks += 8;
    if (ampk_f32_bits(z0) != 0u || ampk_f32_bits(z1) != 0u || ampk_f32_bits(z2) != 0u)
        fails += report_u32_diff("edge_nb0", ampk_f32_bits(z0), 0u);
    if (alien_q8_0_gemv(w, a, 0, 1, g_out_a) != 0 || alien_q8_0_gemv(w, a, 4, 1, 0) != -1 ||
        alien_q8_0_gemv(w, a, 1000000000000000ll, 1000ll, g_out_a) != -1 ||
        alien_q8_0_gemv(w, a, 100000000ll, 0, g_out_a) != -1 ||
        alien_q8_0_gemv_nocopy(w, a, 1000000000000000ll, 1000ll, g_out_a) != -1) {
        hx_puts(2, "[FAIL] edge_gemv_abi_guard\n");
        fails++;
    }
    return fails;
}

typedef struct {
    ampk_dot_qa8_fn ref_fn;
    long checks;
    long fails;
} parity_ctx;

/* Execute full differential suite inside ampk_fenv_call so hostile caller FP modes are neutralized. */
static int run_parity_body(void *vctx) {
    parity_ctx *ctx = vctx;
    uint32_t st = 0x57415637u;
    ctx->fails += run_edge_cases(ctx->ref_fn, &ctx->checks);

    /* Multi-block single-row sweeps: K = 32, 64, 96, 128, 1024, 2048. */
    static const size_t nbs[6] = {1u, 2u, 3u, 4u, 32u, 64u};
    for (size_t i = 0; i < 6u; i++) {
        size_t reps = (nbs[i] <= 4u) ? 16u : 4u;
        for (size_t t = 0; t < reps; t++) {
            uint8_t *w = 0, *a = 0;
            fill_random_gemv(&st, 1u, nbs[i], &w, &a);
            ctx->fails += check_dot_row("sweep_dot_row", ctx->ref_fn, w, a, nbs[i], &ctx->checks);
        }
    }

    /* Multi-row GEMV sweeps: m in {1, 7, 16, 64} x K in {32, 128, 1024, 2048}. */
    static const size_t gm[4] = {1u, 7u, 16u, 64u};
    static const size_t gnb[4] = {1u, 4u, 32u, 64u};
    for (size_t i = 0; i < 4u; i++) {
        uint8_t *w = 0, *a = 0;
        fill_random_gemv(&st, gm[i], gnb[i], &w, &a);
        ctx->fails += check_gemv("sweep_gemv", ctx->ref_fn, w, a, gm[i], gnb[i], &ctx->checks);
    }
    return 0;
}

/* Print one benchmark metric line: "[BENCH] name=val ns/op (iters=N)". */
static void print_bench(const char *tag, uint64_t dt_ns, uint64_t iters) {
    uint64_t per = iters > 0u ? (dt_ns / iters) : 0u;
    hx_puts(1, "[BENCH] ");
    hx_puts(1, tag);
    hx_puts(1, "=");
    hx_put_dec(1, per);
    hx_puts(1, " ns/op (total=");
    hx_put_dec(1, dt_ns);
    hx_puts(1, " ns, iters=");
    hx_put_dec(1, iters);
    hx_puts(1, ")\n");
}

/* Benchmark Alien --lib vs C11 -O2: call crossing, copy cost, resident compute, and end-to-end dot/GEMV. */
static int run_benchmarks(const ampk_tier *tier) {
    uint32_t st = 0xB317C401u;
    uint8_t *w = 0, *a = 0;
    const size_t nb = 64u; /* K = 2048 */
    const size_t m = 64u;
    fill_random_gemv(&st, m, nb, &w, &a);

#if defined(AMPK_NOLIBC)
    const uint64_t noop_n = 50000u, dot_n = 500u, gemv_n = 10u;
#else
    const uint64_t noop_n = 2000000u, dot_n = 10000u, gemv_n = 200u;
#endif
    volatile float fsink = 0.0f;
    volatile int64_t isink = 0;

    /* 1. Pure C -> Alien --lib call-crossing overhead (TC-free leaf path). */
    uint64_t t0 = hx_now_ns();
    int64_t acc = 0;
    for (uint64_t i = 0; i < noop_n; i++) acc += alien_q8_0_noop((int64_t)i);
    isink = acc;
    print_bench("call_crossing_noop", hx_now_ns() - t0, noop_n);

    /* 2. Copy-only cost for K=2048 (nb=64 -> 2176 B weights + 2304 B acts = 4480 B). */
    t0 = hx_now_ns();
    acc = 0;
    for (uint64_t i = 0; i < dot_n; i++) acc += alien_q8_0_copy_only(w, a, (int64_t)nb);
    isink = acc;
    print_bench("copy_only_k2048", hx_now_ns() - t0, dot_n);

    /* 3. C11 reference tier single-row dot (K=2048). */
    t0 = hx_now_ns();
    float ref_r = 0.0f;
    for (uint64_t i = 0; i < dot_n; i++) ref_r = tier->dot_q8_0(w, a, nb);
    fsink = ref_r;
    print_bench("c11_dot_k2048", hx_now_ns() - t0, dot_n);

    /* 4. Alien resident u8-vec Layout-0 dot (zero copy, zero crossing per iter). */
    t0 = hx_now_ns();
    float r_u8 = alien_q8_0_bench_resident(w, a, (int64_t)nb, (int64_t)dot_n, 0);
    fsink = r_u8;
    print_bench("alien_resident_u8_dot_k2048", hx_now_ns() - t0, dot_n);

    /* 5. Alien resident i32-vec 4-wide SIMD dot (zero copy, zero crossing per iter). */
    t0 = hx_now_ns();
    float r_i32 = alien_q8_0_bench_resident(w, a, (int64_t)nb, (int64_t)dot_n, 1);
    fsink = r_i32;
    print_bench("alien_resident_i32_simd_dot_k2048", hx_now_ns() - t0, dot_n);

    /* 6. Alien end-to-end single-row dot: arena-copy vs zero-copy ffi-read-u8. */
    t0 = hx_now_ns();
    float r_e2e = 0.0f;
    for (uint64_t i = 0; i < dot_n; i++) r_e2e = alien_q8_0_dot_row(w, a, (int64_t)nb);
    fsink = r_e2e;
    print_bench("alien_e2e_copy_dot_k2048", hx_now_ns() - t0, dot_n);

    t0 = hx_now_ns();
    float r_nc = 0.0f;
    for (uint64_t i = 0; i < dot_n; i++) r_nc = alien_q8_0_dot_row_nocopy(w, a, (int64_t)nb);
    fsink = r_nc;
    print_bench("alien_e2e_nocopy_dot_k2048", hx_now_ns() - t0, dot_n);

    /* 7. GEMV 64x2048: C11 vs Alien resident vs Alien E2E copy vs Alien E2E nocopy. */
    t0 = hx_now_ns();
    for (uint64_t it = 0; it < gemv_n; it++) {
        for (size_t r = 0; r < m; r++) g_out_c[r] = tier->dot_q8_0(w + r * nb * AMPK_Q8_0_BYTES, a, nb);
    }
    print_bench("c11_gemv_64x2048", hx_now_ns() - t0, gemv_n);

    t0 = hx_now_ns();
    (void)alien_q8_0_bench_gemv_resident(w, a, (int64_t)m, (int64_t)nb, (int64_t)gemv_n, g_out_a);
    print_bench("alien_resident_gemv_64x2048", hx_now_ns() - t0, gemv_n);

    t0 = hx_now_ns();
    for (uint64_t it = 0; it < gemv_n; it++) (void)alien_q8_0_gemv(w, a, (int64_t)m, (int64_t)nb, g_out_a);
    print_bench("alien_e2e_copy_gemv_64x2048", hx_now_ns() - t0, gemv_n);

    t0 = hx_now_ns();
    for (uint64_t it = 0; it < gemv_n; it++) (void)alien_q8_0_gemv_nocopy(w, a, (int64_t)m, (int64_t)nb, g_out_nc);
    print_bench("alien_e2e_nocopy_gemv_64x2048", hx_now_ns() - t0, gemv_n);

    (void)fsink;
    (void)isink;
    if (memcmp(&r_u8, &ref_r, 4) != 0 || memcmp(&r_i32, &ref_r, 4) != 0 || memcmp(&r_e2e, &ref_r, 4) != 0 ||
        memcmp(&r_nc, &ref_r, 4) != 0 || memcmp(g_out_a, g_out_c, m * 4u) != 0 ||
        memcmp(g_out_nc, g_out_c, m * 4u) != 0) {
        hx_puts(2, "[FAIL] benchmark output diverged from C11 reference\n");
        return 1;
    }
    return 0;
}

/* Entry point: parses [--tier NAME] [--hostile] [--bench], initializes Alien --lib, runs checks. */
int hx_main(int argc, char **argv) {
#if defined(AMPK_NOLIBC)
    g_stack_top = ((uintptr_t)&argc + 4095u) & ~(uintptr_t)4095u;
#endif
    const char *tier_name = "scalar";
    int hostile = 0, do_bench = 0;
    for (int i = 1; i < argc; i++) {
        if (hx_streq(argv[i], "--tier") && i + 1 < argc) {
            tier_name = argv[++i];
        } else if (hx_streq(argv[i], "--hostile")) {
            hostile = 1;
        } else if (hx_streq(argv[i], "--bench")) {
            do_bench = 1;
        } else {
            hx_puts(2, "usage: w7_harness [--tier scalar|neon|dotprod] [--hostile] [--bench]\n");
            return 2;
        }
    }
    const ampk_tier *tier = ampk_find_tier(tier_name);
    if (tier == 0) {
        hx_puts(2, "[FAIL] unknown tier\n");
        return 2;
    }
    g_w_buf = hx_guarded(W7_W_CAP);
    g_a_buf = hx_guarded(W7_A_CAP);
    if (g_w_buf == 0 || g_a_buf == 0) {
        hx_puts(2, "[FAIL] guard page setup failed\n");
        return 2;
    }
    if (alien_lib_init() != 0) {
        hx_puts(2, "[FAIL] alien_lib_init failed\n");
        return 2;
    }

    uint64_t c0 = 0, s0 = 0, c1 = 0, s1 = 0;
#if !defined(HX_NO_FENV)
    if (hostile) hx_fenv_set(HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS);
#endif
    ampk_fenv_read(&c0, &s0);
    parity_ctx ctx = {tier->dot_q8_0, 0, 0};
    ampk_fenv_call(run_parity_body, &ctx);
    ampk_fenv_read(&c1, &s1);
#if !defined(HX_NO_FENV)
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
#endif
    if (c1 != c0) ctx.fails += report_u32_diff("hostile_ctrl_restore", (uint32_t)c1, (uint32_t)c0);
    if (s1 != s0) ctx.fails += report_u32_diff("hostile_stat_restore", (uint32_t)s1, (uint32_t)s0);

    int brc = 0;
    if (do_bench && ctx.fails == 0) brc = run_benchmarks(tier);
    (void)alien_lib_shutdown();

    if (ctx.fails != 0 || brc != 0) {
        hx_puts(2, "[FAIL] w7_harness failed\n");
        return 1;
    }
    hx_puts(1, "[PASS] w7_harness: ");
    hx_put_dec(1, (uint64_t)ctx.checks);
    hx_puts(1, " bit-exact ULP=0 checks vs C11 ");
    hx_puts(1, tier->name);
    hx_puts(1, hostile ? " (hostile FP env restored)\n" : "\n");
    return 0;
}
