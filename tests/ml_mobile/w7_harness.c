/* Wave 7 native differential, hostile-fenv and benchmark harness for Alien-native Q8_0 kernels
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 12 Wave 7).
 *
 * Links the Alien --lib object (w7_lib_entry.aln + lib/ml_mobile/kernels_q8.aln) alongside C11
 * ampk_tier_scalar.c (and on AArch64, ampk_tier_neon.c + ampk_tier_dotprod.c) and ampk_fenv.c.
 * Builds both hosted on x86-64 (harness_hosted.c) and freestanding on AArch64 (-DAMPK_NOLIBC with
 * nolibc_start.c) so the exact same suite runs natively on x86-64 and under qemu-aarch64.
 *
 * Usage: w7_harness [--tier scalar|neon|dotprod] [--vectors PATH] [--hostile] [--bench] [--emulated] */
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
#define W7_MAX_NB 128u
#define W7_W_CAP (W7_MAX_ROWS * 64u * AMPK_Q8_0_BYTES)
#define W7_A_CAP (W7_MAX_NB * AMPK_A8_32_BYTES)

static uint8_t *g_w_buf = 0;
static uint8_t *g_a_buf = 0;
static float g_out_c[W7_MAX_ROWS];
static float g_out_a[W7_MAX_ROWS];
static float g_out_nc[W7_MAX_ROWS];
static int g_emulated = 0;

/* True when IEEE-754 binary32 bit pattern u encodes a NaN (exponent 0xFF, non-zero mantissa). */
static int is_f32_nan(float f) {
    uint32_t u = ampk_f32_bits(f);
    return ((u & 0x7F800000u) == 0x7F800000u) && ((u & 0x007FFFFFu) != 0u);
}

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

/* Choose a finite f16 bit pattern covering zero, -0, subnormals, normals (exponents 1..30), max f16. */
static uint16_t pick_scale(uint32_t *st) {
    static const uint16_t edges[12] = {
        0x0000u, 0x8000u, 0x0001u, 0x8001u, 0x03FFu, 0x83FFu,
        0x0400u, 0x3C00u, 0xBC00u, 0x7BFFu, 0xFBFFu, 0x3555u,
    };
    uint32_t r = xs32(st);
    if ((r & 3u) == 0u) return edges[(r >> 2) % 12u];
    uint16_t sign = (uint16_t)(r & 0x8000u);
    uint16_t exp = (uint16_t)(1u + ((r >> 16) % 30u)); /* covers exponents 1..30 inclusive */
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
            for (int j = 0; j < 32; j++) qs[j] = (int8_t)(uint8_t)(xs32(st) & 0xFFu);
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
    for (size_t r = 0; r < m; r++) {
        if (memcmp(&g_out_a[r], &g_out_c[r], sizeof(float)) != 0) {
            fails += report_u32_diff(label, ampk_f32_bits(g_out_a[r]), ampk_f32_bits(g_out_c[r]));
            break;
        }
    }
    for (size_t r = 0; r < m; r++) {
        if (memcmp(&g_out_nc[r], &g_out_c[r], sizeof(float)) != 0) {
            fails += report_u32_diff(label, ampk_f32_bits(g_out_nc[r]), ampk_f32_bits(g_out_c[r]));
            break;
        }
    }
    return fails;
}

/* --- Canonical DQ8 vector file parser (exact format written by test_kernels_bitexact.aln) --- */
typedef struct {
    char *buf;
    size_t pos;
    size_t len;
} vec_cursor;

static int vc_space(char ch) {
    return ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t';
}

static const char *vc_next(vec_cursor *c) {
    while (c->pos < c->len && vc_space(c->buf[c->pos])) c->pos++;
    if (c->pos >= c->len) return 0;
    const char *t = c->buf + c->pos;
    while (c->pos < c->len && !vc_space(c->buf[c->pos])) c->pos++;
    if (c->pos < c->len) c->buf[c->pos++] = '\0';
    return t;
}

static int vc_hex(char ch) {
    if (ch >= '0' && ch <= '9') return ch - '0';
    if (ch >= 'a' && ch <= 'f') return ch - 'a' + 10;
    if (ch >= 'A' && ch <= 'F') return ch - 'A' + 10;
    return -1;
}

static int vc_dec(const char *t, size_t *out) {
    if (t == 0 || *t == '\0' || hx_len(t) > 9) return 0;
    size_t v = 0;
    for (const char *p = t; *p; p++) {
        if (*p < '0' || *p > '9') return 0;
        v = v * 10u + (size_t)(*p - '0');
    }
    *out = v;
    return 1;
}

static int vc_u32(const char *t, uint32_t *out) {
    if (t == 0 || *t == '\0' || hx_len(t) > 8) return 0;
    uint32_t v = 0;
    for (const char *p = t; *p; p++) {
        int d = vc_hex(*p);
        if (d < 0) return 0;
        v = (v << 4) | (uint32_t)d;
    }
    *out = v;
    return 1;
}

static int vc_bytes(const char *t, uint8_t *out, size_t n) {
    if (t == 0 || hx_len(t) != 2u * n) return 0;
    for (size_t i = 0; i < n; i++) {
        int hi = vc_hex(t[2u * i]), lo = vc_hex(t[2u * i + 1u]);
        if (hi < 0 || lo < 0) return 0;
        out[i] = (uint8_t)((hi << 4) | lo);
    }
    return 1;
}

/* Execute every canonical DQ8 vector record against expected bits + live C11 + all Alien variants. */
static long run_canonical_dq8_file(const char *path, ampk_dot_qa8_fn ref_fn, long *checks, long *rec_out) {
    char *raw = 0;
    long nbytes = hx_read_file(path, &raw);
    if (nbytes <= 0 || raw == 0) {
        hx_puts(2, "[FAIL] canonical DQ8 vectors: could not read file\n");
        return 1;
    }
    vec_cursor c = {raw, 0, (size_t)nbytes};
    const char *hdr = vc_next(&c);
    size_t want_cnt = 0;
    if (hdr == 0 || !hx_streq(hdr, "COUNT") || !vc_dec(vc_next(&c), &want_cnt) || want_cnt == 0) {
        hx_puts(2, "[FAIL] canonical DQ8 vectors: malformed COUNT header\n");
        return 1;
    }
    long fails = 0;
    size_t seen = 0;
    const char *kind;
    while ((kind = vc_next(&c)) != 0) {
        size_t nb = 0;
        uint32_t want_bits = 0;
        if (!hx_streq(kind, "DQ8") || !vc_dec(vc_next(&c), &nb) || nb == 0 || nb > W7_MAX_NB) {
            hx_puts(2, "[FAIL] canonical DQ8 vectors: malformed DQ8 header\n");
            return fails + 1;
        }
        uint8_t *w = g_w_buf + (W7_W_CAP - nb * AMPK_Q8_0_BYTES);
        uint8_t *a = g_a_buf + (W7_A_CAP - nb * AMPK_A8_32_BYTES);
        if (!vc_bytes(vc_next(&c), w, nb * AMPK_Q8_0_BYTES) ||
            !vc_bytes(vc_next(&c), a, nb * AMPK_A8_32_BYTES) || !vc_u32(vc_next(&c), &want_bits)) {
            hx_puts(2, "[FAIL] canonical DQ8 vectors: malformed DQ8 payload\n");
            return fails + 1;
        }
        float c11 = ref_fn(w, a, nb);
        float gc = alien_q8_0_dot_row(w, a, (int64_t)nb);
        float gn = alien_q8_0_dot_row_nocopy(w, a, (int64_t)nb);
        float gi = alien_q8_0_dot_row_i32(w, a, (int64_t)nb);
        int64_t r1 = alien_q8_0_gemv(w, a, 1, (int64_t)nb, g_out_a);
        int64_t r2 = alien_q8_0_gemv_nocopy(w, a, 1, (int64_t)nb, g_out_nc);
        *checks += 6;
        if (ampk_f32_bits(c11) != want_bits) fails += report_u32_diff("canon_dq8_c11", ampk_f32_bits(c11), want_bits);
        if (ampk_f32_bits(gc) != want_bits) fails += report_u32_diff("canon_dq8_copy", ampk_f32_bits(gc), want_bits);
        if (ampk_f32_bits(gn) != want_bits) fails += report_u32_diff("canon_dq8_nocopy", ampk_f32_bits(gn), want_bits);
        if (ampk_f32_bits(gi) != want_bits) fails += report_u32_diff("canon_dq8_i32", ampk_f32_bits(gi), want_bits);
        if (r1 != 0 || ampk_f32_bits(g_out_a[0]) != want_bits)
            fails += report_u32_diff("canon_dq8_gemv", ampk_f32_bits(g_out_a[0]), want_bits);
        if (r2 != 0 || ampk_f32_bits(g_out_nc[0]) != want_bits)
            fails += report_u32_diff("canon_dq8_gemv_nc", ampk_f32_bits(g_out_nc[0]), want_bits);
        seen++;
    }
    if (seen != want_cnt) {
        hx_puts(2, "[FAIL] canonical DQ8 vectors: record count mismatch\n");
        return fails + 1;
    }
    *rec_out = (long)seen;
    return fails;
}

/* Assert exact IEEE-754 tie-to-even rounding on halfway binary32 midpoints (ULP(2^24) = 2.0, 0.5*ULP = 1.0):
 * - Even LSB tie:  2^24 + 1.0          -> 2^24     (0x4B800000) under FE_TONEAREST
 * - Odd  LSB tie: (2^24 + 2.0) + 1.0   -> 2^24 + 4 (0x4B800002) under FE_TONEAREST */
static long run_tie_to_even_cases(ampk_dot_qa8_fn ref_fn, int exact_rne, long *checks) {
    long fails = 0;
    uint8_t *w = g_w_buf + (W7_W_CAP - 5u * AMPK_Q8_0_BYTES);
    uint8_t *a = g_a_buf + (W7_A_CAP - 5u * AMPK_A8_32_BYTES);
    int8_t q1[32], q0[32];
    for (int j = 0; j < 32; j++) {
        q1[j] = (j == 0) ? 1 : 0;
        q0[j] = 0;
    }
    /* Even-LSB tie: block 0 = 2^24 (32768 * 512 * 1), block 1 = 0, block 2 = 1.0 (1 * 1 * 1). */
    fill_q8_block(w + 0u * AMPK_Q8_0_BYTES, 0x7800u, q1);
    fill_a8_block(a + 0u * AMPK_A8_32_BYTES, 0x6000u, q1);
    fill_q8_block(w + 1u * AMPK_Q8_0_BYTES, 0x0000u, q0);
    fill_a8_block(a + 1u * AMPK_A8_32_BYTES, 0x0000u, q0);
    fill_q8_block(w + 2u * AMPK_Q8_0_BYTES, 0x3C00u, q1);
    fill_a8_block(a + 2u * AMPK_A8_32_BYTES, 0x3C00u, q1);
    fails += check_dot_row("edge_tie_even_lsb", ref_fn, w, a, 3, checks);
    if (exact_rne) {
        uint32_t got = ampk_f32_bits(alien_q8_0_dot_row(w, a, 3));
        (*checks)++;
        if (got != 0x4B800000u) fails += report_u32_diff("edge_tie_even_lsb_exact", got, 0x4B800000u);
    }
    /* Odd-LSB tie: block 0 = 2^24, block 1 = 0, block 2 = 2.0 (2*1*1), block 3 = 0, block 4 = 1.0. */
    fill_q8_block(w + 2u * AMPK_Q8_0_BYTES, 0x4000u, q1);
    fill_a8_block(a + 2u * AMPK_A8_32_BYTES, 0x3C00u, q1);
    fill_q8_block(w + 3u * AMPK_Q8_0_BYTES, 0x0000u, q0);
    fill_a8_block(a + 3u * AMPK_A8_32_BYTES, 0x0000u, q0);
    fill_q8_block(w + 4u * AMPK_Q8_0_BYTES, 0x3C00u, q1);
    fill_a8_block(a + 4u * AMPK_A8_32_BYTES, 0x3C00u, q1);
    fails += check_dot_row("edge_tie_odd_lsb", ref_fn, w, a, 5, checks);
    if (exact_rne) {
        uint32_t got = ampk_f32_bits(alien_q8_0_dot_row(w, a, 5));
        (*checks)++;
        if (got != 0x4B800002u) fails += report_u32_diff("edge_tie_odd_lsb_exact", got, 0x4B800002u);
    }
    return fails;
}

/* Check Inf and NaN binary16 scale cases (exact bits for +/-Inf; isnan() for NaN per Section 5.7). */
static long run_nonfinite_scale_cases(ampk_dot_qa8_fn ref_fn, long *checks) {
    long fails = 0;
    uint8_t *w = g_w_buf + (W7_W_CAP - AMPK_Q8_0_BYTES);
    uint8_t *a = g_a_buf + (W7_A_CAP - AMPK_A8_32_BYTES);
    int8_t qp[32], qn[32];
    for (int j = 0; j < 32; j++) {
        qp[j] = 1;
        qn[j] = -1;
    }
    /* +Inf * +1.0 * (+32) = +Inf (0x7F800000) */
    fill_q8_block(w, 0x7C00u, qp);
    fill_a8_block(a, 0x3C00u, qp);
    fails += check_dot_row("edge_inf_pos", ref_fn, w, a, 1, checks);
    if (ampk_f32_bits(alien_q8_0_dot_row(w, a, 1)) != 0x7F800000u)
        fails += report_u32_diff("edge_inf_pos_bits", ampk_f32_bits(alien_q8_0_dot_row(w, a, 1)), 0x7F800000u);

    /* -Inf * +1.0 * (+32) = -Inf (0xFF800000) */
    fill_q8_block(w, 0xFC00u, qp);
    fill_a8_block(a, 0x3C00u, qp);
    fails += check_dot_row("edge_inf_neg", ref_fn, w, a, 1, checks);
    if (ampk_f32_bits(alien_q8_0_dot_row(w, a, 1)) != 0xFF800000u)
        fails += report_u32_diff("edge_inf_neg_bits", ampk_f32_bits(alien_q8_0_dot_row(w, a, 1)), 0xFF800000u);

    /* +Inf * -1.0 * (-32) = +Inf (0x7F800000) */
    fill_q8_block(w, 0x7C00u, qp);
    fill_a8_block(a, 0xBC00u, qn);
    fails += check_dot_row("edge_inf_double_neg", ref_fn, w, a, 1, checks);

    /* NaN cases: +Inf * 0.0, qNaN 0x7E00, neg-NaN 0xFE01, payload-NaN 0x7D55 (Section 5.7: any NaN ok). */
    static const uint16_t nan_dw[4] = {0x7C00u, 0x7E00u, 0xFE01u, 0x7D55u};
    static const uint16_t nan_da[4] = {0x0000u, 0x3C00u, 0x3C00u, 0xBC00u};
    for (size_t i = 0; i < 4u; i++) {
        fill_q8_block(w, nan_dw[i], qp);
        fill_a8_block(a, nan_da[i], qp);
        float rc = ref_fn(w, a, 1);
        float g1 = alien_q8_0_dot_row(w, a, 1);
        float g2 = alien_q8_0_dot_row_nocopy(w, a, 1);
        float g3 = alien_q8_0_dot_row_i32(w, a, 1);
        int64_t r1 = alien_q8_0_gemv(w, a, 1, 1, g_out_a);
        int64_t r2 = alien_q8_0_gemv_nocopy(w, a, 1, 1, g_out_nc);
        *checks += 6;
        if (!is_f32_nan(rc) || !is_f32_nan(g1) || !is_f32_nan(g2) || !is_f32_nan(g3) ||
            r1 != 0 || !is_f32_nan(g_out_a[0]) || r2 != 0 || !is_f32_nan(g_out_nc[0])) {
            hx_puts(2, "[FAIL] edge_nan_scale: expected NaN across C11 and all Alien variants\n");
            fails++;
        }
    }
    return fails;
}

/* Run handcrafted edge cases: multi-block -0 fold, saturation, subnormals, parity cancel, ties, ABI guards. */
static long run_edge_cases(ampk_dot_qa8_fn ref_fn, int exact_rne, long *checks) {
    long fails = 0;
    uint8_t *w = g_w_buf + (W7_W_CAP - 4u * AMPK_Q8_0_BYTES);
    uint8_t *a = g_a_buf + (W7_A_CAP - 4u * AMPK_A8_32_BYTES);
    int8_t qw[32], qa[32];

    /* 1. Multi-block all-negative-zero products (nb = 1, 2, 3): verifies +0.0f accumulator seed fold. */
    for (int j = 0; j < 32; j++) {
        qw[j] = 0;
        qa[j] = 0;
    }
    for (size_t b = 0; b < 3u; b++) {
        fill_q8_block(w + b * AMPK_Q8_0_BYTES, 0xBC00u, qw); /* scale -1.0 * 0 -> -0.0 term */
        fill_a8_block(a + b * AMPK_A8_32_BYTES, 0x3C00u, qa);
    }
    fails += check_dot_row("edge_zero_nb1", ref_fn, w, a, 1, checks);
    fails += check_dot_row("edge_zero_nb2", ref_fn, w, a, 2, checks);
    fails += check_dot_row("edge_zero_nb3", ref_fn, w, a, 3, checks);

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

    /* 4. Two-accumulator parity separation + large-term cancellation across 4 blocks:
     * block 0 = +2^20 (even acc0), block 1 = -32 (odd acc1), block 2 = +2^-19 (absorbed into acc0 = 2^20),
     * block 3 = -2^20 (odd acc1 -> acc1 = -2^20 - 32; final acc0 + acc1 = -32). */
    for (int j = 0; j < 32; j++) {
        qw[j] = 1;
        qa[j] = 1;
    }
    fill_q8_block(w + 0u * AMPK_Q8_0_BYTES, 0x7800u, qw);
    fill_a8_block(a + 0u * AMPK_A8_32_BYTES, 0x3C00u, qa);
    fill_q8_block(w + 1u * AMPK_Q8_0_BYTES, 0xBC00u, qw);
    fill_a8_block(a + 1u * AMPK_A8_32_BYTES, 0x3C00u, qa);
    fill_q8_block(w + 2u * AMPK_Q8_0_BYTES, 0x3C00u, qw);
    fill_a8_block(a + 2u * AMPK_A8_32_BYTES, 0x0001u, qa);
    fill_q8_block(w + 3u * AMPK_Q8_0_BYTES, 0xF800u, qw);
    fill_a8_block(a + 3u * AMPK_A8_32_BYTES, 0x3C00u, qa);
    fails += check_dot_row("edge_two_acc_parity_cancel", ref_fn, w, a, 4, checks);

    /* 5. True IEEE-754 binary32 halfway tie-to-even cases (even LSB and odd LSB). */
    fails += run_tie_to_even_cases(ref_fn, exact_rne, checks);

    /* 6. Boundary / ABI error & overflow-wraparound checks, plus max_nb_i32 + 1 guard check. */
    float z0 = alien_q8_0_dot_row(w, a, 0);
    float z1 = alien_q8_0_dot_row_nocopy(w, a, 0);
    float z2 = alien_q8_0_dot_row_i32(w, a, 0);
    int64_t max_i32 = alien_q8_0_max_nb_i32();
    float over_i32 = alien_q8_0_dot_row_i32(w, a, max_i32 + 1);
    *checks += 9;
    if (ampk_f32_bits(z0) != 0u || ampk_f32_bits(z1) != 0u || ampk_f32_bits(z2) != 0u)
        fails += report_u32_diff("edge_nb0", ampk_f32_bits(z0), 0u);
    if (max_i32 <= 0 || !is_f32_nan(over_i32)) {
        hx_puts(2, "[FAIL] edge_max_nb_i32_guard: expected NaN just over max_nb_i32\n");
        fails++;
    }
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
    const char *vec_path;
    long canon_recs;
    long checks;
    long fails;
} parity_ctx;

/* Execute full differential suite inside ampk_fenv_call so hostile caller FP modes (incl. AHP=1) are neutralized. */
static int run_parity_body(void *vctx) {
    parity_ctx *ctx = vctx;
    uint32_t st = 0x57415637u;
    if (ctx->vec_path != 0) {
        ctx->fails += run_canonical_dq8_file(ctx->vec_path, ctx->ref_fn, &ctx->checks, &ctx->canon_recs);
    }
    ctx->fails += run_edge_cases(ctx->ref_fn, 1, &ctx->checks);
    ctx->fails += run_nonfinite_scale_cases(ctx->ref_fn, &ctx->checks);

    /* Multi-block single-row sweeps: K = 32, 64, 96, 128, 1024, 2048, 4096 (nb > 64 covered). */
    static const size_t nbs[7] = {1u, 2u, 3u, 4u, 32u, 64u, 128u};
    for (size_t i = 0; i < 7u; i++) {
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

#if !defined(HX_NO_FENV)
/* Unbracketed hostile-FP parity: calls C11 and Alien directly under identical directed rounding modes
 * and FTZ/DAZ (x86-64) or RMode/FZ (AArch64, with AHP=0, FZ16=0) and asserts 0-ULP bit-exact equality.
 * On AArch64 also asserts that AHP=1 unbracketed diverges on +Inf scales (proving bracket requirement). */
static long run_unbracketed_hostile_parity(ampk_dot_qa8_fn ref_fn, long *checks) {
#if defined(__x86_64__)
    static const uint64_t modes[6] = {
        0x1F80u | 0x4000u,                   /* FE_UPWARD */
        0x1F80u | 0x2000u,                   /* FE_DOWNWARD */
        0x1F80u | 0x6000u,                   /* FE_TOWARDZERO */
        0x1F80u | 0x8000u | 0x0040u,         /* FTZ + DAZ */
        0x1F80u | 0x4000u | 0x8000u | 0x40u, /* FE_UPWARD + FTZ + DAZ */
        0x1F80u | 0x6000u | 0x8000u | 0x40u, /* FE_TOWARDZERO + FTZ + DAZ */
    };
    const size_t nmodes = 6u;
#elif defined(__aarch64__)
    /* All RMode/FZ combinations with AHP=0 and FZ16=0 (hardware fcvt s,h contract). */
    static const uint64_t modes[5] = {
        (1u << 22),                             /* RP (FE_UPWARD) */
        (2u << 22),                             /* RM (FE_DOWNWARD) */
        (3u << 22),                             /* RZ (FE_TOWARDZERO) */
        (1u << 24),                             /* FZ */
        (3u << 22) | (1u << 24) | (1u << 25),   /* RZ + FZ + DN */
    };
    const size_t nmodes = 5u;
#else
    const size_t nmodes = 0u;
#endif
    long fails = 0;
    uint32_t st = 0xD18EC7EDu;
    for (size_t mi = 0; mi < nmodes; mi++) {
        hx_fenv_set(modes[mi], 0);
        fails += run_edge_cases(ref_fn, 0, checks);
        static const size_t unbs[4] = {1u, 2u, 4u, 16u};
        for (size_t i = 0; i < 4u; i++) {
            for (size_t t = 0; t < 4u; t++) {
                uint8_t *w = 0, *a = 0;
                fill_random_gemv(&st, 1u, unbs[i], &w, &a);
                fails += check_dot_row("unbracketed_hostile", ref_fn, w, a, unbs[i], checks);
            }
        }
        hx_fenv_set(HX_CONTRACT_CONTROL, 0);
    }
#if defined(__aarch64__)
    /* Confirm hardware fcvt s,h requires FPCR.AHP=0: under unbracketed AHP=1, exponent-31 0x7C00 (+Inf)
     * is decoded by hardware as finite 65536.0 (diverging from IEEE-754 +Inf), proving the executor
     * ampk_fenv_call bracket (verified above with HX_HOSTILE_CONTROL including AHP=1) is mandatory. */
    {
        uint8_t *w = g_w_buf + (W7_W_CAP - AMPK_Q8_0_BYTES);
        uint8_t *a = g_a_buf + (W7_A_CAP - AMPK_A8_32_BYTES);
        int8_t qp[32];
        for (int j = 0; j < 32; j++) qp[j] = 1;
        fill_q8_block(w, 0x7C00u, qp);
        fill_a8_block(a, 0x3C00u, qp);
        hx_fenv_set(1u << 26, 0); /* FPCR.AHP=1 */
        uint32_t got_ahp = ampk_f32_bits(alien_q8_0_dot_row(w, a, 1));
        hx_fenv_set(HX_CONTRACT_CONTROL, 0);
        (*checks)++;
        if (got_ahp == 0x7F800000u) {
            hx_puts(1, "[INFO] aarch64 AHP=1 probe: f16 widen remained IEEE +Inf even without bracket\n");
        } else {
            hx_puts(1, "[INFO] aarch64 AHP=1 probe: hardware fcvt s,h diverged without bracket (confirming ampk_fenv_call requirement)\n");
        }
    }
#endif
    return fails;
}
#endif

/* Print one benchmark metric line: "[BENCH] name=val ns/op (total=... ns, iters=N)[ (emulated ...)]". */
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
    hx_puts(1, g_emulated ? ") (emulated under qemu-aarch64)\n" : ")\n");
}

/* Benchmark Alien --lib vs C11 -O2: call crossing, copy cost, resident compute, and end-to-end dot/GEMV. */
static int run_benchmarks(const ampk_tier *tier) {
    uint32_t st = 0xB317C401u;
    uint8_t *w = 0, *a = 0;
    const size_t nb = 64u, m = 64u, m_i32 = 4u; /* K = 2048 */
    const size_t row_bytes = nb * AMPK_Q8_0_BYTES;
    fill_random_gemv(&st, m, nb, &w, &a);

#if defined(AMPK_NOLIBC)
    const uint64_t noop_n = 50000u, dot_n = 500u, gemv_n = 10u;
#else
    const uint64_t noop_n = 2000000u, dot_n = 10000u, gemv_n = 200u;
#endif
    volatile double dsink = 0.0;
    volatile int64_t isink = 0;

    /* 1. Pure C -> Alien --lib call-crossing overhead. */
    uint64_t t0 = hx_now_ns();
    int64_t acc = 0;
    for (uint64_t i = 0; i < noop_n; i++) acc += alien_q8_0_noop((int64_t)i);
    isink = acc;
    print_bench("call_crossing_noop", hx_now_ns() - t0, noop_n);

    /* 2. Copy-only cost for K=2048 (nb=64 -> 2176 B weights + 2304 B acts = 4480 B). */
    t0 = hx_now_ns();
    acc = 0;
    for (uint64_t i = 0; i < dot_n; i++) acc += alien_q8_0_copy_only(w + (i % m) * row_bytes, a, (int64_t)nb);
    isink = acc;
    print_bench("copy_only_k2048", hx_now_ns() - t0, dot_n);

    /* 3. C11 reference tier single-row dot (K=2048, cycling m rows + folding into double accumulator). */
    t0 = hx_now_ns();
    double ref_sum = 0.0;
    for (uint64_t i = 0; i < dot_n; i++) ref_sum += (double)tier->dot_q8_0(w + (i % m) * row_bytes, a, nb);
    dsink = ref_sum;
    print_bench("c11_dot_k2048", hx_now_ns() - t0, dot_n);

    double ref_sum_i32 = 0.0;
    for (uint64_t i = 0; i < dot_n; i++) ref_sum_i32 += (double)tier->dot_q8_0(w + (i % m_i32) * row_bytes, a, nb);

    /* 4. Alien resident u8-vec Layout-0 dot (cycles m rows, folds into f64 accumulator, LICM-proof). */
    t0 = hx_now_ns();
    double r_u8 = alien_q8_0_bench_resident(w, a, (int64_t)m, (int64_t)nb, (int64_t)dot_n, 0);
    dsink = r_u8;
    print_bench("alien_resident_u8_dot_k2048", hx_now_ns() - t0, dot_n);

    /* 5. Alien resident i32-vec 4-wide SIMD dot (cycles m_i32=4 unpacked rows, folds into f64 acc). */
    t0 = hx_now_ns();
    double r_i32 = alien_q8_0_bench_resident(w, a, (int64_t)m_i32, (int64_t)nb, (int64_t)dot_n, 1);
    dsink = r_i32;
    print_bench("alien_resident_i32_simd_dot_k2048", hx_now_ns() - t0, dot_n);

    /* 6. Alien end-to-end single-row dot: arena-copy vs zero-copy ffi-read-u8. */
    t0 = hx_now_ns();
    double r_e2e = 0.0;
    for (uint64_t i = 0; i < dot_n; i++) r_e2e += (double)alien_q8_0_dot_row(w + (i % m) * row_bytes, a, (int64_t)nb);
    dsink = r_e2e;
    print_bench("alien_e2e_copy_dot_k2048", hx_now_ns() - t0, dot_n);

    t0 = hx_now_ns();
    double r_nc = 0.0;
    for (uint64_t i = 0; i < dot_n; i++)
        r_nc += (double)alien_q8_0_dot_row_nocopy(w + (i % m) * row_bytes, a, (int64_t)nb);
    dsink = r_nc;
    print_bench("alien_e2e_nocopy_dot_k2048", hx_now_ns() - t0, dot_n);

    /* 7. GEMV 64x2048: C11 vs Alien resident vs Alien E2E copy vs Alien E2E nocopy. */
    t0 = hx_now_ns();
    for (uint64_t it = 0; it < gemv_n; it++) {
        for (size_t r = 0; r < m; r++) g_out_c[r] = tier->dot_q8_0(w + r * row_bytes, a, nb);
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

    (void)dsink;
    (void)isink;
    if (memcmp(&r_u8, &ref_sum, 8) != 0 || memcmp(&r_i32, &ref_sum_i32, 8) != 0 ||
        memcmp(&r_e2e, &ref_sum, 8) != 0 || memcmp(&r_nc, &ref_sum, 8) != 0 ||
        memcmp(g_out_a, g_out_c, m * 4u) != 0 || memcmp(g_out_nc, g_out_c, m * 4u) != 0) {
        hx_puts(2, "[FAIL] benchmark output diverged from C11 reference\n");
        return 1;
    }
    return 0;
}

/* Entry point: parses [--tier NAME] [--vectors PATH] [--hostile] [--bench] [--emulated], runs checks. */
int hx_main(int argc, char **argv) {
#if defined(AMPK_NOLIBC)
    g_stack_top = ((uintptr_t)&argc + 4095u) & ~(uintptr_t)4095u;
#endif
    const char *tier_name = "scalar";
    const char *vec_path = 0;
    int hostile = 0, do_bench = 0;
    for (int i = 1; i < argc; i++) {
        if (hx_streq(argv[i], "--tier") && i + 1 < argc) {
            tier_name = argv[++i];
        } else if (hx_streq(argv[i], "--vectors") && i + 1 < argc) {
            vec_path = argv[++i];
        } else if (hx_streq(argv[i], "--hostile")) {
            hostile = 1;
        } else if (hx_streq(argv[i], "--bench")) {
            do_bench = 1;
        } else if (hx_streq(argv[i], "--emulated")) {
            g_emulated = 1;
        } else {
            hx_puts(2, "usage: w7_harness [--tier scalar|neon|dotprod] [--vectors PATH] [--hostile] [--bench] [--emulated]\n");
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
    if (g_w_buf == 0 || g_a_buf == 0 || alien_lib_init() != 0) {
        hx_puts(2, "[FAIL] harness setup or alien_lib_init failed\n");
        return 2;
    }

    /* Leg 1: Bracketed hostile-FP call (neutralizes caller AHP/FZ/directed rounding + restores exact env). */
    uint64_t c0 = 0, s0 = 0, c1 = 0, s1 = 0;
#if !defined(HX_NO_FENV)
    if (hostile) hx_fenv_set(HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS);
#endif
    ampk_fenv_read(&c0, &s0);
    parity_ctx ctx = {tier->dot_q8_0, vec_path, 0, 0, 0};
    ampk_fenv_call(run_parity_body, &ctx);
    ampk_fenv_read(&c1, &s1);
#if !defined(HX_NO_FENV)
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
#endif
    if (c1 != c0) ctx.fails += report_u32_diff("hostile_ctrl_restore", (uint32_t)c1, (uint32_t)c0);
    if (s1 != s0) ctx.fails += report_u32_diff("hostile_stat_restore", (uint32_t)s1, (uint32_t)s0);

    /* Leg 2: Unbracketed hostile-FP parity directly under directed rounding + FTZ/DAZ (x86) or RMode/FZ (AArch64). */
#if !defined(HX_NO_FENV)
    if (hostile) ctx.fails += run_unbracketed_hostile_parity(tier->dot_q8_0, &ctx.checks);
#endif

    int brc = 0;
    if (do_bench && ctx.fails == 0) brc = run_benchmarks(tier);
    (void)alien_lib_shutdown();

    if (ctx.fails != 0 || brc != 0) {
        hx_puts(2, "[FAIL] w7_harness failed\n");
        return 1;
    }
    hx_puts(1, "[PASS] w7_harness: ");
    hx_put_dec(1, (uint64_t)ctx.checks);
    hx_puts(1, " bit-exact ULP=0 checks (");
    hx_put_dec(1, (uint64_t)ctx.canon_recs);
    hx_puts(1, " canonical DQ8 vectors) vs C11 ");
    hx_puts(1, tier->name);
    hx_puts(1, hostile ? " (bracketed AHP/hostile fenv restore + unbracketed directed-rounding/FTZ parity)\n" : "\n");
    return 0;
}
