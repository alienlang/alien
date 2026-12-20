/* Wave 7 native differential, hostile-fenv and benchmark harness for Alien-native Q8_0 kernels
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 12 Wave 7).
 *
 * Links the Alien --lib object (w7_lib_entry.aln + lib/ml_mobile/kernels_q8.aln) alongside C11
 * ampk_tier_scalar.c (and on AArch64, ampk_tier_neon.c + ampk_tier_dotprod.c) and ampk_fenv.c.
 * Consumes the Pure-Alien W7P1 binary fixture pack built by tests/ml_mobile/w7_pack.aln (which
 * validates canonical DQ8 vectors + extra edge/sweep/GEMV/guard/bench inventory).
 *
 * Usage: w7_harness [--tier scalar|neon|dotprod] --pack PATH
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
/* Minimal single-threaded TLS/join stubs + monotonic clock for freestanding AArch64 --lib runs.
 * Stack-query pthread_* stubs live in nolibc_start.c (-DAMPK_NOLIBC_PTHREAD_STUBS). */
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
#define W7_WANT_CANON 307u
#define W7_W_CAP (W7_MAX_ROWS * 64u * AMPK_Q8_0_BYTES)
#define W7_A_CAP (W7_GUARD_NB * AMPK_A8_32_BYTES)
/* Binary W7P1 record tags and pinned fixture shapes (kept in lockstep with tests/ml_mobile/w7_pack.aln). */
#define W7_TAG_CANON 1u
#define W7_TAG_ROW 2u
#define W7_TAG_NAN 3u
#define W7_TAG_GEMV 4u
#define W7_TAG_GUARD 5u
#define W7_TAG_BENCH 6u

static const uint16_t k_edge_nb[13] = {1u, 2u, 3u, 1u, 1u, 1u, 1u, 4u, 3u, 5u, 1u, 1u, 1u};
static const uint16_t k_sweep_nb[7] = {1u, 2u, 3u, 4u, 32u, 64u, 128u};
static const uint16_t k_gemv_m[4] = {1u, 7u, 16u, 64u};
static const uint16_t k_gemv_nb[4] = {1u, 4u, 32u, 64u};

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

/* Read little-endian unsigned 16-bit integer from unaligned byte cursor p. */
static uint16_t rd_u16(const uint8_t *p) { return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8)); }
/* Read little-endian unsigned 32-bit integer from unaligned byte cursor p. */
static uint32_t rd_u32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
/* Freestanding byte copy into guard-paged scratch buffers. */
static void copy_bytes(uint8_t *dst, const uint8_t *src, size_t n) {
    for (size_t i = 0; i < n; i++) dst[i] = src[i];
}
/* Report one W7P1 framing or inventory failure and return 1. */
static long pack_err(const char *msg) {
    hx_puts(2, "[FAIL] w7_pack: ");
    hx_puts(2, msg);
    hx_puts(2, "\n");
    return 1;
}

/* True when IEEE-754 binary32 bit pattern encodes a NaN (exponent 0xFF, non-zero mantissa). */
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

/* Check ABI error, overflow-wraparound, and pinned max_nb_i32 == 480 guard contracts on C-ABI exports. */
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

/* Validate ROW record identity (rec_id 0..12 = edge, 13..61 = sweep), update unique bitmasks,
 * and derive hostile-subset and AHP membership solely from rec_id (zero trust in flags).
 * Returns 1 if valid, -2 if duplicate rec_id, -1 if invalid rec_id or nb mismatch. */
static int validate_row_id(uint16_t rec_id, size_t nb, uint32_t *edge_mask, uint64_t *sweep_mask,
                           int *is_hostile, int *is_ahp) {
    if (rec_id < 13u) {
        if (nb != (size_t)k_edge_nb[rec_id]) return -1;
        if (((*edge_mask) & (1u << rec_id)) != 0u) return -2;
        *edge_mask |= (1u << rec_id);
        *is_hostile = 1;
        *is_ahp = (rec_id == 10u);
        return 1;
    }
    if (rec_id < 62u) {
        uint32_t s = (uint32_t)(rec_id - 13u);
        uint32_t b = (s < 40u) ? (s / 10u) : (4u + (s - 40u) / 3u);
        if (nb != (size_t)k_sweep_nb[b]) return -1;
        if (((*sweep_mask) & (1ull << s)) != 0ull) return -2;
        *sweep_mask |= (1ull << s);
        *is_hostile = (s >= 40u || (s % 10u) < 4u);
        *is_ahp = 0;
        return 1;
    }
    return -1;
}

/* Replay W7P1 binary fixture pack built by w7_pack.aln, validating pinned header counts, exact
 * per-record identity masks, exact GEMV shapes, guard-page capacities, and hostile-subset replay. */
static long run_pack_buf(const uint8_t *raw, size_t nbytes, ampk_dot_qa8_fn ref_fn, int hostile_subset,
                         long *checks, long *canon_out, const uint8_t **ahp_rec_out) {
    if (nbytes < 24u || raw[0] != 'W' || raw[1] != '7' || raw[2] != 'P' || raw[3] != '1')
        return pack_err("invalid W7P1 magic");
    uint32_t want_canon = rd_u32(raw + 4), want_rows = rd_u32(raw + 8), want_nans = rd_u32(raw + 12);
    uint32_t want_gemvs = rd_u32(raw + 16), want_hostile = rd_u32(raw + 20);
    if (want_canon != W7_WANT_CANON || want_rows != 62u || want_nans != 4u || want_gemvs != 4u || want_hostile != 38u)
        return pack_err("unexpected W7P1 header counts");
    size_t pos = 24u;
    uint32_t s_canon = 0u, edge_mask = 0u, nan_mask = 0u, gemv_mask = 0u;
    uint32_t s_guards = 0u, s_benches = 0u, s_hostile = 0u, s_ahp = 0u;
    uint64_t sweep_mask = 0ull;
    long fails = 0;
    while (pos < nbytes) {
        if (nbytes - pos < 8u) return fails + pack_err("truncated record header");
        uint8_t kind = raw[pos], flags = raw[pos + 1];
        size_t m = rd_u16(raw + pos + 2), nb = rd_u16(raw + pos + 4);
        uint16_t rec_id = rd_u16(raw + pos + 6);
        pos += 8u;
        if (kind == W7_TAG_CANON) {
            if (flags != 0u || m != 1u || nb == 0u || nb > W7_MAX_NB || rec_id != s_canon)
                return fails + pack_err("bad canon record");
            size_t wb = nb * AMPK_Q8_0_BYTES, ab = nb * AMPK_A8_32_BYTES;
            if (wb > W7_W_CAP || ab > W7_A_CAP || nbytes - pos < wb + ab + 4u)
                return fails + pack_err("bad canon record");
            if (!hostile_subset) {
                uint8_t *w = g_w_buf + (W7_W_CAP - wb), *a = g_a_buf + (W7_A_CAP - ab);
                uint32_t want = rd_u32(raw + pos + wb + ab);
                copy_bytes(w, raw + pos, wb);
                copy_bytes(a, raw + pos + wb, ab);
                float c11 = ref_fn(w, a, nb), gc = alien_q8_0_dot_row(w, a, (int64_t)nb);
                float gn = alien_q8_0_dot_row_nocopy(w, a, (int64_t)nb), gi = alien_q8_0_dot_row_i32(w, a, (int64_t)nb);
                int64_t r1 = alien_q8_0_gemv(w, a, 1, (int64_t)nb, g_out_a);
                int64_t r2 = alien_q8_0_gemv_nocopy(w, a, 1, (int64_t)nb, g_out_nc);
                *checks += 6;
                if (ampk_f32_bits(c11) != want) fails += report_u32_diff("canon_dq8_c11", ampk_f32_bits(c11), want);
                if (ampk_f32_bits(gc) != want) fails += report_u32_diff("canon_dq8_copy", ampk_f32_bits(gc), want);
                if (ampk_f32_bits(gn) != want) fails += report_u32_diff("canon_dq8_nocopy", ampk_f32_bits(gn), want);
                if (ampk_f32_bits(gi) != want) fails += report_u32_diff("canon_dq8_i32", ampk_f32_bits(gi), want);
                if (r1 != 0 || ampk_f32_bits(g_out_a[0]) != want)
                    fails += report_u32_diff("canon_dq8_gemv", ampk_f32_bits(g_out_a[0]), want);
                if (r2 != 0 || ampk_f32_bits(g_out_nc[0]) != want)
                    fails += report_u32_diff("canon_dq8_gemv_nc", ampk_f32_bits(g_out_nc[0]), want);
            }
            pos += wb + ab + 4u;
            s_canon++;
        } else if (kind == W7_TAG_ROW) {
            int is_hostile = 0, is_ahp = 0;
            int vr = (flags == 0u && m == 1u)
                         ? validate_row_id(rec_id, nb, &edge_mask, &sweep_mask, &is_hostile, &is_ahp)
                         : -1;
            if (vr == -2) return fails + pack_err("duplicate row record");
            if (vr != 1) return fails + pack_err("bad row record");
            size_t wb = nb * AMPK_Q8_0_BYTES, ab = nb * AMPK_A8_32_BYTES;
            if (wb > W7_W_CAP || ab > W7_A_CAP || nbytes - pos < wb + ab + 4u)
                return fails + pack_err("bad row record");
            uint32_t want = rd_u32(raw + pos + wb + ab);
            if (is_hostile) s_hostile++;
            if (is_ahp) {
                if (want != 0x7F800000u) return fails + pack_err("bad ahp record");
                if (ahp_rec_out != 0) *ahp_rec_out = raw + pos;
                s_ahp++;
            }
            if (!hostile_subset || is_hostile) {
                uint8_t *w = g_w_buf + (W7_W_CAP - wb), *a = g_a_buf + (W7_A_CAP - ab);
                copy_bytes(w, raw + pos, wb);
                copy_bytes(a, raw + pos + wb, ab);
                fails += check_dot_row(hostile_subset ? "unbracketed_hostile" : "extra_row", ref_fn, w, a, nb,
                                       !hostile_subset, want, checks);
            }
            pos += wb + ab + 4u;
        } else if (kind == W7_TAG_NAN) {
            size_t wb = AMPK_Q8_0_BYTES, ab = AMPK_A8_32_BYTES;
            if (flags != 0u || m != 1u || nb != 1u || rec_id >= 4u || (nan_mask & (1u << rec_id)) != 0u ||
                nbytes - pos < wb + ab)
                return fails + pack_err("bad nan record");
            nan_mask |= (1u << rec_id);
            if (!hostile_subset) {
                uint8_t *w = g_w_buf + (W7_W_CAP - wb), *a = g_a_buf + (W7_A_CAP - ab);
                copy_bytes(w, raw + pos, wb);
                copy_bytes(a, raw + pos + wb, ab);
                float rc = ref_fn(w, a, 1), g1 = alien_q8_0_dot_row(w, a, 1);
                float g2 = alien_q8_0_dot_row_nocopy(w, a, 1), g3 = alien_q8_0_dot_row_i32(w, a, 1);
                int64_t r1 = alien_q8_0_gemv(w, a, 1, 1, g_out_a), r2 = alien_q8_0_gemv_nocopy(w, a, 1, 1, g_out_nc);
                *checks += 6;
                if (!is_f32_nan(rc) || !is_f32_nan(g1) || !is_f32_nan(g2) || !is_f32_nan(g3) ||
                    r1 != 0 || !is_f32_nan(g_out_a[0]) || r2 != 0 || !is_f32_nan(g_out_nc[0])) fails++;
            }
            pos += wb + ab;
        } else if (kind == W7_TAG_GEMV) {
            if (flags != 0u || rec_id >= 4u || (gemv_mask & (1u << rec_id)) != 0u ||
                m != (size_t)k_gemv_m[rec_id] || nb != (size_t)k_gemv_nb[rec_id])
                return fails + pack_err("bad gemv record");
            size_t wb = m * nb * AMPK_Q8_0_BYTES, ab = nb * AMPK_A8_32_BYTES;
            if (wb > W7_W_CAP || ab > W7_A_CAP || nbytes - pos < wb + ab + m * 4u)
                return fails + pack_err("bad gemv record");
            gemv_mask |= (1u << rec_id);
            if (!hostile_subset) {
                uint8_t *w = g_w_buf + (W7_W_CAP - wb), *a = g_a_buf + (W7_A_CAP - ab);
                copy_bytes(w, raw + pos, wb);
                copy_bytes(a, raw + pos + wb, ab);
                for (size_t r = 0; r < m; r++) g_want_row[r] = rd_u32(raw + pos + wb + ab + r * 4u);
                fails += check_gemv("extra_gemv", ref_fn, w, a, m, nb, g_want_row, checks);
            }
            pos += wb + ab + m * 4u;
        } else if (kind == W7_TAG_GUARD) {
            size_t wb = W7_GUARD_NB * AMPK_Q8_0_BYTES, ab = W7_GUARD_NB * AMPK_A8_32_BYTES;
            if (flags != 0u || m != 1u || nb != W7_GUARD_NB || rec_id != 0u || s_guards != 0u ||
                nbytes - pos < wb + ab + 4u)
                return fails + pack_err("bad guard record");
            if (!hostile_subset) {
                uint8_t *w = g_w_buf + (W7_W_CAP - wb), *a = g_a_buf + (W7_A_CAP - ab);
                copy_bytes(w, raw + pos, wb);
                copy_bytes(a, raw + pos + wb, ab);
                fails += check_dot_row("guard_max_nb_480", ref_fn, w, a, W7_GUARD_NB, 1,
                                       rd_u32(raw + pos + wb + ab), checks);
            }
            pos += wb + ab + 4u;
            s_guards++;
        } else if (kind == W7_TAG_BENCH) {
            if (flags != 0u || m != W7_MAX_ROWS || nb != 64u || rec_id != 0u || s_benches != 0u ||
                nbytes - pos < W7_MAX_ROWS * 4u)
                return fails + pack_err("bad bench record");
            if (!hostile_subset) {
                for (size_t r = 0; r < W7_MAX_ROWS; r++) g_bench_want[r] = rd_u32(raw + pos + r * 4u);
                g_bench_want_ok = 1;
            }
            pos += W7_MAX_ROWS * 4u;
            s_benches++;
        } else {
            return fails + pack_err("unknown W7P1 tag");
        }
    }
    if (pos != nbytes || s_canon != W7_WANT_CANON || edge_mask != 0x1FFFu ||
        sweep_mask != ((1ull << 49) - 1ull) || nan_mask != 0xFu || gemv_mask != 0xFu ||
        s_guards != 1u || s_benches != 1u || s_hostile != 38u || s_ahp != 1u)
        return fails + pack_err("incomplete or corrupted W7P1 inventory");
    if (canon_out != 0) *canon_out = (long)s_canon;
    return fails + check_abi_guards(checks);
}

typedef struct {
    ampk_dot_qa8_fn ref_fn;
    const uint8_t *pack_raw;
    size_t pack_len;
    const uint8_t *ahp_rec;
    long canon_recs;
    long checks;
    long fails;
} parity_ctx;

/* Execute full differential suite inside ampk_fenv_call so hostile caller FP modes (incl. AHP=1) are neutralized. */
static int run_parity_body(void *vctx) {
    parity_ctx *ctx = vctx;
    ctx->fails += run_pack_buf(ctx->pack_raw, ctx->pack_len, ctx->ref_fn, 0, &ctx->checks, &ctx->canon_recs,
                               &ctx->ahp_rec);
    return 0;
}

#if !defined(HX_NO_FENV)
/* Unbracketed hostile-FP parity across directed rounding + FTZ/DAZ (plus AArch64 FPCR.AHP=1 probe). */
static long run_unbracketed_hostile_parity(const uint8_t *pack_raw, size_t pack_len, const uint8_t *ahp_rec,
                                           ampk_dot_qa8_fn ref_fn, long *checks) {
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
        fails += run_pack_buf(pack_raw, pack_len, ref_fn, 1, checks, 0, 0);
        hx_fenv_set(HX_CONTRACT_CONTROL, 0);
    }
#if defined(__aarch64__)
    if (ahp_rec == 0) return fails + 1;
    uint8_t *w = g_w_buf + (W7_W_CAP - AMPK_Q8_0_BYTES);
    uint8_t *a = g_a_buf + (W7_A_CAP - AMPK_A8_32_BYTES);
    copy_bytes(w, ahp_rec, AMPK_Q8_0_BYTES);
    copy_bytes(a, ahp_rec + AMPK_Q8_0_BYTES, AMPK_A8_32_BYTES);
    hx_fenv_set(1u << 26, 0); /* FPCR.AHP=1 */
    uint32_t got_ahp = ampk_f32_bits(alien_q8_0_dot_row(w, a, 1));
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
    (*checks)++;
    hx_puts(1, got_ahp == 0x7F800000u
        ? "[INFO] aarch64 AHP=1 probe: f16 widen remained IEEE +Inf even without bracket\n"
        : "[INFO] aarch64 AHP=1 probe: hardware fcvt s,h diverged without bracket (confirming ampk_fenv_call requirement)\n");
#else
    (void)ahp_rec;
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
    copy_bytes(w, (const uint8_t *)braw, wbytes);
    copy_bytes(a, (const uint8_t *)braw + wbytes, abytes);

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

/* Entry point: parses CLI flags, runs bracketed + unbracketed parity on W7P1 pack, and benchmarks. */
int hx_main(int argc, char **argv) {
    const char *tier_name = "scalar", *pack_path = 0, *bench_bin_path = 0;
    int hostile = 0, do_bench = 0;
    for (int i = 1; i < argc; i++) {
        if (hx_streq(argv[i], "--tier") && i + 1 < argc) {
            tier_name = argv[++i];
        } else if (hx_streq(argv[i], "--pack") && i + 1 < argc) {
            pack_path = argv[++i];
        } else if (hx_streq(argv[i], "--bench-bin") && i + 1 < argc) {
            bench_bin_path = argv[++i];
        } else if (hx_streq(argv[i], "--hostile")) {
            hostile = 1;
        } else if (hx_streq(argv[i], "--bench")) {
            do_bench = 1;
        } else if (hx_streq(argv[i], "--emulated")) {
            g_emulated = 1;
        } else {
            hx_puts(2, "usage: w7_harness [--tier NAME] --pack PATH [--bench-bin PATH] [--hostile] [--bench] [--emulated]\n");
            return 2;
        }
    }
    const ampk_tier *tier = ampk_find_tier(tier_name);
    if (tier == 0 || tier->name == 0 || !hx_streq(tier->name, tier_name) || tier->dot_q8_0 == 0 ||
        pack_path == 0 || (do_bench && bench_bin_path == 0)) {
        hx_puts(2, "[FAIL] missing required tier/--pack/--bench-bin argument\n");
        return 2;
    }
    char *pack_raw = 0;
    long pack_len = hx_read_file(pack_path, &pack_raw);
    if (pack_len <= 0 || pack_raw == 0) {
        hx_puts(2, "[FAIL] w7_pack: could not read W7P1 file\n");
        return 1;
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
    parity_ctx ctx = {tier->dot_q8_0, (const uint8_t *)pack_raw, (size_t)pack_len, 0, 0, 0, 0};
    ampk_fenv_call(run_parity_body, &ctx);
    ampk_fenv_read(&c1, &s1);
#if !defined(HX_NO_FENV)
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
#endif
    if (c1 != c0) ctx.fails += report_u32_diff("hostile_ctrl_restore", (uint32_t)c1, (uint32_t)c0);
    if (s1 != s0) ctx.fails += report_u32_diff("hostile_stat_restore", (uint32_t)s1, (uint32_t)s0);

#if !defined(HX_NO_FENV)
    if (hostile && ctx.fails == 0) {
        ctx.fails += run_unbracketed_hostile_parity(ctx.pack_raw, ctx.pack_len, ctx.ahp_rec, tier->dot_q8_0, &ctx.checks);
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
