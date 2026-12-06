/* tests/ml/fixtures/m13_bp_bug11_driver.c -- BP-Bug11 elementwise / reduce / GEMM-epilogue NaN FP-trap probes,
 * built and run by tests/ml/m13_bp_bug11_recsys_test.aln once per compiler and ISA tier.
 *
 *   driver [case ...]      (no case runs all of them)
 *
 * Every case runs in a forked child with FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO trapping armed, so a SIGFPE
 * fails only that case. Each prints "[PASS] <case>" or "[FAIL] <case>: ..."; the exit status is 0 iff every case
 * passed, and the last line is M13_BP_BUG11_DRIVER_OK on success. In every case one input element is a quiet NaN:
 * the op must not raise an FP exception, the poisoned output element must be what the scalar contract says
 * (NaN, or false / true for the compares), and every other element must equal the call with that input set to a
 * clean value bit for bit.
 *
 *   reduce-max   REDUCE_AXIS max over f32 rows of 32..100 (the AVX-512 scan ran MAXPS on the NaN block).
 *   unary-act    EW_UNARY sigmoid / silu / gelu / relu on f32, f64, bf16 and f16 (the f64 path, which also
 *                serves bf16 / f16, tested x >= 0 before NaN; gcc vectorized the scalar f32 relu into a
 *                signaling CMPLTPS; clang lowered the AVX-512 _CMP_NLE_UQ to VCMPNLEPS).
 *   cmp          EW_BINARY eq / ne / lt / le / gt / ge on f64, bf16 and f16, elementwise and broadcast (C
 *                relational operators are signaling COMISD / COMISS).
 *   minmax       EW_BINARY max / min on f32 and f64 (clang evaluated the float compares of rt_max_f32 on NaN).
 *   gemm-epi     GEMM_EPI relu (with and without bias) and relu_bwd with a NaN residual / pre-activation.
 *   signed-zero  pins max(-0, +0) = +0, min(+0, -0) = -0, relu(-0) = +0 and -0 == +0 on every dtype.
 */
#define _GNU_SOURCE
#define main rt_daemon_main
#include "alien_ml_rt.c"
#undef main

#include <fenv.h>
#include <sys/wait.h>

int feenableexcept(int);

#define BP11_TRAPS (FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO)

static int bp11_failures;
static RtState *bp11_st;

/* Records one failed expectation of the current case. */
static void bp11_fail(const char *cs, const char *what, int64_t a, int64_t b) {
    if (bp11_failures < 20) printf("[FAIL] %s: %s (%lld, %lld)\n", cs, what, (long long)a, (long long)b);
    bp11_failures++;
}

/* Allocates a zeroed slot of n elements; aborts the case on failure. */
static RtSlot *bp11_slot(RtDtype dt, int64_t n) {
    uint64_t h = 0;
    char eb[128];
    int s = rt_alloc_slot_ex(bp11_st, dt, n, true, &h, eb, sizeof(eb));
    if (s < 0) {
        printf("[FAIL] slot allocation: %s\n", eb);
        _exit(2);
    }
    return &bp11_st->slots[s];
}

/* Stores f at element i of a float slot of any float dtype. */
static void bp11_put(RtSlot *s, int64_t i, float f) {
    switch (s->dtype) {
        case DT_F64: ((double *)s->host_ptr)[i] = (double)f; break;
        case DT_BF16: ((uint16_t *)s->host_ptr)[i] = rt_f32_to_bf16(f); break;
        case DT_F16: ((uint16_t *)s->host_ptr)[i] = rt_f32_to_f16(f); break;
        default: ((float *)s->host_ptr)[i] = f; break;
    }
}

/* Raw bits of element i (any float dtype, or bool), zero extended. */
static uint64_t bp11_bits(const RtSlot *s, int64_t i) {
    switch (s->dtype) {
        case DT_F64: { uint64_t u; memcpy(&u, (const double *)s->host_ptr + i, 8); return u; }
        case DT_BF16: case DT_F16: return ((const uint16_t *)s->host_ptr)[i];
        case DT_BOOL: return ((const uint8_t *)s->host_ptr)[i];
        default: { uint32_t u; memcpy(&u, (const float *)s->host_ptr + i, 4); return u; }
    }
}

/* True when element i of a float slot is a NaN. */
static bool bp11_is_nan(const RtSlot *s, int64_t i) {
    uint64_t u = bp11_bits(s, i);
    switch (s->dtype) {
        case DT_F64: return (u & ~(UINT64_C(1) << 63)) > UINT64_C(0x7ff0000000000000);
        case DT_BF16: return (u & 0x7fffu) > 0x7f80u;
        case DT_F16: return (u & 0x7fffu) > 0x7c00u;
        default: return (u & 0x7fffffffu) > 0x7f800000u;
    }
}

/* Deterministic finite test value with both signs, zeros and magnitudes past the activation clamps. */
static float bp11_val(int64_t i, int salt) {
    static const float v[] = {0.75f, -1.5f, 0.0f, -0.0f, 3.25f, -100.0f, 95.0f, -13.0f, 0.03125f, -2.0f, 14.0f};
    return v[(i * 7 + salt) % 11];
}

/* Fills a slot of n elements with test values, putting val at pos (pos < 0: none). */
static RtSlot *bp11_input(RtDtype dt, int64_t n, int salt, int64_t pos, float val) {
    RtSlot *s = bp11_slot(dt, n);
    for (int64_t i = 0; i < n; ++i) bp11_put(s, i, i == pos ? val : bp11_val(i, salt));
    return s;
}

static RtSlot *bp11_out(uint64_t h) { return rt_lookup_handle(bp11_st, h); }

/* Frees every live slot so a sweep never exhausts the slot table. */
static void bp11_reset(void) {
    for (int s = 1; s < RT_MAX_SLOTS; ++s)
        if (bp11_st->slots[s].in_use) rt_free_slot_idx(bp11_st, s);
}

/* Compares a poisoned output with its clean twin: element pos must satisfy the poisoned contract (NaN, or the
 * given bool), every other element must match bit for bit. */
static void bp11_compare(const char *cs, const RtSlot *clean, const RtSlot *bad, int64_t pos, int want_bool,
                         int64_t tag) {
    for (int64_t i = 0; i < bad->numel; ++i) {
        if (i == pos) {
            if (want_bool < 0 ? !bp11_is_nan(bad, i) : bp11_bits(bad, i) != (uint64_t)want_bool)
                bp11_fail(cs, "poisoned element has the wrong value (tag, i)", tag, i);
        } else if (bp11_bits(clean, i) != bp11_bits(bad, i)) {
            bp11_fail(cs, "unpoisoned element differs (tag, i)", tag, i);
        }
    }
}

static const RtDtype BP11_FLOATS[] = {DT_F32, DT_F64, DT_BF16, DT_F16};

static void bp11_case_reduce_max(const char *cs) {
    const int64_t axes[] = {32, 33, 48, 100};
    char ec[64], eb[256];
    for (size_t a = 0; a < 4; ++a) {
        int64_t L = axes[a];
        for (int64_t p = 0; p < L; p += 7) {
            int64_t pos = L + p; /* row 1 of 3 */
            uint64_t hc = 0, hb = 0;
            if (!rt_op_reduce_axis(bp11_st, "max", bp11_input(DT_F32, 3 * L, 1, pos, 0.5f), 3, L, 1, &hc, ec, eb,
                                   sizeof(eb)) ||
                !rt_op_reduce_axis(bp11_st, "max", bp11_input(DT_F32, 3 * L, 1, pos, __builtin_nanf("")), 3, L, 1,
                                   &hb, ec, eb, sizeof(eb)))
                bp11_fail(cs, "REDUCE_AXIS rejected the inputs (L, p)", L, p);
            else
                bp11_compare(cs, bp11_out(hc), bp11_out(hb), 1, -1, L);
            bp11_reset();
        }
    }
}

static void bp11_case_unary(const char *cs) {
    static const char *ops[] = {"sigmoid", "silu", "gelu", "relu"};
    const int64_t ns[] = {7, 37, 67};
    char ec[64], eb[256];
    for (int d = 0; d < 4; ++d)
        for (int o = 0; o < 4; ++o)
            for (int ni = 0; ni < 3; ++ni) {
                int64_t n = ns[ni], pos = n - 3;
                uint64_t hc = 0, hb = 0;
                if (!rt_op_ew_unary(bp11_st, ops[o], bp11_input(BP11_FLOATS[d], n, o, pos, 0.5f), &hc, ec, eb,
                                    sizeof(eb)) ||
                    !rt_op_ew_unary(bp11_st, ops[o], bp11_input(BP11_FLOATS[d], n, o, pos, __builtin_nanf("")), &hb,
                                    ec, eb, sizeof(eb)))
                    bp11_fail(cs, "EW_UNARY rejected the inputs (dtype, op)", d, o);
                else
                    bp11_compare(cs, bp11_out(hc), bp11_out(hb), pos, -1, d * 100 + o * 10 + ni);
                bp11_reset();
            }
}

/* One EW_BINARY probe: a has the NaN at pos (or b when nan_in_b); bc selects elementwise (0), scalar a (1) or
 * scalar b (2). want_bool is the poisoned result of a compare, -1 for NaN. */
static void bp11_binary(const char *cs, const char *op, RtDtype dt, int64_t n, int bc, bool nan_in_b,
                        int want_bool, int64_t tag) {
    char ec[64], eb[256];
    int64_t na = bc == 1 ? 1 : n, nb = bc == 2 ? 1 : n;
    bool poison_a = !nan_in_b;
    if ((poison_a && bc == 1) || (!poison_a && bc == 2)) return; /* the NaN would hit every element */
    int64_t pa = poison_a ? na - 2 : -1, pb = poison_a ? -1 : nb - 2;
    int64_t pos = poison_a ? pa : pb;
    uint64_t hc = 0, hb = 0;
    bool ok = rt_op_ew_binary(bp11_st, op, bp11_input(dt, na, 3, pa, 0.5f), bp11_input(dt, nb, 5, pb, 0.5f), &hc,
                              ec, eb, sizeof(eb));
    ok = ok && rt_op_ew_binary(bp11_st, op, bp11_input(dt, na, 3, pa, __builtin_nanf("")),
                               bp11_input(dt, nb, 5, pb, __builtin_nanf("")), &hb, ec, eb, sizeof(eb));
    if (!ok) bp11_fail(cs, "EW_BINARY rejected the inputs (tag, n)", tag, n);
    else bp11_compare(cs, bp11_out(hc), bp11_out(hb), pos, want_bool, tag);
    bp11_reset();
}

static void bp11_case_cmp(const char *cs) {
    static const char *ops[] = {"eq", "ne", "lt", "le", "gt", "ge"};
    const int64_t ns[] = {5, 37};
    for (int d = 0; d < 4; ++d)
        for (int o = 0; o < 6; ++o)
            for (int ni = 0; ni < 2; ++ni)
                for (int bc = 0; bc < 3; ++bc)
                    for (int side = 0; side < 2; ++side)
                        bp11_binary(cs, ops[o], BP11_FLOATS[d], ns[ni], bc, side != 0, o == 1 ? 1 : 0,
                                    d * 1000 + o * 100 + ni * 10 + bc * 2 + side);
}

static void bp11_case_minmax(const char *cs) {
    static const char *ops[] = {"max", "min"};
    const int64_t ns[] = {5, 37};
    for (int d = 0; d < 4; ++d)
        for (int o = 0; o < 2; ++o)
            for (int ni = 0; ni < 2; ++ni)
                for (int bc = 0; bc < 3; ++bc)
                    for (int side = 0; side < 2; ++side)
                        bp11_binary(cs, ops[o], BP11_FLOATS[d], ns[ni], bc, side != 0, -1,
                                    d * 1000 + o * 100 + ni * 10 + bc * 2 + side);
}

/* GEMM_EPI over a 3 x N output with K = 2 and a NaN in the residual at row 1, column N - 2. relu / relu+bias must
 * give NaN there; relu_bwd must keep the GEMM value there (a NaN pre-activation is not <= 0). */
static void bp11_case_gemm_epi(const char *cs) {
    static const char *acts[] = {"relu", "relu", "relu_bwd"};
    const int64_t Ns[] = {5, 37, 40};
    char ec[64], eb[256];
    for (int k = 0; k < 3; ++k)
        for (int ni = 0; ni < 3; ++ni) {
            int64_t N = Ns[ni], pos = N + N - 2;
            uint64_t h[3] = {0, 0, 0};
            for (int v = 0; v < 3; ++v) { /* clean, poisoned, and the plain GEMM (act none, no residual) */
                RtSlot *a = bp11_input(DT_F32, 6, 1, -1, 0.0f), *b = bp11_input(DT_F32, 2 * N, 2, -1, 0.0f);
                RtSlot *r = bp11_input(DT_F32, 3 * N, 4, pos, v == 1 ? __builtin_nanf("") : 0.5f);
                RtSlot *bias = k == 1 && v < 2 ? bp11_input(DT_F32, N, 6, -1, 0.0f) : NULL;
                if (!rt_op_gemm_epi(bp11_st, v == 2 ? "none" : acts[k], a, b, bias, v == 2 ? NULL : r, 3, N, 2,
                                    false, false, &h[v], ec, eb, sizeof(eb)))
                    bp11_fail(cs, "GEMM_EPI rejected the inputs (act, N)", k, N);
            }
            if (h[0] && h[1] && h[2]) {
                RtSlot *clean = bp11_out(h[0]), *bad = bp11_out(h[1]);
                if (k < 2) {
                    bp11_compare(cs, clean, bad, pos, -1, k * 100 + N);
                } else {
                    for (int64_t i = 0; i < bad->numel; ++i) {
                        uint64_t want = bp11_bits(i == pos ? bp11_out(h[2]) : clean, i);
                        if (bp11_bits(bad, i) != want) bp11_fail(cs, "relu_bwd element differs (N, i)", N, i);
                    }
                }
            }
            bp11_reset();
        }
}

/* Signed-zero and Inf semantics the bit-pattern rewrites must keep. */
static void bp11_case_signed_zero(const char *cs) {
    char ec[64], eb[256];
    for (int d = 0; d < 4; ++d) {
        RtDtype dt = BP11_FLOATS[d];
        const float xa[] = {-0.0f, 0.0f, -0.0f, INFINITY, -INFINITY, 2.0f};
        const float xb[] = {0.0f, -0.0f, -0.0f, -INFINITY, 1.0f, 2.0f};
        RtSlot *a = bp11_slot(dt, 6), *b = bp11_slot(dt, 6);
        for (int i = 0; i < 6; ++i) { bp11_put(a, i, xa[i]); bp11_put(b, i, xb[i]); }
        uint64_t hmax = 0, hmin = 0, heq = 0, hlt = 0, hrelu = 0;
        if (!rt_op_ew_binary(bp11_st, "max", a, b, &hmax, ec, eb, sizeof(eb)) ||
            !rt_op_ew_binary(bp11_st, "min", a, b, &hmin, ec, eb, sizeof(eb)) ||
            !rt_op_ew_binary(bp11_st, "eq", a, b, &heq, ec, eb, sizeof(eb)) ||
            !rt_op_ew_binary(bp11_st, "lt", a, b, &hlt, ec, eb, sizeof(eb)) ||
            !rt_op_ew_unary(bp11_st, "relu", a, &hrelu, ec, eb, sizeof(eb))) {
            bp11_fail(cs, "op rejected the inputs (dtype, 0)", d, 0);
            continue;
        }
        RtSlot *ref = bp11_slot(dt, 6);
        const float wmax[] = {0.0f, 0.0f, -0.0f, INFINITY, 1.0f, 2.0f};
        const float wmin[] = {-0.0f, -0.0f, -0.0f, -INFINITY, -INFINITY, 2.0f};
        const float wrelu[] = {0.0f, 0.0f, 0.0f, INFINITY, 0.0f, 2.0f};
        const uint64_t weq[] = {1, 1, 1, 0, 0, 1}, wlt[] = {0, 0, 0, 0, 1, 0};
        for (int i = 0; i < 6; ++i) {
            bp11_put(ref, i, wmax[i]);
            if (bp11_bits(bp11_out(hmax), i) != bp11_bits(ref, i)) bp11_fail(cs, "max (dtype, i)", d, i);
            bp11_put(ref, i, wmin[i]);
            if (bp11_bits(bp11_out(hmin), i) != bp11_bits(ref, i)) bp11_fail(cs, "min (dtype, i)", d, i);
            bp11_put(ref, i, wrelu[i]);
            if (bp11_bits(bp11_out(hrelu), i) != bp11_bits(ref, i)) bp11_fail(cs, "relu (dtype, i)", d, i);
            if (bp11_bits(bp11_out(heq), i) != weq[i]) bp11_fail(cs, "eq (dtype, i)", d, i);
            if (bp11_bits(bp11_out(hlt), i) != wlt[i]) bp11_fail(cs, "lt (dtype, i)", d, i);
        }
        bp11_reset();
    }
}

typedef struct {
    const char *name;
    void (*fn)(const char *);
} Bp11Case;

static const Bp11Case BP11_CASES[] = {
    {"reduce-max", bp11_case_reduce_max}, {"unary-act", bp11_case_unary}, {"cmp", bp11_case_cmp},
    {"minmax", bp11_case_minmax},         {"gemm-epi", bp11_case_gemm_epi}, {"signed-zero", bp11_case_signed_zero},
};

/* Runs one case in a forked child with FP traps armed; returns true when it passed. */
static bool bp11_run_case(const Bp11Case *c) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) {
        printf("[FAIL] %s: fork failed\n", c->name);
        return false;
    }
    if (pid == 0) {
        feenableexcept(BP11_TRAPS);
        bp11_st = (RtState *)calloc(1, sizeof(RtState));
        if (!bp11_st) _exit(2);
        c->fn(c->name);
        bp11_reset();
        free(bp11_st);
        if (bp11_failures == 0) printf("[PASS] %s\n", c->name);
        fflush(stdout);
        _exit(bp11_failures == 0 ? 0 : 1);
    }
    int status = 0;
    if (waitpid(pid, &status, 0) < 0) status = -1;
    if (WIFSIGNALED(status)) {
        printf("[FAIL] %s: killed by signal %d%s\n", c->name, WTERMSIG(status),
               WTERMSIG(status) == SIGFPE ? " (SIGFPE: an FP exception was raised)" : "");
        return false;
    }
    return WIFEXITED(status) && WEXITSTATUS(status) == 0;
}

int main(int argc, char **argv) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    size_t ncase = sizeof(BP11_CASES) / sizeof(BP11_CASES[0]);
    int bad = 0, ran = 0;
    for (size_t i = 0; i < ncase; ++i) {
        bool want = argc < 2;
        for (int a = 1; a < argc; ++a) want = want || strcmp(argv[a], BP11_CASES[i].name) == 0;
        if (!want) continue;
        ran++;
        if (!bp11_run_case(&BP11_CASES[i])) bad++;
    }
    if (ran == 0) {
        printf("[FAIL] no case matched\n");
        return 2;
    }
    if (bad == 0) printf("M13_BP_BUG11_DRIVER_OK\n");
    return bad == 0 ? 0 : 1;
}
