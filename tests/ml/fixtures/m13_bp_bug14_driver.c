/* tests/ml/fixtures/m13_bp_bug14_driver.c -- BP-Bug14 CPU RecSys FP-trap probes, built and run by
 * tests/ml/m13_bp_bug14_recsys_test.aln once per compiler and ISA tier.
 *
 *   driver [case ...]      (no case runs all of them)
 *
 * Every case runs in a forked child with FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO trapping armed, so a SIGFPE
 * fails only that case. Each prints "[PASS] <case>" or "[FAIL] <case>: ..."; the exit status is 0 iff every case
 * passed, and the last line is M13_BP_BUG14_DRIVER_OK on success. The ops must not raise an FP exception where
 * no result needs one, and every output element is pinned bit for bit.
 *
 *   fused-relu    PLAN CPU_FUSED relu, f32 and widened f64 (widen / relu / narrow), on rows of 4, 16 and 20
 *                 columns and a 2 x 32 matrix with quiet-NaN lanes: the scalar isnan-guarded `a > 0` select was
 *                 if-converted into a signaling compare and clang lowered the tile _CMP_NLE_UQ to VCMPNLEPS.
 *   bucketize     BUCKETIZE f32 / f64 (left and right) against boundaries holding a quiet NaN: the negated
 *                 searches !(b > x) / !(b >= x) used the signaling relational operators.
 *   adagrad-skip  ROWWISE_ADAGRAD_PARAM f32 with zero-gradient rows whose lr / (sqrt(s) + eps) overflows f32, and
 *                 a quiet-NaN accumulator: sqrtf and the division ran before the zero-gradient skip (the f64 path
 *                 skips first), and the ordered s >= 0 test ran before isfinite.
 */
#define _GNU_SOURCE
#define main rt_daemon_main
#include "alien_ml_rt.c"
#undef main

#include <fenv.h>
#include <sys/wait.h>

int feenableexcept(int);

#define BP14_TRAPS (FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO)

static int bp14_failures;
static RtState *bp14_st;

/* Records one failed expectation of the current case. */
static void bp14_fail(const char *cs, const char *what, int64_t a, int64_t b) {
    if (bp14_failures < 20) printf("[FAIL] %s: %s (%lld, %lld)\n", cs, what, (long long)a, (long long)b);
    bp14_failures++;
}

/* Allocates an uninitialized slot of n elements; aborts the case on failure. */
static RtSlot *bp14_slot(RtDtype dt, int64_t n) {
    uint64_t h = 0;
    char eb[128];
    int s = rt_alloc_slot_ex(bp14_st, dt, n, true, &h, eb, sizeof(eb));
    if (s < 0) {
        printf("[FAIL] slot allocation: %s\n", eb);
        _exit(2);
    }
    return &bp14_st->slots[s];
}

/* An f32 slot holding vals[0..n). */
static RtSlot *bp14_f32(const float *vals, int64_t n) {
    RtSlot *s = bp14_slot(DT_F32, n);
    memcpy(s->host_ptr, vals, (size_t)n * sizeof(float));
    return s;
}

/* An f64 slot holding vals[0..n). */
static RtSlot *bp14_f64(const double *vals, int64_t n) {
    RtSlot *s = bp14_slot(DT_F64, n);
    memcpy(s->host_ptr, vals, (size_t)n * sizeof(double));
    return s;
}

static RtSlot *bp14_out(uint64_t h) { return rt_lookup_handle(bp14_st, h); }

/* Frees every live slot so a sweep never exhausts the slot table. */
static void bp14_reset(void) {
    for (int s = 1; s < RT_MAX_SLOTS; ++s)
        if (bp14_st->slots[s].in_use) rt_free_slot_idx(bp14_st, s);
}

static uint32_t bp14_bits32(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    return u;
}

static uint64_t bp14_bits64(double f) {
    uint64_t u;
    memcpy(&u, &f, sizeof(u));
    return u;
}

/* ReLU contract on the bits: a NaN passes through unchanged, x > 0 is kept, everything else is +0.0. */
static uint32_t bp14_relu_bits(float x) {
    uint32_t u = bp14_bits32(x);
    if ((u & 0x7fffffffu) > 0x7f800000u) return u;
    return (!(u >> 31) && u != 0u) ? u : 0u;
}

/* Deterministic finite value with both signs and signed zeros. */
static float bp14_val(int64_t i) {
    static const float v[] = {0.75f, -1.5f, 0.0f, -0.0f, 3.25f, -100.0f, 95.0f, -13.0f, 0.03125f, -2.0f, 14.0f};
    return v[(i * 7 + 3) % 11];
}

/* Runs a matrix-layout CPU_FUSED ReLU (f32, or widened to f64) on NaN-poisoned rows and pins every lane. */
static void bp14_fused_relu(const char *cs, int64_t rows, int64_t cols, bool wide, int64_t tag) {
    char rbuf[32], cbuf[32], t0[] = "CPU_FUSED", t1[] = "input:0:3", t2[] = "relu:0:3", w1[] = "widen:0:3",
         w2[] = "relu:1:3", w3[] = "narrow:2:3";
    snprintf(rbuf, sizeof(rbuf), "%lld", (long long)rows);
    snprintf(cbuf, sizeof(cbuf), "%lld", (long long)cols);
    char *narrow_toks[] = {t0, rbuf, cbuf, t1, t2};
    char *wide_toks[] = {t0, rbuf, cbuf, t1, w1, w2, w3};
    RtPlanOp op;
    memset(&op, 0, sizeof(op));
    char eb[256] = {0}, ec[64] = {0};
    if (!rt_plan_parse_cpu_fused(wide ? wide_toks : narrow_toks, wide ? 7 : 5, 1, &op, eb, sizeof(eb))) {
        bp14_fail(cs, "CPU_FUSED program rejected (tag, cols)", tag, cols);
        return;
    }
    int64_t n = rows * cols;
    float x[64];
    for (int64_t i = 0; i < n; ++i) x[i] = bp14_val(i);
    x[1] = __builtin_nanf("");
    x[n - 2] = -__builtin_nanf("");
    if (n > 17) x[17] = __builtin_nanf("");
    RtSlot *in = bp14_f32(x, n);
    RtSlot *ins[1] = {in};
    uint64_t h = 0;
    if (!rt_plan_cpu_fused(bp14_st, op.cpu_fused, ins, &h, ec, eb, sizeof(eb))) {
        bp14_fail(cs, "CPU_FUSED run failed (tag, cols)", tag, cols);
    } else {
        const RtSlot *out = bp14_out(h);
        for (int64_t i = 0; i < n; ++i) {
            uint32_t want = bp14_relu_bits(x[i]), got = bp14_bits32(((const float *)out->host_ptr)[i]);
            if (got != want) bp14_fail(cs, "ReLU lane differs (tag, i)", tag, i);
        }
    }
    free(op.cpu_fused);
    bp14_reset();
}

static void bp14_case_fused_relu(const char *cs) {
    const int64_t cols[] = {4, 16, 20};
    for (int w = 0; w < 2; ++w) {
        for (int c = 0; c < 3; ++c) bp14_fused_relu(cs, 1, cols[c], w != 0, w * 10 + c);
        bp14_fused_relu(cs, 2, 32, w != 0, w * 10 + 9);
    }
}

/* torch.bucketize reference with the quiet comparison macros (lo moves past b unless b > x, or b >= x). */
static int64_t bp14_bucket_ref(const double *b, int64_t nb, double x, bool right) {
    if (isnan(x)) return nb;
    int64_t lo = 0, hi = nb;
    while (lo < hi) {
        int64_t mid = lo + (hi - lo) / 2;
        if (right ? !isgreater(b[mid], x) : !isgreaterequal(b[mid], x)) lo = mid + 1; else hi = mid;
    }
    return lo;
}

static void bp14_case_bucketize(const char *cs) {
    const double nan = __builtin_nan("");
    const double bnds[2][5] = {{1.0, 2.0, 3.0, nan, nan}, {-1.0, nan, 2.0, 4.0, 8.0}};
    const double xs[] = {-2.0, -1.0, 0.5, 1.0, 2.0, 2.5, 3.0, 5.0, 9.0, INFINITY, -INFINITY, nan};
    const int64_t nx = (int64_t)(sizeof(xs) / sizeof(xs[0]));
    char ec[64], eb[256];
    for (int dt = 0; dt < 2; ++dt)
        for (int bi = 0; bi < 2; ++bi)
            for (int right = 0; right < 2; ++right) {
                RtSlot *in, *bs;
                if (dt == 0) {
                    float xf[16], bf[5];
                    for (int64_t i = 0; i < nx; ++i) xf[i] = (float)xs[i];
                    for (int i = 0; i < 5; ++i) bf[i] = (float)bnds[bi][i];
                    in = bp14_f32(xf, nx);
                    bs = bp14_f32(bf, 5);
                } else {
                    in = bp14_f64(xs, nx);
                    bs = bp14_f64(bnds[bi], 5);
                }
                uint64_t h = 0;
                int64_t tag = dt * 100 + bi * 10 + right;
                if (!rt_op_bucketize(bp14_st, in, bs, right != 0, &h, ec, eb, sizeof(eb))) {
                    bp14_fail(cs, "BUCKETIZE rejected the inputs (tag, 0)", tag, 0);
                } else {
                    const int64_t *got = bp14_out(h)->host_ptr;
                    for (int64_t i = 0; i < nx; ++i)
                        if (got[i] != bp14_bucket_ref(bnds[bi], 5, xs[i], right != 0))
                            bp14_fail(cs, "bucket index differs (tag, i)", tag, i);
                }
                bp14_reset();
            }
    /* Ordered values keep the plain answers: [1, 2, 3, NaN, NaN] puts 2 in bucket 1 (left) or 2 (right). */
    const double two = 2.0;
    if (bp14_bucket_ref(bnds[0], 5, two, false) != 1 || bp14_bucket_ref(bnds[0], 5, two, true) != 2)
        bp14_fail(cs, "reference bucket of 2.0 changed", 0, 0);
}

static void bp14_case_adagrad_skip(const char *cs) {
    enum { V = 4, D = 20 };
    float w[V * D], g[V * D];
    for (int i = 0; i < V * D; ++i) {
        w[i] = bp14_val(i);
        g[i] = 0.0f;
    }
    for (int d = 0; d < D; ++d) g[2 * D + d] = 0.25f * (float)(d - 7); /* row 2 updates */
    /* Row 0: zero gradient, s = 0, so lr / (sqrt(0) + eps) = 1e30 / 1e-30 overflows f32. Row 1: zero gradient and a
     * quiet-NaN accumulator. Row 2: a normal update. Row 3: zero gradient, s = 4. */
    const float s[V] = {0.0f, __builtin_nanf(""), 1.0f, 4.0f};
    char ec[64], eb[256];
    uint64_t h = 0;
    if (!rt_op_rowwise_adagrad_param(bp14_st, bp14_f32(w, V * D), bp14_f32(g, V * D), bp14_f32(s, V), V, D, 1e30,
                                     0.0, 1e-30, &h, ec, eb, sizeof(eb))) {
        bp14_fail(cs, "ROWWISE_ADAGRAD_PARAM rejected the overflow inputs", 0, 0);
    } else {
        const float *o = bp14_out(h)->host_ptr;
        for (int d = 0; d < D; ++d) {
            if (bp14_bits32(o[d]) != bp14_bits32(w[d])) bp14_fail(cs, "skipped row 0 changed (d, 0)", d, 0);
            if (bp14_bits32(o[3 * D + d]) != bp14_bits32(w[3 * D + d])) bp14_fail(cs, "skipped row 3 changed", d, 3);
            if (!isnan(o[D + d])) bp14_fail(cs, "NaN-accumulator row is not NaN (d, 1)", d, 1);
        }
    }
    bp14_reset();
    /* The same rows with an ordinary lr: the update row follows w - g * (lr / (sqrt(s) + eps)) bit for bit. */
    const float lr = 0.5f, eps = 1e-8f;
    if (!rt_op_rowwise_adagrad_param(bp14_st, bp14_f32(w, V * D), bp14_f32(g, V * D), bp14_f32(s, V), V, D, lr,
                                     0.0, eps, &h, ec, eb, sizeof(eb))) {
        bp14_fail(cs, "ROWWISE_ADAGRAD_PARAM rejected the ordinary inputs", 0, 0);
    } else {
        const float *o = bp14_out(h)->host_ptr;
        volatile float denom = sqrtf(s[2]) + eps;
        float scale = lr / denom;
        for (int d = 0; d < D; ++d) {
            volatile float step = g[2 * D + d] * scale;
            float want = w[2 * D + d] - step;
            if (bp14_bits32(o[2 * D + d]) != bp14_bits32(want)) bp14_fail(cs, "update row differs (d, 2)", d, 2);
            if (bp14_bits32(o[d]) != bp14_bits32(w[d])) bp14_fail(cs, "zero row changed (d, 0)", d, 0);
        }
    }
    bp14_reset();
    /* f64 parity: the overflow-free double path still skips the zero-gradient rows. */
    double wd[V * D], gd[V * D], sd[V];
    for (int i = 0; i < V * D; ++i) {
        wd[i] = (double)w[i];
        gd[i] = (double)g[i];
    }
    for (int v = 0; v < V; ++v) sd[v] = (double)s[v];
    if (!rt_op_rowwise_adagrad_param(bp14_st, bp14_f64(wd, V * D), bp14_f64(gd, V * D), bp14_f64(sd, V), V, D,
                                     1e300, 0.0, 1e-300, &h, ec, eb, sizeof(eb))) {
        bp14_fail(cs, "ROWWISE_ADAGRAD_PARAM f64 rejected the inputs", 0, 0);
    } else {
        const double *o = bp14_out(h)->host_ptr;
        for (int d = 0; d < D; ++d)
            if (bp14_bits64(o[d]) != bp14_bits64(wd[d])) bp14_fail(cs, "f64 skipped row changed (d, 0)", d, 0);
    }
    bp14_reset();
}

typedef struct {
    const char *name;
    void (*fn)(const char *);
} Bp14Case;

static const Bp14Case BP14_CASES[] = {
    {"fused-relu", bp14_case_fused_relu},
    {"bucketize", bp14_case_bucketize},
    {"adagrad-skip", bp14_case_adagrad_skip},
};

/* Runs one case in a forked child with FP traps armed; returns true when it passed. */
static bool bp14_run_case(const Bp14Case *c) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) {
        printf("[FAIL] %s: fork failed\n", c->name);
        return false;
    }
    if (pid == 0) {
        feenableexcept(BP14_TRAPS);
        bp14_st = (RtState *)calloc(1, sizeof(RtState));
        if (!bp14_st) _exit(2);
        c->fn(c->name);
        bp14_reset();
        free(bp14_st);
        if (bp14_failures == 0) printf("[PASS] %s\n", c->name);
        fflush(stdout);
        _exit(bp14_failures == 0 ? 0 : 1);
    }
    int status = 0;
    if (waitpid(pid, &status, 0) < 0) status = -1;
    if (WIFSIGNALED(status)) {
        printf("[FAIL] %s: killed by signal %d%s\n", c->name, WTERMSIG(status),
               WTERMSIG(status) == SIGFPE ? " (SIGFPE: an FP exception was raised)" : "");
        return false;
    }
    if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) {
        /* A sanitizer reports a SIGFPE itself and exits non-zero. */
        printf("[FAIL] %s: exit status %d\n", c->name, WIFEXITED(status) ? WEXITSTATUS(status) : -1);
        return false;
    }
    return true;
}

int main(int argc, char **argv) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    size_t ncase = sizeof(BP14_CASES) / sizeof(BP14_CASES[0]);
    int bad = 0, ran = 0;
    for (size_t i = 0; i < ncase; ++i) {
        bool want = argc < 2;
        for (int a = 1; a < argc; ++a) want = want || strcmp(argv[a], BP14_CASES[i].name) == 0;
        if (!want) continue;
        ran++;
        if (!bp14_run_case(&BP14_CASES[i])) bad++;
    }
    if (ran == 0) {
        printf("[FAIL] no case matched\n");
        return 2;
    }
    if (bad == 0) printf("M13_BP_BUG14_DRIVER_OK\n");
    return bad == 0 ? 0 : 1;
}
