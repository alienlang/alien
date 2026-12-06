/* tests/ml/fixtures/m13_bp_bug8_driver.c -- BP-Bug8 CPU RecSys kernel probes, built and run by
 * tests/ml/m13_bp_bug8_recsys_test.aln once per compiler and ISA tier (AVX-512 native, scalar, ASan+UBSan).
 *
 *   driver [case ...]      (no case runs all of them)
 *
 * Every case runs in a forked child, so a SIGFPE from an armed FP trap fails only that case. Each prints
 * "[PASS] <case>: ..." or "[FAIL] <case>: ..."; the exit status is 0 iff every case passed, and the last
 * line is M13_BP_BUG8_DRIVER_OK on success.
 *
 *   tbe-trap       TBE_QUANT_FWD INT8 / INT4 over extreme finite rows (scale ~ +-6e38 / qmax) with FE_INVALID |
 *                  FE_OVERFLOW trapping armed: no exception and the double-path value. Before the fix the AVX-512
 *                  D == 32 fast path evaluated its overflow guard as `255.0f * scale` in f32 (FE_OVERFLOW), and the
 *                  other paths sent a negative extreme scale through the overflowing f32 multiply.
 *   tbe-qnan       Quiet-NaN scales (both signs) under the same traps: NaN output and no FE_INVALID.
 *   tbe-neg-scale  An extreme NEGATIVE scale with a large positive bias has a finite exact dequantization, but the
 *                  generic paths only tested `qmax * scale <= FLT_MAX`, so q * scale overflowed to -Inf in f32.
 *   tbe-sweep      Scales straddling +-FLT_MAX / qmax, biases and bag shapes: the D == 32 fast path, the generic
 *                  per-bag kernel and an independent reference agree bit for bit (sum and mean pooling).
 *   hybrid-zero    Hybrid RowWiseAdagrad on a row whose pooled gradient is all zero with a negative stored
 *                  accumulator or a subnormal eps, under FP traps: no exception, weights and accumulator
 *                  bit-identical to the reference. Before the fix sqrtf / lr / denom ran anyway (FE_INVALID /
 *                  FE_OVERFLOW) on a row that updates nothing.
 *   hybrid-active  Active rows with g^2 overflow, accumulator overflow, step underflow, NaN / Inf lanes, F32 and
 *                  BF16 storage and SIMD tails match the pure reference bit for bit.
 */
#define _GNU_SOURCE
#define main rt_daemon_main
#include "alien_ml_rt.c"
#undef main

#include <fenv.h>
#include <sys/wait.h>

int feenableexcept(int);

#define BP8_TRAPS (FE_INVALID | FE_OVERFLOW)

static int bp8_failures;

/* Records one failed expectation of the current case. */
static void bp8_fail(const char *cs, const char *what) {
    printf("[FAIL] %s: %s\n", cs, what);
    bp8_failures++;
}

static uint32_t bp8_bits(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    return u;
}

/* Bitwise equality, with every NaN equal to every NaN (payload selection is unspecified). */
static bool bp8_same(float a, float b) {
    if (isnan(a) || isnan(b)) return isnan(a) && isnan(b);
    return bp8_bits(a) == bp8_bits(b);
}

/* ---------------------------------------------------------------- TBE_QUANT_FWD ------------------------------- */

#define BP8_ROWS 8
#define BP8_MAXD 200

typedef struct {
    uint8_t q[BP8_ROWS * BP8_MAXD];
    float params[2 * BP8_ROWS];
    int64_t idx[16];
    int64_t bags[3];
    int64_t roff[1];
    RtSlot s_idx, s_bags, s_roff;
    float out[2 * BP8_MAXD];
    int64_t D, stride;
    int bits;
} Bp8Tbe;

/* Independent dequantization contract: rows whose largest |q * scale| is not a finite f32 (or whose
 * scale is NaN) dequantize in double with one rounding; all others use the f32 multiply-add. */
static float bp8_ref_deq(unsigned q, float s, float b, int bits) {
    double mp = fabs((bits == 8 ? 255.0 : 15.0) * (double)s);
    if (isnan(mp) || mp > (double)FLT_MAX) return (float)((double)q * (double)s + (double)b);
    return (float)q * s + b;
}

static unsigned bp8_code(const Bp8Tbe *t, int64_t row, int64_t d) {
    const uint8_t *r = t->q + row * t->stride;
    if (t->bits == 8) return r[d];
    return (d & 1) ? (unsigned)(r[d >> 1] >> 4) : (unsigned)(r[d >> 1] & 15u);
}

/* Fills rows with codes covering 0 and qmax, two bags {0..n0-1} and {n0..n0+n1-1}. */
static void bp8_tbe_init(Bp8Tbe *t, int64_t D, int bits, int n0, int n1, uint32_t seed) {
    memset(t, 0, sizeof(*t));
    t->D = D;
    t->bits = bits;
    t->stride = rt_tbe_quant_stride(bits, D);
    unsigned qmax = bits == 8 ? 255u : 15u;
    for (int64_t r = 0; r < BP8_ROWS; ++r) {
        for (int64_t d = 0; d < D; ++d) {
            seed = seed * 1664525u + 1013904223u;
            unsigned q = d == 0 ? qmax : d == 1 ? 0u : (seed >> 24) % (qmax + 1u);
            uint8_t *p = t->q + r * t->stride;
            if (bits == 8) p[d] = (uint8_t)q;
            else if (d & 1) p[d >> 1] = (uint8_t)(p[d >> 1] | (q << 4));
            else p[d >> 1] = (uint8_t)(p[d >> 1] | q);
        }
    }
    for (int k = 0; k < n0 + n1; ++k) t->idx[k] = (k * 3 + 1) % BP8_ROWS;
    t->bags[0] = 0;
    t->bags[1] = n0;
    t->bags[2] = n0 + n1;
    t->s_idx.dtype = DT_I64;
    t->s_idx.host_ptr = t->idx;
    t->s_bags.dtype = DT_I64;
    t->s_bags.host_ptr = t->bags;
    t->s_roff.dtype = DT_I64;
    t->s_roff.host_ptr = t->roff;
}

static RtTbeQuantFwdCtx bp8_ctx(Bp8Tbe *t, int mode) {
    RtTbeQuantFwdCtx c;
    memset(&c, 0, sizeof(c));
    c.q_data = t->q;
    c.q_params = t->params;
    c.row_offs = &t->s_roff;
    c.indices = &t->s_idx;
    c.bag_offs = &t->s_bags;
    c.out = t->out;
    c.B = 2;
    c.T = 1;
    c.D = t->D;
    c.q_stride = t->stride;
    c.bits = t->bits;
    c.mode = mode;
    return c;
}

/* The reference pooled value of out[b, d]: F32 sum in CSR order, then the F32 reciprocal for mean. */
static float bp8_ref_out(const Bp8Tbe *t, int mode, int b, int64_t d) {
    int64_t s0 = t->bags[b], s1 = t->bags[b + 1];
    float acc = 0.0f;
    for (int64_t k = s0; k < s1; ++k) {
        int64_t row = t->idx[k];
        acc += bp8_ref_deq(bp8_code(t, row, d), t->params[2 * row], t->params[2 * row + 1], t->bits);
    }
    if (s1 - s0 == 0) return 0.0f;
    if (mode == 1 && s1 - s0 > 1) acc *= 1.0f / (float)(s1 - s0);
    return acc;
}

/* Runs both dispatch routes: the pool worker (the D == 32 AVX-512 fast path when compiled in) and the
 * generic per-bag kernel. Reports the first mismatching lane of either. */
static void bp8_tbe_check(const char *cs, Bp8Tbe *t, int mode, const char *what) {
    char msg[256];
    for (int route = 0; route < 2; ++route) {
        RtTbeQuantFwdCtx c = bp8_ctx(t, mode);
        memset(t->out, 0x5a, sizeof(t->out));
        if (route == 0) rt_tbe_quant_fwd_worker(&c, 0, 1);
        else {
            for (int b = 0; b < 2; ++b)
                rt_tbe_quant_fwd_one_bag(&c, t->idx, NULL, 0, t->bags[b], t->bags[b + 1], -1, t->out + b * t->D);
        }
        for (int b = 0; b < 2; ++b) {
            for (int64_t d = 0; d < t->D; ++d) {
                float want = bp8_ref_out(t, mode, b, d), got = t->out[b * t->D + d];
                if (!bp8_same(want, got)) {
                    snprintf(msg, sizeof(msg), "%s, %s route, D=%lld bits=%d mode=%d out[%d,%lld] = %a, want %a",
                             what, route ? "per-bag" : "worker", (long long)t->D, t->bits, mode, b,
                             (long long)d, (double)got, (double)want);
                    bp8_fail(cs, msg);
                    return;
                }
            }
        }
    }
}

static const int64_t bp8_dims[] = {32, 17, 160, 200};

/* Sets every row to (scale, bias), optionally alternating the sign of the scale. */
static void bp8_set_rows(Bp8Tbe *t, float scale, float bias) {
    for (int r = 0; r < BP8_ROWS; ++r) {
        t->params[2 * r] = scale;
        t->params[2 * r + 1] = bias;
    }
}

static void case_tbe_trap(void) {
    const char *cs = "tbe-trap";
    feenableexcept(BP8_TRAPS);
    for (size_t i = 0; i < sizeof(bp8_dims) / sizeof(bp8_dims[0]); ++i) {
        for (int bits = 4; bits <= 8; bits += 4) {
            double qmax = bits == 8 ? 255.0 : 15.0;
            Bp8Tbe t;
            bp8_tbe_init(&t, bp8_dims[i], bits, 1, 1, 7u);
            bp8_set_rows(&t, (float)(6.0e38 / qmax), -3.0e38f);
            bp8_tbe_check(cs, &t, 0, "extreme positive scale");
            bp8_set_rows(&t, (float)(-6.0e38 / qmax), 3.0e38f);
            bp8_tbe_check(cs, &t, 0, "extreme negative scale");
        }
    }
}

static void case_tbe_qnan(void) {
    const char *cs = "tbe-qnan";
    feenableexcept(BP8_TRAPS);
    for (size_t i = 0; i < sizeof(bp8_dims) / sizeof(bp8_dims[0]); ++i) {
        for (int bits = 4; bits <= 8; bits += 4) {
            Bp8Tbe t;
            bp8_tbe_init(&t, bp8_dims[i], bits, 1, 2, 5u);
            bp8_set_rows(&t, NAN, 1.0f);
            bp8_tbe_check(cs, &t, 0, "quiet-NaN scale");
            bp8_set_rows(&t, -NAN, -2.0f);
            bp8_tbe_check(cs, &t, 1, "negative quiet-NaN scale, mean");
        }
    }
}

static void case_tbe_neg_scale(void) {
    const char *cs = "tbe-neg-scale";
    for (size_t i = 0; i < sizeof(bp8_dims) / sizeof(bp8_dims[0]); ++i) {
        for (int bits = 4; bits <= 8; bits += 4) {
            double qmax = bits == 8 ? 255.0 : 15.0;
            Bp8Tbe t;
            bp8_tbe_init(&t, bp8_dims[i], bits, 1, 1, 11u);
            bp8_set_rows(&t, (float)(-6.0e38 / qmax), 3.0e38f);
            bp8_tbe_check(cs, &t, 0, "negative scale row is finite");
            for (int64_t d = 0; d < t.D; ++d)
                if (!isfinite(t.out[d])) { bp8_fail(cs, "finite row dequantized to a non-finite value"); return; }
        }
    }
}

static void case_tbe_sweep(void) {
    const char *cs = "tbe-sweep";
    const float biases[] = {0.0f, -3.0e38f, 3.0e38f, 1.5f, -0.0f};
    const int shapes[][2] = {{1, 1}, {3, 2}, {0, 4}};
    for (int bits = 4; bits <= 8; bits += 4) {
        float edge = (float)((double)FLT_MAX / (bits == 8 ? 255.0 : 15.0));
        float scales[8];
        scales[0] = nextafterf(edge, 0.0f);
        scales[1] = edge;
        scales[2] = nextafterf(edge, INFINITY);
        scales[3] = FLT_MAX;
        for (int j = 0; j < 4; ++j) scales[4 + j] = -scales[j];
        for (int si = 0; si < 8; ++si) {
            for (size_t bi = 0; bi < sizeof(biases) / sizeof(biases[0]); ++bi) {
                for (size_t sh = 0; sh < sizeof(shapes) / sizeof(shapes[0]); ++sh) {
                    for (size_t di = 0; di < sizeof(bp8_dims) / sizeof(bp8_dims[0]); ++di) {
                        Bp8Tbe t;
                        bp8_tbe_init(&t, bp8_dims[di], bits, shapes[sh][0], shapes[sh][1], (uint32_t)(si * 31 + bi));
                        bp8_set_rows(&t, scales[si], biases[bi]);
                        t.params[2] = 0.25f; /* one ordinary row among the extreme ones */
                        t.params[3] = -1.0f;
                        bp8_tbe_check(cs, &t, (int)(sh & 1), "boundary sweep");
                        if (bp8_failures) return;
                    }
                }
            }
        }
    }
}

/* ---------------------------------------------------------------- Hybrid RowWiseAdagrad ----------------------- */

/* Pure reference: per-row mean square summed scalar-sequentially in F32, F32 accumulator, then the
 * rt_op_rowwise_adagrad_param update on every lane with a nonzero gradient (zero lanes keep their bits).
 * A row whose gradient is all zero updates no weight and skips the step entirely. */
static void bp8_ref_adagrad(float *w, float *acc, const float *g, uint32_t dim, bool bf16, float lr, float eps) {
    float ss = 0.0f;
    bool active = false;
    for (uint32_t d = 0; d < dim; ++d) {
        ss += g[d] * g[d];
        if (g[d] != 0.0f) active = true;
    }
    *acc = *acc + ss * (1.0f / (float)dim);
    if (!active) return;
    float denom = sqrtf(*acc) + eps;
    float scale = lr / denom;
    bool fast = isfinite(scale) && scale != 0.0f;
    for (uint32_t d = 0; d < dim; ++d) {
        if (g[d] == 0.0f) continue;
        float v = w[d] - (fast ? g[d] * scale : lr * (g[d] / denom));
        w[d] = bf16 ? rt_bf16_to_f32(rt_f32_to_bf16(v)) : v;
    }
}

typedef struct {
    uint8_t row[4u * 64u + 4u];
    HtTable t;
} Bp8Row;

static void bp8_row_init(Bp8Row *r, uint32_t dim, bool bf16, const float *w, float acc) {
    memset(r, 0, sizeof(*r));
    r->t.dim = dim;
    r->t.bf16 = bf16;
    r->t.weight_bytes = dim * (bf16 ? 2u : 4u);
    r->t.stride = r->t.weight_bytes + 4u;
    for (uint32_t d = 0; d < dim; ++d) ht_store_weight(&r->t, r->row, d, w[d]);
    memcpy(r->row + r->t.stride - 4u, &acc, 4);
}

/* Runs ht_bwd_row against the reference and reports the first differing weight or accumulator. */
static void bp8_hybrid_check(const char *cs, const char *what, uint32_t dim, bool bf16, const float *w0,
                             float acc0, const float *g, float lr, float eps) {
    Bp8Row r;
    float want_w[64], want_acc = acc0;
    char msg[256];
    bp8_row_init(&r, dim, bf16, w0, acc0);
    for (uint32_t d = 0; d < dim; ++d) want_w[d] = ht_load_weight(&r.t, r.row, d);
    bp8_ref_adagrad(want_w, &want_acc, g, dim, bf16, lr, eps);
    ht_bwd_row(&r.t, r.row, g, lr, eps);
    float got_acc;
    memcpy(&got_acc, r.row + r.t.stride - 4u, 4);
    if (!bp8_same(got_acc, want_acc)) {
        snprintf(msg, sizeof(msg), "%s (dim=%u %s): acc %a, want %a", what, dim, bf16 ? "bf16" : "f32",
                 (double)got_acc, (double)want_acc);
        bp8_fail(cs, msg);
        return;
    }
    for (uint32_t d = 0; d < dim; ++d) {
        float got = ht_load_weight(&r.t, r.row, d);
        if (!bp8_same(got, want_w[d])) {
            snprintf(msg, sizeof(msg), "%s (dim=%u %s): w[%u] %a, want %a", what, dim, bf16 ? "bf16" : "f32", d,
                     (double)got, (double)want_w[d]);
            bp8_fail(cs, msg);
            return;
        }
    }
}

static const uint32_t bp8_hdims[] = {16, 32, 37, 64};

static void bp8_fill(float *w, uint32_t dim, float base) {
    for (uint32_t d = 0; d < dim; ++d) w[d] = base + 0.125f * (float)d;
}

static void case_hybrid_zero(void) {
    const char *cs = "hybrid-zero";
    float w[64], g[64];
    feenableexcept(BP8_TRAPS);
    for (size_t i = 0; i < sizeof(bp8_hdims) / sizeof(bp8_hdims[0]); ++i) {
        uint32_t dim = bp8_hdims[i];
        for (int bf = 0; bf < 2; ++bf) {
            bp8_fill(w, dim, -1.0f);
            for (uint32_t d = 0; d < dim; ++d) g[d] = (d & 1) ? -0.0f : 0.0f;
            bp8_hybrid_check(cs, "zero grad, negative accumulator", dim, bf, w, -1.0f, g, 0.1f, 1e-8f);
            bp8_hybrid_check(cs, "zero grad, zero accumulator, subnormal eps", dim, bf, w, 0.0f, g, 0.5f, FLT_TRUE_MIN);
            bp8_hybrid_check(cs, "zero grad, -Inf accumulator", dim, bf, w, -INFINITY, g, 0.1f, 1e-8f);
            bp8_hybrid_check(cs, "zero grad, quiet-NaN accumulator", dim, bf, w, NAN, g, 0.1f, 1e-8f);
            bp8_hybrid_check(cs, "zero grad, lr 0", dim, bf, w, 0.0f, g, 0.0f, FLT_TRUE_MIN);
        }
    }
}

static void case_hybrid_active(void) {
    const char *cs = "hybrid-active";
    float w[64], g[64];
    for (size_t i = 0; i < sizeof(bp8_hdims) / sizeof(bp8_hdims[0]); ++i) {
        uint32_t dim = bp8_hdims[i];
        for (int bf = 0; bf < 2; ++bf) {
            bp8_fill(w, dim, 0.5f);
            for (uint32_t d = 0; d < dim; ++d) g[d] = (d % 3 == 0) ? 0.0f : 0.01f * (float)(d + 1);
            bp8_hybrid_check(cs, "ordinary sparse row", dim, bf, w, 0.25f, g, 0.1f, 1e-8f);
            g[dim - 1] = 2.0e19f; /* g^2 overflows: accumulator +Inf, step 0 */
            bp8_hybrid_check(cs, "g^2 overflow", dim, bf, w, 0.0f, g, 0.1f, 1e-8f);
            g[dim - 1] = 1.0f;
            bp8_hybrid_check(cs, "accumulator overflow", dim, bf, w, FLT_MAX, g, 0.1f, 1e-8f);
            bp8_hybrid_check(cs, "step underflow", dim, bf, w, 1.0e38f, g, 1.0e-30f, 1e-8f);
            g[1] = 1.0e-25f; /* the only nonzero lane: its square underflows, the step overflows */
            for (uint32_t d = 0; d < dim; ++d) if (d != 1) g[d] = 0.0f;
            bp8_hybrid_check(cs, "underflowing square, subnormal eps", dim, bf, w, 0.0f, g, 0.5f, FLT_TRUE_MIN);
            g[2] = NAN;
            bp8_hybrid_check(cs, "NaN lane", dim, bf, w, 0.0f, g, 0.1f, 1e-8f);
            g[2] = -INFINITY;
            bp8_hybrid_check(cs, "-Inf lane", dim, bf, w, 0.0f, g, 0.1f, 1e-8f);
            bp8_hybrid_check(cs, "-Inf lane, lr 0", dim, bf, w, 0.0f, g, 0.0f, 1e-8f);
        }
    }
}

/* ---------------------------------------------------------------- driver -------------------------------------- */

typedef struct {
    const char *name;
    void (*run)(void);
} Bp8Case;

static const Bp8Case bp8_cases[] = {
    {"tbe-trap", case_tbe_trap},           {"tbe-qnan", case_tbe_qnan},
    {"tbe-neg-scale", case_tbe_neg_scale}, {"tbe-sweep", case_tbe_sweep},
    {"hybrid-zero", case_hybrid_zero},     {"hybrid-active", case_hybrid_active},
};

/* Runs one case in a child so an FP trap or a sanitizer abort fails only that case. */
static bool bp8_run_case(const Bp8Case *c) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) {
        printf("[FAIL] %s: fork failed\n", c->name);
        return false;
    }
    if (pid == 0) {
        c->run();
        fflush(stdout);
        _exit(bp8_failures ? 1 : 0);
    }
    int status = 0;
    if (waitpid(pid, &status, 0) != pid) {
        printf("[FAIL] %s: waitpid failed\n", c->name);
        return false;
    }
    if (WIFSIGNALED(status)) {
        printf("[FAIL] %s: killed by signal %d%s\n", c->name, WTERMSIG(status),
               WTERMSIG(status) == SIGFPE ? " (SIGFPE: an armed FP trap fired)" : "");
        return false;
    }
    if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) {
        printf("[FAIL] %s: exit status %d\n", c->name, WIFEXITED(status) ? WEXITSTATUS(status) : -1);
        return false;
    }
    printf("[PASS] %s\n", c->name);
    return true;
}

int main(int argc, char **argv) {
    size_t n = sizeof(bp8_cases) / sizeof(bp8_cases[0]);
    int bad = 0;
#if defined(__AVX512F__)
    printf("[INFO] AVX-512F kernels compiled in (the D == 32 fast path is covered)\n");
#else
    printf("[INFO] no AVX-512F kernels in this build (scalar paths only)\n");
#endif
    for (size_t i = 0; i < n; ++i) {
        bool selected = argc < 2;
        for (int a = 1; a < argc; ++a) selected = selected || strcmp(argv[a], bp8_cases[i].name) == 0;
        if (selected && !bp8_run_case(&bp8_cases[i])) bad++;
    }
    if (bad) {
        printf("%d case(s) failed\n", bad);
        return 1;
    }
    printf("M13_BP_BUG8_DRIVER_OK\n");
    return 0;
}
