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

/* Upper bounds of one record, so every buffer is static (no allocator in freestanding builds). */
#define MAX_FLOATS (1u << 16)
#define MAX_BLOCKS (MAX_FLOATS / 32u)

static float g_x_static[MAX_FLOATS];
static float g_y_static[MAX_FLOATS];
static uint8_t g_w_static[MAX_BLOCKS * AMPK_Q8_0_BYTES];
static uint8_t g_a_static[MAX_BLOCKS * AMPK_A8_32_BYTES];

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

static int streq(const char *a, const char *b) {
    while (*a && *a == *b) {
        a++;
        b++;
    }
    return *a == *b;
}

static size_t slen(const char *s) {
    size_t n = 0;
    while (s[n]) n++;
    return n;
}

static int hex_digit(char ch) {
    if (ch >= '0' && ch <= '9') return ch - '0';
    if (ch >= 'a' && ch <= 'f') return ch - 'a' + 10;
    if (ch >= 'A' && ch <= 'F') return ch - 'A' + 10;
    return -1;
}

static int parse_u32(const char *t, uint32_t *out) {
    uint32_t v = 0;
    if (t == 0 || *t == '\0' || slen(t) > 8) return 0;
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
    if (t == 0 || *t == '\0' || slen(t) > 9) return 0;
    for (const char *p = t; *p; p++) {
        if (*p < '0' || *p > '9') return 0;
        v = v * 10u + (size_t)(*p - '0');
    }
    *out = v;
    return 1;
}

/* Decode a hex string of exactly n bytes into out. */
static int parse_bytes(const char *t, uint8_t *out, size_t n) {
    if (t == 0 || slen(t) != 2u * n) return 0;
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
    } else if (!streq(payload, "-")) {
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

/* MAX a b r, MIN a b r and RELU a r: the comparison helpers' exact bits, signed zeros included. */
static int run_cmp(cursor *c, const char *kind, long idx) {
    uint32_t a, b = 0, want;
    int unary = streq(kind, "RELU");
    if (!parse_u32(next_token(c), &a) || (!unary && !parse_u32(next_token(c), &b)) ||
        !parse_u32(next_token(c), &want)) {
        return 0;
    }
    float x = ampk_bits_f32(a), y = ampk_bits_f32(b), r;
    if (unary) {
        r = ampk_relu(x);
    } else if (streq(kind, "MAX")) {
        r = ampk_fmax(x, y);
    } else {
        r = ampk_fmin(x, y);
    }
    if (ampk_f32_bits(r) != want) report(kind, idx, ampk_f32_bits(r), want);
    return 1;
}

static int run_record(cursor *c, const ampk_tier *tier, const char *kind, long idx) {
    uint32_t a, b;
    if (streq(kind, "H2F")) {
        if (!parse_u32(next_token(c), &a) || !parse_u32(next_token(c), &b) || a > 0xFFFFu) return 0;
        uint32_t got = ampk_f32_bits(ampk_f16_to_f32((uint16_t)a));
        if (got != b) report("H2F", idx, got, b);
        return 1;
    }
    if (streq(kind, "F2H")) {
        if (!parse_u32(next_token(c), &a) || !parse_u32(next_token(c), &b) || b > 0xFFFFu) return 0;
        uint32_t got = ampk_f32_to_f16(ampk_bits_f32(a));
        if (got != b) report("F2H", idx, got, b);
        return 1;
    }
    if (streq(kind, "QA8")) return run_qa8(c, tier, idx);
    if (streq(kind, "DQ8")) return run_dot_q(c, tier, idx, 0);
    if (streq(kind, "DQ4")) return run_dot_q(c, tier, idx, 1);
    if (streq(kind, "DF32")) return run_dot_f32(c, tier, idx);
    if (streq(kind, "MAX") || streq(kind, "MIN") || streq(kind, "RELU")) return run_cmp(c, kind, idx);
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
    if (head == 0 || !streq(head, "COUNT") || !parse_dec(next_token(&c), &want_count) || want_count == 0) {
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
    int hostile = argc == 4 && streq(argv[3], "--hostile");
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
