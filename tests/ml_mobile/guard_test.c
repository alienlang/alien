/* Guard-page test (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3 and 10.2): every kernel input, and the quantized
 * output, ends exactly where an inaccessible page begins, so a vector tail that reads or writes past its data
 * faults even where sanitizers cannot see it (an over-read inside a larger buffer). Every result must also
 * match the scalar tier. With --canary it reads one float past a guarded buffer on purpose and must die, which
 * proves the guard pages work on this platform. Usage: guard_test [TIER | --canary] */
#include "harness_io.h"

#include "ampk_kernels.h"

static int g_bad;

static void fail(const char *what, size_t n) {
    g_bad++;
    hx_puts(2, "[FAIL] guard ");
    hx_puts(2, what);
    hx_puts(2, " n=");
    hx_put_dec(2, n);
    hx_puts(2, "\n");
}

static float val(size_t i, size_t salt) {
    return (float)((int)((i * 37 + salt * 11) % 29) - 14) * 0.25f;
}

/* f32 dots of every length 1..40, both inputs at a guard page. */
static void check_dots(const ampk_tier *t) {
    for (size_t n = 1; n <= 40; n++) {
        float *x = hx_guarded(4 * n), *y = hx_guarded(4 * n);
        if (x == 0 || y == 0) {
            fail("allocation", n);
            return;
        }
        for (size_t i = 0; i < n; i++) {
            x[i] = val(i, n);
            y[i] = val(i, n + 1);
        }
        if (ampk_f32_bits(t->dot_f32(x, y, n)) != ampk_f32_bits(ampk_tier_scalar.dot_f32(x, y, n))) fail("dot_f32", n);
    }
}

/* Quantization of 1..3 blocks, input and output at guard pages; then the block dots over those blocks. */
static void check_blocks(const ampk_tier *t) {
    static uint8_t ref[3 * AMPK_A8_32_BYTES];
    for (size_t nb = 1; nb <= 3; nb++) {
        size_t k = 32 * nb;
        float *x = hx_guarded(4 * k);
        uint8_t *out = hx_guarded(AMPK_A8_32_BYTES * nb);
        uint8_t *w8 = hx_guarded(AMPK_Q8_0_BYTES * nb), *w4 = hx_guarded(AMPK_Q4_0_BYTES * nb);
        if (x == 0 || out == 0 || w8 == 0 || w4 == 0) {
            fail("allocation", nb);
            return;
        }
        for (size_t i = 0; i < k; i++) x[i] = val(i, nb);
        for (size_t i = 0; i < AMPK_Q8_0_BYTES * nb; i++) w8[i] = (uint8_t)(i * 29 + 3);
        for (size_t i = 0; i < AMPK_Q4_0_BYTES * nb; i++) w4[i] = (uint8_t)(i * 53 + 5);
        for (size_t b = 0; b < nb; b++) {
            w8[b * AMPK_Q8_0_BYTES] = 0x00;
            w8[b * AMPK_Q8_0_BYTES + 1] = 0x3C;
            w4[b * AMPK_Q4_0_BYTES] = 0x00;
            w4[b * AMPK_Q4_0_BYTES + 1] = 0x38;
        }
        int rc = t->quant_a8_32(x, k, out), rr = ampk_tier_scalar.quant_a8_32(x, k, ref);
        if (rc != rr) fail("quant status", nb);
        for (size_t i = 0; i < AMPK_A8_32_BYTES * nb; i++) {
            if (out[i] != ref[i]) {
                fail("quant bytes", nb);
                break;
            }
        }
        if (ampk_f32_bits(t->dot_q8_0(w8, out, nb)) != ampk_f32_bits(ampk_tier_scalar.dot_q8_0(w8, ref, nb))) fail("dot_q8_0", nb);
        if (ampk_f32_bits(t->dot_q4_0(w4, out, nb)) != ampk_f32_bits(ampk_tier_scalar.dot_q4_0(w4, ref, nb))) fail("dot_q4_0", nb);
    }
}

/* Zero-length calls with pointers right at a PROT_NONE guard page must touch zero bytes and return +0 / OK. */
static void check_zero_len(const ampk_tier *t) {
    void *guard = hx_guarded(0);
    if (guard == 0) {
        fail("allocation", 0);
        return;
    }
    if (t->quant_a8_32((const float *)guard, 0, (uint8_t *)guard) != AMPK_OK) fail("quant k=0", 0);
    if (ampk_f32_bits(t->dot_q8_0((const uint8_t *)guard, (const uint8_t *)guard, 0)) != 0u) fail("dot_q8_0 nb=0", 0);
    if (ampk_f32_bits(t->dot_q4_0((const uint8_t *)guard, (const uint8_t *)guard, 0)) != 0u) fail("dot_q4_0 nb=0", 0);
    if (ampk_f32_bits(t->dot_f32((const float *)guard, (const float *)guard, 0)) != 0u) fail("dot_f32 n=0", 0);
    if (hx_guarded(~(size_t)0) != 0) fail("wrap", 0);
    if (hx_guarded_lead(~(size_t)0) != 0) fail("wrap_lead", 0);
}

int hx_main(int argc, char **argv) {
    if (argc > 1 && argv[1][0] == '-') {
        volatile float *x = hx_guarded(4);
        if (x == 0) {
            hx_puts(2, "[FAIL] guard canary: no guard page could be set up\n");
            return 3;
        }
        x[0] = 1.0f;
        hx_puts(1, "guard canary armed\n");
        float past = x[1]; /* faults: x[1] lies on the guard page */
        hx_puts(1, past == 0.0f ? "guard canary read zero\n" : "guard canary read a value\n");
        return 0;
    }
    const ampk_tier *t = ampk_find_tier(argc > 1 ? argv[1] : "scalar");
    if (t == 0) {
        hx_puts(2, "[FAIL] guard: unknown or unavailable tier\n");
        return 2;
    }
    check_zero_len(t);
    check_dots(t);
    check_blocks(t);
    if (g_bad != 0) return 1;
    hx_puts(1, "[PASS] guard: every input and output at a guard page, no fault, every result equal to scalar (tier ");
    hx_puts(1, t->name);
    hx_puts(1, ")\n");
    return 0;
}
