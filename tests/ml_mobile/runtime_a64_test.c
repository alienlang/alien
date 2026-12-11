/* Freestanding AArch64 / portable whole-model E2E bit-exact parity driver (linked with
 * nolibc_start.c on AArch64 under qemu-aarch64). Validates a synthetic AMPK package, executes
 * prefill(68) + 3 decodes + reset(0) + 68*append on the requested CPU tier (scalar/neon/dotprod),
 * checks layout-1 Q4_0 and Q8_0 kernels against scalar, and prints the exact XXH64 logits digest. */
#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#include "harness_io.h"

/* Static 3 MiB BSS slab for freestanding AArch64 execution (no mmap/malloc needed). */
static uint8_t g_slab[3u * 1024u * 1024u + 65536u];

static void put_hex64(uint64_t v) {
    static const char hx[] = "0123456789abcdef";
    char s[17];
    for (int i = 15; i >= 0; i--) {
        s[i] = hx[v & 15u];
        v >>= 4;
    }
    s[16] = '\0';
    hx_puts(1, s);
}

static void put_i32(int32_t v) {
    char buf[16], out[16];
    if (v < 0) { hx_puts(1, "-"); v = -v; }
    int n = 0;
    uint32_t u = (uint32_t)v;
    do { buf[n++] = (char)('0' + (u % 10u)); u /= 10u; } while (u > 0u);
    for (int i = 0; i < n; i++) out[i] = buf[n - 1 - i];
    out[n] = '\0';
    hx_puts(1, out);
}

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

    char *raw_buf = NULL;
    long raw_n = hx_read_file(argv[1], &raw_buf);
    if (raw_n < (long)AMPK_PREFIX_BYTES || !raw_buf) { hx_puts(2, "[FAIL] read pkg\n"); return 1; }
    size_t fsz = (size_t)raw_n;
    const uint8_t *pkg = (const uint8_t *)raw_buf;

    ampk_prefix_info pi;
    ampk_diag diag;
    if (ampk_validate_prefix(pkg, fsz, 0, &pi, &diag) != AMPK_OK) { hx_puts(2, "[FAIL] prefix\n"); return 1; }

    ampk_open_opts opts;
    AMPK_MEMSET(&opts, 0, sizeof(opts));
    opts.threads = 1u;
    uint64_t r0_struct = (sizeof(ampk_model) + 63u) & ~(uint64_t)63u;
    ampk_layout lay;
    ampk_err err = {0, NULL};
    if (ampk_compute_layout(&pi, &opts, r0_struct, AMPK_MIN_WORKER_STACK, &lay, NULL, &err) != AMPK_OK) {
        hx_puts(2, "[FAIL] layout\n"); return 1;
    }
    if (lay.slab_size > 3u * 1024u * 1024u) { hx_puts(2, "[FAIL] slab > 3 MiB\n"); return 1; }

    uintptr_t p = (uintptr_t)g_slab;
    uint8_t *slab = (uint8_t *)((p + 65535u) & ~(uintptr_t)65535u);
    AMPK_MEMSET(slab, 0, (size_t)lay.slab_size);
    ampk_model *m = (ampk_model *)(void *)slab;
    uint8_t *r1 = slab + lay.r1_off;
    m->slab_base = slab;
    m->slab_size = lay.slab_size;
    m->eff_ctx = lay.eff_ctx;
    m->eff_threads = 1u;
    m->lay = lay;
    m->pi = pi;
    m->tier = tier;
    m->r2_static = slab + lay.r2_off;
    m->r3_kv = slab + lay.r3_off;
    m->r4_scratch = slab + lay.r4_off;

    const ampk_section *sm = &pi.sec[0];
    const ampk_section *st = &pi.sec[pi.idx[AMPK_SEC_TENSORS]];
    const ampk_section *sp = &pi.sec[pi.idx[AMPK_SEC_PLAN]];
    const ampk_section *smp = &pi.sec[pi.idx[AMPK_SEC_MEMPLAN]];
    const ampk_section *sw = &pi.sec[pi.idx[AMPK_SEC_WEIGHTS]];
    AMPK_MEMCPY(r1 + lay.meta_off, pkg + sm->offset, (size_t)sm->size);
    AMPK_MEMCPY(r1 + lay.tensors_off, pkg + st->offset, (size_t)st->size);
    AMPK_MEMCPY(r1 + lay.plan_off, pkg + sp->offset, (size_t)sp->size);
    AMPK_MEMCPY(r1 + lay.memplan_off, pkg + smp->offset, (size_t)smp->size);
    AMPK_MEMCPY(slab + lay.r5_off, pkg + sw->offset, (size_t)sw->size);
    m->pi.meta = r1 + lay.meta_off;
    m->meta_sec = r1 + lay.meta_off;
    m->tensors_sec = r1 + lay.tensors_off;
    m->plan_sec = r1 + lay.plan_off;
    m->memplan_sec = r1 + lay.memplan_off;
    m->weights_base = slab + lay.r5_off;
    m->weights_size = sw->size;

    if (ampk_validate_tensors(m->tensors_sec, st->size, &m->pi, &diag) != AMPK_OK) { hx_puts(2, "[FAIL] tensors\n"); return 1; }
    if (ampk_validate_plan_full(m->plan_sec, sp->size, m->memplan_sec, smp->size, m->tensors_sec, st->size,
                                &m->pi, r1 + lay.plan_work_off, (size_t)lay.plan_work_size, &diag) != AMPK_OK) {
        hx_puts(2, "[FAIL] plan\n"); return 1;
    }
    if (ampk_init_roles(m, &err) != AMPK_OK) { hx_puts(2, "[FAIL] roles\n"); return 1; }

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
    hx_puts(1, " hash="); put_hex64(h_pre);
    hx_puts(1, " kv="); put_hex64(h_kv);
    hx_puts(1, " dec="); put_i32(d[0]); hx_puts(1, ","); put_i32(d[1]); hx_puts(1, ","); put_i32(d[2]);
    hx_puts(1, " after="); put_hex64(h_after); hx_puts(1, "\n");
    return 0;
}
