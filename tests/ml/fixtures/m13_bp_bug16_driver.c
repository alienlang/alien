/* tests/ml/fixtures/m13_bp_bug16_driver.c -- BP-Bug16 CPU fused activation FP-trap probes, built and run by
 * tests/ml/m13_bp_bug16_recsys_test.aln once per compiler and ISA tier.
 *
 *   driver [case ...]      (no case runs all of them)
 *
 * Every case runs in a forked child with FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO trapping armed, so a SIGFPE
 * fails only that case. Each prints "[PASS] <case>" or "[FAIL] <case>: ..."; the exit status is 0 iff every case
 * passed, and the last line is M13_BP_BUG16_DRIVER_OK on success.
 *
 *   gelu-tanh-f32  CPU_GELU_TANH_FWD f32 with quiet-NaN, +/-Inf, and large finite |x| >= 1e13f: AVX-512 trapped
 *                  FE_INVALID in _mm512_max_ps/_mm512_min_ps on NaN and unconditional v * 0.0f on +/-Inf, and
 *                  FE_OVERFLOW in v * v * v on large finite values.
 *   gelu-tanh-f64  CPU_GELU_TANH_FWD f64 with quiet-NaN, +/-Inf, and large finite |x| >= 1e103: rt_cfo_gelu_tanh_d
 *                  trapped FE_OVERFLOW in x * x * x on large finite values.
 *   swiglu-f32     CPU_SWIGLU_FWD / CPU_SWIGLU_BWD_GATE / CPU_SWIGLU_BWD_UP f32 with quiet-NaN and +/-Inf gates:
 *                  AVX-512 trapped FE_INVALID on (+Inf)*(1-s) and (-Inf)*s before masking, and scalar builds
 *                  trapped FE_INVALID on quiet-NaN in rt_cfo_sigmoid_d (g >= 0.0).
 *   swiglu-f64     CPU_SWIGLU_FWD / CPU_SWIGLU_BWD_GATE / CPU_SWIGLU_BWD_UP f64 with quiet-NaN and +/-Inf gates:
 *                  rt_cfo_sigmoid_d trapped FE_INVALID on quiet-NaN in g >= 0.0.
 */
#define _GNU_SOURCE
#define main rt_daemon_main
#include "alien_ml_rt.c"
#undef main

#include <fenv.h>
#include <float.h>
#include <sys/wait.h>

int feenableexcept(int);

#define BP16_TRAPS (FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO)

static int bp16_failures;
static RtState *bp16_st;

static void bp16_fail(const char *cs, const char *what, int64_t a, int64_t b) {
    if (bp16_failures < 20) printf("[FAIL] %s: %s (%lld, %lld)\n", cs, what, (long long)a, (long long)b);
    bp16_failures++;
}

static RtSlot *bp16_slot(RtDtype dt, int64_t n) {
    uint64_t h = 0;
    char eb[128];
    int s = rt_alloc_slot_ex(bp16_st, dt, n, true, &h, eb, sizeof(eb));
    if (s < 0) {
        printf("[FAIL] slot allocation: %s\n", eb);
        _exit(2);
    }
    return &bp16_st->slots[s];
}

static RtSlot *bp16_f32(const float *vals, int64_t n) {
    RtSlot *s = bp16_slot(DT_F32, n);
    memcpy(s->host_ptr, vals, (size_t)n * sizeof(float));
    return s;
}

static RtSlot *bp16_f64(const double *vals, int64_t n) {
    RtSlot *s = bp16_slot(DT_F64, n);
    memcpy(s->host_ptr, vals, (size_t)n * sizeof(double));
    return s;
}

static void bp16_reset(void) {
    for (int s = 1; s < RT_MAX_SLOTS; ++s)
        if (bp16_st->slots[s].in_use) rt_free_slot_idx(bp16_st, s);
}

static uint32_t bp16_bits32(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    return u;
}

static uint64_t bp16_bits64(double f) {
    uint64_t u;
    memcpy(&u, &f, sizeof(u));
    return u;
}

static RtSlot *bp16_exec_cfo(const char *cs, char **toks, int ntoks) {
    uint64_t out_h = 0;
    char ec[64] = {0}, eb[256] = {0};
    int rc = rt_cpu_fused_exec(bp16_st, toks, ntoks, false, NULL, 0, &out_h, ec, eb, sizeof(eb));
    if (rc != 1 || out_h == 0) {
        printf("[FAIL] %s: %s failed (%s: %s)\n", cs, toks[0], ec, eb);
        bp16_failures++;
        return NULL;
    }
    RtSlot *o = rt_lookup_handle(bp16_st, out_h);
    if (!o) {
        bp16_fail(cs, "missing output slot", rc, (int64_t)out_h);
        return NULL;
    }
    return o;
}

static void bp16_check_gelu_f32(const char *cs) {
    const float qnan = __builtin_nanf("");
    const float nqnan = -__builtin_nanf("");
    const float in[20] = {
        -3.0f, -1.0f, -0.5f, -0.0f, 0.0f, 0.5f, 1.0f, 3.0f,
        -12.0f, 12.0f, -1e15f, 1e15f, -FLT_MAX, FLT_MAX,
        INFINITY, -INFINITY, qnan, nqnan, -2.5f, 2.5f
    };
    RtSlot *sx = bp16_f32(in, 20);
    char v0[] = "CPU_GELU_TANH_FWD", h0[32];
    snprintf(h0, sizeof(h0), "%" PRIu64, rt_make_handle((int)(sx - bp16_st->slots), sx->gen));
    char *toks[] = {v0, h0};
    RtSlot *so = bp16_exec_cfo(cs, toks, 2);
    if (!so) return;
    const float *out = (const float *)so->host_ptr;
    for (int i = 0; i < 20; ++i) {
        float x = in[i], y = out[i];
        if (isnan(x) || (isinf(x) && signbit(x))) {
            if (!isnan(y)) bp16_fail(cs, "expected NaN", i, (int64_t)bp16_bits32(y));
        } else if (isinf(x) && !signbit(x)) {
            if (!(isinf(y) && !signbit(y))) bp16_fail(cs, "expected +Inf", i, (int64_t)bp16_bits32(y));
        } else if (x > 10.0f) {
            if (bp16_bits32(y) != bp16_bits32(x)) bp16_fail(cs, "large +x mismatch", i, (int64_t)bp16_bits32(y));
        } else if (x < -10.0f) {
            if (bp16_bits32(y) != 0x80000000u) bp16_fail(cs, "large -x expected -0.0", i, (int64_t)bp16_bits32(y));
        } else if (x == 0.0f) {
            if (bp16_bits32(y) != bp16_bits32(x)) bp16_fail(cs, "signed zero mismatch", i, (int64_t)bp16_bits32(y));
        } else {
            double xd = (double)x;
            double z = 0.7978845608028654 * (xd + 0.044715 * xd * xd * xd);
            float ref = (float)(0.5 * xd * (1.0 + tanh(z)));
            if (fabsf(y - ref) > 1e-5f * (1.0f + fabsf(ref)))
                bp16_fail(cs, "normal value mismatch", i, (int64_t)bp16_bits32(y));
        }
    }
    bp16_reset();
}

static void bp16_check_gelu_f64(const char *cs) {
    const double qnan = __builtin_nan("");
    const double nqnan = -__builtin_nan("");
    const double in[14] = {
        -3.0, -1.0, -0.0, 0.0, 1.0, 3.0,
        -25.0, 25.0, -1e105, 1e105, -DBL_MAX, DBL_MAX,
        INFINITY, -INFINITY
    };
    const double nans[2] = {qnan, nqnan};
    double all[16];
    memcpy(all, in, sizeof(in));
    memcpy(all + 14, nans, sizeof(nans));
    RtSlot *sx = bp16_f64(all, 16);
    char v0[] = "CPU_GELU_TANH_FWD", h0[32];
    snprintf(h0, sizeof(h0), "%" PRIu64, rt_make_handle((int)(sx - bp16_st->slots), sx->gen));
    char *toks[] = {v0, h0};
    RtSlot *so = bp16_exec_cfo(cs, toks, 2);
    if (!so) return;
    const double *out = (const double *)so->host_ptr;
    for (int i = 0; i < 16; ++i) {
        double x = all[i], y = out[i];
        if (isnan(x) || (isinf(x) && signbit(x))) {
            if (!isnan(y)) bp16_fail(cs, "expected NaN", i, (int64_t)bp16_bits64(y));
        } else if (isinf(x) && !signbit(x)) {
            if (!(isinf(y) && !signbit(y))) bp16_fail(cs, "expected +Inf", i, (int64_t)bp16_bits64(y));
        } else if (x > 20.0) {
            if (bp16_bits64(y) != bp16_bits64(x)) bp16_fail(cs, "large +x mismatch", i, (int64_t)bp16_bits64(y));
        } else if (x < -20.0) {
            if (bp16_bits64(y) != UINT64_C(0x8000000000000000))
                bp16_fail(cs, "large -x expected -0.0", i, (int64_t)bp16_bits64(y));
        } else {
            double z = 0.7978845608028654 * (x + 0.044715 * x * x * x);
            double ref = 0.5 * x * (1.0 + tanh(z));
            if (bp16_bits64(y) != bp16_bits64(ref))
                bp16_fail(cs, "normal value mismatch", i, (int64_t)bp16_bits64(y));
        }
    }
    bp16_reset();
}

static void bp16_check_swiglu_f32(const char *cs) {
    const float qnan = __builtin_nanf("");
    const float nqnan = -__builtin_nanf("");
    const float gate[20] = {
        -3.0f, -1.0f, -0.5f, -0.0f, 0.0f, 0.5f, 1.0f, 3.0f,
        -90.0f, 90.0f, -1e20f, 1e20f, -FLT_MAX, FLT_MAX,
        INFINITY, -INFINITY, qnan, nqnan, -2.0f, 2.0f
    };
    float up[20], dout[20];
    for (int i = 0; i < 20; ++i) {
        up[i] = (i & 1) ? -0.5f : 0.5f;
        dout[i] = (i % 3 == 0) ? -0.25f : 0.75f;
    }
    RtSlot *sg = bp16_f32(gate, 20), *su = bp16_f32(up, 20), *sd = bp16_f32(dout, 20);
    char hg[32], hu[32], hd[32];
    snprintf(hg, sizeof(hg), "%" PRIu64, rt_make_handle((int)(sg - bp16_st->slots), sg->gen));
    snprintf(hu, sizeof(hu), "%" PRIu64, rt_make_handle((int)(su - bp16_st->slots), su->gen));
    snprintf(hd, sizeof(hd), "%" PRIu64, rt_make_handle((int)(sd - bp16_st->slots), sd->gen));

    char vfwd[] = "CPU_SWIGLU_FWD", vbg[] = "CPU_SWIGLU_BWD_GATE", vbu[] = "CPU_SWIGLU_BWD_UP";
    char *t_fwd[] = {vfwd, hg, hu};
    char *t_bg[] = {vbg, hd, hg, hu};
    char *t_bu[] = {vbu, hd, hg};
    RtSlot *ofwd = bp16_exec_cfo(cs, t_fwd, 3);
    RtSlot *obg = bp16_exec_cfo(cs, t_bg, 4);
    RtSlot *obu = bp16_exec_cfo(cs, t_bu, 3);
    if (!ofwd || !obg || !obu) return;

    const float *pf = (const float *)ofwd->host_ptr;
    const float *pg = (const float *)obg->host_ptr;
    const float *pu = (const float *)obu->host_ptr;
    for (int i = 0; i < 20; ++i) {
        float g = gate[i];
        if (isnan(g)) {
            if (!isnan(pf[i]) || !isnan(pg[i]) || !isnan(pu[i]))
                bp16_fail(cs, "NaN gate must produce NaN", i, 0);
        } else if (isinf(g) && !signbit(g)) {
            if (!(isinf(pf[i]) && (signbit(pf[i]) == signbit(up[i]))))
                bp16_fail(cs, "+Inf gate fwd mismatch", i, (int64_t)bp16_bits32(pf[i]));
            float want_bg = dout[i] * up[i];
            if (bp16_bits32(pg[i]) != bp16_bits32(want_bg))
                bp16_fail(cs, "+Inf gate bwd_gate mismatch", i, (int64_t)bp16_bits32(pg[i]));
            if (!(isinf(pu[i]) && (signbit(pu[i]) == signbit(dout[i]))))
                bp16_fail(cs, "+Inf gate bwd_up mismatch", i, (int64_t)bp16_bits32(pu[i]));
        } else if (isinf(g) && signbit(g)) {
            if (pf[i] != 0.0f || pg[i] != 0.0f || pu[i] != 0.0f)
                bp16_fail(cs, "-Inf gate must produce 0", i, 0);
        } else {
            if (!isfinite(pf[i]) || !isfinite(pg[i]) || !isfinite(pu[i]))
                bp16_fail(cs, "finite gate produced non-finite", i, 0);
        }
    }
    bp16_reset();
}

static void bp16_check_swiglu_f64(const char *cs) {
    const double qnan = __builtin_nan("");
    const double nqnan = -__builtin_nan("");
    const double gate[12] = {
        -3.0, -1.0, 0.0, 1.0, 3.0, -1000.0, 1000.0, -DBL_MAX, DBL_MAX,
        INFINITY, -INFINITY, qnan
    };
    double g2[14], up[14], dout[14];
    memcpy(g2, gate, sizeof(gate));
    g2[12] = nqnan;
    g2[13] = 0.25;
    for (int i = 0; i < 14; ++i) {
        up[i] = (i & 1) ? -0.5 : 0.5;
        dout[i] = (i % 3 == 0) ? -0.25 : 0.75;
    }
    RtSlot *sg = bp16_f64(g2, 14), *su = bp16_f64(up, 14), *sd = bp16_f64(dout, 14);
    char hg[32], hu[32], hd[32];
    snprintf(hg, sizeof(hg), "%" PRIu64, rt_make_handle((int)(sg - bp16_st->slots), sg->gen));
    snprintf(hu, sizeof(hu), "%" PRIu64, rt_make_handle((int)(su - bp16_st->slots), su->gen));
    snprintf(hd, sizeof(hd), "%" PRIu64, rt_make_handle((int)(sd - bp16_st->slots), sd->gen));

    char vfwd[] = "CPU_SWIGLU_FWD", vbg[] = "CPU_SWIGLU_BWD_GATE", vbu[] = "CPU_SWIGLU_BWD_UP";
    char *t_fwd[] = {vfwd, hg, hu};
    char *t_bg[] = {vbg, hd, hg, hu};
    char *t_bu[] = {vbu, hd, hg};
    RtSlot *ofwd = bp16_exec_cfo(cs, t_fwd, 3);
    RtSlot *obg = bp16_exec_cfo(cs, t_bg, 4);
    RtSlot *obu = bp16_exec_cfo(cs, t_bu, 3);
    if (!ofwd || !obg || !obu) return;

    const double *pf = (const double *)ofwd->host_ptr;
    const double *pg = (const double *)obg->host_ptr;
    const double *pu = (const double *)obu->host_ptr;
    for (int i = 0; i < 14; ++i) {
        double g = g2[i];
        if (isnan(g)) {
            if (!isnan(pf[i]) || !isnan(pg[i]) || !isnan(pu[i]))
                bp16_fail(cs, "NaN gate must produce NaN", i, 0);
        } else if (isinf(g) && !signbit(g)) {
            if (!(isinf(pf[i]) && (signbit(pf[i]) == signbit(up[i]))))
                bp16_fail(cs, "+Inf gate fwd mismatch", i, 0);
            double want_bg = dout[i] * up[i];
            if (bp16_bits64(pg[i]) != bp16_bits64(want_bg))
                bp16_fail(cs, "+Inf gate bwd_gate mismatch", i, 0);
            if (!(isinf(pu[i]) && (signbit(pu[i]) == signbit(dout[i]))))
                bp16_fail(cs, "+Inf gate bwd_up mismatch", i, 0);
        } else if (isinf(g) && signbit(g)) {
            if (pf[i] != 0.0 || pg[i] != 0.0 || pu[i] != 0.0)
                bp16_fail(cs, "-Inf gate must produce 0", i, 0);
        }
    }
    bp16_reset();
}

typedef struct {
    const char *name;
    void (*fn)(const char *);
} Bp16Case;

static const Bp16Case bp16_cases[] = {
    {"gelu-tanh-f32", bp16_check_gelu_f32},
    {"gelu-tanh-f64", bp16_check_gelu_f64},
    {"swiglu-f32", bp16_check_swiglu_f32},
    {"swiglu-f64", bp16_check_swiglu_f64},
};

static int bp16_run_one(const Bp16Case *c) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) {
        printf("[FAIL] %s: fork failed\n", c->name);
        return 1;
    }
    if (pid == 0) {
        bp16_st = (RtState *)calloc(1, sizeof(*bp16_st));
        if (!bp16_st) _exit(2);
        feclearexcept(FE_ALL_EXCEPT);
        if (feenableexcept(BP16_TRAPS) < 0) {
            printf("[FAIL] %s: feenableexcept failed\n", c->name);
            _exit(2);
        }
        bp16_failures = 0;
        c->fn(c->name);
        fflush(stdout);
        _exit(bp16_failures == 0 ? 0 : 1);
    }
    int status = 0;
    if (waitpid(pid, &status, 0) < 0) {
        printf("[FAIL] %s: waitpid failed\n", c->name);
        return 1;
    }
    if (WIFSIGNALED(status)) {
        printf("[FAIL] %s: killed by signal %d\n", c->name, WTERMSIG(status));
        return 1;
    }
    if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) {
        return 1;
    }
    printf("[PASS] %s\n", c->name);
    return 0;
}

int main(int argc, char **argv) {
    int fails = 0;
    size_t nc = sizeof(bp16_cases) / sizeof(bp16_cases[0]);
    if (argc <= 1) {
        for (size_t i = 0; i < nc; ++i) fails += bp16_run_one(&bp16_cases[i]);
    } else {
        for (int a = 1; a < argc; ++a) {
            bool found = false;
            for (size_t i = 0; i < nc; ++i) {
                if (strcmp(argv[a], bp16_cases[i].name) == 0) {
                    fails += bp16_run_one(&bp16_cases[i]);
                    found = true;
                    break;
                }
            }
            if (!found) {
                printf("[FAIL] unknown case: %s\n", argv[a]);
                fails++;
            }
        }
    }
    if (fails == 0) printf("M13_BP_BUG16_DRIVER_OK\n");
    return fails == 0 ? 0 : 1;
}
