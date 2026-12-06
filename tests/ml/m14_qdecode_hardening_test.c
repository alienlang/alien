/* tests/ml/m14_qdecode_hardening_test.c -- white-box regressions for ext/ml/rt_qdecode.h.
 *
 * Built by tests/ml/m14_qdecode_hardening_test.aln with
 *   cc -std=c11 -O1 -g -march=native -Iext/ml -fsanitize=address,undefined,float-cast-overflow
 *      -fno-sanitize-recover=all tests/ml/m14_qdecode_hardening_test.c -o T -pthread -ldl -lm
 * so any undefined behavior aborts, and run with FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO trapping:
 *   1. scale-zero: activation quantization of blocks whose fp16 scale rounds to zero (amax down to
 *      subnormals, where 127 / amax overflows) stores q = 0, d = 0, corr = 0 on every compiled tier, and a
 *      block just above the boundary quantizes normally and identically;
 *   2. reference / fp16-inf: the QD_QUANTIZE reference quantizer never overflows 1 / d (zero quants under a
 *      zero scale), and both quantizers reject a scale that would be an fp16 infinity;
 *   3. nonfinite: quiet / signaling NaN and Inf rows are rejected without raising FE_INVALID;
 *   4. rne: rt_qd_rne saturates instead of shifting or negating out of range;
 *   5. extent: QD_PACK_W / QD_PACK_S / QD_QUANTIZE / QGEMM / QGATHER with extents near INT64_MAX fail
 *      cleanly and publish nothing.
 * Prints M14_QD_HARDEN_C_OK on success. */
#define main m14_qd_hardening_daemon_main
#include "alien_ml_rt.c"
#undef main
#include <fenv.h>

static int failures;
static char code[64], message[256];

#define CHECK(expr) do { if (!(expr)) { \
    fprintf(stderr, "FAIL line %d: %s (%s: %s)\n", __LINE__, #expr, code, message); ++failures; \
} } while (0)

/* The float with IEEE bits u (no arithmetic, so a signaling NaN stays quiet). */
static float fbits(uint32_t u) {
    float f;
    memcpy(&f, &u, 4);
    return f;
}

/* Fills the tiers this build compiled, scalar first; returns their count. */
static int compiled_tiers(RtQdTier *out) {
    int n = 0;
    out[n++] = RT_QD_TIER_SCALAR;
    if (RT_QD_HAVE_AVX2) out[n++] = RT_QD_TIER_AVX2;
    if (RT_QD_HAVE_VNNI512) out[n++] = RT_QD_TIER_VNNI512;
    return n;
}

/* Five activation blocks: tiny normals (127 / amax overflows), subnormals only, the exact fp16 tie that
 * rounds the scale to zero, the first amax with a nonzero scale, and ordinary values. */
static void fill_scale_edges(float *x) {
    for (int j = 0; j < 160; ++j) x[j] = 0.0f;
    x[0] = 1e-37f; x[1] = -2e-38f; x[5] = FLT_MIN; x[7] = fbits(0x00000001u);
    x[32] = fbits(0x00400000u); x[40] = -fbits(0x00000003u);
    x[64] = ldexpf(127.0f, -25); x[65] = -1e-6f;
    x[96] = ldexpf(128.0f, -25); x[97] = -ldexpf(64.0f, -25); x[127] = ldexpf(1.0f, -25);
    for (int j = 128; j < 160; ++j) x[j] = (float)(j - 144) * 0.37f;
}

/* Finding HIGH-1: activation quantization at the edge scales, identical on every tier. */
static void scale_zero_cases(void) {
    float x[160];
    RtQdTier ts[3];
    int nt = compiled_tiers(ts);
    int8_t q0[160];
    float d0[5];
    int32_t c0[5];
    fill_scale_edges(x);
    for (int t = 0; t < nt; ++t) {
        int8_t q[160];
        float d[5];
        int32_t c[5];
        memset(q, 0x55, sizeof(q));
        CHECK(rt_qd_quant_row(x, 5, 128, q, d, c, ts[t]));
        for (int b = 0; b < 3; ++b) {
            CHECK(d[b] == 0.0f && c[b] == 0);
            for (int j = 0; j < 32; ++j) CHECK(q[32 * b + j] == 0);
        }
        CHECK(d[3] == ldexpf(1.0f, -24) && q[96] == 127 && q[97] == -64 && q[127] == 1);
        CHECK(d[4] > 0.0f);
        if (t == 0) {
            memcpy(q0, q, sizeof(q));
            memcpy(d0, d, sizeof(d));
            memcpy(c0, c, sizeof(c));
        } else {
            CHECK(memcmp(q0, q, sizeof(q)) == 0 && memcmp(d0, d, sizeof(d)) == 0 && memcmp(c0, c, sizeof(c)) == 0);
        }
    }
}

/* Finding MEDIUM-3: quiet / signaling NaN and Inf rows are rejected by both quantizers on every tier
 * without raising FE_INVALID. */
static void nonfinite_cases(void) {
    RtQdTier ts[3];
    int nt = compiled_tiers(ts);
    const uint32_t bad[] = {0x7FC00000u, 0x7FA00000u, 0xFFC00001u, 0xFF800001u, 0x7F800000u, 0xFF800000u};
    const int pos[] = {0, 17, 31, 47};
    int8_t q[64];
    float d[2];
    int32_t c[2];
    uint8_t raw[68];
    for (int i = 0; i < 6; ++i)
        for (int p = 0; p < 4; ++p) {
            float y[64];
            for (int j = 0; j < 64; ++j) y[j] = (float)(j % 7) - 3.0f;
            y[pos[p]] = fbits(bad[i]);
            for (int t = 0; t < nt; ++t) CHECK(!rt_qd_quant_row(y, 2, 128, q, d, c, ts[t]));
            CHECK(!rt_qd_quantize_row_ref(RT_QD_Q8_0, y, 2, raw));
            CHECK(!rt_qd_quantize_row_ref(RT_QD_Q4_0, y, 2, raw));
        }
}

/* Finding HIGH-1: a scale that would be an fp16 infinity is rejected by both quantizers. */
static void fp16_inf_cases(void) {
    RtQdTier ts[3];
    int nt = compiled_tiers(ts);
    float x[32];
    int8_t q[32];
    float d[1];
    int32_t c[1];
    uint8_t raw[34];
    for (int j = 0; j < 32; ++j) x[j] = 1e7f * (float)(j % 3);
    for (int t = 0; t < nt; ++t) CHECK(!rt_qd_quant_row(x, 1, 128, q, d, c, ts[t])); /* fp16(2e7 / 127) = inf */
    for (int j = 0; j < 32; ++j) x[j] = 1e7f;
    CHECK(!rt_qd_quantize_row_ref(RT_QD_Q8_0, x, 1, raw)); /* fp16(1e7 / 127) = inf */
    for (int j = 0; j < 32; ++j) x[j] = -6e5f;
    CHECK(!rt_qd_quantize_row_ref(RT_QD_Q4_0, x, 1, raw)); /* fp16(6e5 / 8) = inf */
}

/* Finding HIGH-1: the GGUF reference quantizer at tiny inputs, where ggml's 1 / d can overflow. */
static void reference_cases(void) {
    float x[32];
    uint8_t raw[34];
    memset(x, 0, sizeof(x));
    x[0] = 1e-37f; x[3] = -5e-38f; /* d = amax / 127 < 1 / FLT_MAX: 1 / d would overflow */
    CHECK(rt_qd_quantize_row_ref(RT_QD_Q8_0, x, 1, raw));
    for (int j = 0; j < 34; ++j) CHECK(raw[j] == 0);
    memset(x, 0, sizeof(x));
    x[2] = fbits(0x00000005u); /* subnormal: d = x / -8 underflows to a negative subnormal */
    CHECK(rt_qd_quantize_row_ref(RT_QD_Q4_0, x, 1, raw));
    CHECK((raw[0] | (raw[1] << 8) | 0x8000) == 0x8000);
    for (int j = 2; j < 18; ++j) CHECK(raw[j] == 0);
    memset(x, 0, sizeof(x));
    x[9] = 1e-37f; /* Q4 d = -1.25e-38: 1 / d stays finite, ordinary nibbles under a zero scale */
    CHECK(rt_qd_quantize_row_ref(RT_QD_Q4_0, x, 1, raw));
    CHECK((raw[0] | (raw[1] << 8) | 0x8000) == 0x8000 && raw[2 + 9] == 0x80 && raw[2] == 0x88);
}

/* Finding HIGH-1: round-half-even saturates out of range, ties go to even. */
static void rne_cases(void) {
    CHECK(rt_qd_rne(1e30f) == INT32_MAX && rt_qd_rne(-1e30f) == INT32_MIN);
    CHECK(rt_qd_rne(INFINITY) == INT32_MAX && rt_qd_rne(-INFINITY) == INT32_MIN);
    CHECK(rt_qd_rne(fbits(0x7FC00000u)) == INT32_MAX && rt_qd_rne(fbits(0xFFA00000u)) == INT32_MIN);
    CHECK(rt_qd_rne(2147483520.0f) == 2147483520 && rt_qd_rne(-2147483520.0f) == -2147483520);
    CHECK(rt_qd_rne(2.5f) == 2 && rt_qd_rne(3.5f) == 4 && rt_qd_rne(-2.5f) == -2 && rt_qd_rne(0.49999997f) == 0);
}

/* Allocates an n-element slot of dt, exiting on failure. */
static uint64_t allocate(RtState *st, RtDtype dt, int64_t n) {
    uint64_t h = 0;
    if (rt_alloc_slot(st, dt, n, &h, message, sizeof(message)) < 0) {
        fprintf(stderr, "alloc: %s\n", message);
        exit(2);
    }
    return h;
}

/* Finding HIGH-2: extents near INT64_MAX are rejected without signed overflow and publish nothing. */
static void extent_cases(RtState *st) {
    CHECK(rt_qd_alloc_panels(INT64_MAX) == 576460752303423488LL);
    CHECK(rt_qd_alloc_panels(0) == 0 && rt_qd_alloc_panels(1) == 2 && rt_qd_alloc_panels(17) == 2 &&
          rt_qd_alloc_panels(33) == 4);
    uint64_t hraw = allocate(st, DT_U8, 64), hsrc = allocate(st, DT_F32, 64), hidx = allocate(st, DT_I32, 1);
    const RtSlot *raw = rt_lookup_handle(st, hraw), *src = rt_lookup_handle(st, hsrc), *idx = rt_lookup_handle(st, hidx);
    int64_t before = st->active_handles;
    uint64_t out = 0;
    const int64_t big_k = INT64_MAX & ~(int64_t)31;
    CHECK(!rt_qd_op_pack(st, true, "ggml_q8_0", raw, INT64_MAX, 32, 0, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_pack(st, false, "ggml_q4_0", raw, INT64_MAX, 32, 0, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_pack(st, true, "ggml_q8_0", raw, 1, big_k, 0, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_quantize(st, "ggml_q8_0", src, 1, big_k, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_quantize(st, "ggml_q4_0", src, INT64_MAX, 32, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_qgemm(st, "ggml_q8_0", src, raw, raw, 2, INT64_MAX, 32, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_qgemm(st, "ggml_q4_0", src, raw, raw, 2, 16, big_k, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_gather(st, "ggml_q8_0", raw, raw, idx, INT64_MAX, 32, &out, code, message, sizeof(message)));
    CHECK(st->active_handles == before);
    rt_free_slot_idx(st, rt_handle_slot(hraw));
    rt_free_slot_idx(st, rt_handle_slot(hsrc));
    rt_free_slot_idx(st, rt_handle_slot(hidx));
}

/* Runs every case group (or only the one named in argv[1]: scale-zero, reference, fp16-inf, nonfinite, rne,
 * extent) with FP traps armed; prints the pass marker and exits 0 on success. */
int main(int argc, char **argv) {
    const char *only = argc > 1 ? argv[1] : "";
    RtState *st = calloc(1, sizeof(*st));
    if (!st) return 2;
    st->dir_fd = -1;
    st->lock_fd = -1;
    st->handle_seed = 0x1234u & RT_HANDLE_GEN_MASK;
    feenableexcept(FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO);
    if (!*only || strcmp(only, "scale-zero") == 0) scale_zero_cases();
    if (!*only || strcmp(only, "reference") == 0) reference_cases();
    if (!*only || strcmp(only, "fp16-inf") == 0) fp16_inf_cases();
    if (!*only || strcmp(only, "nonfinite") == 0) nonfinite_cases();
    if (!*only || strcmp(only, "rne") == 0) rne_cases();
    if (!*only || strcmp(only, "extent") == 0) extent_cases(st);
    fedisableexcept(FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO);
    CHECK(st->active_handles == 0);
    rt_qd_scratch_free(st);
    rt_pool_destroy(&st->pool);
    free(st);
    if (failures) {
        fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    printf("M14_QD_HARDEN_C_OK\n");
    return 0;
}
