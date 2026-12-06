/* tests/ml/fixtures/m13_bp_bug9_driver.c -- BP-Bug9 quantized AllToAllv (QComms INT8) probes, built and run by
 * tests/ml/m13_bp_bug9_recsys_test.aln once per compiler and ISA tier (AVX-512 native, scalar, ASan+UBSan).
 *
 *   driver [case ...]      (no case runs all of them)
 *
 * Every case runs in a forked child with FE_INVALID | FE_OVERFLOW trapping armed, so a SIGFPE fails only that
 * case. Each prints "[PASS] <case>" or "[FAIL] <case>: ..."; the exit status is 0 iff every case passed, and the
 * last line is M13_BP_BUG9_DRIVER_OK on success.
 *
 *   unpack-qnan    rt_dist_quant_unpack_buf on an INT8 wire row whose scale is a quiet NaN (either sign): NaN
 *                  output and no FP exception. Before the fix the extreme-row guard `!(max_prod <= FLT_MAX)`
 *                  compiled to an ordered compare (comisd), raising FE_INVALID (SIGFPE) on the peer-supplied scale.
 *   unpack-sweep   Scales straddling +-FLT_MAX / 255 (both signs, with biases that cancel), plus ordinary rows and
 *                  every SIMD tail length, match an independent reference bit for bit.
 *   finite-scan    rt_dist_check_finite_f32 on rows with a quiet NaN / +-Inf at every position: returns false and
 *                  raises nothing; all-finite rows return true. Before the fix the AVX-512 body folded MINPS / MAXPS
 *                  over the NaN lane first (FE_INVALID), while the scalar build returned false cleanly.
 *   pack-nonfinite rt_dist_quant_pack_buf (INT8) rejects a row with a NaN / +-Inf lane at every position without
 *                  an FP exception (same MINPS / MAXPS defect in its AVX-512 min/max scan), and still packs finite
 *                  rows to the bytes of a pure reference quantizer.
 */
#define _GNU_SOURCE
#define main rt_daemon_main
#include "alien_ml_rt.c"
#undef main

#include <fenv.h>
#include <sys/wait.h>

int feenableexcept(int);

#define BP9_TRAPS (FE_INVALID | FE_OVERFLOW)
#define BP9_MAXD 80

static int bp9_failures;

/* Records one failed expectation of the current case. */
static void bp9_fail(const char *cs, const char *what, int64_t a, int64_t b) {
    printf("[FAIL] %s: %s (%lld, %lld)\n", cs, what, (long long)a, (long long)b);
    bp9_failures++;
}

static uint32_t bp9_bits(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    return u;
}

/* Bitwise equality, with every NaN equal to every NaN (payload selection is unspecified). */
static bool bp9_same(float a, float b) {
    if (isnan(a) || isnan(b)) return isnan(a) && isnan(b);
    return bp9_bits(a) == bp9_bits(b);
}

/* Independent dequantization contract shared with TBE_QUANT_FWD: rows whose largest |255 * scale| is not a
 * finite f32 (or whose scale is NaN) dequantize in double with one rounding, all others use f32 q * s + b. */
static float bp9_ref_deq(unsigned q, float s, float b) {
    double mp = fabs(255.0 * (double)s);
    if (!islessequal(mp, (double)FLT_MAX)) return (float)((double)q * (double)s + (double)b);
    return (float)q * s + b;
}

/* Writes one INT8 wire row: f32 scale, f32 bias, then row_dim codes. */
static void bp9_wire_row(uint8_t *dst, int64_t row_dim, float scale, float bias, uint32_t seed) {
    memcpy(dst, &scale, 4);
    memcpy(dst + 4, &bias, 4);
    for (int64_t d = 0; d < row_dim; ++d) {
        seed = seed * 1103515245u + 12345u;
        dst[8 + d] = (uint8_t)(d == 0 ? 0u : d == 1 ? 255u : (seed >> 16) & 0xffu);
    }
}

/* Unpacks two wire rows of row_dim and checks them against the reference. */
static void bp9_unpack_check(const char *cs, int64_t row_dim, float s0, float b0, float s1, float b1) {
    uint8_t wire[2 * (BP9_MAXD + 8)];
    float out[2 * BP9_MAXD];
    int64_t rb = row_dim + 8;
    bp9_wire_row(wire, row_dim, s0, b0, (uint32_t)row_dim);
    bp9_wire_row(wire + rb, row_dim, s1, b1, (uint32_t)row_dim * 7u + 1u);
    rt_dist_quant_unpack_buf(wire, 2 * row_dim, RT_DIST_Q_INT8, row_dim, out);
    for (int r = 0; r < 2; ++r) {
        float s = r ? s1 : s0, b = r ? b1 : b0;
        for (int64_t d = 0; d < row_dim; ++d) {
            float want = bp9_ref_deq(wire[r * rb + 8 + d], s, b);
            if (!bp9_same(out[r * row_dim + d], want)) bp9_fail(cs, "dequantized value differs at (row_dim, d)", row_dim, d);
        }
    }
}

static void case_unpack_qnan(void) {
    feenableexcept(BP9_TRAPS);
    float qn = __builtin_nanf("");
    for (int64_t D = 1; D <= 40; ++D) {
        bp9_unpack_check("unpack-qnan", D, qn, 1.0f, -qn, -2.0f);
        bp9_unpack_check("unpack-qnan", D, 0.5f, 0.0f, qn, 0.0f);
    }
}

static void case_unpack_sweep(void) {
    feenableexcept(BP9_TRAPS);
    const float edge = FLT_MAX / 255.0f;
    const float scales[] = {edge, nextafterf(edge, 0.0f), nextafterf(edge, INFINITY), 1e36f, 0.25f, 0.0f, -0.0f};
    const int64_t dims[] = {1, 15, 16, 17, 32, 33, 64, 80};
    for (size_t si = 0; si < sizeof(scales) / sizeof(scales[0]); ++si) {
        for (size_t di = 0; di < sizeof(dims) / sizeof(dims[0]); ++di) {
            float s = scales[si];
            /* Biases centred on the code range keep every q * s + b finite; the second row has a negative scale. */
            bp9_unpack_check("unpack-sweep", dims[di], s, -127.5f * s, -s, 127.5f * s + 1.5f);
        }
    }
}

static void case_finite_scan(void) {
    feenableexcept(BP9_TRAPS);
    float buf[BP9_MAXD];
    const float bad[] = {__builtin_nanf(""), -__builtin_nanf(""), INFINITY, -INFINITY};
    for (int64_t n = 1; n <= 70; n += 3) {
        for (int64_t i = 0; i < n; ++i) buf[i] = (float)(i % 9) - 4.0f;
        if (!rt_dist_check_finite_f32(buf, n)) bp9_fail("finite-scan", "finite buffer rejected (n, -)", n, 0);
        for (int64_t p = 0; p < n; ++p) {
            for (size_t k = 0; k < sizeof(bad) / sizeof(bad[0]); ++k) {
                float keep = buf[p];
                buf[p] = bad[k];
                if (rt_dist_check_finite_f32(buf, n)) bp9_fail("finite-scan", "non-finite lane accepted (n, p)", n, p);
                buf[p] = keep;
            }
        }
    }
}

/* Reference INT8 row quantizer for the common case (finite row, 1e-30 < scale and range < 1e30). */
static void bp9_ref_pack_row(const float *row, int64_t D, uint8_t *dst) {
    float mn = row[0], mx = row[0];
    for (int64_t d = 1; d < D; ++d) {
        if (row[d] < mn) mn = row[d];
        if (row[d] > mx) mx = row[d];
    }
    if (mn == 0.0f) mn = 0.0f;
    double range = (double)mx - (double)mn;
    double scale_d = range > 0.0 ? range / 255.0 : 0.0;
    float scale_f = rt_tbe_quant_stored_scale(scale_d, 255.0, mn, mx);
    memcpy(dst, &scale_f, 4);
    memcpy(dst + 4, &mn, 4);
    float inv = (float)(1.0 / scale_d);
    for (int64_t d = 0; d < D; ++d) dst[8 + d] = rt_dist_quant_int8_f32_scalar(row[d], mn, inv);
}

static void case_pack_nonfinite(void) {
    feenableexcept(BP9_TRAPS);
    float row[BP9_MAXD];
    uint8_t got[BP9_MAXD + 8], want[BP9_MAXD + 8];
    const float bad[] = {__builtin_nanf(""), -__builtin_nanf(""), INFINITY, -INFINITY};
    const int64_t dims[] = {1, 15, 16, 17, 31, 32, 48, 63, 80};
    for (size_t di = 0; di < sizeof(dims) / sizeof(dims[0]); ++di) {
        int64_t D = dims[di];
        for (int64_t d = 0; d < D; ++d) row[d] = (float)((d * 37) % 23) * 0.125f - 1.0f;
        if (D > 1) {
            if (!rt_dist_quant_pack_buf(row, D, RT_DIST_Q_INT8, D, got)) {
                bp9_fail("pack-nonfinite", "finite row rejected (D, -)", D, 0);
            } else {
                bp9_ref_pack_row(row, D, want);
                if (memcmp(got, want, (size_t)D + 8u) != 0) bp9_fail("pack-nonfinite", "packed bytes differ (D, -)", D, 0);
            }
        }
        for (int64_t p = 0; p < D; ++p) {
            for (size_t k = 0; k < sizeof(bad) / sizeof(bad[0]); ++k) {
                float keep = row[p];
                row[p] = bad[k];
                if (rt_dist_quant_pack_buf(row, D, RT_DIST_Q_INT8, D, got)) {
                    bp9_fail("pack-nonfinite", "non-finite row packed (D, p)", D, p);
                }
                row[p] = keep;
            }
        }
    }
}

/* ---------------------------------------------------------------- driver -------------------------------------- */

typedef struct {
    const char *name;
    void (*run)(void);
} Bp9Case;

static const Bp9Case bp9_cases[] = {
    {"unpack-qnan", case_unpack_qnan},
    {"unpack-sweep", case_unpack_sweep},
    {"finite-scan", case_finite_scan},
    {"pack-nonfinite", case_pack_nonfinite},
};

/* Runs one case in a child so an FP trap or a sanitizer abort fails only that case. */
static bool bp9_run_case(const Bp9Case *c) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) {
        printf("[FAIL] %s: fork failed\n", c->name);
        return false;
    }
    if (pid == 0) {
        c->run();
        fflush(stdout);
        _exit(bp9_failures ? 1 : 0);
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
    size_t n = sizeof(bp9_cases) / sizeof(bp9_cases[0]);
    int bad = 0;
#if defined(__AVX512F__)
    printf("[INFO] AVX-512F kernels compiled in\n");
#else
    printf("[INFO] no AVX-512F kernels in this build (scalar paths only)\n");
#endif
    for (size_t i = 0; i < n; ++i) {
        bool selected = argc < 2;
        for (int a = 1; a < argc; ++a) selected = selected || strcmp(argv[a], bp9_cases[i].name) == 0;
        if (selected && !bp9_run_case(&bp9_cases[i])) bad++;
    }
    if (bad) {
        printf("%d case(s) failed\n", bad);
        return 1;
    }
    printf("M13_BP_BUG9_DRIVER_OK\n");
    return 0;
}
