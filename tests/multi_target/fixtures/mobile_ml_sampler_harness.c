/* tests/multi_target/fixtures/mobile_ml_sampler_harness.c -- Edge-case and lifecycle checks for the mobile ML sampler
 *
 * Linked by tests/multi_target/mobile_ml_sampler_regress_test.aln with the --lib object of mobile_ml_sampler.aln
 * (generated header sampler.h) and mobile_ml_kernel_bench.c built with -DMOBILE_ML_WITH_ALIEN -DMOBILE_ML_NO_MAIN:
 *   - R61-3: ml_sample_argmax returns the true argmax at extreme temperatures (scaling by 1/temp overflowed to inf
 *     or underflowed to 0 and turned distinct logits into ties that index 0 won), skips NaN logits (a leading NaN
 *     won the whole scan, or its half of the parallel split), and returns -1 when every logit is NaN;
 *   - R61-4: the exported mobile_ml_run_parity() can run again, from any thread: it called alien_lib_shutdown(),
 *     which is final for the process, so a second call failed with "library has been shut down".
 * Prints MOBILE_ML_SAMPLER_HARNESS_OK and exits 0 when every check passes.
 */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "sampler.h"

int mobile_ml_run_parity(void);

enum { WIDE = 128 };

static int g_fail = 0;

/* Records a failure unless ml_sample_argmax(v, n, temp) returns want with no error. */
static void expect_argmax(const double *v, int64_t n, double temp, int64_t want, const char *what) {
    int64_t got = ml_sample_argmax((void *)v, n, temp);
    const char *e = alien_last_error();
    if (got != want || e != NULL) {
        fprintf(stderr, "FAIL argmax %s: got %lld want %lld err=%s\n", what, (long long)got, (long long)want,
                e ? e : "(null)");
        g_fail++;
    }
}

/* Extreme temperatures: positive scaling never changes the winner, whatever 1/temp overflows or underflows to. */
static void check_temperatures(void) {
    const double zero_one[2] = {0.0, 1.0};
    const double huge[2] = {1e300, 2e300};
    const double tiny[2] = {1e-20, 2e-20};
    const double neg[2] = {-2.0, -1.0};
    const double three[3] = {1.0, 2.0, 3.0};
    expect_argmax(zero_one, 2, 1e-320, 1, "[0, 1] at temp 1e-320 (1/temp = inf)");
    expect_argmax(huge, 2, 1e-10, 1, "[1e300, 2e300] at temp 1e-10 (both scale to inf)");
    expect_argmax(tiny, 2, 1e308, 1, "[1e-20, 2e-20] at temp 1e308 (both scale to 0)");
    expect_argmax(neg, 2, INFINITY, 1, "[-2, -1] at temp +inf (1/temp = 0)");
    expect_argmax(neg, 2, NAN, 1, "[-2, -1] at temp NaN (greedy)");
    expect_argmax(neg, 2, -1.0, 1, "[-2, -1] at temp -1 (greedy)");
    expect_argmax(three, 3, 0.7, 2, "[1, 2, 3] at temp 0.7");
    expect_argmax(three, 3, 0.0, 2, "[1, 2, 3] greedy");
}

/* NaN logits never win, ties keep the lowest index, and an all-NaN or empty input returns -1. */
static void check_nan_ties_and_sizes(void) {
    const double lead_nan[3] = {NAN, 1.0, 2.0};
    const double mid_nan[3] = {1.0, NAN, 2.0};
    const double all_nan[2] = {NAN, NAN};
    const double neg_inf[2] = {-INFINITY, -INFINITY};
    const double nan_ninf[2] = {NAN, -INFINITY};
    const double tie[3] = {3.0, 3.0, 1.0};
    expect_argmax(lead_nan, 3, 0.0, 2, "[NaN, 1, 2]");
    expect_argmax(mid_nan, 3, 0.0, 2, "[1, NaN, 2]");
    expect_argmax(all_nan, 2, 0.0, -1, "[NaN, NaN]");
    expect_argmax(neg_inf, 2, 0.0, 0, "[-inf, -inf]");
    expect_argmax(nan_ninf, 2, 0.0, 1, "[NaN, -inf]");
    expect_argmax(tie, 3, 0.0, 0, "[3, 3, 1] tie");
    expect_argmax(tie, 0, 0.0, -1, "vocab_size 0");
    expect_argmax(tie, -3, 0.0, -1, "vocab_size -3");
    int64_t got = ml_sample_argmax(NULL, 10, 0.0);
    const char *e = alien_last_error();
    if (got != 0 || e == NULL || strstr(e, "null pointer") == NULL) {
        fprintf(stderr, "FAIL argmax NULL logits: got %lld err=%s\n", (long long)got, e ? e : "(null)");
        g_fail++;
    }
}

/* The parallel path (vocab_size >= 64 splits the scan in two halves). */
static void check_wide(void) {
    double v[WIDE];
    for (int i = 0; i < WIDE; ++i) v[i] = (i == 100) ? 2e300 : 1e300;
    expect_argmax(v, WIDE, 1e-10, 100, "128 logits, [100] = 2e300, temp 1e-10");
    for (int i = 0; i < WIDE; ++i) v[i] = 0.5 * (double)i;
    v[0] = NAN;
    expect_argmax(v, WIDE, 0.0, WIDE - 1, "128 logits, leading NaN in the left half");
    for (int i = 0; i < WIDE; ++i) v[i] = (i < WIDE / 2) ? NAN : -1.0;
    expect_argmax(v, WIDE, 0.0, WIDE / 2, "128 logits, NaN left half");
    for (int i = 0; i < WIDE; ++i) v[i] = NAN;
    expect_argmax(v, WIDE, 0.0, -1, "128 NaN logits");
    for (int i = 0; i < WIDE; ++i) v[i] = (i == 10 || i == 100) ? 7.0 : 1.0;
    expect_argmax(v, WIDE, 0.0, 10, "128 logits, tie across halves");
}

/* Thread body: one more parity run from a thread the Alien runtime has not seen yet. */
static void *parity_thread(void *arg) {
    *(int *)arg = mobile_ml_run_parity();
    return NULL;
}

/* mobile_ml_run_parity() twice on this thread and once on another one: every run must pass. */
static void check_parity_rerun(void) {
    int first = mobile_ml_run_parity();
    int second = mobile_ml_run_parity();
    int third = -1;
    pthread_t th;
    if (pthread_create(&th, NULL, parity_thread, &third) == 0) pthread_join(th, NULL);
    if (first != 0 || second != 0 || third != 0) {
        fprintf(stderr, "FAIL mobile_ml_run_parity reruns: first=%d second=%d thread=%d\n", first, second, third);
        g_fail++;
    }
}

int main(void) {
    if (alien_lib_init() != 0) {
        fprintf(stderr, "FAIL alien_lib_init: %s\n", alien_last_error() ? alien_last_error() : "(null)");
        return 1;
    }
    check_temperatures();
    check_nan_ties_and_sizes();
    check_wide();
    check_parity_rerun();
    int det = alien_lib_thread_detach();
    int shut = alien_lib_shutdown();
    if (det != 0 || shut != 0) {
        fprintf(stderr, "FAIL detach=%d shutdown=%d\n", det, shut);
        g_fail++;
    }
    if (g_fail != 0) {
        fprintf(stderr, "mobile ML sampler harness: %d failure(s)\n", g_fail);
        return 1;
    }
    printf("MOBILE_ML_SAMPLER_HARNESS_OK\n");
    return 0;
}
