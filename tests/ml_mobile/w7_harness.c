/* Wave 7 native differential, hostile-fenv and benchmark harness for Alien-native Q8_0 kernels
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 12 Wave 7).
 *
 * Links the Alien --lib object (w7_lib_entry.aln + lib/ml_mobile/kernels_q8.aln) alongside C11
 * ampk_tier_scalar.c (and on AArch64, ampk_tier_neon.c + ampk_tier_dotprod.c) and ampk_fenv.c.
 * Consumes pure-Alien canonical DQ8 vectors (test_kernels_bitexact.aln) and extra/bench fixtures
 * (w7_wasm_audit.aln + lib/ml_mobile/ref_numerics.aln) on both hosted x86-64 and freestanding AArch64.
 *
 * Usage: w7_harness [--tier scalar|neon|dotprod] --vectors PATH --extra PATH
 *                   [--bench-bin PATH] [--hostile] [--bench] [--emulated] */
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
#define W7_GUARD_NB 480u
#define W7_W_CAP (W7_MAX_ROWS * 64u * AMPK_Q8_0_BYTES)
#define W7_A_CAP (W7_GUARD_NB * AMPK_A8_32_BYTES)

static uint8_t *g_w_buf = 0;
static uint8_t *g_a_buf = 0;
static float g_out_c[W7_MAX_ROWS];
static float g_out_res[W7_MAX_ROWS];
static float g_out_a[W7_MAX_ROWS];
static float g_out_nc[W7_MAX_ROWS];
static uint32_t g_want_row[W7_MAX_ROWS];
static uint32_t g_bench_want[W7_MAX_ROWS];
static int g_bench_want_ok = 0;
static int g_emulated = 0;

/* True when IEEE-754 binary32 bit pattern u encodes a NaN (exponent 0xFF, non-zero mantissa). */
static int is_f32_nan(float f) {
    uint32_t u = ampk_f32_bits(f);
    return ((u & 0x7F800000u) == 0x7F800000u) && ((u & 0x007FFFFFu) != 0u);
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

static long check_f32_eq(const char *label, const float *got, const float *want, size_t m) {
    for (size_t r = 0; r < m; r++) {
        if (memcmp(&got[r], &want[r], sizeof(float)) != 0)
            return report_u32_diff(label, ampk_f32_bits(got[r]), ampk_f32_bits(want[r]));
    }
    return 0;
}

/* Check all three single-row Alien variants against C11 ref_fn (and optional RNE want_bits) via memcmp. */
static long check_dot_row(const char *label, ampk_dot_qa8_fn ref_fn, const uint8_t *w, const uint8_t *a,
                          size_t nb, int check_want, uint32_t want_bits, long *checks) {
    long fails = 0;
    float want = ref_fn(w, a, nb);
    float gs[3] = {alien_q8_0_dot_row(w, a, (int64_t)nb), alien_q8_0_dot_row_nocopy(w, a, (int64_t)nb),
                   alien_q8_0_dot_row_i32(w, a, (int64_t)nb)};
    *checks += 3;
    if (check_want && (++(*checks), ampk_f32_bits(want) != want_bits))
        fails += report_u32_diff(label, ampk_f32_bits(want), want_bits);
    for (int k = 0; k < 3; k++) fails += check_f32_eq(label, &gs[k], &want, 1u);
    return fails;
}

/* Check multi-row GEMV (both arena-copy and zero-copy) via memcmp against C11 ref_fn and want_row bits. */
static long check_gemv(const char *label, ampk_dot_qa8_fn ref_fn, const uint8_t *w, const uint8_t *a,
                       size_t m, size_t nb, const uint32_t *want_row, long *checks) {
    long fails = 0;
    int want_err = 0;
    for (size_t r = 0; r < m; r++) {
        g_out_c[r] = ref_fn(w + r * nb * AMPK_Q8_0_BYTES, a, nb);
        if (want_row != 0 && !want_err && ampk_f32_bits(g_out_c[r]) != want_row[r]) {
            fails += report_u32_diff(label, ampk_f32_bits(g_out_c[r]), want_row[r]);
            want_err = 1;
        }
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
    fails += check_f32_eq(label, g_out_a, g_out_c, m);
    fails += check_f32_eq(label, g_out_nc, g_out_c, m);
    return fails;
}

/* --- Non-mutating fixture token reader shared by canonical DQ8 and pure-Alien extra vector files --- */
typedef struct {
    const char *buf;
    size_t pos;
    size_t len;
} vec_cursor;

typedef struct {
    const char *p;
    size_t n;
} vc_span;

static int vc_space(char ch) { return ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t'; }

static int vc_next(vec_cursor *c, vc_span *out) {
    while (c->pos < c->len && vc_space(c->buf[c->pos])) c->pos++;
    if (c->pos >= c->len) return 0;
    size_t start = c->pos;
    while (c->pos < c->len && !vc_space(c->buf[c->pos])) c->pos++;
    out->p = c->buf + start;
    out->n = c->pos - start;
    return 1;
}

static int vc_eq(vc_span s, const char *lit) {
    size_t ln = hx_len(lit);
    if (s.n != ln) return 0;
    for (size_t i = 0; i < ln; i++) {
        if (s.p[i] != lit[i]) return 0;
    }
    return 1;
}

static int vc_starts_with(vc_span s, const char *pfx) {
    size_t ln = hx_len(pfx);
    if (s.n < ln) return 0;
    for (size_t i = 0; i < ln; i++) {
        if (s.p[i] != pfx[i]) return 0;
    }
    return 1;
}

static int vc_hex(char ch) {
    if (ch >= '0' && ch <= '9') return ch - '0';
    if (ch >= 'a' && ch <= 'f') return ch - 'a' + 10;
    if (ch >= 'A' && ch <= 'F') return ch - 'A' + 10;
    return -1;
}

static int vc_dec(vc_span s, size_t *out) {
    if (s.n == 0 || s.n > 9) return 0;
    size_t v = 0;
    for (size_t i = 0; i < s.n; i++) {
        if (s.p[i] < '0' || s.p[i] > '9') return 0;
        v = v * 10u + (size_t)(s.p[i] - '0');
    }
    *out = v;
    return 1;
}

static int vc_u32(vc_span s, uint32_t *out) {
    if (s.n != 8u) return 0;
    uint32_t v = 0;
    for (size_t i = 0; i < 8u; i++) {
        int d = vc_hex(s.p[i]);
        if (d < 0) return 0;
        v = (v << 4) | (uint32_t)d;
    }
    *out = v;
    return 1;
}

static int vc_bytes(vc_span s, uint8_t *out, size_t n) {
    if (s.n != 2u * n) return 0;
    for (size_t i = 0; i < n; i++) {
        int hi = vc_hex(s.p[2u * i]), lo = vc_hex(s.p[2u * i + 1u]);
        if (hi < 0 || lo < 0) return 0;
        out[i] = (uint8_t)((hi << 4) | lo);
    }
    return 1;
}

static int vc_csv_u32(vc_span s, uint32_t *out, size_t want_m) {
    if (want_m == 0 || s.n != want_m * 9u - 1u) return 0;
    for (size_t r = 0; r < want_m; r++) {
        if (r > 0u && s.p[r * 9u - 1u] != ',') return 0;
        vc_span item = {s.p + r * 9u, 8u};
        if (!vc_u32(item, &out[r])) return 0;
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
    vc_span hdr, cnt_s, kind, nb_s, w_s, a_s, want_s;
    size_t want_cnt = 0;
    if (!vc_next(&c, &hdr) || !vc_eq(hdr, "COUNT") || !vc_next(&c, &cnt_s) || !vc_dec(cnt_s, &want_cnt) ||
        want_cnt == 0) {
        hx_puts(2, "[FAIL] canonical DQ8 vectors: malformed COUNT header\n");
        return 1;
    }
    long fails = 0;
    size_t seen = 0;
    while (vc_next(&c, &kind)) {
        size_t nb = 0;
        uint32_t want_bits = 0;
        if (!vc_eq(kind, "DQ8") || !vc_next(&c, &nb_s) || !vc_dec(nb_s, &nb) || nb == 0 || nb > W7_MAX_NB ||
            !vc_next(&c, &w_s) || !vc_next(&c, &a_s) || !vc_next(&c, &want_s)) {
            hx_puts(2, "[FAIL] canonical DQ8 vectors: malformed DQ8 record\n");
            return fails + 1;
        }
        uint8_t *w = g_w_buf + (W7_W_CAP - nb * AMPK_Q8_0_BYTES);
        uint8_t *a = g_a_buf + (W7_A_CAP - nb * AMPK_A8_32_BYTES);
        if (!vc_bytes(w_s, w, nb * AMPK_Q8_0_BYTES) || !vc_bytes(a_s, a, nb * AMPK_A8_32_BYTES) ||
            !vc_u32(want_s, &want_bits)) {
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

/* Check ABI error, overflow-wraparound, and pinned max_nb_i32 == 480 guard contracts directly on C-ABI exports. */
static long check_abi_guards(long *checks) {
    long fails = 0;
    const uint8_t *w = g_w_buf + (W7_W_CAP - AMPK_Q8_0_BYTES);
    const uint8_t *a = g_a_buf + (W7_A_CAP - AMPK_A8_32_BYTES);
    float z0 = alien_q8_0_dot_row(w, a, 0);
    float z1 = alien_q8_0_dot_row_nocopy(w, a, 0);
    float z2 = alien_q8_0_dot_row_i32(w, a, 0);
    int64_t max_i32 = alien_q8_0_max_nb_i32();
    *checks += 9;
    if (ampk_f32_bits(z0) != 0u || ampk_f32_bits(z1) != 0u || ampk_f32_bits(z2) != 0u)
        fails += report_u32_diff("edge_nb0", ampk_f32_bits(z0), 0u);
    if (max_i32 != (int64_t)W7_GUARD_NB) {
        hx_puts(2, "[FAIL] edge_max_nb_i32_guard: expected pinned max_nb_i32 == 480\n");
        fails++;
    } else if (!is_f32_nan(alien_q8_0_dot_row_i32(w, a, max_i32 + 1)) ||
               !is_f32_nan(alien_q8_0_dot_row_i32(w, a, 50000))) {
        hx_puts(2, "[FAIL] edge_max_nb_i32_guard: expected NaN over max_nb_i32\n");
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

/* Match exact expected edge ROW label + nb; returns bit index 0..12 or -1. */
static int match_edge_row(vc_span lbl, size_t nb) {
    static const char *const names[13] = {
        "edge_zero_nb1", "edge_zero_nb2", "edge_zero_nb3",
        "edge_sat_neg128_pos127_maxf16", "edge_sat_neg128_neg128_negmaxf16",
        "edge_subnormal_min", "edge_subnormal_max_neg", "edge_two_acc_parity_cancel",
        "edge_tie_even_lsb", "edge_tie_odd_lsb", "edge_inf_pos", "edge_inf_neg", "edge_inf_double_neg",
    };
    static const size_t nbs[13] = {1u, 2u, 3u, 1u, 1u, 1u, 1u, 4u, 3u, 5u, 1u, 1u, 1u};
    for (int i = 0; i < 13; i++) {
        if (vc_eq(lbl, names[i]) && nb == nbs[i]) return i;
    }
    return -1;
}

/* Match exact expected sweep_nb<nb>_<t> label; sets bucket 0..6 and rep 0..9, returns 1 on match. */
static int match_sweep_row(vc_span lbl, size_t nb, int *bkt_out, int *rep_out) {
    static const size_t nbs[7] = {1u, 2u, 3u, 4u, 32u, 64u, 128u};
    static const char *const pfxs[7] = {
        "sweep_nb1_", "sweep_nb2_", "sweep_nb3_", "sweep_nb4_",
        "sweep_nb32_", "sweep_nb64_", "sweep_nb128_",
    };
    static const size_t reps[7] = {10u, 10u, 10u, 10u, 3u, 3u, 3u};
    for (int b = 0; b < 7; b++) {
        if (nb == nbs[b] && vc_starts_with(lbl, pfxs[b])) {
            size_t pl = hx_len(pfxs[b]);
            if (lbl.n == pl + 1u && lbl.p[pl] >= '0' && lbl.p[pl] <= '9') {
                size_t idx = (size_t)(lbl.p[pl] - '0');
                if (idx < reps[b]) {
                    *bkt_out = b;
                    *rep_out = (int)idx;
                    return 1;
                }
            }
        }
    }
    return 0;
}

/* Match exact expected NAN (0..3) or GEMV (0..3) label and shape; returns index or -1. */
static int match_nan_or_gemv(vc_span lbl, size_t m, size_t nb, int is_gemv) {
    static const char *const nans[4] = {"edge_nan_scale_0", "edge_nan_scale_1", "edge_nan_scale_2", "edge_nan_scale_3"};
    static const char *const gemvs[4] = {"gemv_1x32", "gemv_7x128", "gemv_16x1024", "gemv_64x2048"};
    static const size_t gm[4] = {1u, 7u, 16u, 64u};
    static const size_t gn[4] = {1u, 4u, 32u, 64u};
    for (int i = 0; i < 4; i++) {
        if (!is_gemv && vc_eq(lbl, nans[i]) && nb == 1u) return i;
        if (is_gemv && vc_eq(lbl, gemvs[i]) && m == gm[i] && nb == gn[i]) return i;
    }
    return -1;
}

/* Replay pure-Alien extra fixture buffer (ROW/NAN/GEMV/GUARD/BENCH from w7_wasm_audit.aln)
 * enforcing exact unique record identity across all 62 ROW, 4 NAN, 4 GEMV, 1 GUARD (nb=480), and 1 BENCH. */
static long run_extra_buf(const char *raw, size_t nbytes, ampk_dot_qa8_fn ref_fn, int hostile_subset, long *checks) {
    vec_cursor c = {raw, 0, nbytes};
    vc_span kind;
    long fails = 0;
    uint32_t edge_mask = 0u, nan_mask = 0u, gemv_mask = 0u;
    uint16_t sw_mask[7] = {0u, 0u, 0u, 0u, 0u, 0u, 0u};
    size_t guards = 0u, benches = 0u;
    while (vc_next(&c, &kind)) {
        if (vc_eq(kind, "ROW")) {
            vc_span lbl, nb_s, w_s, a_s, want_s;
            size_t nb = 0;
            uint32_t wb = 0;
            int eidx = -1, sb = -1, sr = -1;
            if (!vc_next(&c, &lbl) || !vc_next(&c, &nb_s) || !vc_dec(nb_s, &nb) || nb == 0 || nb > W7_MAX_NB ||
                !vc_next(&c, &w_s) || !vc_next(&c, &a_s) || !vc_next(&c, &want_s) || !vc_u32(want_s, &wb)) {
                hx_puts(2, "[FAIL] w7_extra: malformed ROW record\n");
                return fails + 1;
            }
            if ((eidx = match_edge_row(lbl, nb)) >= 0) {
                if ((edge_mask & (1u << (unsigned)eidx)) != 0u) return fails + 1;
                edge_mask |= (1u << (unsigned)eidx);
            } else if (match_sweep_row(lbl, nb, &sb, &sr)) {
                if ((sw_mask[sb] & (uint16_t)(1u << (unsigned)sr)) != 0u) return fails + 1;
                sw_mask[sb] |= (uint16_t)(1u << (unsigned)sr);
            } else {
                hx_puts(2, "[FAIL] w7_extra: unexpected ROW label/nb\n");
                return fails + 1;
            }
            int run_it = !hostile_subset || eidx >= 0 || sb >= 4 || sr < 4;
            if (run_it) {
                uint8_t *w = g_w_buf + (W7_W_CAP - nb * AMPK_Q8_0_BYTES);
                uint8_t *a = g_a_buf + (W7_A_CAP - nb * AMPK_A8_32_BYTES);
                if (!vc_bytes(w_s, w, nb * AMPK_Q8_0_BYTES) || !vc_bytes(a_s, a, nb * AMPK_A8_32_BYTES)) return fails + 1;
                fails += check_dot_row(hostile_subset ? "unbracketed_hostile" : "extra_row",
                                       ref_fn, w, a, nb, !hostile_subset, wb, checks);
            }
        } else if (vc_eq(kind, "NAN")) {
            vc_span lbl, nb_s, w_s, a_s;
            size_t nb = 0;
            int nidx = -1;
            if (!vc_next(&c, &lbl) || !vc_next(&c, &nb_s) || !vc_dec(nb_s, &nb) ||
                (nidx = match_nan_or_gemv(lbl, 1u, nb, 0)) < 0 || (nan_mask & (1u << (unsigned)nidx)) != 0u ||
                !vc_next(&c, &w_s) || !vc_next(&c, &a_s)) return fails + 1;
            nan_mask |= (1u << (unsigned)nidx);
            if (!hostile_subset) {
                uint8_t *w = g_w_buf + (W7_W_CAP - AMPK_Q8_0_BYTES);
                uint8_t *a = g_a_buf + (W7_A_CAP - AMPK_A8_32_BYTES);
                if (!vc_bytes(w_s, w, AMPK_Q8_0_BYTES) || !vc_bytes(a_s, a, AMPK_A8_32_BYTES)) return fails + 1;
                float rc = ref_fn(w, a, 1), g1 = alien_q8_0_dot_row(w, a, 1);
                float g2 = alien_q8_0_dot_row_nocopy(w, a, 1), g3 = alien_q8_0_dot_row_i32(w, a, 1);
                int64_t r1 = alien_q8_0_gemv(w, a, 1, 1, g_out_a), r2 = alien_q8_0_gemv_nocopy(w, a, 1, 1, g_out_nc);
                *checks += 6;
                if (!is_f32_nan(rc) || !is_f32_nan(g1) || !is_f32_nan(g2) || !is_f32_nan(g3) ||
                    r1 != 0 || !is_f32_nan(g_out_a[0]) || r2 != 0 || !is_f32_nan(g_out_nc[0])) fails++;
            }
        } else if (vc_eq(kind, "GEMV")) {
            vc_span lbl, m_s, nb_s, w_s, a_s, wants_s;
            size_t m = 0, nb = 0;
            int gidx = -1;
            if (!vc_next(&c, &lbl) || !vc_next(&c, &m_s) || !vc_dec(m_s, &m) ||
                !vc_next(&c, &nb_s) || !vc_dec(nb_s, &nb) ||
                (gidx = match_nan_or_gemv(lbl, m, nb, 1)) < 0 || (gemv_mask & (1u << (unsigned)gidx)) != 0u ||
                m * nb > W7_MAX_ROWS * 64u ||
                !vc_next(&c, &w_s) || !vc_next(&c, &a_s) || !vc_next(&c, &wants_s) ||
                !vc_csv_u32(wants_s, g_want_row, m)) return fails + 1;
            gemv_mask |= (1u << (unsigned)gidx);
            if (!hostile_subset) {
                uint8_t *w = g_w_buf + (W7_W_CAP - m * nb * AMPK_Q8_0_BYTES);
                uint8_t *a = g_a_buf + (W7_A_CAP - nb * AMPK_A8_32_BYTES);
                if (!vc_bytes(w_s, w, m * nb * AMPK_Q8_0_BYTES) || !vc_bytes(a_s, a, nb * AMPK_A8_32_BYTES))
                    return fails + 1;
                fails += check_gemv("extra_gemv", ref_fn, w, a, m, nb, g_want_row, checks);
            }
        } else if (vc_eq(kind, "GUARD")) {
            vc_span t1, t2, t3, t4;
            size_t gnb = 0;
            uint32_t gwb = 0;
            if (!vc_next(&c, &t1) || !vc_dec(t1, &gnb) || gnb != W7_GUARD_NB ||
                !vc_next(&c, &t2) || !vc_next(&c, &t3) || !vc_next(&c, &t4) || !vc_u32(t4, &gwb))
                return fails + 1;
            guards++;
            if (!hostile_subset) {
                uint8_t *w = g_w_buf + (W7_W_CAP - W7_GUARD_NB * AMPK_Q8_0_BYTES);
                uint8_t *a = g_a_buf + (W7_A_CAP - W7_GUARD_NB * AMPK_A8_32_BYTES);
                if (!vc_bytes(t2, w, W7_GUARD_NB * AMPK_Q8_0_BYTES) || !vc_bytes(t3, a, W7_GUARD_NB * AMPK_A8_32_BYTES))
                    return fails + 1;
                fails += check_dot_row("guard_max_nb_480", ref_fn, w, a, W7_GUARD_NB, 1, gwb, checks);
            }
        } else if (vc_eq(kind, "BENCH")) {
            vc_span t1, t2, t3, t4;
            size_t bm = 0, bmi = 0, bnb = 0;
            if (!vc_next(&c, &t1) || !vc_dec(t1, &bm) || bm != W7_MAX_ROWS ||
                !vc_next(&c, &t2) || !vc_dec(t2, &bmi) || bmi != 4u ||
                !vc_next(&c, &t3) || !vc_dec(t3, &bnb) || bnb != 64u ||
                !vc_next(&c, &t4) || !vc_csv_u32(t4, g_bench_want, W7_MAX_ROWS)) return fails + 1;
            g_bench_want_ok = 1;
            benches++;
        } else {
            return fails + 1;
        }
    }
    if (edge_mask != 0x1FFFu || nan_mask != 0xFu || gemv_mask != 0xFu || guards != 1u || benches != 1u ||
        sw_mask[0] != 0x3FFu || sw_mask[1] != 0x3FFu || sw_mask[2] != 0x3FFu || sw_mask[3] != 0x3FFu ||
        sw_mask[4] != 0x7u || sw_mask[5] != 0x7u || sw_mask[6] != 0x7u) {
        hx_puts(2, "[FAIL] w7_extra: incomplete or duplicate record inventory\n");
        return fails + 1;
    }
    return fails + check_abi_guards(checks);
}

typedef struct {
    ampk_dot_qa8_fn ref_fn;
    const char *vec_path;
    const char *extra_path;
    const char *extra_raw;
    size_t extra_len;
    long canon_recs;
    long checks;
    long fails;
} parity_ctx;

/* Execute full differential suite inside ampk_fenv_call so hostile caller FP modes (incl. AHP=1) are neutralized. */
static int run_parity_body(void *vctx) {
    parity_ctx *ctx = vctx;
    if (ctx->vec_path != 0) {
        ctx->fails += run_canonical_dq8_file(ctx->vec_path, ctx->ref_fn, &ctx->checks, &ctx->canon_recs);
    }
    char *raw = 0;
    long nbytes = hx_read_file(ctx->extra_path, &raw);
    if (nbytes <= 0 || raw == 0) {
        hx_puts(2, "[FAIL] w7_extra: could not read extra fixture file\n");
        ctx->fails++;
        return 0;
    }
    ctx->extra_raw = raw;
    ctx->extra_len = (size_t)nbytes;
    ctx->fails += run_extra_buf(raw, (size_t)nbytes, ctx->ref_fn, 0, &ctx->checks);
    return 0;
}

#if !defined(HX_NO_FENV)
#if defined(__aarch64__)
/* Locate edge_inf_pos in extra_raw (record-aware) and run the unbracketed FPCR.AHP=1 confirmation probe. */
static long run_a64_ahp_probe(const char *raw, size_t nbytes, long *checks) {
    vec_cursor c = {raw, 0, nbytes};
    vc_span kind, t;
    while (vc_next(&c, &kind)) {
        if (vc_eq(kind, "ROW")) {
            vc_span lbl, nb_s, w_s, a_s, want_s;
            size_t nb = 0;
            if (!vc_next(&c, &lbl) || !vc_next(&c, &nb_s) || !vc_dec(nb_s, &nb) ||
                !vc_next(&c, &w_s) || !vc_next(&c, &a_s) || !vc_next(&c, &want_s)) {
                hx_puts(2, "[FAIL] aarch64 AHP=1 probe: malformed ROW record\n");
                return 1;
            }
            if (vc_eq(lbl, "edge_inf_pos") && nb == 1u) {
                uint8_t *w = g_w_buf + (W7_W_CAP - AMPK_Q8_0_BYTES);
                uint8_t *a = g_a_buf + (W7_A_CAP - AMPK_A8_32_BYTES);
                if (!vc_bytes(w_s, w, AMPK_Q8_0_BYTES) || !vc_bytes(a_s, a, AMPK_A8_32_BYTES)) {
                    hx_puts(2, "[FAIL] aarch64 AHP=1 probe: bad edge_inf_pos payload\n");
                    return 1;
                }
                hx_fenv_set(1u << 26, 0); /* FPCR.AHP=1 */
                uint32_t got_ahp = ampk_f32_bits(alien_q8_0_dot_row(w, a, 1));
                hx_fenv_set(HX_CONTRACT_CONTROL, 0);
                (*checks)++;
                hx_puts(1, got_ahp == 0x7F800000u
                    ? "[INFO] aarch64 AHP=1 probe: f16 widen remained IEEE +Inf even without bracket\n"
                    : "[INFO] aarch64 AHP=1 probe: hardware fcvt s,h diverged without bracket (confirming ampk_fenv_call requirement)\n");
                return 0;
            }
        } else {
            size_t skip = vc_eq(kind, "GEMV") ? 6u : (vc_eq(kind, "NAN") || vc_eq(kind, "GUARD") || vc_eq(kind, "BENCH") ? 4u : 0u);
            if (skip == 0u) {
                hx_puts(2, "[FAIL] aarch64 AHP=1 probe: malformed record\n");
                return 1;
            }
            for (size_t k = 0; k < skip; k++) {
                if (!vc_next(&c, &t)) {
                    hx_puts(2, "[FAIL] aarch64 AHP=1 probe: truncated record\n");
                    return 1;
                }
            }
        }
    }
    hx_puts(2, "[FAIL] aarch64 AHP=1 probe: edge_inf_pos missing\n");
    return 1;
}
#endif

/* Unbracketed hostile-FP parity: calls C11 and Alien directly under identical directed rounding modes
 * and FTZ/DAZ (x86-64) or RMode/FZ (AArch64, with AHP=0, FZ16=0) and asserts 0-ULP bit-exact equality. */
static long run_unbracketed_hostile_parity(const char *extra_raw, size_t extra_len, ampk_dot_qa8_fn ref_fn,
                                           long *checks) {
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
    static const uint64_t modes[5] = {
        (1u << 22),                           /* RP (FE_UPWARD) */
        (2u << 22),                           /* RM (FE_DOWNWARD) */
        (3u << 22),                           /* RZ (FE_TOWARDZERO) */
        (1u << 24),                           /* FZ */
        (3u << 22) | (1u << 24) | (1u << 25), /* RZ + FZ + DN */
    };
    const size_t nmodes = 5u;
#else
    const size_t nmodes = 0u;
#endif
    long fails = 0;
    for (size_t mi = 0; mi < nmodes; mi++) {
        hx_fenv_set(modes[mi], 0);
        fails += run_extra_buf(extra_raw, extra_len, ref_fn, 1, checks);
        hx_fenv_set(HX_CONTRACT_CONTROL, 0);
    }
#if defined(__aarch64__)
    fails += run_a64_ahp_probe(extra_raw, extra_len, checks);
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

/* Benchmark Alien --lib vs C11 -O2 using pure-Alien pre-generated 64x64 benchmark buffer file. */
static int run_benchmarks(const ampk_tier *tier, const char *bench_bin_path) {
    const size_t nb = 64u, m = 64u, m_i32 = 4u;
    const size_t row_bytes = nb * AMPK_Q8_0_BYTES;
    const size_t wbytes = m * row_bytes, abytes = nb * AMPK_A8_32_BYTES;
    char *braw = 0;
    long nbytes = bench_bin_path != 0 ? hx_read_file(bench_bin_path, &braw) : -1;
    if (braw == 0 || nbytes != (long)(wbytes + abytes)) {
        hx_puts(2, "[FAIL] w7 benchmark binary missing or wrong size\n");
        return 1;
    }
    uint8_t *w = g_w_buf + (W7_W_CAP - wbytes);
    uint8_t *a = g_a_buf + (W7_A_CAP - abytes);
    for (size_t i = 0; i < wbytes; i++) w[i] = (uint8_t)braw[i];
    for (size_t i = 0; i < abytes; i++) a[i] = (uint8_t)braw[wbytes + i];

#if defined(AMPK_NOLIBC)
    const uint64_t noop_n = 50000u, dot_n = 500u, gemv_n = 10u;
#else
    const uint64_t noop_n = 2000000u, dot_n = 10000u, gemv_n = 200u;
#endif
    volatile double dsink = 0.0;
    volatile int64_t isink = 0;

    uint64_t t0 = hx_now_ns();
    int64_t acc = 0;
    for (uint64_t i = 0; i < noop_n; i++) acc += alien_q8_0_noop((int64_t)i);
    isink = acc;
    print_bench("call_crossing_noop", hx_now_ns() - t0, noop_n);

    t0 = hx_now_ns();
    acc = 0;
    for (uint64_t i = 0; i < dot_n; i++) acc += alien_q8_0_copy_only(w + (i % m) * row_bytes, a, (int64_t)nb);
    isink = acc;
    print_bench("copy_only_k2048", hx_now_ns() - t0, dot_n);

    t0 = hx_now_ns();
    double ref_sum = 0.0;
    for (uint64_t i = 0; i < dot_n; i++) ref_sum += (double)tier->dot_q8_0(w + (i % m) * row_bytes, a, nb);
    dsink = ref_sum;
    print_bench("c11_dot_k2048", hx_now_ns() - t0, dot_n);

    double ref_sum_i32 = 0.0;
    for (uint64_t i = 0; i < dot_n; i++) ref_sum_i32 += (double)tier->dot_q8_0(w + (i % m_i32) * row_bytes, a, nb);

    t0 = hx_now_ns();
    double r_u8 = alien_q8_0_bench_resident(w, a, (int64_t)m, (int64_t)nb, (int64_t)dot_n, 0);
    dsink = r_u8;
    print_bench("alien_resident_u8_dot_k2048", hx_now_ns() - t0, dot_n);

    t0 = hx_now_ns();
    double r_i32 = alien_q8_0_bench_resident(w, a, (int64_t)m_i32, (int64_t)nb, (int64_t)dot_n, 1);
    dsink = r_i32;
    print_bench("alien_resident_i32_simd_dot_k2048", hx_now_ns() - t0, dot_n);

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

    t0 = hx_now_ns();
    for (uint64_t it = 0; it < gemv_n; it++) {
        for (size_t r = 0; r < m; r++) g_out_c[r] = tier->dot_q8_0(w + r * row_bytes, a, nb);
    }
    print_bench("c11_gemv_64x2048", hx_now_ns() - t0, gemv_n);

    t0 = hx_now_ns();
    int64_t rc_res = alien_q8_0_bench_gemv_resident(w, a, (int64_t)m, (int64_t)nb, (int64_t)gemv_n, g_out_res);
    print_bench("alien_resident_gemv_64x2048", hx_now_ns() - t0, gemv_n);

    t0 = hx_now_ns();
    int64_t rc_e2e = 0;
    for (uint64_t it = 0; it < gemv_n; it++) rc_e2e |= alien_q8_0_gemv(w, a, (int64_t)m, (int64_t)nb, g_out_a);
    print_bench("alien_e2e_copy_gemv_64x2048", hx_now_ns() - t0, gemv_n);

    t0 = hx_now_ns();
    int64_t rc_nc = 0;
    for (uint64_t it = 0; it < gemv_n; it++) rc_nc |= alien_q8_0_gemv_nocopy(w, a, (int64_t)m, (int64_t)nb, g_out_nc);
    print_bench("alien_e2e_nocopy_gemv_64x2048", hx_now_ns() - t0, gemv_n);

    (void)dsink;
    (void)isink;
    int bench_oracle_ok = g_bench_want_ok && rc_res == 0 && rc_e2e == 0 && rc_nc == 0;
    for (size_t r = 0; bench_oracle_ok && r < m; r++) {
        if (ampk_f32_bits(g_out_c[r]) != g_bench_want[r]) bench_oracle_ok = 0;
    }
    /* Zero-width no-copy GEMV (+0.0f for m=3, sentinel [3] intact) and m=3 wrap across modes 0/1/2. */
    float zbuf[4] = {-1.0f, -1.0f, -1.0f, -1.0f};
    int z0_ok = alien_q8_0_gemv_nocopy(w, a, 3, 0, zbuf) == 0 && !ampk_f32_bits(zbuf[0]) && !ampk_f32_bits(zbuf[1]) &&
                !ampk_f32_bits(zbuf[2]) && ampk_f32_bits(zbuf[3]) == ampk_f32_bits(-1.0f);
    double ref_w3 = 0.0;
    for (size_t i = 0; i < 7u; i++) ref_w3 += (double)g_out_c[i % 3u];
    int wrap3_ok = 1;
    for (int64_t md = 0; md < 3; md++) {
        double rw = alien_q8_0_bench_resident(w, a, 3, (int64_t)nb, 7, md);
        if (memcmp(&rw, &ref_w3, 8) != 0) wrap3_ok = 0;
    }
    if (!bench_oracle_ok || !z0_ok || !wrap3_ok || memcmp(&r_u8, &ref_sum, 8) != 0 ||
        memcmp(&r_i32, &ref_sum_i32, 8) != 0 ||
        memcmp(&r_e2e, &ref_sum, 8) != 0 || memcmp(&r_nc, &ref_sum, 8) != 0 ||
        memcmp(g_out_res, g_out_c, m * 4u) != 0 ||
        memcmp(g_out_a, g_out_c, m * 4u) != 0 || memcmp(g_out_nc, g_out_c, m * 4u) != 0) {
        hx_puts(2, "[FAIL] benchmark output diverged from C11/Alien reference\n");
        return 1;
    }
    return 0;
}

/* Entry point: parses CLI flags, runs bracketed + unbracketed parity against pure-Alien fixtures, and benchmarks. */
int hx_main(int argc, char **argv) {
#if defined(AMPK_NOLIBC)
    g_stack_top = ((uintptr_t)&argc + 4095u) & ~(uintptr_t)4095u;
#endif
    const char *tier_name = "scalar", *vec_path = 0, *extra_path = 0, *bench_bin_path = 0;
    int hostile = 0, do_bench = 0;
    for (int i = 1; i < argc; i++) {
        if (hx_streq(argv[i], "--tier") && i + 1 < argc) {
            tier_name = argv[++i];
        } else if (hx_streq(argv[i], "--vectors") && i + 1 < argc) {
            vec_path = argv[++i];
        } else if (hx_streq(argv[i], "--extra") && i + 1 < argc) {
            extra_path = argv[++i];
        } else if (hx_streq(argv[i], "--bench-bin") && i + 1 < argc) {
            bench_bin_path = argv[++i];
        } else if (hx_streq(argv[i], "--hostile")) {
            hostile = 1;
        } else if (hx_streq(argv[i], "--bench")) {
            do_bench = 1;
        } else if (hx_streq(argv[i], "--emulated")) {
            g_emulated = 1;
        } else {
            hx_puts(2, "usage: w7_harness [--tier NAME] --vectors PATH --extra PATH [--bench-bin PATH] [--hostile] [--bench] [--emulated]\n");
            return 2;
        }
    }
    const ampk_tier *tier = ampk_find_tier(tier_name);
    if (tier == 0 || vec_path == 0 || extra_path == 0 || (do_bench && bench_bin_path == 0)) {
        hx_puts(2, "[FAIL] missing required tier/--vectors/--extra/--bench-bin argument\n");
        return 2;
    }
    g_w_buf = hx_guarded(W7_W_CAP);
    g_a_buf = hx_guarded(W7_A_CAP);
    if (g_w_buf == 0 || g_a_buf == 0 || alien_lib_init() != 0) {
        hx_puts(2, "[FAIL] harness setup or alien_lib_init failed\n");
        return 2;
    }

    uint64_t c0 = 0, s0 = 0, c1 = 0, s1 = 0;
#if !defined(HX_NO_FENV)
    if (hostile) hx_fenv_set(HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS);
#endif
    ampk_fenv_read(&c0, &s0);
    parity_ctx ctx = {tier->dot_q8_0, vec_path, extra_path, 0, 0, 0, 0, 0};
    ampk_fenv_call(run_parity_body, &ctx);
    ampk_fenv_read(&c1, &s1);
#if !defined(HX_NO_FENV)
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
#endif
    if (c1 != c0) ctx.fails += report_u32_diff("hostile_ctrl_restore", (uint32_t)c1, (uint32_t)c0);
    if (s1 != s0) ctx.fails += report_u32_diff("hostile_stat_restore", (uint32_t)s1, (uint32_t)s0);

#if !defined(HX_NO_FENV)
    if (hostile && ctx.extra_raw != 0) {
        ctx.fails += run_unbracketed_hostile_parity(ctx.extra_raw, ctx.extra_len, tier->dot_q8_0, &ctx.checks);
    }
#endif

    int brc = 0;
    if (do_bench && ctx.fails == 0) brc = run_benchmarks(tier, bench_bin_path);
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
