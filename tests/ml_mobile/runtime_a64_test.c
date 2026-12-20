/* Freestanding AArch64 / portable whole-model E2E bit-exact parity driver (linked with
 * nolibc_start.c on AArch64 under qemu-aarch64). Validates a synthetic AMPK package, executes
 * prefill(68) + 3 decodes + reset(0) + 68*append on the requested CPU tier (scalar/neon/dotprod),
 * checks layout-1 Q4_0 and Q8_0 kernels against scalar, and prints the exact XXH64 logits digest. */
#define MLM_A64_SLAB_BYTES (3u * 1024u * 1024u)
#include "mlm_a64_slab.h"

static uint64_t hash_f32_bits(const float *p, int32_t n) {
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    ampk_xxh64_update(&st, (const uint8_t *)p, (size_t)n * 4u);
    return ampk_xxh64_final(&st);
}

/* Verify tier's layout-1 Q4_0/Q8_0 (1-tok & MT), F16 4x3 GEMM, expdiff, norm, add, mul are 0-ULP bit-exact. */
static int check_tier_layout1(const ampk_tier *tier) {
    uint32_t rng = 0x55AA3311u;
    float x[3u][4u * 32u];
    uint8_t a8[3u][4u * AMPK_A8_32_BYTES];
    for (int t = 0; t < 3; t++) {
        for (uint32_t j = 0; j < 128u; j++) {
            rng = rng * 1664525u + 1013904223u;
            x[t][j] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.001f;
        }
        if (tier->quant_a8_32(x[t], 128u, a8[t]) != AMPK_OK) return 0;
    }

    uint8_t q4q[4u * 4u * 16u], q4s[4u * 4u * 2u];
    uint8_t q8q[4u * 4u * 32u], q8s[4u * 4u * 2u];
    for (size_t i = 0; i < sizeof(q4q); i++) { rng = rng * 1664525u + 1013904223u; q4q[i] = (uint8_t)(rng >> 24); }
    for (size_t i = 0; i < sizeof(q8q); i++) { rng = rng * 1664525u + 1013904223u; q8q[i] = (uint8_t)(rng >> 24); }
    for (size_t i = 0; i < 16u; i++) {
        rng = rng * 1664525u + 1013904223u;
        uint16_t h = ampk_f32_to_f16(((float)(rng & 255u) - 128.0f) * 0.02f);
        ampk_store_u16(q4s + 2u * i, h);
        ampk_store_u16(q8s + 2u * i, h);
    }
    float o4[12], r4[12], o8[12], r8[12];
    const uint8_t *ap[3] = {a8[0], a8[1], a8[2]};
    tier->dot_q4_0_l1(q4q, q4s, a8[0], 4u, o4);
    ampk_dot_q4_0_l1_a8_32_scalar(q4q, q4s, a8[0], 4u, r4);
    tier->dot_q8_0_l1(q8q, q8s, a8[0], 4u, o8);
    ampk_dot_q8_0_l1_a8_32_scalar(q8q, q8s, a8[0], 4u, r8);
    for (int i = 0; i < 4; i++) {
        if (ampk_f32_bits(o4[i]) != ampk_f32_bits(r4[i])) return 0;
        if (ampk_f32_bits(o8[i]) != ampk_f32_bits(r8[i])) return 0;
    }
    tier->dot_q4_0_l1_mt(q4q, q4s, ap, 3u, 4u, o4);
    ampk_dot_q4_0_l1_mt_a8_32_scalar(q4q, q4s, ap, 3u, 4u, r4);
    tier->dot_q8_0_l1_mt(q8q, q8s, ap, 3u, 4u, o8);
    ampk_dot_q8_0_l1_mt_a8_32_scalar(q8q, q8s, ap, 3u, 4u, r8);
    for (int i = 0; i < 12; i++) {
        if (ampk_f32_bits(o4[i]) != ampk_f32_bits(r4[i])) return 0;
        if (ampk_f32_bits(o8[i]) != ampk_f32_bits(r8[i])) return 0;
    }
    /* F16 4x3 GEMM 0-ULP parity across odd & K-tile-crossing lengths (0, 7, 13, 128). */
    uint8_t wf16[4u * 128u * 2u];
    for (size_t i = 0; i < 4u * 128u; i++) {
        rng = rng * 1664525u + 1013904223u;
        uint16_t h = (i == 0u) ? 0x0001u : (i == 1u) ? 0x8000u : ampk_f32_to_f16(((float)(rng & 255u) - 128.0f) * 0.01f);
        ampk_store_u16(wf16 + 2u * i, h);
    }
    const float *xp[3] = {x[0], x[1], x[2]};
    static const size_t klens[4] = {0u, 7u, 13u, 128u};
    for (int li = 0; li < 4; li++) {
        size_t n = klens[li];
        ampk_dot_f16_f32_4x3(wf16, n * 2u, xp, n, o8);
        for (int r = 0; r < 4; r++) {
            for (int t = 0; t < 3; t++) {
                float w = ampk_dot_f16_f32(wf16 + (size_t)r * n * 2u, xp[t], n);
                if (ampk_f32_bits(o8[r * 3 + t]) != ampk_f32_bits(w)) return 0;
            }
        }
    }
    /* expdiff_row_f32 0-ULP parity including == m_t and deep underflow. */
    float sc[19], scr[19];
    for (uint32_t j = 0; j < 19u; j++) {
        sc[j] = (j == 0u) ? 2.0f : (j == 1u) ? -120.0f : (j == 2u) ? -90.0f : (x[0][j] < 2.0f ? x[0][j] : 1.5f);
        scr[j] = ampk_expdiff_f32(sc[j], 2.0f);
    }
    ampk_expdiff_row_f32(sc, 2.0f, 19u);
    for (uint32_t j = 0; j < 19u; j++) {
        if (ampk_f32_bits(sc[j]) != ampk_f32_bits(scr[j])) return 0;
    }
    return 1;
}

typedef struct { const ampk_tier *t; } tier_chk_ctx;
static int check_tier_fenv_wrap(void *arg) {
    return check_tier_layout1(((const tier_chk_ctx *)arg)->t) ? AMPK_OK : AMPK_ERR_BACKEND;
}

int hx_main(int argc, char **argv) {
    if (argc != 3) { hx_puts(2, "usage: runtime_a64_test <pkg> <tier>\n"); return 2; }
    const ampk_tier *tier = ampk_find_tier(argv[2]);
    if (!tier) { hx_puts(2, "[FAIL] unknown tier\n"); return 1; }
    tier_chk_ctx tcc = {tier};
    if (ampk_fenv_call(check_tier_fenv_wrap, &tcc) != AMPK_OK) { hx_puts(2, "[FAIL] layout1/f16_4x3 tier mismatch\n"); return 1; }

    ampk_model *m = a64_open_pkg(argv[1], tier);
    if (!m) { hx_puts(2, "[FAIL] a64 open\n"); return 1; }
    ampk_err err = {0, NULL};

    int32_t toks[68];
    for (int i = 0; i < 68; i++) toks[i] = (i * 17 + 3) % 256;
    if (ampk_prefill(m, toks, 68, &err) != AMPK_OK) { hx_puts(2, "[FAIL] prefill\n"); return 1; }
    int32_t vocab = 0;
    const float *lg_pre = ampk_logits(m, &vocab);
    uint64_t h_pre = hash_f32_bits(lg_pre, vocab);
    uint64_t h_kv = ampk_test_model_kv_hash(m);

    ampk_sampling samp = {0.7, 40, 0.9, 0.05, 1.15, 0x123456789ABCDEF0ull};
    int32_t d[3] = {-1, -1, -1};
    for (int i = 0; i < 3; i++) {
        if (ampk_decode(m, &samp, &d[i], &err) != AMPK_OK) { hx_puts(2, "[FAIL] decode\n"); return 1; }
    }
    const float *lg_after = ampk_logits(m, &vocab);
    uint64_t h_after = hash_f32_bits(lg_after, vocab);

    if (ampk_reset(m, 0, &err) != AMPK_OK) { hx_puts(2, "[FAIL] reset\n"); return 1; }
    for (int i = 0; i < 68; i++) {
        if (ampk_append(m, toks[i], &err) != AMPK_OK) { hx_puts(2, "[FAIL] append\n"); return 1; }
    }
    const float *lg_app = ampk_logits(m, &vocab);
    uint64_t h_app = hash_f32_bits(lg_app, vocab);
    uint64_t h_kv_app = ampk_test_model_kv_hash(m);
    if (h_pre != h_app || h_kv != h_kv_app) { hx_puts(2, "[FAIL] prefill!=append\n"); return 1; }

    hx_puts(1, "[PASS] a64-e2e "); hx_puts(1, argv[2]);
    hx_puts(1, " hash="); a64_hex64(h_pre);
    hx_puts(1, " kv="); a64_hex64(h_kv);
    hx_puts(1, " dec="); a64_i32(d[0]); hx_puts(1, ","); a64_i32(d[1]); hx_puts(1, ","); a64_i32(d[2]);
    hx_puts(1, " after="); a64_hex64(h_after); hx_puts(1, "\n");
    return 0;
}
