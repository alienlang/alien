/* Bit-exact kernel harness for tests/ml_mobile/test_kernels_bitexact.aln. It reads the vector file
 * that the Alien reference (lib/ml_mobile/ref_numerics.aln) writes, runs every record through the
 * selected tier, and fails on any mismatch, any malformed record, or a record count that differs from
 * the header. The core uses no libc, so the same file builds hosted (main) and freestanding
 * (AMPK_NOLIBC, with tests/ml_mobile/nolibc_start.c providing _start and the system calls).
 * With --hostile the caller environment is flush-to-zero, round toward zero and sticky flags (see
 * fenv_hostile.h): every record must still match, and the environment must come back exactly.
 * Usage: kernels_harness VECTOR_FILE [TIER [--hostile]] */
#include "fenv_hostile.h"
#include "harness_io.h"

#include "ampk_fenv.h"
#include "ampk_kernels.h"
#include "ampk_math.h"

/* Upper bounds of one record, so every buffer is static (no allocator in freestanding builds). */
#define MAX_FLOATS (1u << 16)
#define MAX_BLOCKS (MAX_FLOATS / 32u)
#define MAX_KBLOCKS (MAX_FLOATS / 256u)
#define MAX_L2_M 16u
#define MAX_L2_NB 32u

static float g_x_static[MAX_FLOATS];
static float g_y_static[MAX_FLOATS];
static float g_aux0[256];
static float g_aux1[256];
static float g_out_f[2080];
static uint8_t g_w_static[MAX_BLOCKS * AMPK_Q8_0_BYTES];
static uint8_t g_a_static[MAX_BLOCKS * AMPK_A8_32_BYTES];
static uint8_t g_wq3[MAX_KBLOCKS * AMPK_Q6_K_Q_BYTES];
static uint8_t g_wh3[MAX_KBLOCKS * AMPK_Q6_K_HDR_BYTES];
static uint8_t g_ws2[MAX_L2_NB * 16u];

/* The input buffers. Where the platform offers guard pages (hx_guarded) each ends where an inaccessible page
 * begins, and every record's inputs are placed at the end of their buffer, so a kernel that reads past n
 * floats or nb blocks faults instead of reading leftover bytes. */
static float *g_xb = g_x_static, *g_yb = g_y_static;
static uint8_t *g_wb = g_w_static, *g_ab = g_a_static;
static float *g_x, *g_y;
/* Quantization output, with GUARD_BYTES after each record's logical end that no kernel may touch. */
#define GUARD_BYTES 64u
#define GUARD_FILL 0xA5u
static uint8_t g_got[MAX_BLOCKS * AMPK_A8_32_BYTES + GUARD_BYTES];
static uint8_t g_want[MAX_BLOCKS * AMPK_A8_32_BYTES];
static uint8_t *g_w, *g_a;

/* Switch to guarded input buffers; returns 0 when the platform cannot provide them. Only WebAssembly, whose
 * linear memory has no guard pages, keeps the static buffers. */
static int use_guarded_inputs(void) {
    float *x = hx_guarded(sizeof g_x_static), *y = hx_guarded(sizeof g_y_static);
    uint8_t *w = hx_guarded(sizeof g_w_static), *a = hx_guarded(sizeof g_a_static);
    if (x == 0 || y == 0 || w == 0 || a == 0) return 0;
    g_xb = x;
    g_yb = y;
    g_wb = w;
    g_ab = a;
    return 1;
}

typedef struct {
    char *buf;
    size_t pos;
    size_t len;
} cursor;

static int is_space(char ch) {
    return ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t';
}

static const char *next_token(cursor *c) {
    while (c->pos < c->len && is_space(c->buf[c->pos])) c->pos++;
    if (c->pos >= c->len) return 0;
    const char *t = c->buf + c->pos;
    while (c->pos < c->len && !is_space(c->buf[c->pos])) c->pos++;
    if (c->pos < c->len) c->buf[c->pos++] = '\0';
    return t;
}

static int hex_digit(char ch) {
    if (ch >= '0' && ch <= '9') return ch - '0';
    if (ch >= 'a' && ch <= 'f') return ch - 'a' + 10;
    if (ch >= 'A' && ch <= 'F') return ch - 'A' + 10;
    return -1;
}

static int parse_u32(const char *t, uint32_t *out) {
    uint32_t v = 0;
    if (t == 0 || *t == '\0' || hx_len(t) > 8) return 0;
    for (const char *p = t; *p; p++) {
        int d = hex_digit(*p);
        if (d < 0) return 0;
        v = (v << 4) | (uint32_t)d;
    }
    *out = v;
    return 1;
}

static int parse_dec(const char *t, size_t *out) {
    size_t v = 0;
    if (t == 0 || *t == '\0' || hx_len(t) > 9) return 0;
    for (const char *p = t; *p; p++) {
        if (*p < '0' || *p > '9') return 0;
        v = v * 10u + (size_t)(*p - '0');
    }
    *out = v;
    return 1;
}

/* Decode a hex string of exactly n bytes into out. */
static int parse_bytes(const char *t, uint8_t *out, size_t n) {
    if (t == 0 || hx_len(t) != 2u * n) return 0;
    for (size_t i = 0; i < n; i++) {
        int hi = hex_digit(t[2 * i]);
        int lo = hex_digit(t[2 * i + 1]);
        if (hi < 0 || lo < 0) return 0;
        out[i] = (uint8_t)((hi << 4) | lo);
    }
    return 1;
}

static int parse_floats(cursor *c, float *out, size_t n) {
    for (size_t i = 0; i < n; i++) {
        uint32_t u;
        if (!parse_u32(next_token(c), &u)) return 0;
        out[i] = ampk_bits_f32(u);
    }
    return 1;
}

/* The index of the first differing byte, or n when the two spans are equal. */
static size_t first_difference(const uint8_t *a, const uint8_t *b, size_t n) {
    for (size_t i = 0; i < n; i++) {
        if (a[i] != b[i]) return i;
    }
    return n;
}

static long n_fail = 0;

static void report(const char *kind, long idx, uint32_t got, uint32_t want) {
    n_fail++;
    if (n_fail <= 10) {
        hx_puts(2, "[FAIL] ");
        hx_puts(2, kind);
        hx_puts(2, " record ");
        hx_put_dec(2, (uint64_t)idx);
        hx_puts(2, ": got ");
        hx_put_hex32(2, got);
        hx_puts(2, " want ");
        hx_put_hex32(2, want);
        hx_puts(2, "\n");
    }
}

static void report_byte(long idx, size_t off, uint8_t got, uint8_t want) {
    n_fail++;
    if (n_fail <= 10) {
        hx_puts(2, "[FAIL] QA8 record ");
        hx_put_dec(2, (uint64_t)idx);
        hx_puts(2, ": first differing block byte at offset ");
        hx_put_dec(2, (uint64_t)off);
        hx_puts(2, ": got ");
        hx_put_hex32(2, got);
        hx_puts(2, " want ");
        hx_put_hex32(2, want);
        hx_puts(2, "\n");
    }
}

/* QA8 k x... status payload: the payload is the block bytes for status 0 and exactly "-" otherwise. */
static int run_qa8(cursor *c, const ampk_tier *tier, long idx) {
    size_t k;
    uint32_t want_status;
    if (!parse_dec(next_token(c), &k) || k == 0 || k % 32 != 0 || k > MAX_FLOATS) return 0;
    g_x = g_xb + (MAX_FLOATS - k);
    if (!parse_floats(c, g_x, k) || !parse_u32(next_token(c), &want_status)) return 0;
    const char *payload = next_token(c);
    if (payload == 0) return 0;
    size_t nbytes = (k / 32) * AMPK_A8_32_BYTES;
    if (want_status == AMPK_OK) {
        if (!parse_bytes(payload, g_want, nbytes)) return 0;
    } else if (!hx_streq(payload, "-")) {
        return 0;
    }
    for (size_t i = 0; i < GUARD_BYTES; i++) g_got[nbytes + i] = GUARD_FILL;
    int rc = tier->quant_a8_32(g_x, k, g_got);
    for (size_t i = 0; i < GUARD_BYTES; i++) {
        if (g_got[nbytes + i] != GUARD_FILL) {
            report("QA8 wrote past its output (guard byte offset)", idx, (uint32_t)i, GUARD_FILL);
            break;
        }
    }
    if ((uint32_t)rc != want_status) {
        report("QA8 status", idx, (uint32_t)rc, want_status);
    } else if (rc == AMPK_OK) {
        size_t i = first_difference(g_got, g_want, nbytes);
        if (i < nbytes) report_byte(idx, i, g_got[i], g_want[i]);
    }
    return 1;
}

static int run_dot_q(cursor *c, const ampk_tier *tier, long idx, int q4) {
    size_t nb;
    uint32_t want;
    size_t wbytes = q4 ? AMPK_Q4_0_BYTES : AMPK_Q8_0_BYTES;
    if (!parse_dec(next_token(c), &nb) || nb == 0 || nb > MAX_BLOCKS) return 0;
    g_w = g_wb + (MAX_BLOCKS * AMPK_Q8_0_BYTES - nb * wbytes);
    g_a = g_ab + (MAX_BLOCKS * AMPK_A8_32_BYTES - nb * AMPK_A8_32_BYTES);
    if (!parse_bytes(next_token(c), g_w, nb * wbytes) ||
        !parse_bytes(next_token(c), g_a, nb * AMPK_A8_32_BYTES) || !parse_u32(next_token(c), &want)) {
        return 0;
    }
    float r = q4 ? tier->dot_q4_0(g_w, g_a, nb) : tier->dot_q8_0(g_w, g_a, nb);
    if (ampk_f32_bits(r) != want) report(q4 ? "DQ4" : "DQ8", idx, ampk_f32_bits(r), want);
    return 1;
}

/* QA256 k x... status payload: A8_256 quantization (Section 5.4, Appendix A.9). */
static int run_qa256(cursor *c, const ampk_tier *tier, long idx) {
    size_t k;
    uint32_t want_status;
    if (!parse_dec(next_token(c), &k) || k == 0 || k % 256 != 0 || k > MAX_FLOATS) return 0;
    g_x = g_xb + (MAX_FLOATS - k);
    if (!parse_floats(c, g_x, k) || !parse_u32(next_token(c), &want_status)) return 0;
    const char *payload = next_token(c);
    if (payload == 0) return 0;
    size_t nbytes = (k / 256u) * AMPK_A8_256_BYTES;
    if (want_status == AMPK_OK) {
        if (!parse_bytes(payload, g_want, nbytes)) return 0;
    } else if (!hx_streq(payload, "-")) {
        return 0;
    }
    for (size_t i = 0; i < GUARD_BYTES; i++) g_got[nbytes + i] = GUARD_FILL;
    int rc = tier->quant_a8_256(g_x, k, g_got);
    for (size_t i = 0; i < GUARD_BYTES; i++) {
        if (g_got[nbytes + i] != GUARD_FILL) {
            report("QA256 wrote past output", idx, (uint32_t)i, GUARD_FILL);
            break;
        }
    }
    if ((uint32_t)rc != want_status) {
        report("QA256 status", idx, (uint32_t)rc, want_status);
    } else if (rc == AMPK_OK) {
        size_t i = first_difference(g_got, g_want, nbytes);
        if (i < nbytes) report_byte(idx, i, g_got[i], g_want[i]);
    }
    return 1;
}

/* DQ4K / DQ6K nb w_hex a_hex want_hex: checks BOTH Layout 0 and Layout 3 split arrays bit-exact. */
static int run_dot_k(cursor *c, const ampk_tier *tier, long idx, int q6) {
    size_t nb;
    uint32_t want;
    size_t wb = q6 ? AMPK_Q6_K_BYTES : AMPK_Q4_K_BYTES;
    if (!parse_dec(next_token(c), &nb) || nb == 0 || nb > MAX_KBLOCKS) return 0;
    g_w = g_wb + (sizeof g_w_static - nb * wb);
    g_a = g_ab + (sizeof g_a_static - nb * AMPK_A8_256_BYTES);
    if (!parse_bytes(next_token(c), g_w, nb * wb) ||
        !parse_bytes(next_token(c), g_a, nb * AMPK_A8_256_BYTES) || !parse_u32(next_token(c), &want)) {
        return 0;
    }
    float r0 = q6 ? tier->dot_q6_k(g_w, g_a, nb) : tier->dot_q4_k(g_w, g_a, nb);
    if (ampk_f32_bits(r0) != want) report(q6 ? "DQ6K" : "DQ4K", idx, ampk_f32_bits(r0), want);
    for (size_t s = 0; s < nb; s++) {
        if (q6) {
            AMPK_MEMCPY(g_wq3 + s * AMPK_Q6_K_Q_BYTES, g_w + s * AMPK_Q6_K_BYTES, AMPK_Q6_K_Q_BYTES);
            AMPK_MEMCPY(g_wh3 + s * AMPK_Q6_K_HDR_BYTES, g_w + s * AMPK_Q6_K_BYTES + AMPK_Q6_K_Q_BYTES, AMPK_Q6_K_HDR_BYTES);
        } else {
            AMPK_MEMCPY(g_wh3 + s * AMPK_Q4_K_HDR_BYTES, g_w + s * AMPK_Q4_K_BYTES, AMPK_Q4_K_HDR_BYTES);
            AMPK_MEMCPY(g_wq3 + s * AMPK_Q4_K_Q_BYTES, g_w + s * AMPK_Q4_K_BYTES + AMPK_Q4_K_HDR_BYTES, AMPK_Q4_K_Q_BYTES);
        }
    }
    float r3 = q6 ? tier->dot_q6_k_l3(g_wq3, g_wh3, g_a, nb) : tier->dot_q4_k_l3(g_wq3, g_wh3, g_a, nb);
    if (ampk_f32_bits(r3) != want) report(q6 ? "DQ6K_L3" : "DQ4K_L3", idx, ampk_f32_bits(r3), want);
    return 1;
}

/* DL18 / DL14 nb wq_hex ws_hex a_hex want_0 ... want_3: Layout 1 (R=4, C=Bq). */
static int run_dot_l1(cursor *c, const ampk_tier *tier, long idx, int q4) {
    size_t nb;
    if (!parse_dec(next_token(c), &nb) || nb == 0 || nb > MAX_L2_NB) return 0;
    size_t qbytes = nb * (q4 ? 64u : 128u);
    size_t sbytes = nb * 8u;
    size_t abytes = nb * AMPK_A8_32_BYTES;
    g_w = g_wb + (sizeof g_w_static - qbytes);
    g_a = g_ab + (sizeof g_a_static - abytes);
    if (!parse_bytes(next_token(c), g_w, qbytes) || !parse_bytes(next_token(c), g_ws2, sbytes) ||
        !parse_bytes(next_token(c), g_a, abytes))
        return 0;
    uint32_t want[4];
    for (size_t i = 0; i < 4u; i++) {
        if (!parse_u32(next_token(c), &want[i])) return 0;
    }
    float out[4];
    if (q4) tier->dot_q4_0_l1(g_w, g_ws2, g_a, nb, out);
    else tier->dot_q8_0_l1(g_w, g_ws2, g_a, nb, out);
    for (size_t i = 0; i < 4u; i++) {
        if (ampk_f32_bits(out[i]) != want[i]) {
            report(q4 ? "DL14" : "DL18", idx, ampk_f32_bits(out[i]), want[i]);
            break;
        }
    }
    return 1;
}

/* DL28 / DL24 m nb wq_hex ws_hex a_0 ... a_{m-1} want_0 ... want_{8*m-1}: Layout 2 (R=8, C=8). */
static int run_dot_l2(cursor *c, const ampk_tier *tier, long idx, int q4) {
    size_t m, nb;
    if (!parse_dec(next_token(c), &m) || m == 0 || m > MAX_L2_M) return 0;
    if (!parse_dec(next_token(c), &nb) || nb == 0 || nb > MAX_L2_NB) return 0;
    size_t qbytes = nb * (q4 ? 128u : 256u);
    size_t sbytes = nb * 16u;
    size_t abytes = nb * AMPK_A8_32_BYTES;
    g_w = g_wb + (sizeof g_w_static - qbytes);
    g_a = g_ab + (sizeof g_a_static - m * abytes);
    if (!parse_bytes(next_token(c), g_w, qbytes) || !parse_bytes(next_token(c), g_ws2, sbytes)) return 0;
    const uint8_t *ap[MAX_L2_M];
    for (size_t t = 0; t < m; t++) {
        ap[t] = g_a + t * abytes;
        if (!parse_bytes(next_token(c), g_a + t * abytes, abytes)) return 0;
    }
    uint32_t want[MAX_L2_M * 8u];
    for (size_t i = 0; i < m * 8u; i++) {
        if (!parse_u32(next_token(c), &want[i])) return 0;
    }
    float out[MAX_L2_M * 8u];
    if (q4) tier->dot_q4_0_l2(g_w, g_ws2, ap, m, nb, out);
    else tier->dot_q8_0_l2(g_w, g_ws2, ap, m, nb, out);
    for (size_t i = 0; i < m * 8u; i++) {
        if (ampk_f32_bits(out[i]) != want[i]) {
            report(q4 ? "DL24" : "DL28", idx, ampk_f32_bits(out[i]), want[i]);
            break;
        }
    }
    return 1;
}

static int run_dot_f32(cursor *c, const ampk_tier *tier, long idx) {
    size_t n;
    uint32_t want;
    if (!parse_dec(next_token(c), &n) || n == 0 || n > MAX_FLOATS) return 0;
    g_x = g_xb + (MAX_FLOATS - n);
    g_y = g_yb + (MAX_FLOATS - n);
    if (!parse_floats(c, g_x, n) || !parse_floats(c, g_y, n) || !parse_u32(next_token(c), &want)) return 0;
    float r = tier->dot_f32(g_x, g_y, n);
    if (ampk_f32_bits(r) != want) report("DF32", idx, ampk_f32_bits(r), want);
    return 1;
}

/* DF16 n off w_hex x_0..x_{n-1} want: binary16 x binary32 8-partial dot at byte alignment offset 0..3. */
static int run_dot_f16(cursor *c, long idx) {
    size_t n, off;
    uint32_t want;
    if (!parse_dec(next_token(c), &n) || n > MAX_FLOATS) return 0;
    if (!parse_dec(next_token(c), &off) || off > 3u) return 0;
    if (2u * n + off > sizeof g_w_static) return 0;
    const char *wtok = next_token(c);
    if (wtok == 0) return 0;
    g_w = g_wb + (sizeof g_w_static - 2u * n - off);
    g_x = g_xb + (MAX_FLOATS - n);
    if (n == 0u) {
        if (!hx_streq(wtok, "-")) return 0;
    } else if (!parse_bytes(wtok, g_w, 2u * n)) {
        return 0;
    }
    if (!parse_floats(c, g_x, n) || !parse_u32(next_token(c), &want)) return 0;
    float r = ampk_dot_f16_f32(g_w, g_x, n);
    if (ampk_f32_bits(r) != want) report("DF16", idx, ampk_f32_bits(r), want);
    return 1;
}

/* SF32 (mode 0), SSQ (mode 1) and SSQD (mode 2): 8-partial sum, sum-of-squares and sum-of-squared-diffs. */
static int run_sum_f32(cursor *c, long idx, int mode) {
    size_t n;
    uint32_t mean_u = 0u, want;
    if (!parse_dec(next_token(c), &n) || n > MAX_FLOATS) return 0;
    if (mode == 2 && !parse_u32(next_token(c), &mean_u)) return 0;
    g_x = g_xb + (MAX_FLOATS - n);
    if (!parse_floats(c, g_x, n) || !parse_u32(next_token(c), &want)) return 0;
    float r = (mode == 0) ? ampk_sum_f32(g_x, n)
            : (mode == 1) ? ampk_sum_sq_f32(g_x, n)
                          : ampk_sum_sq_diff_f32(g_x, ampk_bits_f32(mean_u), n);
    const char *tag = (mode == 0) ? "SF32" : (mode == 1) ? "SSQ" : "SSQD";
    if (ampk_f32_bits(r) != want) report(tag, idx, ampk_f32_bits(r), want);
    return 1;
}

/* ARSC n a b o_0..o_{n-1} ot_0..ot_{n-1} want_0..want_{n-1}: online-softmax rescale O = O*a + ot*b. */
static int run_attn_rescale(cursor *c, long idx) {
    size_t n;
    uint32_t au, bu;
    if (!parse_dec(next_token(c), &n) || n > MAX_FLOATS) return 0;
    if (!parse_u32(next_token(c), &au) || !parse_u32(next_token(c), &bu)) return 0;
    g_x = g_xb + (MAX_FLOATS - n);
    g_y = g_yb + (MAX_FLOATS - n);
    if (!parse_floats(c, g_x, n) || !parse_floats(c, g_y, n)) return 0;
    ampk_attn_rescale_f32(g_x, g_y, ampk_bits_f32(au), ampk_bits_f32(bu), (uint32_t)n);
    for (size_t i = 0; i < n; i++) {
        uint32_t want;
        if (!parse_u32(next_token(c), &want)) return 0;
        if (ampk_f32_bits(g_x[i]) != want) {
            report("ARSC", idx, ampk_f32_bits(g_x[i]), want);
            for (size_t j = i + 1u; j < n; j++) {
                if (!parse_u32(next_token(c), &want)) return 0;
            }
            break;
        }
    }
    return 1;
}

/* Fill and verify 16 trailing guard floats (64 bytes) past an output float buffer. */
static void guard_f_fill(float *p, size_t n) {
    for (size_t i = 0; i < 16u; i++) p[n + i] = ampk_bits_f32(0xA5A5A5A5u);
}

static void guard_f_check(const float *p, size_t n, const char *tag, long idx) {
    for (size_t i = 0; i < 16u; i++) {
        if (ampk_f32_bits(p[n + i]) != 0xA5A5A5A5u) {
            report(tag, idx, (uint32_t)i, 0xA5A5A5A5u);
            break;
        }
    }
}

/* ROPE mode hd x_0..x_{hd-1} cos_0..cos_{half-1} sin_0..sin_{half-1} want_0..want_{hd-1}:
 * checks both out-of-place (dst != src) and in-place aliasing (dst == src) bit-exact with guard canaries. */
static int run_rope(cursor *c, long idx) {
    size_t mode, hd;
    if (!parse_dec(next_token(c), &mode) || (mode != 1u && mode != 2u)) return 0;
    if (!parse_dec(next_token(c), &hd) || (hd & 1u) != 0u || hd == 0u || hd > 512u) return 0;
    size_t half = hd / 2u;
    g_x = g_xb + (MAX_FLOATS - hd);
    if (!parse_floats(c, g_x, hd) || !parse_floats(c, g_aux0, half) || !parse_floats(c, g_aux1, half)) return 0;
    guard_f_fill(g_out_f, hd);
    ampk_rope_head_f32(g_x, g_out_f, g_aux0, g_aux1, (uint32_t)hd, (uint32_t)mode);
    guard_f_check(g_out_f, hd, "ROPE wrote past output", idx);
    /* Also check in-place aliasing dst == src in g_out_f + 1040 with trailing guard canaries. */
    float *inpl = g_out_f + 1040u;
    AMPK_MEMCPY(inpl, g_x, hd * sizeof(float));
    guard_f_fill(inpl, hd);
    ampk_rope_head_f32(inpl, inpl, g_aux0, g_aux1, (uint32_t)hd, (uint32_t)mode);
    guard_f_check(inpl, hd, "ROPE_INPL wrote past output", idx);
    int failed = 0;
    for (size_t i = 0; i < hd; i++) {
        uint32_t want;
        if (!parse_u32(next_token(c), &want)) return 0;
        if (!failed && ampk_f32_bits(g_out_f[i]) != want) {
            report("ROPE", idx, ampk_f32_bits(g_out_f[i]), want);
            failed = 1;
        }
        if (!failed && ampk_f32_bits(inpl[i]) != want) {
            report("ROPE_INPL", idx, ampk_f32_bits(inpl[i]), want);
            failed = 1;
        }
    }
    return 1;
}

/* SILU n has_up gate_0..gate_{n-1} [up_0..up_{n-1}] want_status [want_0..want_{n-1}]:
 * checks out-of-place & in-place ampk_silu_swiglu_row_f32 with guard canaries, plus 4-wide exp/SiLU. */
static int run_silu(cursor *c, long idx) {
    size_t n, has_up;
    uint32_t want_status;
    if (!parse_dec(next_token(c), &n) || n > 1024u) return 0;
    if (!parse_dec(next_token(c), &has_up) || has_up > 1u) return 0;
    g_x = g_xb + (MAX_FLOATS - n);
    g_y = g_yb + (MAX_FLOATS - n);
    if (!parse_floats(c, g_x, n)) return 0;
    if (has_up && !parse_floats(c, g_y, n)) return 0;
    if (!parse_u32(next_token(c), &want_status)) return 0;
    guard_f_fill(g_out_f, n);
    int rc = ampk_silu_swiglu_row_f32(g_x, has_up ? g_y : NULL, g_out_f, (uint32_t)n);
    guard_f_check(g_out_f, n, "SILU wrote past output", idx);
    if ((uint32_t)rc != want_status) report("SILU status", idx, (uint32_t)rc, want_status);
    /* Also verify in-place dst == gate (and dst == up when SwiGLU) with guard canaries. */
    float *inpl = g_out_f + 1040u;
    if (n > 0u) AMPK_MEMCPY(inpl, g_x, n * sizeof(float));
    guard_f_fill(inpl, n);
    int rc_in = ampk_silu_swiglu_row_f32(inpl, has_up ? g_y : NULL, inpl, (uint32_t)n);
    guard_f_check(inpl, n, "SILU_INPL wrote past output", idx);
    if ((uint32_t)rc_in != want_status) report("SILU_INPL status", idx, (uint32_t)rc_in, want_status);
    if (want_status == AMPK_OK) {
        int failed = 0;
        for (size_t i = 0; i < n; i++) {
            uint32_t want;
            if (!parse_u32(next_token(c), &want)) return 0;
            if (!failed && ampk_f32_bits(g_out_f[i]) != want) {
                report(has_up ? "SWIGLU" : "SILU", idx, ampk_f32_bits(g_out_f[i]), want);
                failed = 1;
            }
            if (!failed && ampk_f32_bits(inpl[i]) != want) {
                report(has_up ? "SWIGLU_INPL" : "SILU_INPL", idx, ampk_f32_bits(inpl[i]), want);
                failed = 1;
            }
        }
        if (has_up && !failed && n > 0u) {
            AMPK_MEMCPY(inpl, g_y, n * sizeof(float));
            guard_f_fill(inpl, n);
            int rc_up = ampk_silu_swiglu_row_f32(g_x, inpl, inpl, (uint32_t)n);
            guard_f_check(inpl, n, "SWIGLU_INPL_UP wrote past output", idx);
            if (rc_up != AMPK_OK) report("SWIGLU_INPL_UP status", idx, (uint32_t)rc_up, AMPK_OK);
            for (size_t i = 0; i < n && !failed; i++) {
                if (ampk_f32_bits(inpl[i]) != ampk_f32_bits(g_out_f[i])) {
                    report("SWIGLU_INPL_UP", idx, ampk_f32_bits(inpl[i]), ampk_f32_bits(g_out_f[i]));
                    failed = 1;
                }
            }
        }
#if defined(__aarch64__) || defined(__wasm_simd128__)
        /* Directly verify total 4-wide ampk_exp_f32x4 and ampk_silu_f32x4 against scalar on every 4-lane chunk. */
        if (!has_up && !failed) {
            for (size_t j = 0; j + 4u <= n; j += 4u) {
                float ev[4], sv[4];
#if defined(__aarch64__)
                vst1q_f32(ev, ampk_exp_f32x4(vld1q_f32(g_x + j)));
                vst1q_f32(sv, ampk_silu_f32x4(vld1q_f32(g_x + j)));
#else
                wasm_v128_store(ev, ampk_exp_f32x4(wasm_v128_load(g_x + j)));
                wasm_v128_store(sv, ampk_silu_f32x4(wasm_v128_load(g_x + j)));
#endif
                for (size_t k = 0; k < 4u; k++) {
                    uint32_t we = ampk_f32_bits(ampk_exp_f32(g_x[j + k]));
                    if (ampk_f32_bits(ev[k]) != we) {
                        report("EXP4", idx, ampk_f32_bits(ev[k]), we);
                        failed = 1;
                        break;
                    }
                    uint32_t ws = ampk_f32_bits(ampk_silu_f32(g_x[j + k]));
                    if (ampk_f32_bits(sv[k]) != ws) {
                        report("SILU4", idx, ampk_f32_bits(sv[k]), ws);
                        failed = 1;
                        break;
                    }
                }
                if (failed) break;
            }
        }
#endif
    } else {
        const char *dash = next_token(c);
        if (dash == 0 || !hx_streq(dash, "-")) return 0;
    }
    return 1;
}

/* F2H4 n off x_0..x_{n-1} want_status payload: checks ampk_store_f16_row at alignment offset 0..3. */
static int run_f2h4(cursor *c, long idx) {
    size_t n, off;
    uint32_t want_status;
    if (!parse_dec(next_token(c), &n) || n > MAX_FLOATS) return 0;
    if (!parse_dec(next_token(c), &off) || off > 3u) return 0;
    size_t nbytes = 2u * n;
    if (nbytes + off + GUARD_BYTES > sizeof g_got) return 0;
    g_x = g_xb + (MAX_FLOATS - n);
    if (!parse_floats(c, g_x, n) || !parse_u32(next_token(c), &want_status)) return 0;
    const char *payload = next_token(c);
    if (payload == 0) return 0;
    if (want_status == AMPK_OK) {
        if (n == 0u) {
            if (!hx_streq(payload, "-")) return 0;
        } else if (!parse_bytes(payload, g_want, nbytes)) {
            return 0;
        }
    } else if (!hx_streq(payload, "-")) {
        return 0;
    }
    uint8_t *dst = g_got + off;
    for (size_t i = 0; i < GUARD_BYTES; i++) dst[nbytes + i] = GUARD_FILL;
    int rc = ampk_store_f16_row(g_x, dst, (uint32_t)n);
    for (size_t i = 0; i < GUARD_BYTES; i++) {
        if (dst[nbytes + i] != GUARD_FILL) {
            report("F2H4 wrote past output", idx, (uint32_t)i, GUARD_FILL);
            break;
        }
    }
    if ((uint32_t)rc != want_status) {
        report("F2H4 status", idx, (uint32_t)rc, want_status);
    } else if (rc == AMPK_OK && nbytes > 0u) {
        size_t i = first_difference(dst, g_want, nbytes);
        if (i < nbytes) report("F2H4 byte", idx, dst[i], g_want[i]);
    }
    return 1;
}

/* MAX a b r, MIN a b r and RELU a r: the comparison helpers' exact bits, signed zeros included. */
static int run_cmp(cursor *c, const char *kind, long idx) {
    uint32_t a, b = 0, want;
    int unary = hx_streq(kind, "RELU");
    if (!parse_u32(next_token(c), &a) || (!unary && !parse_u32(next_token(c), &b)) ||
        !parse_u32(next_token(c), &want)) {
        return 0;
    }
    float x = ampk_bits_f32(a), y = ampk_bits_f32(b), r;
    if (unary) {
        r = ampk_relu(x);
    } else if (hx_streq(kind, "MAX")) {
        r = ampk_fmax(x, y);
    } else {
        r = ampk_fmin(x, y);
    }
    if (ampk_f32_bits(r) != want) report(kind, idx, ampk_f32_bits(r), want);
    return 1;
}

static int run_record(cursor *c, const ampk_tier *tier, const char *kind, long idx) {
    uint32_t a, b;
    if (hx_streq(kind, "H2F")) {
        if (!parse_u32(next_token(c), &a) || !parse_u32(next_token(c), &b) || a > 0xFFFFu) return 0;
        uint32_t got = ampk_f32_bits(ampk_f16_to_f32((uint16_t)a));
        if (got != b) report("H2F", idx, got, b);
        return 1;
    }
    if (hx_streq(kind, "F2H")) {
        if (!parse_u32(next_token(c), &a) || !parse_u32(next_token(c), &b) || b > 0xFFFFu) return 0;
        uint32_t got = ampk_f32_to_f16(ampk_bits_f32(a));
        if (got != b) report("F2H", idx, got, b);
        return 1;
    }
    if (hx_streq(kind, "QA8")) return run_qa8(c, tier, idx);
    if (hx_streq(kind, "QA256")) return run_qa256(c, tier, idx);
    if (hx_streq(kind, "DQ8")) return run_dot_q(c, tier, idx, 0);
    if (hx_streq(kind, "DQ4")) return run_dot_q(c, tier, idx, 1);
    if (hx_streq(kind, "DQ4K")) return run_dot_k(c, tier, idx, 0);
    if (hx_streq(kind, "DQ6K")) return run_dot_k(c, tier, idx, 1);
    if (hx_streq(kind, "DL18")) return run_dot_l1(c, tier, idx, 0);
    if (hx_streq(kind, "DL14")) return run_dot_l1(c, tier, idx, 1);
    if (hx_streq(kind, "DL28")) return run_dot_l2(c, tier, idx, 0);
    if (hx_streq(kind, "DL24")) return run_dot_l2(c, tier, idx, 1);
    if (hx_streq(kind, "DF32")) return run_dot_f32(c, tier, idx);
    if (hx_streq(kind, "DF16")) return run_dot_f16(c, idx);
    if (hx_streq(kind, "SF32")) return run_sum_f32(c, idx, 0);
    if (hx_streq(kind, "SSQ")) return run_sum_f32(c, idx, 1);
    if (hx_streq(kind, "SSQD")) return run_sum_f32(c, idx, 2);
    if (hx_streq(kind, "ARSC")) return run_attn_rescale(c, idx);
    if (hx_streq(kind, "ROPE")) return run_rope(c, idx);
    if (hx_streq(kind, "SILU")) return run_silu(c, idx);
    if (hx_streq(kind, "F2H4")) return run_f2h4(c, idx);
    if (hx_streq(kind, "MAX") || hx_streq(kind, "MIN") || hx_streq(kind, "RELU")) return run_cmp(c, kind, idx);
    return 0;
}

/* The record loop, run inside the FP-environment bracket (ampk_fenv_call). */
typedef struct {
    cursor *c;
    const ampk_tier *tier;
    long n;
    int malformed;
} run_ctx;

static int run_records(void *ctx) {
    run_ctx *rc = ctx;
    if (rc->tier->quant_a8_32(g_x, 33, g_got) != AMPK_ERR_ARG) report("QA8 k = 33 status", 0, 0, AMPK_ERR_ARG);
    if (rc->tier->quant_a8_256(g_x, 257, g_got) != AMPK_ERR_ARG) report("QA256 k = 257 status", 0, 0, AMPK_ERR_ARG);
    const char *kind;
    while ((kind = next_token(rc->c)) != 0) {
        rc->n++;
        if (!run_record(rc->c, rc->tier, kind, rc->n)) {
            rc->malformed = 1;
            break;
        }
    }
    return 0;
}

/* Run a whole vector file: "COUNT n" first, then exactly n records. Returns 0, 1 (mismatch) or 2. */
int harness_run(char *buf, size_t len, const char *tier_name, int hostile) {
    const ampk_tier *tier = ampk_find_tier(tier_name);
    n_fail = 0;
#if defined(__wasm__)
    (void)use_guarded_inputs();
#else
    if (!use_guarded_inputs()) {
        hx_puts(2, "[FAIL] guard pages for the vector inputs could not be set up\n");
        return 2;
    }
#endif
    g_x = g_xb;
    if (tier == 0) {
        hx_puts(2, "[FAIL] unknown or unavailable tier\n");
        return 2;
    }
    for (size_t i = 0; i < len; i++) {
        if (buf[i] == '\0') {
            hx_puts(2, "[FAIL] vector file holds a NUL byte\n");
            return 2;
        }
    }
    cursor c = {buf, 0, len};
    size_t want_count;
    const char *head = next_token(&c);
    if (head == 0 || !hx_streq(head, "COUNT") || !parse_dec(next_token(&c), &want_count) || want_count == 0) {
        hx_puts(2, "[FAIL] vector file lacks a COUNT header\n");
        return 2;
    }
    uint64_t c0 = 0, s0 = 0, c1 = 0, s1 = 0;
#if !defined(HX_NO_FENV)
    if (hostile) hx_fenv_set(HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS);
#endif
    ampk_fenv_read(&c0, &s0);
    run_ctx rc = {&c, tier, 0, 0};
    ampk_fenv_call(run_records, &rc);
    long n = rc.n;
    int malformed = rc.malformed;
    ampk_fenv_read(&c1, &s1);
#if !defined(HX_NO_FENV)
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
#endif
    if (c1 != c0) report("caller control register after the bracket", 0, (uint32_t)c1, (uint32_t)c0);
    if (s1 != s0) report("caller status register after the bracket", 0, (uint32_t)s1, (uint32_t)s0);
    if (malformed) {
        hx_puts(2, "[FAIL] malformed vector record ");
        hx_put_dec(2, (uint64_t)n);
        hx_puts(2, "\n");
        return 2;
    }
    if ((size_t)n != want_count) {
        hx_puts(2, "[FAIL] record count ");
        hx_put_dec(2, (uint64_t)n);
        hx_puts(2, " differs from the COUNT header\n");
        return 2;
    }
    if (n_fail != 0) {
        hx_puts(2, "[FAIL] ");
        hx_put_dec(2, (uint64_t)n_fail);
        hx_puts(2, " kernel records mismatched\n");
        return 1;
    }
    hx_puts(1, "[PASS] ");
    hx_put_dec(1, (uint64_t)n);
    hx_puts(1, " kernel records bit-exact (tier ");
    hx_puts(1, tier->name);
    hx_puts(1, hostile ? ", hostile caller environment restored)\n" : ")\n");
    return 0;
}

/* Entry: VECTOR_FILE [TIER], the tier defaulting to "scalar". */
int hx_main(int argc, char **argv) {
    int hostile = argc == 4 && hx_streq(argv[3], "--hostile");
    if (argc < 2 || argc > 4 || (argc == 4 && !hostile)) {
        hx_puts(2, "usage: kernels_harness VECTOR_FILE [TIER [--hostile]]\n");
        return 2;
    }
    char *buf;
    long len = hx_read_file(argv[1], &buf);
    if (len < 0) {
        hx_puts(2, "[FAIL] cannot read the vector file\n");
        return 2;
    }
    return harness_run(buf, (size_t)len, argc >= 3 ? argv[2] : "scalar", hostile);
}
