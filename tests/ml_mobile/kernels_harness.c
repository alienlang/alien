/* Bit-exact kernel harness for tests/ml_mobile/test_kernels_bitexact.aln. It reads the vector file
 * that the Alien reference (lib/ml_mobile/ref_numerics.aln) writes, runs each case through the
 * compiled tier, and fails on the first mismatching bits. Usage: kernels_harness VECTOR_FILE. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ampk_fenv.h"
#include "ampk_kernels.h"

typedef struct {
    char *buf;
    size_t pos;
    size_t len;
} cursor;

static const char *next_token(cursor *c) {
    while (c->pos < c->len && (c->buf[c->pos] == ' ' || c->buf[c->pos] == '\n' || c->buf[c->pos] == '\r')) {
        c->pos++;
    }
    if (c->pos >= c->len) return NULL;
    const char *t = c->buf + c->pos;
    while (c->pos < c->len && c->buf[c->pos] != ' ' && c->buf[c->pos] != '\n' && c->buf[c->pos] != '\r') {
        c->pos++;
    }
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
    if (t == NULL || *t == '\0') return 0;
    for (const char *p = t; *p; p++) {
        int d = hex_digit(*p);
        if (d < 0 || (v >> 28) != 0) return 0;
        v = (v << 4) | (uint32_t)d;
    }
    *out = v;
    return 1;
}

static int parse_size(const char *t, size_t *out) {
    size_t v = 0;
    if (t == NULL || *t == '\0') return 0;
    for (const char *p = t; *p; p++) {
        if (*p < '0' || *p > '9' || v > 100000000u) return 0;
        v = v * 10u + (size_t)(*p - '0');
    }
    *out = v;
    return 1;
}

/* Decode a hex string of exactly n bytes into out. */
static int parse_bytes(const char *t, uint8_t *out, size_t n) {
    if (t == NULL || strlen(t) != 2u * n) return 0;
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

static long n_cases = 0;
static long n_fail = 0;

static void report(const char *kind, long line, uint32_t got, uint32_t want) {
    n_fail++;
    if (n_fail <= 10) {
        fprintf(stderr, "[FAIL] %s case %ld: got %08x want %08x\n", kind, line, (unsigned)got, (unsigned)want);
    }
}

static int run_qa8(cursor *c, long idx) {
    size_t k;
    uint32_t want_status;
    if (!parse_size(next_token(c), &k) || k == 0 || k % 32 != 0 || k > 1u << 20) return 0;
    float *x = malloc(k * sizeof(float));
    uint8_t *got = malloc((k / 32) * AMPK_A8_32_BYTES);
    uint8_t *want = malloc((k / 32) * AMPK_A8_32_BYTES);
    int ok = x != NULL && got != NULL && want != NULL && parse_floats(c, x, k) &&
             parse_u32(next_token(c), &want_status);
    const char *blocks = ok ? next_token(c) : NULL;
    if (ok) {
        int rc = ampk_quant_a8_32_scalar(x, k, got);
        if ((uint32_t)rc != want_status) {
            report("QA8 status", idx, (uint32_t)rc, want_status);
        } else if (rc == AMPK_OK) {
            ok = parse_bytes(blocks, want, (k / 32) * AMPK_A8_32_BYTES);
            if (ok && memcmp(got, want, (k / 32) * AMPK_A8_32_BYTES) != 0) report("QA8 blocks", idx, 1, 0);
        }
    }
    free(x);
    free(got);
    free(want);
    return ok;
}

static int run_dot_q(cursor *c, long idx, int q4) {
    size_t nb;
    uint32_t want;
    size_t wbytes = q4 ? AMPK_Q4_0_BYTES : AMPK_Q8_0_BYTES;
    if (!parse_size(next_token(c), &nb) || nb == 0 || nb > 1u << 15) return 0;
    uint8_t *w = malloc(nb * wbytes);
    uint8_t *a = malloc(nb * AMPK_A8_32_BYTES);
    int ok = w != NULL && a != NULL && parse_bytes(next_token(c), w, nb * wbytes) &&
             parse_bytes(next_token(c), a, nb * AMPK_A8_32_BYTES) && parse_u32(next_token(c), &want);
    if (ok) {
        float r = q4 ? ampk_dot_q4_0_a8_32_scalar(w, a, nb) : ampk_dot_q8_0_a8_32_scalar(w, a, nb);
        if (ampk_f32_bits(r) != want) report(q4 ? "DQ4" : "DQ8", idx, ampk_f32_bits(r), want);
    }
    free(w);
    free(a);
    return ok;
}

static int run_dot_f32(cursor *c, long idx) {
    size_t n;
    uint32_t want;
    if (!parse_size(next_token(c), &n) || n == 0 || n > 1u << 20) return 0;
    float *x = malloc(n * sizeof(float));
    float *y = malloc(n * sizeof(float));
    int ok = x != NULL && y != NULL && parse_floats(c, x, n) && parse_floats(c, y, n) &&
             parse_u32(next_token(c), &want);
    if (ok) {
        float r = ampk_dot_f32_scalar(x, y, n);
        if (ampk_f32_bits(r) != want) report("DF32", idx, ampk_f32_bits(r), want);
    }
    free(x);
    free(y);
    return ok;
}

static int run_case(cursor *c, const char *kind, long idx) {
    uint32_t a, b;
    if (strcmp(kind, "H2F") == 0) {
        if (!parse_u32(next_token(c), &a) || !parse_u32(next_token(c), &b) || a > 0xFFFFu) return 0;
        uint32_t got = ampk_f32_bits(ampk_f16_to_f32((uint16_t)a));
        if (got != b) report("H2F", idx, got, b);
        return 1;
    }
    if (strcmp(kind, "F2H") == 0) {
        if (!parse_u32(next_token(c), &a) || !parse_u32(next_token(c), &b)) return 0;
        uint32_t got = ampk_f32_to_f16(ampk_bits_f32(a));
        if (got != b) report("F2H", idx, got, b);
        return 1;
    }
    if (strcmp(kind, "QA8") == 0) return run_qa8(c, idx);
    if (strcmp(kind, "DQ8") == 0) return run_dot_q(c, idx, 0);
    if (strcmp(kind, "DQ4") == 0) return run_dot_q(c, idx, 1);
    if (strcmp(kind, "DF32") == 0) return run_dot_f32(c, idx);
    return 0;
}

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "usage: kernels_harness VECTOR_FILE\n");
        return 2;
    }
    FILE *f = fopen(argv[1], "rb");
    if (f == NULL) {
        fprintf(stderr, "[FAIL] cannot open %s\n", argv[1]);
        return 2;
    }
    if (fseek(f, 0, SEEK_END) != 0) return 2;
    long sz = ftell(f);
    if (sz < 0 || fseek(f, 0, SEEK_SET) != 0) return 2;
    cursor c = {malloc((size_t)sz + 1), 0, (size_t)sz};
    if (c.buf == NULL || fread(c.buf, 1, (size_t)sz, f) != (size_t)sz) return 2;
    fclose(f);
    c.buf[sz] = '\0';
    ampk_fenv_saved env;
    ampk_fenv_enter(&env);
    const char *kind;
    while ((kind = next_token(&c)) != NULL) {
        n_cases++;
        if (!run_case(&c, kind, n_cases)) {
            ampk_fenv_leave(&env);
            fprintf(stderr, "[FAIL] malformed vector record %ld (%s)\n", n_cases, kind);
            return 2;
        }
    }
    ampk_fenv_leave(&env);
    free(c.buf);
    if (n_fail != 0) {
        fprintf(stderr, "[FAIL] %ld of %ld kernel cases mismatched\n", n_fail, n_cases);
        return 1;
    }
    printf("[PASS] %ld kernel cases bit-exact\n", n_cases);
    return 0;
}
