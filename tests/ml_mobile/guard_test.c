/* Guard-page test (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3 and 10.2): every kernel input, and
 * every quantized/matmul output, ends right where an inaccessible page begins, so any vector tail
 * over-read or over-write faults immediately. Every result must also match the scalar tier.
 * Usage: guard_test [TIER | --canary] */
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
        if (x == 0 || y == 0) { fail("allocation", n); return; }
        for (size_t i = 0; i < n; i++) { x[i] = val(i, n); y[i] = val(i, n + 1); }
        if (ampk_f32_bits(t->dot_f32(x, y, n)) != ampk_f32_bits(ampk_tier_scalar.dot_f32(x, y, n))) fail("dot_f32", n);
    }
}

/* A8_32 + Q8_0/Q4_0 L0, L1, L2 (m=1,2,3,5,8) at trailing guard pages. */
static void check_blocks(const ampk_tier *t) {
    static uint8_t ref[3 * AMPK_A8_32_BYTES];
    for (size_t nb = 1; nb <= 3; nb++) {
        size_t k = 32 * nb;
        float *x = hx_guarded(4 * k);
        uint8_t *out = hx_guarded(AMPK_A8_32_BYTES * nb);
        uint8_t *w8 = hx_guarded(AMPK_Q8_0_BYTES * nb), *w4 = hx_guarded(AMPK_Q4_0_BYTES * nb);
        uint8_t *l2q8 = hx_guarded(nb * 256u), *l2q4 = hx_guarded(nb * 128u), *l2s = hx_guarded(nb * 16u);
        if (x == 0 || out == 0 || w8 == 0 || w4 == 0 || l2q8 == 0 || l2q4 == 0 || l2s == 0) {
            fail("allocation", nb); return;
        }
        for (size_t i = 0; i < k; i++) x[i] = val(i, nb);
        for (size_t i = 0; i < AMPK_Q8_0_BYTES * nb; i++) w8[i] = (uint8_t)(i * 29 + 3);
        for (size_t i = 0; i < AMPK_Q4_0_BYTES * nb; i++) w4[i] = (uint8_t)(i * 53 + 5);
        for (size_t b = 0; b < nb; b++) {
            w8[b * AMPK_Q8_0_BYTES] = 0x00; w8[b * AMPK_Q8_0_BYTES + 1] = 0x3C;
            w4[b * AMPK_Q4_0_BYTES] = 0x00; w4[b * AMPK_Q4_0_BYTES + 1] = 0x38;
        }
        for (size_t i = 0; i < nb * 256u; i++) l2q8[i] = (uint8_t)(i * 19 + 7);
        for (size_t i = 0; i < nb * 128u; i++) l2q4[i] = (uint8_t)(i * 31 + 11);
        for (size_t i = 0; i < nb * 8u; i++) { l2s[2 * i] = 0x00; l2s[2 * i + 1] = 0x38; }
        int rc = t->quant_a8_32(x, k, out), rr = ampk_tier_scalar.quant_a8_32(x, k, ref);
        if (rc != rr) fail("quant status", nb);
        for (size_t i = 0; i < AMPK_A8_32_BYTES * nb; i++) if (out[i] != ref[i]) { fail("quant bytes", nb); break; }
        if (ampk_f32_bits(t->dot_q8_0(w8, out, nb)) != ampk_f32_bits(ampk_tier_scalar.dot_q8_0(w8, ref, nb))) fail("dot_q8_0", nb);
        if (ampk_f32_bits(t->dot_q4_0(w4, out, nb)) != ampk_f32_bits(ampk_tier_scalar.dot_q4_0(w4, ref, nb))) fail("dot_q4_0", nb);
        static const size_t ms[5] = {1, 2, 3, 5, 8};
        for (size_t mi = 0; mi < 5; mi++) {
            size_t m = ms[mi];
            const uint8_t *ap[8];
            for (size_t j = 0; j < m; j++) ap[j] = out;
            float *go8 = hx_guarded(4u * 8u * m), *go4 = hx_guarded(4u * 8u * m);
            float ro8[64], ro4[64];
            if (go8 == 0 || go4 == 0) { fail("l2 alloc", m); return; }
            t->dot_q8_0_l2(l2q8, l2s, ap, m, nb, go8);
            ampk_tier_scalar.dot_q8_0_l2(l2q8, l2s, ap, m, nb, ro8);
            t->dot_q4_0_l2(l2q4, l2s, ap, m, nb, go4);
            ampk_tier_scalar.dot_q4_0_l2(l2q4, l2s, ap, m, nb, ro4);
            for (size_t j = 0; j < 8u * m; j++) {
                if (ampk_f32_bits(go8[j]) != ampk_f32_bits(ro8[j])) { fail("dot_q8_0_l2", m); break; }
                if (ampk_f32_bits(go4[j]) != ampk_f32_bits(ro4[j])) { fail("dot_q4_0_l2", m); break; }
            }
        }
    }
}

/* A8_256 + Q4_K/Q6_K L0 and L3 at trailing guard pages. */
static void check_kquants(const ampk_tier *t) {
    static uint8_t ref[2 * AMPK_A8_256_BYTES];
    for (size_t nb = 1; nb <= 2; nb++) {
        size_t k = 256u * nb;
        float *x = hx_guarded(4u * k);
        uint8_t *out = hx_guarded(AMPK_A8_256_BYTES * nb);
        uint8_t *w4k = hx_guarded(AMPK_Q4_K_BYTES * nb);
        uint8_t *w4kq = hx_guarded(AMPK_Q4_K_Q_BYTES * nb), *w4kh = hx_guarded(AMPK_Q4_K_HDR_BYTES * nb);
        uint8_t *w6k = hx_guarded(AMPK_Q6_K_BYTES * nb);
        uint8_t *w6kq = hx_guarded(AMPK_Q6_K_Q_BYTES * nb), *w6kh = hx_guarded(AMPK_Q6_K_HDR_BYTES * nb);
        if (!x || !out || !w4k || !w4kq || !w4kh || !w6k || !w6kq || !w6kh) { fail("kq alloc", nb); return; }
        for (size_t i = 0; i < k; i++) x[i] = val(i, nb + 5);
        for (size_t b = 0; b < nb; b++) {
            uint8_t *p4 = w4k + b * AMPK_Q4_K_BYTES;
            p4[0] = 0x00; p4[1] = 0x38; p4[2] = 0x00; p4[3] = 0x34;
            for (size_t i = 4; i < AMPK_Q4_K_BYTES; i++) p4[i] = (uint8_t)(i * 41 + b * 17);
            AMPK_MEMCPY(w4kh + b * AMPK_Q4_K_HDR_BYTES, p4, AMPK_Q4_K_HDR_BYTES);
            AMPK_MEMCPY(w4kq + b * AMPK_Q4_K_Q_BYTES, p4 + AMPK_Q4_K_HDR_BYTES, AMPK_Q4_K_Q_BYTES);
            uint8_t *p6 = w6k + b * AMPK_Q6_K_BYTES;
            for (size_t i = 0; i < 208; i++) p6[i] = (uint8_t)(i * 23 + b * 13);
            p6[208] = 0x00; p6[209] = 0x38;
            AMPK_MEMCPY(w6kq + b * AMPK_Q6_K_Q_BYTES, p6, AMPK_Q6_K_Q_BYTES);
            AMPK_MEMCPY(w6kh + b * AMPK_Q6_K_HDR_BYTES, p6 + AMPK_Q6_K_Q_BYTES, AMPK_Q6_K_HDR_BYTES);
        }
        int rc = t->quant_a8_256(x, k, out), rr = ampk_tier_scalar.quant_a8_256(x, k, ref);
        if (rc != rr) fail("quant256 status", nb);
        for (size_t i = 0; i < AMPK_A8_256_BYTES * nb; i++) if (out[i] != ref[i]) { fail("quant256 bytes", nb); break; }
        if (ampk_f32_bits(t->dot_q4_k(w4k, out, nb)) != ampk_f32_bits(ampk_tier_scalar.dot_q4_k(w4k, ref, nb))) fail("dot_q4_k", nb);
        if (ampk_f32_bits(t->dot_q4_k_l3(w4kq, w4kh, out, nb)) != ampk_f32_bits(ampk_tier_scalar.dot_q4_k(w4k, ref, nb))) fail("dot_q4_k_l3", nb);
        if (ampk_f32_bits(t->dot_q6_k(w6k, out, nb)) != ampk_f32_bits(ampk_tier_scalar.dot_q6_k(w6k, ref, nb))) fail("dot_q6_k", nb);
        if (ampk_f32_bits(t->dot_q6_k_l3(w6kq, w6kh, out, nb)) != ampk_f32_bits(ampk_tier_scalar.dot_q6_k(w6k, ref, nb))) fail("dot_q6_k_l3", nb);
    }
}

/* Zero-length calls with pointers right at a PROT_NONE guard page must touch zero bytes and return +0 / OK. */
static void check_zero_len(const ampk_tier *t) {
    void *guard = hx_guarded(0);
    if (guard == 0) { fail("allocation", 0); return; }
    const uint8_t *ap[2] = {(const uint8_t *)guard, (const uint8_t *)guard};
    float out16[16];
    if (t->quant_a8_32((const float *)guard, 0, (uint8_t *)guard) != AMPK_OK) fail("quant k=0", 0);
    if (t->quant_a8_256((const float *)guard, 0, (uint8_t *)guard) != AMPK_OK) fail("quant256 k=0", 0);
    if (ampk_f32_bits(t->dot_q8_0((const uint8_t *)guard, (const uint8_t *)guard, 0)) != 0u) fail("dot_q8_0 nb=0", 0);
    if (ampk_f32_bits(t->dot_q4_0((const uint8_t *)guard, (const uint8_t *)guard, 0)) != 0u) fail("dot_q4_0 nb=0", 0);
    if (ampk_f32_bits(t->dot_q4_k((const uint8_t *)guard, (const uint8_t *)guard, 0)) != 0u) fail("dot_q4_k nb=0", 0);
    if (ampk_f32_bits(t->dot_q4_k_l3((const uint8_t *)guard, (const uint8_t *)guard, (const uint8_t *)guard, 0)) != 0u) fail("dot_q4_k_l3 nb=0", 0);
    if (ampk_f32_bits(t->dot_q6_k((const uint8_t *)guard, (const uint8_t *)guard, 0)) != 0u) fail("dot_q6_k nb=0", 0);
    if (ampk_f32_bits(t->dot_q6_k_l3((const uint8_t *)guard, (const uint8_t *)guard, (const uint8_t *)guard, 0)) != 0u) fail("dot_q6_k_l3 nb=0", 0);
    t->dot_q8_0_l2((const uint8_t *)guard, (const uint8_t *)guard, ap, 0, 2, (float *)guard);
    t->dot_q4_0_l2((const uint8_t *)guard, (const uint8_t *)guard, ap, 0, 2, (float *)guard);
    t->dot_q8_0_l2((const uint8_t *)guard, (const uint8_t *)guard, ap, 2, 0, out16);
    t->dot_q4_0_l2((const uint8_t *)guard, (const uint8_t *)guard, ap, 2, 0, out16);
    for (int i = 0; i < 16; i++) if (ampk_f32_bits(out16[i]) != 0u) fail("l2 nb=0", (size_t)i);
    if (ampk_f32_bits(t->dot_f32((const float *)guard, (const float *)guard, 0)) != 0u) fail("dot_f32 n=0", 0);
    if (hx_guarded(~(size_t)0) != 0) fail("wrap", 0);
    if (hx_guarded_lead(~(size_t)0) != 0) fail("wrap_lead", 0);
}

int hx_main(int argc, char **argv) {
    if (argc > 1 && argv[1][0] == '-') {
        volatile float *x = hx_guarded(4);
        if (x == 0) { hx_puts(2, "[FAIL] guard canary: no guard page could be set up\n"); return 3; }
        x[0] = 1.0f;
        hx_puts(1, "guard canary armed\n");
        float past = x[1];
        hx_puts(1, past == 0.0f ? "guard canary read zero\n" : "guard canary read a value\n");
        return 0;
    }
    const ampk_tier *t = ampk_find_tier(argc > 1 ? argv[1] : "scalar");
    if (t == 0) { hx_puts(2, "[FAIL] guard: unknown or unavailable tier\n"); return 2; }
    check_zero_len(t);
    check_dots(t);
    check_blocks(t);
    check_kquants(t);
    if (g_bad != 0) return 1;
    hx_puts(1, "[PASS] guard: every input and output at a guard page, no fault, every result equal to scalar (tier ");
    hx_puts(1, t->name);
    hx_puts(1, ")\n");
    return 0;
}
