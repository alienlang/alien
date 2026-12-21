/* -------------------------------------------------------------------------
 * Full live Apple Silicon Metal GPU verification driver for the 18 kernels in
 * ext/ml/rt_metal_ops.{h,m} (including the simdgroup_matrix GEMM fast path and
 * the add / embed / cast / strided-copy decode kernels), cross-checked against
 * exact FP64 scalar references and the AArch64 NEON/SDOT CPU kernels in
 * ext/ml/rt_neon_ops.h.
 *
 * Written in plain C11 (valid Objective-C) so the same file builds as:
 *   macOS:  clang -fobjc-arc -O2 -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror \
 *             -DALIEN_ML_HAVE_GENERATED_MSL -I. -Iext/ml -Iext/ml/build tests/ml/fixtures/m13_metal_full_driver.m ext/ml/rt_metal_ops.m \
 *             -framework Metal -framework Foundation -lm
 *   Linux:  cc -x c -std=c11 -O2 -Wall -Wextra -Werror -I. -Iext/ml \
 *             tests/ml/fixtures/m13_metal_full_driver.m -lm
 *
 * Usage: m13_metal_full_driver [--bench] [--dump-msl PATH]
 *   - Every CPU-side reference and NEON parity check runs on every host.
 *   - Without a Metal device (non-Apple host or headless VM) the GPU checks are
 *     skipped, METAL_SKIP_NO_DEVICE is printed, and the exit code is 0.
 *   - --bench prints Metal vs NEON timings (simdgroup_matrix vs 16x16 GEMM 512/1024/2048,
 *     Q8_0/Q4_G32 GEMV at the Llama-3-8B decode shapes N=4096/14336 K=4096, SDPA H=32 Hkv=8
 *     D=128 decode Sq=1 Sk=2048 and prefill Sq=128 Sk=1024).
 *   - --dump-msl PATH writes rt_metal_msl_source() for offline `metal -c` checks.
 * Prints M13_METAL_FULL_DRIVER_PASSED on success; exits 1 on any failure.
 * ------------------------------------------------------------------------- */

#if !defined(__APPLE__) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include <float.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "ext/ml/rt_metal_ops.h"
#include "ext/ml/rt_neon_ops.h"

/* -------------------------------------------------------------------------
 * 0. Bookkeeping, RNG, timing, IEEE FP16 host conversion
 * ------------------------------------------------------------------------- */

static RtMetalCtx *g_ctx = NULL;
static long g_checks = 0;
static long g_failures = 0;
static uint64_t g_rng = 0x9E3779B97F4A7C15ull;

static void fail_msg(const char *tag, const char *msg) {
    fprintf(stderr, "[FAIL] %s: %s\n", tag, msg ? msg : "");
    g_failures++;
}

static void die(const char *tag, const char *msg) {
    fprintf(stderr, "[FATAL] %s: %s\n", tag, msg ? msg : "");
    exit(1);
}

static void *xmalloc(size_t n) {
    void *p = malloc(n ? n : 1u);
    if (!p) die("malloc", "out of host memory");
    return p;
}

static uint64_t rng_next(void) {
    g_rng ^= g_rng << 13;
    g_rng ^= g_rng >> 7;
    g_rng ^= g_rng << 17;
    return g_rng;
}

/* Uniform float in [-1, 1). */
static float frand(void) {
    return (float)((double)(rng_next() >> 40) / (double)(1ull << 23) - 1.0);
}

static void fill_rand(float *x, size_t n, float scale) {
    for (size_t i = 0; i < n; ++i) x[i] = frand() * scale;
}

static double now_s(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

static uint32_t f32_bits(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    return u;
}

static float bits_f32(uint32_t u) {
    float f;
    memcpy(&f, &u, sizeof(f));
    return f;
}

/* IEEE-754 binary32 -> binary16 with round-to-nearest-even (subnormals, Inf, NaN). */
static uint16_t f32_to_f16(float f) {
    uint32_t x = f32_bits(f);
    uint32_t sign = (x >> 16) & 0x8000u;
    uint32_t ax = x & 0x7fffffffu;
    if (ax > 0x7f800000u) return (uint16_t)(sign | 0x7e00u | ((ax >> 13) & 0x3ffu));
    if (ax >= 0x477ff000u) return (uint16_t)(sign | 0x7c00u);
    if (ax < 0x38800000u) {
        if (ax < 0x33000000u) return (uint16_t)sign;
        uint32_t e = ax >> 23;
        uint32_t m = (ax & 0x7fffffu) | 0x800000u;
        uint32_t shift = 126u - e;
        uint32_t q = m >> shift;
        uint32_t rem = m & ((1u << shift) - 1u);
        uint32_t halfv = 1u << (shift - 1u);
        if (rem > halfv || (rem == halfv && (q & 1u) != 0u)) q++;
        return (uint16_t)(sign | q);
    }
    uint32_t h = (ax - 0x38000000u) >> 13;
    uint32_t rem = ax & 0x1fffu;
    if (rem > 0x1000u || (rem == 0x1000u && (h & 1u) != 0u)) h++;
    return (uint16_t)(sign | h);
}

/* Random binary16 input kept out of the subnormal range so GPU denormal flushing cannot matter. */
static uint16_t f16_rand(float scale) {
    float v = frand() * scale;
    if (fabsf(v) < 1e-3f) v = (v < 0.0f) ? -1e-3f : 1e-3f;
    return f32_to_f16(v);
}

static float f16_to_f32(uint16_t h) {
    uint32_t sign = ((uint32_t)h & 0x8000u) << 16;
    uint32_t e = ((uint32_t)h >> 10) & 0x1fu;
    uint32_t m = (uint32_t)h & 0x3ffu;
    if (e == 0u) {
        float v = (float)m * 5.9604644775390625e-8f;
        return (sign != 0u) ? -v : v;
    }
    if (e == 31u) return bits_f32(sign | 0x7f800000u | (m << 13));
    return bits_f32(sign | ((e + 112u) << 23) | (m << 13));
}

/* Worst-case relative error factor for an n-term FP32 fma accumulation (2x safety). */
static double gam(size_t n) {
    return 2.0 * (double)(n + 2u) * 5.9604644775390625e-8;
}

/* Compares got against an FP64 reference: NaN must match NaN, Inf must match the
 * same Inf, otherwise |got - ref| <= atol + rtol * |ref| + bound[i]. */
static void check_arr(const char *tag, const float *got, const double *ref, const double *bound,
                      size_t n, double atol, double rtol) {
    size_t bad = 0, first = 0;
    double max_err = 0.0;
    for (size_t i = 0; i < n; ++i) {
        double g = (double)got[i], r = ref[i];
        bool ok;
        if (isnan(r)) {
            ok = isnan(g);
        } else if (isinf(r)) {
            ok = (g == r);
        } else if (!isfinite(g)) {
            ok = false;
        } else {
            double err = fabs(g - r);
            if (err > max_err) max_err = err;
            ok = err <= atol + rtol * fabs(r) + (bound ? bound[i] : 0.0);
        }
        if (!ok) {
            if (bad == 0) first = i;
            bad++;
        }
    }
    g_checks++;
    if (bad != 0) {
        fprintf(stderr, "[FAIL] %s: %zu/%zu mismatches (first idx=%zu got=%.9g ref=%.9g) max_err=%.3g\n",
                tag, bad, n, first, (double)got[first], ref[first], max_err);
        g_failures++;
    }
}

static void expect_status(const char *tag, RtMetalStatus got, RtMetalStatus want) {
    g_checks++;
    if (got != want) {
        fprintf(stderr, "[FAIL] %s: status %d, expected %d (%s)\n", tag, (int)got, (int)want,
                g_ctx ? rt_metal_last_error(g_ctx) : "no ctx");
        g_failures++;
    }
}

/* Prints a section verdict: [PASS] only when no failure was recorded since mark. */
static void section(long mark, const char *msg) {
    printf("%s %s%s\n", g_failures == mark ? "[PASS]" : "[FAIL]", msg,
           g_ctx ? "" : " [CPU ref + NEON only; Metal skipped]");
}

/* -------------------------------------------------------------------------
 * 1. Metal buffer helpers (all fatal on infrastructure failure)
 * ------------------------------------------------------------------------- */

static uint64_t gnew(const void *src, size_t bytes) {
    uint64_t h = 0;
    RtMetalStatus st = rt_metal_alloc(g_ctx, bytes, &h);
    if (st != RT_METAL_OK || h == 0) die("rt_metal_alloc", rt_metal_last_error(g_ctx));
    if (src && bytes) {
        st = rt_metal_upload(g_ctx, h, src, bytes);
        if (st != RT_METAL_OK) die("rt_metal_upload", rt_metal_last_error(g_ctx));
    }
    return h;
}

static void gget(uint64_t h, void *dst, size_t bytes) {
    if (rt_metal_download(g_ctx, h, dst, bytes) != RT_METAL_OK) {
        die("rt_metal_download", rt_metal_last_error(g_ctx));
    }
}

static void gfree(uint64_t h) {
    if (rt_metal_free(g_ctx, h) != RT_METAL_OK) die("rt_metal_free", "free failed");
}

/* -------------------------------------------------------------------------
 * 2. FP64 scalar references
 * ------------------------------------------------------------------------- */

/* C[M,N] = op(A) op(B) with A [M,K] ([K,M] if ta), B [K,N] ([N,K] if tb); bound = gamma_K * sum|ab|. */
static void ref_gemm(const float *A, const float *B, size_t M, size_t N, size_t K,
                     bool ta, bool tb, double *ref, double *bound) {
    for (size_t m = 0; m < M; ++m) {
        for (size_t n = 0; n < N; ++n) {
            double s = 0.0, as = 0.0;
            for (size_t k = 0; k < K; ++k) {
                double a = ta ? (double)A[k * M + m] : (double)A[m * K + k];
                double b = tb ? (double)B[n * K + k] : (double)B[k * N + n];
                s += a * b;
                as += fabs(a * b);
            }
            ref[m * N + n] = s;
            bound[m * N + n] = gam(K) * as;
        }
    }
}

static double ref_silu(double x) {
    if (isnan(x)) return x;
    if (isinf(x)) return (x < 0.0) ? 0.0 : x;
    if (x >= 0.0) return x / (1.0 + exp(-x));
    double e = exp(x);
    return x * e / (1.0 + e);
}

static void ref_softmax(const float *x, double *y, size_t rows, size_t D) {
    for (size_t r = 0; r < rows; ++r) {
        const float *xr = x + r * D;
        double m = -INFINITY;
        bool nan_row = false;
        for (size_t j = 0; j < D; ++j) {
            if (isnan(xr[j])) nan_row = true;
            else if ((double)xr[j] > m) m = (double)xr[j];
        }
        if (nan_row || !isfinite(m)) {
            for (size_t j = 0; j < D; ++j) y[r * D + j] = NAN;
            continue;
        }
        double sum = 0.0;
        for (size_t j = 0; j < D; ++j) sum += exp((double)xr[j] - m);
        for (size_t j = 0; j < D; ++j) y[r * D + j] = exp((double)xr[j] - m) / sum;
    }
}

static void ref_rmsnorm(const float *x, const float *w, double *y, size_t rows, size_t D, float eps) {
    for (size_t r = 0; r < rows; ++r) {
        double ss = 0.0;
        for (size_t j = 0; j < D; ++j) ss += (double)x[r * D + j] * (double)x[r * D + j];
        double inv = 1.0 / sqrt(ss / (double)D + (double)eps);
        for (size_t j = 0; j < D; ++j) {
            double v = (double)x[r * D + j] * inv;
            y[r * D + j] = w ? v * (double)w[j] : v;
        }
    }
}

static void ref_rope(const float *x, const float *c, const float *s, double *y,
                     size_t rows, size_t S, size_t D, bool bwd) {
    size_t half = D / 2u;
    for (size_t r = 0; r < rows; ++r) {
        size_t p = r % S;
        for (size_t k = 0; k < half; ++k) {
            double x1 = x[r * D + k], x2 = x[r * D + half + k];
            double cc = c[p * half + k], sn = s[p * half + k];
            y[r * D + k] = bwd ? (x1 * cc + x2 * sn) : (x1 * cc - x2 * sn);
            y[r * D + half + k] = bwd ? (x2 * cc - x1 * sn) : (x1 * sn + x2 * cc);
        }
    }
}

typedef struct {
    size_t B, H, Hkv, Sq, Sk, D;
    float scale;
    bool causal;
} SdpaShape;

static size_t sdpa_k_limit(const SdpaShape *sh, size_t qi) {
    if (!sh->causal) return sh->Sk;
    size_t lim = qi + sh->Sk + 1u;
    if (lim <= sh->Sq) return 0;
    lim -= sh->Sq;
    return lim > sh->Sk ? sh->Sk : lim;
}

/* Exact row softmax attention in FP64 (bottom-right causal, GQA h -> h / (H / Hkv)). */
static void ref_sdpa(const SdpaShape *sh, const float *Q, const float *K, const float *V, double *O) {
    size_t D = sh->D, gqa = sh->H / sh->Hkv;
    double *sc = (double *)xmalloc((sh->Sk ? sh->Sk : 1u) * sizeof(double));
    for (size_t b = 0; b < sh->B; ++b) {
        for (size_t h = 0; h < sh->H; ++h) {
            size_t bh = b * sh->H + h, bkv = b * sh->Hkv + h / gqa;
            for (size_t qi = 0; qi < sh->Sq; ++qi) {
                const float *q = Q + (bh * sh->Sq + qi) * D;
                double *o = O + (bh * sh->Sq + qi) * D;
                size_t kl = sdpa_k_limit(sh, qi);
                double m = -INFINITY;
                bool bad = false;
                for (size_t j = 0; j < kl; ++j) {
                    const float *k = K + (bkv * sh->Sk + j) * D;
                    double dot = 0.0;
                    for (size_t d = 0; d < D; ++d) dot += (double)q[d] * (double)k[d];
                    sc[j] = dot * (double)sh->scale;
                    if (isnan(sc[j])) bad = true;
                    else if (sc[j] > m) m = sc[j];
                }
                if (kl == 0) {
                    for (size_t d = 0; d < D; ++d) o[d] = 0.0;
                    continue;
                }
                if (bad || !isfinite(m)) {
                    for (size_t d = 0; d < D; ++d) o[d] = NAN;
                    continue;
                }
                double l = 0.0;
                for (size_t d = 0; d < D; ++d) o[d] = 0.0;
                for (size_t j = 0; j < kl; ++j) {
                    double p = exp(sc[j] - m);
                    const float *v = V + (bkv * sh->Sk + j) * D;
                    l += p;
                    for (size_t d = 0; d < D; ++d) o[d] += p * (double)v[d];
                }
                for (size_t d = 0; d < D; ++d) o[d] /= l;
            }
        }
    }
    free(sc);
}

/* NEON CPU SDPA via the single-head PagedAttention kernel with one block of Sk keys per batch. */
static void neon_sdpa(const SdpaShape *sh, const float *Q, const float *K, const float *V, float *O) {
    size_t D = sh->D, gqa = sh->H / sh->Hkv;
    for (size_t b = 0; b < sh->B; ++b) {
        int32_t phys = (int32_t)b;
        for (size_t h = 0; h < sh->H; ++h) {
            size_t bh = b * sh->H + h;
            for (size_t qi = 0; qi < sh->Sq; ++qi) {
                rt_neon_paged_attn_head_f32(Q + (bh * sh->Sq + qi) * D, K, V, &phys,
                                            (int64_t)sh->Hkv, (int64_t)(h / gqa),
                                            (int64_t)(sh->Sk ? sh->Sk : 1u), (int64_t)D,
                                            (int64_t)sdpa_k_limit(sh, qi), sh->scale,
                                            O + (bh * sh->Sq + qi) * D);
            }
        }
    }
}

/* -------------------------------------------------------------------------
 * 3. Host self-tests (FP16 conversion)
 * ------------------------------------------------------------------------- */

static void test_f16_host(void) {
    for (uint32_t h = 0; h < 0x10000u; ++h) {
        uint16_t hv = (uint16_t)h;
        float f = f16_to_f32(hv);
        if (isnan(f)) continue;
        if (f32_to_f16(f) != hv) {
            fail_msg("f16_roundtrip", "binary16 -> binary32 -> binary16 not exact");
            return;
        }
    }
    struct { float f; uint16_t h; } cases[] = {
        { 1.0f, 0x3c00u }, { -2.0f, 0xc000u }, { 65504.0f, 0x7bffu }, { 65520.0f, 0x7c00u },
        { 65519.996f, 0x7bffu }, { 5.9604644775390625e-8f, 0x0001u }, { 2.98023223876953125e-8f, 0x0000u },
        { 2.98023259e-8f, 0x0001u }, { 1.0009765625f, 0x3c01u }, { 1.00048828125f, 0x3c00u },
        { 1.00146484375f, 0x3c02u }, { 6.103515625e-5f, 0x0400u }, { -0.0f, 0x8000u }
    };
    for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
        if (f32_to_f16(cases[i].f) != cases[i].h) {
            fprintf(stderr, "[FAIL] f16_cases: %.9g -> 0x%04x expected 0x%04x\n",
                    (double)cases[i].f, f32_to_f16(cases[i].f), cases[i].h);
            g_failures++;
        }
    }
    if (f32_to_f16(INFINITY) != 0x7c00u || f16_to_f32(0xfc00u) != -INFINITY ||
        !isnan(f16_to_f32(f32_to_f16(NAN)))) {
        fail_msg("f16_special", "Inf/NaN conversion mismatch");
    }
    g_checks++;
    printf("%s IEEE binary16 host conversion (65536 exhaustive round-trips + RNE ties)\n",
           g_failures == 0 ? "[PASS]" : "[FAIL]");
}

/* -------------------------------------------------------------------------
 * 4. GEMM / GEMV (FP32 + FP16)
 * ------------------------------------------------------------------------- */

static void test_gemm_f32_shape(size_t M, size_t N, size_t K, bool ta, bool tb) {
    char tag[96];
    float *A = (float *)xmalloc(M * K * sizeof(float));
    float *B = (float *)xmalloc(K * N * sizeof(float));
    float *C = (float *)xmalloc(M * N * sizeof(float));
    double *ref = (double *)xmalloc(M * N * sizeof(double));
    double *bnd = (double *)xmalloc(M * N * sizeof(double));
    fill_rand(A, M * K, 1.0f);
    fill_rand(B, K * N, 1.0f);
    ref_gemm(A, B, M, N, K, ta, tb, ref, bnd);
    rt_neon_gemm_f32(A, B, C, (int64_t)M, (int64_t)N, (int64_t)K, ta, tb);
    snprintf(tag, sizeof(tag), "neon_gemm_f32 %zux%zux%zu ta=%d tb=%d", M, N, K, ta, tb);
    check_arr(tag, C, ref, bnd, M * N, 1e-6, 0.0);
    if (g_ctx) {
        uint64_t ha = gnew(A, M * K * sizeof(float)), hb = gnew(B, K * N * sizeof(float));
        uint64_t hc = gnew(NULL, M * N * sizeof(float));
        snprintf(tag, sizeof(tag), "metal_gemm_f32 %zux%zux%zu ta=%d tb=%d", M, N, K, ta, tb);
        expect_status(tag, rt_metal_gemm_f32(g_ctx, ha, hb, hc, (uint32_t)M, (uint32_t)N,
                                             (uint32_t)K, ta, tb), RT_METAL_OK);
        memset(C, 0xff, M * N * sizeof(float));
        gget(hc, C, M * N * sizeof(float));
        check_arr(tag, C, ref, bnd, M * N, 1e-6, 0.0);
        gfree(ha); gfree(hb); gfree(hc);
    }
    free(A); free(B); free(C); free(ref); free(bnd);
}

static void test_gemm_f16_shape(size_t M, size_t N, size_t K, bool ta, bool tb) {
    char tag[96];
    uint16_t *Ah = (uint16_t *)xmalloc(M * K * sizeof(uint16_t));
    uint16_t *Bh = (uint16_t *)xmalloc(K * N * sizeof(uint16_t));
    uint16_t *Ch = (uint16_t *)xmalloc(M * N * sizeof(uint16_t));
    float *A = (float *)xmalloc(M * K * sizeof(float));
    float *B = (float *)xmalloc(K * N * sizeof(float));
    float *C = (float *)xmalloc(M * N * sizeof(float));
    double *ref = (double *)xmalloc(M * N * sizeof(double));
    double *bnd = (double *)xmalloc(M * N * sizeof(double));
    for (size_t i = 0; i < M * K; ++i) { Ah[i] = f16_rand(2.0f); A[i] = f16_to_f32(Ah[i]); }
    for (size_t i = 0; i < K * N; ++i) { Bh[i] = f16_rand(2.0f); B[i] = f16_to_f32(Bh[i]); }
    ref_gemm(A, B, M, N, K, ta, tb, ref, bnd);
    /* FP32 accumulation then one RNE rounding to binary16 (<= 2^-11 relative), plus the binary16
     * min-normal 2^-14 absolute slack in case the GPU flushes binary16 subnormal outputs. */
    for (size_t i = 0; i < M * N; ++i) bnd[i] += fabs(ref[i]) * 4.8828125e-4 + 6.103515625e-5;
    for (size_t i = 0; i < M * N; ++i) C[i] = f16_to_f32(f32_to_f16((float)ref[i]));
    snprintf(tag, sizeof(tag), "host_f16_round %zux%zux%zu", M, N, K);
    check_arr(tag, C, ref, bnd, M * N, 0.0, 0.0);
    if (g_ctx) {
        uint64_t ha = gnew(Ah, M * K * 2u), hb = gnew(Bh, K * N * 2u), hc = gnew(NULL, M * N * 2u);
        snprintf(tag, sizeof(tag), "metal_gemm_f16 %zux%zux%zu ta=%d tb=%d", M, N, K, ta, tb);
        expect_status(tag, rt_metal_gemm_f16(g_ctx, ha, hb, hc, (uint32_t)M, (uint32_t)N,
                                             (uint32_t)K, ta, tb), RT_METAL_OK);
        gget(hc, Ch, M * N * 2u);
        for (size_t i = 0; i < M * N; ++i) C[i] = f16_to_f32(Ch[i]);
        check_arr(tag, C, ref, bnd, M * N, 0.0, 0.0);
        gfree(ha); gfree(hb); gfree(hc);
    }
    free(Ah); free(Bh); free(Ch); free(A); free(B); free(C); free(ref); free(bnd);
}

static void test_gemv_shape(size_t N, size_t K, bool tb, bool f16) {
    char tag[96];
    float *a = (float *)xmalloc(K * sizeof(float));
    float *B = (float *)xmalloc(N * K * sizeof(float));
    float *y = (float *)xmalloc(N * sizeof(float));
    uint16_t *ah = (uint16_t *)xmalloc(K * 2u), *Bh = (uint16_t *)xmalloc(N * K * 2u);
    uint16_t *yh = (uint16_t *)xmalloc(N * 2u);
    double *ref = (double *)xmalloc(N * sizeof(double)), *bnd = (double *)xmalloc(N * sizeof(double));
    fill_rand(a, K, 1.0f);
    fill_rand(B, N * K, 1.0f);
    if (f16) {
        for (size_t i = 0; i < K; ++i) { ah[i] = f16_rand(1.0f); a[i] = f16_to_f32(ah[i]); }
        for (size_t i = 0; i < N * K; ++i) { Bh[i] = f16_rand(1.0f); B[i] = f16_to_f32(Bh[i]); }
    }
    ref_gemm(a, B, 1u, N, K, false, tb, ref, bnd);
    if (f16) {
        for (size_t i = 0; i < N; ++i) bnd[i] += fabs(ref[i]) * 4.8828125e-4 + 6.103515625e-5;
    } else {
        rt_neon_gemv_f32(a, B, y, (int64_t)N, (int64_t)K, tb);
        snprintf(tag, sizeof(tag), "neon_gemv_f32 N=%zu K=%zu tb=%d", N, K, tb);
        check_arr(tag, y, ref, bnd, N, 1e-6, 0.0);
    }
    if (g_ctx) {
        size_t es = f16 ? 2u : 4u;
        uint64_t ha = gnew(f16 ? (const void *)ah : (const void *)a, K * es);
        uint64_t hb = gnew(f16 ? (const void *)Bh : (const void *)B, N * K * es);
        uint64_t hy = gnew(NULL, N * es);
        snprintf(tag, sizeof(tag), "metal_gemv_%s N=%zu K=%zu tb=%d", f16 ? "f16" : "f32", N, K, tb);
        RtMetalStatus st = f16 ? rt_metal_gemv_f16(g_ctx, ha, hb, hy, (uint32_t)N, (uint32_t)K, tb)
                               : rt_metal_gemv_f32(g_ctx, ha, hb, hy, (uint32_t)N, (uint32_t)K, tb);
        expect_status(tag, st, RT_METAL_OK);
        if (f16) {
            gget(hy, yh, N * 2u);
            for (size_t i = 0; i < N; ++i) y[i] = f16_to_f32(yh[i]);
        } else {
            gget(hy, y, N * 4u);
        }
        check_arr(tag, y, ref, bnd, N, 1e-6, 0.0);
        gfree(ha); gfree(hb); gfree(hy);
    }
    free(a); free(B); free(y); free(ah); free(Bh); free(yh); free(ref); free(bnd);
}

static void test_gemm_gemv_all(void) {
    long mark = g_failures;
    static const size_t shapes32[][3] = { {64, 64, 64}, {17, 33, 65}, {1, 1, 1}, {5, 70, 3}, {33, 16, 17} };
    for (size_t s = 0; s < sizeof(shapes32) / sizeof(shapes32[0]); ++s) {
        for (int t = 0; t < 4; ++t) {
            test_gemm_f32_shape(shapes32[s][0], shapes32[s][1], shapes32[s][2], (t & 1) != 0, (t & 2) != 0);
        }
    }
    section(mark, "gemm_f32 NN/NT/TN/TT (64^3, 17x33x65, 1x1x1, 5x70x3, 33x16x17)");
    mark = g_failures;
    static const size_t shapes16[][3] = { {19, 29, 47}, {64, 64, 64}, {3, 1, 33} };
    for (size_t s = 0; s < sizeof(shapes16) / sizeof(shapes16[0]); ++s) {
        for (int t = 0; t < 4; ++t) {
            test_gemm_f16_shape(shapes16[s][0], shapes16[s][1], shapes16[s][2], (t & 1) != 0, (t & 2) != 0);
        }
    }
    section(mark, "gemm_f16 NN/NT/TN/TT (19x29x47, 64^3, 3x1x33; FP32 acc + RNE binary16)");
    mark = g_failures;
    static const size_t gv[][2] = { {37, 131}, {1, 1}, {130, 33}, {4, 1000} };
    for (size_t s = 0; s < sizeof(gv) / sizeof(gv[0]); ++s) {
        for (int t = 0; t < 2; ++t) {
            test_gemv_shape(gv[s][0], gv[s][1], t != 0, false);
            test_gemv_shape(gv[s][0], gv[s][1], t != 0, true);
        }
    }
    section(mark, "gemv_f32 / gemv_f16 trans_b=false/true (N=37 K=131, 1x1, 130x33, 4x1000)");
}

/* -------------------------------------------------------------------------
 * 5. Q8_0 and Q4_G32 dequant-GEMV
 * ------------------------------------------------------------------------- */

static void test_q8_shape(size_t N, size_t K) {
    char tag[96];
    float *a = (float *)xmalloc(K * sizeof(float)), *s = (float *)xmalloc(N * sizeof(float));
    float *y = (float *)xmalloc(N * sizeof(float));
    int8_t *w = (int8_t *)xmalloc(N * K);
    double *ref = (double *)xmalloc(N * sizeof(double)), *bnd = (double *)xmalloc(N * sizeof(double));
    fill_rand(a, K, 1.0f);
    for (size_t i = 0; i < N * K; ++i) w[i] = (int8_t)((int)((rng_next() >> 32) % 256u) - 128);
    for (size_t n = 0; n < N; ++n) s[n] = 0.001f + 0.02f * (frand() + 1.0f);
    for (size_t n = 0; n < N; ++n) {
        double acc = 0.0, as = 0.0;
        for (size_t k = 0; k < K; ++k) {
            acc += (double)a[k] * (double)w[n * K + k];
            as += fabs((double)a[k] * (double)w[n * K + k]);
        }
        ref[n] = acc * (double)s[n];
        bnd[n] = gam(K + 1u) * as * (double)s[n];
    }
    rt_neon_q8_0_gemv_f32(a, w, s, y, (int64_t)N, (int64_t)K);
    snprintf(tag, sizeof(tag), "neon_q8_0_gemv N=%zu K=%zu", N, K);
    check_arr(tag, y, ref, bnd, N, 1e-6, 0.0);
    if (g_ctx) {
        uint64_t ha = gnew(a, K * 4u), hw = gnew(w, N * K), hs = gnew(s, N * 4u), hy = gnew(NULL, N * 4u);
        snprintf(tag, sizeof(tag), "metal_q8_0_gemv N=%zu K=%zu", N, K);
        expect_status(tag, rt_metal_q8_0_gemv(g_ctx, ha, hw, hs, hy, (uint32_t)N, (uint32_t)K), RT_METAL_OK);
        gget(hy, y, N * 4u);
        check_arr(tag, y, ref, bnd, N, 1e-6, 0.0);
        gfree(ha); gfree(hw); gfree(hs); gfree(hy);
    }
    free(a); free(s); free(y); free(w); free(ref); free(bnd);
}

/* Q4 packing: element k of row n lives in byte n*K/2 + k/2, low nibble for even k, high
 * nibble for odd k, value = nibble - 8, matching rt_neon_ops.h and rt_metal_ops.h. */
static void test_q4_shape(size_t N, size_t K, size_t gs) {
    char tag[96];
    size_t ng = K / gs;
    float *a = (float *)xmalloc(K * 4u), *s = (float *)xmalloc(N * ng * 4u), *y = (float *)xmalloc(N * 4u);
    int8_t *q = (int8_t *)xmalloc(N * K);
    uint8_t *w = (uint8_t *)xmalloc(N * K / 2u);
    double *ref = (double *)xmalloc(N * sizeof(double)), *bnd = (double *)xmalloc(N * sizeof(double));
    fill_rand(a, K, 1.0f);
    for (size_t i = 0; i < N * K; ++i) q[i] = (int8_t)((int)((rng_next() >> 32) % 16u) - 8);
    for (size_t i = 0; i < N * ng; ++i) s[i] = 0.01f + 0.05f * (frand() + 1.0f);
    for (size_t n = 0; n < N; ++n) {
        for (size_t k = 0; k < K; k += 2u) {
            uint8_t lo = (uint8_t)(q[n * K + k] + 8), hi = (uint8_t)(q[n * K + k + 1u] + 8);
            w[n * (K / 2u) + k / 2u] = (uint8_t)(lo | (uint8_t)(hi << 4));
        }
    }
    for (size_t n = 0; n < N; ++n) {
        double tot = 0.0, as = 0.0;
        for (size_t g = 0; g < ng; ++g) {
            double gacc = 0.0, gabs = 0.0;
            for (size_t k = g * gs; k < (g + 1u) * gs; ++k) {
                gacc += (double)a[k] * (double)q[n * K + k];
                gabs += fabs((double)a[k] * (double)q[n * K + k]);
            }
            tot += gacc * (double)s[n * ng + g];
            as += gabs * (double)s[n * ng + g];
        }
        ref[n] = tot;
        bnd[n] = gam(K + ng) * as;
    }
    rt_neon_q4_g32_gemv_f32(a, w, s, y, (int64_t)N, (int64_t)K, (int64_t)gs);
    snprintf(tag, sizeof(tag), "neon_q4_gemv N=%zu K=%zu gs=%zu", N, K, gs);
    check_arr(tag, y, ref, bnd, N, 1e-6, 0.0);
    if (g_ctx) {
        uint64_t ha = gnew(a, K * 4u), hw = gnew(w, N * K / 2u), hs = gnew(s, N * ng * 4u);
        uint64_t hy = gnew(NULL, N * 4u);
        snprintf(tag, sizeof(tag), "metal_q4_g32_gemv N=%zu K=%zu gs=%zu", N, K, gs);
        expect_status(tag, rt_metal_q4_g32_gemv(g_ctx, ha, hw, hs, hy, (uint32_t)N, (uint32_t)K,
                                                (uint32_t)gs), RT_METAL_OK);
        gget(hy, y, N * 4u);
        check_arr(tag, y, ref, bnd, N, 1e-6, 0.0);
        expect_status("metal_q4 gs=0", rt_metal_q4_g32_gemv(g_ctx, ha, hw, hs, hy, (uint32_t)N,
                                                            (uint32_t)K, 0u), RT_METAL_ERR_INVALID_ARG);
        expect_status("metal_q4 gs odd", rt_metal_q4_g32_gemv(g_ctx, ha, hw, hs, hy, (uint32_t)N,
                                                              (uint32_t)K, 31u), RT_METAL_ERR_INVALID_ARG);
        expect_status("metal_q4 K%gs", rt_metal_q4_g32_gemv(g_ctx, ha, hw, hs, hy, (uint32_t)N,
                                                            (uint32_t)K, (uint32_t)(K + 2u)), RT_METAL_ERR_INVALID_ARG);
        gfree(ha); gfree(hw); gfree(hs); gfree(hy);
    }
    free(a); free(s); free(y); free(q); free(w); free(ref); free(bnd);
}

static void test_quant_all(void) {
    long mark = g_failures;
    /* Cooperative 2-rows-per-simdgroup edges: K % 4 != 0 (scalar rows), 16-element chunk tails, odd N. */
    static const size_t q8[][2] = { {33, 160}, {33, 96}, {7, 224}, {5, 33}, {64, 4096}, {1, 1},
                                    {1, 4}, {2, 4}, {7, 20}, {3, 515}, {17, 1028}, {9, 4096} };
    for (size_t i = 0; i < sizeof(q8) / sizeof(q8[0]); ++i) test_q8_shape(q8[i][0], q8[i][1]);
    section(mark, "q8_0_gemv (N=33 K=160/96, 7x224, 5x33, 64x4096, 1x1, 1x4, 2x4, 7x20, 3x515, 17x1028, 9x4096; "
                  "full int8 range)");
    mark = g_failures;
    /* Chunk path (gs % 32 == 0), per-word scales (gs = 8/16/24), word tails (K % 32 != 0), per-byte gs = 6. */
    static const size_t q4[][3] = { {33, 160, 32}, {33, 96, 32}, {9, 4096, 32}, {17, 192, 64}, {3, 64, 2},
                                    {5, 40, 8}, {7, 104, 8}, {3, 48, 16}, {11, 96, 24}, {4, 6, 6}, {6, 36, 6},
                                    {1, 2, 2}, {3, 1056, 32}, {2, 128, 128} };
    for (size_t i = 0; i < sizeof(q4) / sizeof(q4[0]); ++i) test_q4_shape(q4[i][0], q4[i][1], q4[i][2]);
    section(mark, "q4_g32_gemv (N=33 K=160/96, 9x4096, gs=2/6/8/16/24/32/64/128, word tails; low nibble even, "
                  "bias -8)");
}

/* -------------------------------------------------------------------------
 * 6. RMSNorm, RoPE, Softmax, SwiGLU
 * ------------------------------------------------------------------------- */

static void test_rmsnorm_shape(size_t rows, size_t D, bool weighted, float mag, float eps) {
    char tag[96];
    size_t n = rows * D;
    float *x = (float *)xmalloc(n * 4u), *w = (float *)xmalloc(D * 4u), *y = (float *)xmalloc(n * 4u);
    double *ref = (double *)xmalloc(n * sizeof(double));
    fill_rand(x, n, mag);
    for (size_t j = 0; j < D; ++j) w[j] = 1.0f + 0.5f * frand();
    if (mag <= 1.0f && rows >= 7u) {
        x[5u * D + 3u] = NAN;      /* row 5: NaN -> whole row NaN */
        x[6u * D + 1u] = INFINITY; /* row 6: Inf -> Inf * 0 = NaN at j=1, finite * 0 elsewhere */
    }
    ref_rmsnorm(x, weighted ? w : NULL, ref, rows, D, eps);
    rt_neon_rmsnorm_f32(x, weighted ? w : NULL, y, (int64_t)rows, (int64_t)D, eps);
    snprintf(tag, sizeof(tag), "neon_rmsnorm rows=%zu D=%zu w=%d mag=%g eps=%g", rows, D, weighted, (double)mag,
             (double)eps);
    check_arr(tag, y, ref, NULL, n, 1e-6, 2e-6);
    if (g_ctx) {
        uint64_t hx = gnew(x, n * 4u), hw = weighted ? gnew(w, D * 4u) : 0, hy = gnew(NULL, n * 4u);
        snprintf(tag, sizeof(tag), "metal_rmsnorm rows=%zu D=%zu w=%d mag=%g eps=%g", rows, D, weighted,
                 (double)mag, (double)eps);
        expect_status(tag, rt_metal_rmsnorm_f32(g_ctx, hx, hw, hy, (uint32_t)rows, (uint32_t)D, eps), RT_METAL_OK);
        gget(hy, y, n * 4u);
        check_arr(tag, y, ref, NULL, n, 1e-6, 1e-5);
        gfree(hx); gfree(hy);
        if (hw) gfree(hw);
    }
    free(x); free(w); free(y); free(ref);
}

static void test_rope_shape(size_t rows, size_t S, size_t D) {
    char tag[96];
    size_t n = rows * D, half = D / 2u;
    float *x = (float *)xmalloc(n * 4u), *y = (float *)xmalloc(n * 4u), *z = (float *)xmalloc(n * 4u);
    float *c = (float *)xmalloc(S * half * 4u), *sn = (float *)xmalloc(S * half * 4u);
    double *ref = (double *)xmalloc(n * sizeof(double)), *xd = (double *)xmalloc(n * sizeof(double));
    fill_rand(x, n, 1.0f);
    for (size_t p = 0; p < S; ++p) {
        for (size_t k = 0; k < half; ++k) {
            double theta = (double)p * pow(10000.0, -2.0 * (double)k / (double)D);
            c[p * half + k] = (float)cos(theta);
            sn[p * half + k] = (float)sin(theta);
        }
    }
    for (size_t i = 0; i < n; ++i) xd[i] = (double)x[i];
    for (int bwd = 0; bwd < 2; ++bwd) {
        ref_rope(x, c, sn, ref, rows, S, D, bwd != 0);
        rt_neon_rope_f32(x, c, sn, y, (int64_t)rows, (int64_t)S, (int64_t)D, bwd != 0);
        snprintf(tag, sizeof(tag), "neon_rope rows=%zu S=%zu D=%zu bwd=%d", rows, S, D, bwd);
        check_arr(tag, y, ref, NULL, n, 1e-6, 1e-6);
        if (!g_ctx) continue;
        uint64_t hx = gnew(x, n * 4u), hc = gnew(c, S * half * 4u), hs = gnew(sn, S * half * 4u);
        uint64_t hy = gnew(NULL, n * 4u);
        snprintf(tag, sizeof(tag), "metal_rope rows=%zu S=%zu D=%zu bwd=%d", rows, S, D, bwd);
        expect_status(tag, rt_metal_rope_f32(g_ctx, hx, hc, hs, hy, (uint32_t)rows, (uint32_t)S,
                                             (uint32_t)D, bwd != 0), RT_METAL_OK);
        gget(hy, y, n * 4u);
        check_arr(tag, y, ref, NULL, n, 1e-6, 1e-6);
        /* bwd(fwd(x)) == x (in place on hy) */
        expect_status("metal_rope inverse", rt_metal_rope_f32(g_ctx, hy, hc, hs, hy, (uint32_t)rows,
                                                              (uint32_t)S, (uint32_t)D, bwd == 0), RT_METAL_OK);
        gget(hy, z, n * 4u);
        snprintf(tag, sizeof(tag), "metal_rope roundtrip rows=%zu S=%zu D=%zu bwd=%d", rows, S, D, bwd);
        check_arr(tag, z, xd, NULL, n, 1e-5, 1e-5);
        expect_status("metal_rope odd D", rt_metal_rope_f32(g_ctx, hx, hc, hs, hy, (uint32_t)rows,
                                                            (uint32_t)S, (uint32_t)(D - 1u), false),
                      (D - 1u) <= 1u ? RT_METAL_OK : RT_METAL_ERR_INVALID_ARG);
        expect_status("metal_rope S=0", rt_metal_rope_f32(g_ctx, hx, hc, hs, hy, (uint32_t)rows, 0u,
                                                          (uint32_t)D, false), RT_METAL_ERR_INVALID_ARG);
        gfree(hx); gfree(hc); gfree(hs); gfree(hy);
    }
    free(x); free(y); free(z); free(c); free(sn); free(ref); free(xd);
}

static void fill_softmax_rows(float *x, size_t rows, size_t D) {
    for (size_t r = 0; r < rows; ++r) {
        float *xr = x + r * D;
        for (size_t j = 0; j < D; ++j) {
            float v = frand();
            switch (r % 7u) {
            case 0: xr[j] = v; break;
            case 1: xr[j] = v + 1000.0f; break;
            case 2: xr[j] = v - 1000.0f; break;
            case 3: xr[j] = v * 80.0f; break;
            case 4: xr[j] = (j % 3u == 1u) ? -INFINITY : v * 4.0f; break;
            case 5: xr[j] = v * 1e-3f; break;
            default: xr[j] = v + 88.0f; break;
            }
        }
    }
}

static void test_softmax_rows(const float *x, size_t rows, size_t D, const char *what) {
    char tag[96];
    size_t n = rows * D;
    float *y = (float *)xmalloc(n * 4u);
    double *ref = (double *)xmalloc(n * sizeof(double));
    ref_softmax(x, ref, rows, D);
    rt_neon_softmax_f32(x, y, (int64_t)rows, (int64_t)D);
    snprintf(tag, sizeof(tag), "neon_softmax %s rows=%zu D=%zu", what, rows, D);
    check_arr(tag, y, ref, NULL, n, 1e-7, 2e-5);
    if (g_ctx) {
        uint64_t hx = gnew(x, n * 4u), hy = gnew(NULL, n * 4u);
        snprintf(tag, sizeof(tag), "metal_softmax %s rows=%zu D=%zu", what, rows, D);
        expect_status(tag, rt_metal_softmax_f32(g_ctx, hx, hy, (uint32_t)rows, (uint32_t)D), RT_METAL_OK);
        gget(hy, y, n * 4u);
        check_arr(tag, y, ref, NULL, n, 1e-7, 2e-5);
        gfree(hx); gfree(hy);
    }
    free(y); free(ref);
}

static void test_swiglu_n(size_t n) {
    char tag[96];
    float *g = (float *)xmalloc(n * 4u), *u = (float *)xmalloc(n * 4u), *y = (float *)xmalloc(n * 4u);
    double *ref = (double *)xmalloc(n * sizeof(double));
    static const float special[] = { 0.0f, -0.0f, 100.0f, -100.0f, 1e30f, -1e30f, INFINITY, -INFINITY,
                                     NAN, 88.7f, -88.7f, 3e38f, -3e38f, 1e-30f, -1e-30f, 15.5f, -15.5f };
    fill_rand(g, n, 20.0f);
    for (size_t i = 0; i < n; ++i) u[i] = 0.25f + 0.75f * (frand() + 1.0f) * ((i & 1u) ? -1.0f : 1.0f);
    for (size_t i = 0; i < sizeof(special) / sizeof(special[0]) && i < n; ++i) {
        g[i] = special[i];
        u[i] = (i & 1u) ? -0.5f : 0.75f; /* |up| < 1 keeps silu(3e38) * up finite in FP32 */
    }
    for (size_t i = 0; i < n; ++i) ref[i] = ref_silu((double)g[i]) * (double)u[i];
    rt_neon_silu_mul_f32(g, u, y, (int64_t)n);
    snprintf(tag, sizeof(tag), "neon_swiglu n=%zu", n);
    check_arr(tag, y, ref, NULL, n, 1e-6, 1e-5);
    if (g_ctx) {
        uint64_t hg = gnew(g, n * 4u), hu = gnew(u, n * 4u), ho = gnew(NULL, n * 4u);
        snprintf(tag, sizeof(tag), "metal_swiglu n=%zu", n);
        expect_status(tag, rt_metal_swiglu_f32(g_ctx, hg, hu, ho, (uint32_t)n), RT_METAL_OK);
        gget(ho, y, n * 4u);
        check_arr(tag, y, ref, NULL, n, 1e-6, 1e-5);
        gfree(hg); gfree(hu); gfree(ho);
    }
    free(g); free(u); free(y); free(ref);
}

static void test_elementwise_all(void) {
    long mark = g_failures;
    test_rmsnorm_shape(7, 255, true, 1.0f, 1e-5f);
    test_rmsnorm_shape(7, 513, true, 1.0f, 1e-5f);
    test_rmsnorm_shape(7, 255, false, 1.0f, 1e-5f);
    test_rmsnorm_shape(3, 1, true, 1.0f, 1e-5f);
    test_rmsnorm_shape(4, 300, true, 3e20f, 1e-5f); /* FP32 sum of squares overflows: rescaled path */
    test_rmsnorm_shape(4, 300, true, 3e38f, 1e-5f); /* 1/max|x| is subnormal: FTZ-safe 2^-64 pre-scale */
    test_rmsnorm_shape(3, 300, true, 1e-25f, 0.0f); /* eps=0, FP32 squares underflow: 2^64 pre-scale */
    section(mark, "rmsnorm_f32 (rows=7 D=255/513, no-weight, D=1, NaN/Inf rows, |x|~3e20/3e38, eps=0 |x|~1e-25)");
    mark = g_failures;
    test_rope_shape(15, 5, 34);
    test_rope_shape(7, 3, 130);
    test_rope_shape(3, 1, 2);
    test_rope_shape(9, 4, 1026);
    section(mark, "rope_f32 fwd + bwd + bwd(fwd(x)) == x (rows=15 S=5 D=34, 7x3x130, D=2, D=1026)");
    mark = g_failures;
    static const size_t sd[] = { 255, 513, 1, 31, 4097 };
    for (size_t i = 0; i < sizeof(sd) / sizeof(sd[0]); ++i) {
        float *x = (float *)xmalloc(7u * sd[i] * 4u);
        fill_softmax_rows(x, 7, sd[i]);
        test_softmax_rows(x, 7, sd[i], "shifted");
        free(x);
    }
    {
        float x[3 * 33];
        fill_rand(x, 3 * 33, 1.0f);
        x[5] = NAN;
        x[33 + 7] = INFINITY;
        for (size_t j = 0; j < 33; ++j) x[66 + j] = -INFINITY;
        test_softmax_rows(x, 3, 33, "nan/inf/-inf rows");
    }
    section(mark, "softmax_f32 (D=255/513/1/31/4097, +/-1000 shifts, -Inf masks, NaN/Inf rows)");
    mark = g_failures;
    test_swiglu_n(1027);
    test_swiglu_n(1);
    test_swiglu_n(256);
    section(mark, "swiglu_f32 (n=1027/1/256, +/-Inf, NaN, +/-3e38, +/-100, denormal-range tails)");
}

/* -------------------------------------------------------------------------
 * 7. Causal / non-causal GQA SDPA
 * ------------------------------------------------------------------------- */

static void test_sdpa_case(const SdpaShape *sh, float vmag, bool nan_q, const char *what) {
    char tag[128];
    size_t nq = sh->B * sh->H * sh->Sq * sh->D, nkv = sh->B * sh->Hkv * sh->Sk * sh->D;
    float *Q = (float *)xmalloc(nq * 4u), *K = (float *)xmalloc((nkv ? nkv : 1u) * 4u);
    float *V = (float *)xmalloc((nkv ? nkv : 1u) * 4u), *O = (float *)xmalloc(nq * 4u);
    double *ref = (double *)xmalloc(nq * sizeof(double));
    fill_rand(Q, nq, 1.0f);
    fill_rand(K, nkv, 1.0f);
    if (vmag > 1.0f) {
        for (size_t i = 0; i < nkv; ++i) V[i] = vmag;
    } else {
        fill_rand(V, nkv, 1.0f);
    }
    if (nan_q) Q[3] = NAN;
    ref_sdpa(sh, Q, K, V, ref);
    if (!nan_q) {
        neon_sdpa(sh, Q, K, V, O);
        snprintf(tag, sizeof(tag), "neon_sdpa %s", what);
        check_arr(tag, O, ref, NULL, nq, 2e-5, 1e-4);
    }
    if (g_ctx) {
        uint64_t hq = gnew(Q, nq * 4u), hk = gnew(K, nkv * 4u), hv = gnew(V, nkv * 4u);
        uint64_t ho = gnew(NULL, nq * 4u);
        /* Automatic split, then every forced key split (1 / 2 / 4 simdgroups per query row). */
        static const uint32_t splits[4] = { 0u, 1u, 2u, 4u };
        for (size_t si = 0; si < 4u; ++si) {
            snprintf(tag, sizeof(tag), "metal_sdpa %s split=%u", what, splits[si]);
            expect_status(tag, rt_metal_set_sdpa_split(g_ctx, splits[si]), RT_METAL_OK);
            expect_status(tag, rt_metal_causal_sdpa_f32(g_ctx, hq, hk, hv, ho, (uint32_t)sh->B, (uint32_t)sh->H,
                                                        (uint32_t)sh->Hkv, (uint32_t)sh->Sq, (uint32_t)sh->Sk,
                                                        (uint32_t)sh->D, sh->scale, sh->causal), RT_METAL_OK);
            gget(ho, O, nq * 4u);
            check_arr(tag, O, ref, NULL, nq, 2e-5, 1e-4);
        }
        expect_status("metal_sdpa split=3", rt_metal_set_sdpa_split(g_ctx, 3u), RT_METAL_ERR_INVALID_ARG);
        expect_status("metal_sdpa split=auto", rt_metal_set_sdpa_split(g_ctx, 0u), RT_METAL_OK);
        expect_status("metal_sdpa H%Hkv", rt_metal_causal_sdpa_f32(g_ctx, hq, hk, hv, ho, (uint32_t)sh->B,
                      (uint32_t)sh->H, (uint32_t)sh->H + 1u, (uint32_t)sh->Sq, (uint32_t)sh->Sk,
                      (uint32_t)sh->D, sh->scale, sh->causal), RT_METAL_ERR_INVALID_ARG);
        expect_status("metal_sdpa Hkv=0", rt_metal_causal_sdpa_f32(g_ctx, hq, hk, hv, ho, (uint32_t)sh->B,
                      (uint32_t)sh->H, 0u, (uint32_t)sh->Sq, (uint32_t)sh->Sk,
                      (uint32_t)sh->D, sh->scale, sh->causal), RT_METAL_ERR_INVALID_ARG);
        gfree(hq); gfree(hk); gfree(hv); gfree(ho);
    }
    free(Q); free(K); free(V); free(O); free(ref);
}

static void test_sdpa_all(void) {
    long mark = g_failures;
    for (int c = 0; c < 2; ++c) {
        SdpaShape a = { 2, 4, 2, 13, 19, 64, 0.125f, c != 0 };
        test_sdpa_case(&a, 0.0f, false, c ? "GQA H=4 Hkv=2 Sq=13 Sk=19 D=64 causal" : "GQA H=4 Hkv=2 Sq=13 Sk=19 D=64 full");
        SdpaShape b = { 1, 4, 4, 19, 13, 33, 0.17f, c != 0 };
        test_sdpa_case(&b, 0.0f, false, c ? "MHA Sq=19>Sk=13 D=33 causal (empty rows)" : "MHA Sq=19 Sk=13 D=33 full");
        SdpaShape d = { 1, 6, 1, 5, 7, 300, 0.05f, c != 0 };
        test_sdpa_case(&d, 0.0f, false, c ? "MQA H=6 Hkv=1 D=300 causal (2 chunks)" : "MQA H=6 Hkv=1 D=300 full");
        SdpaShape e = { 1, 2, 1, 4, 9, 16, 0.25f, c != 0 };
        test_sdpa_case(&e, 3e38f, false, c ? "V=3e38 causal (normalized accumulation)" : "V=3e38 full");
        test_sdpa_case(&e, 0.0f, true, c ? "nan query causal" : "nan query full");
        SdpaShape f = { 1, 2, 1, 6, 33, 40, 2.0f, c != 0 };
        test_sdpa_case(&f, FLT_MAX, false, c ? "V=FLT_MAX causal (halved accumulation)" : "V=FLT_MAX full");
        SdpaShape g = { 1, 8, 2, 1, 133, 128, 0.0883883f, c != 0 };
        test_sdpa_case(&g, 0.0f, false, c ? "decode GQA 8/2 Sq=1 Sk=133 D=128 causal (5 key tiles)"
                                          : "decode GQA 8/2 Sq=1 Sk=133 D=128 full");
        SdpaShape h = { 2, 8, 2, 40, 70, 32, 0.17f, c != 0 };
        test_sdpa_case(&h, 0.0f, false, c ? "prefill B=2 GQA 8/2 Sq=40 Sk=70 D=32 causal" : "prefill Sq=40 Sk=70 D=32 full");
        SdpaShape k = { 1, 3, 3, 9, 65, 7, 0.4f, c != 0 };
        test_sdpa_case(&k, 0.0f, false, c ? "MHA D=7 Sk=65 causal (scalar dot)" : "MHA D=7 Sk=65 full");
    }
    section(mark, "causal_sdpa_f32 (GQA 4/2 Sq=13 Sk=19 D=64, Sq>Sk, MQA D=300, V=3e38/FLT_MAX, NaN, decode Sk=133, "
                  "prefill Sq=40, D=7; causal + full; split auto/1/2/4)");
}

/* -------------------------------------------------------------------------
 * 7b. Transformer decode kernels: add, embed, casts, strided copy, RoPE pos_off, strided-KV SDPA
 * ------------------------------------------------------------------------- */

static void test_add_n(size_t n) {
    char tag[64];
    float *a = (float *)xmalloc(n * 4u), *b = (float *)xmalloc(n * 4u), *y = (float *)xmalloc(n * 4u);
    double *ref = (double *)xmalloc(n * sizeof(double));
    fill_rand(a, n, 10.0f);
    fill_rand(b, n, 10.0f);
    if (n > 3) { a[0] = INFINITY; b[1] = NAN; a[2] = 3e38f; b[2] = 3e38f; }
    for (size_t i = 0; i < n; ++i) ref[i] = (double)(a[i] + b[i]);
    if (g_ctx) {
        uint64_t ha = gnew(a, n * 4u), hb = gnew(b, n * 4u), hy = gnew(NULL, n * 4u);
        snprintf(tag, sizeof(tag), "metal_add n=%zu", n);
        expect_status(tag, rt_metal_add_f32(g_ctx, ha, hb, hy, (uint32_t)n), RT_METAL_OK);
        gget(hy, y, n * 4u);
        check_arr(tag, y, ref, NULL, n, 0.0, 0.0);
        snprintf(tag, sizeof(tag), "metal_add in-place n=%zu", n);
        expect_status(tag, rt_metal_add_f32(g_ctx, ha, hb, ha, (uint32_t)n), RT_METAL_OK);
        gget(ha, y, n * 4u);
        check_arr(tag, y, ref, NULL, n, 0.0, 0.0);
        expect_status("metal_add short", rt_metal_add_f32(g_ctx, ha, hb, hy, (uint32_t)n + 1u),
                      RT_METAL_ERR_INVALID_ARG);
        gfree(ha); gfree(hb); gfree(hy);
    }
    free(a); free(b); free(y); free(ref);
}

/* Packs T token ids of the given kind (little-endian) and returns the byte size. */
static size_t pack_ids(RtMetalIdKind kind, const int64_t *ids, size_t T, uint8_t *out) {
    size_t es = kind == RT_METAL_ID_I64 ? 8u : 4u;
    for (size_t t = 0; t < T; ++t) {
        if (kind == RT_METAL_ID_I64) memcpy(out + t * 8u, &ids[t], 8u);
        else { int32_t v = (int32_t)ids[t]; memcpy(out + t * 4u, &v, 4u); }
    }
    return T * es;
}

static void test_embed_kind(RtMetalIdKind kind, size_t T, size_t D, size_t V) {
    char tag[96];
    float *table = (float *)xmalloc(V * D * 4u), *y = (float *)xmalloc(T * D * 4u);
    int64_t *ids = (int64_t *)xmalloc(T * sizeof(int64_t));
    uint8_t *raw = (uint8_t *)xmalloc(T * 8u);
    double *ref = (double *)xmalloc(T * D * sizeof(double));
    fill_rand(table, V * D, 1.0f);
    for (size_t t = 0; t < T; ++t) ids[t] = (int64_t)((rng_next() >> 33) % V);
    ids[0] = (int64_t)V - 1;
    for (size_t t = 0; t < T; ++t) {
        for (size_t d = 0; d < D; ++d) ref[t * D + d] = (double)table[(size_t)ids[t] * D + d];
    }
    size_t nb = pack_ids(kind, ids, T, raw);
    g_checks++;
    if (!rt_metal_embed_ids_ok(raw, (uint32_t)T, (uint32_t)V, kind)) fail_msg("embed_ids_ok", "valid ids rejected");
    if (g_ctx) {
        uint64_t ht = gnew(table, V * D * 4u), hi = gnew(raw, nb), hy = gnew(NULL, T * D * 4u);
        snprintf(tag, sizeof(tag), "metal_embed kind=%d T=%zu D=%zu V=%zu", (int)kind, T, D, V);
        expect_status(tag, rt_metal_embed_f32(g_ctx, ht, hi, hy, (uint32_t)T, (uint32_t)D, (uint32_t)V, kind),
                      RT_METAL_OK);
        gget(hy, y, T * D * 4u);
        check_arr(tag, y, ref, NULL, T * D, 0.0, 0.0);
        int64_t bad[2] = { (int64_t)V, -1 };
        for (int b = 0; b < (kind == RT_METAL_ID_U32 ? 1 : 2); ++b) {
            size_t bn = pack_ids(kind, &bad[b], 1, raw);
            uint64_t hb = gnew(raw, bn);
            expect_status("metal_embed OOB id", rt_metal_embed_f32(g_ctx, ht, hb, hy, 1u, (uint32_t)D,
                                                                   (uint32_t)V, kind), RT_METAL_ERR_INVALID_ARG);
            gfree(hb);
        }
        gfree(ht); gfree(hi); gfree(hy);
    }
    /* Host contract (every platform): ids >= V and negative signed ids are rejected. */
    int64_t oob = (int64_t)V, neg = -1;
    g_checks++;
    pack_ids(kind, &oob, 1, raw);
    if (rt_metal_embed_ids_ok(raw, 1u, (uint32_t)V, kind)) fail_msg("embed_ids_ok", "id == V accepted");
    pack_ids(kind, &neg, 1, raw);
    if (kind != RT_METAL_ID_U32 && rt_metal_embed_ids_ok(raw, 1u, (uint32_t)V, kind)) {
        fail_msg("embed_ids_ok", "negative id accepted");
    }
    free(table); free(y); free(ids); free(raw); free(ref);
}

static void test_cast_n(size_t n) {
    char tag[64];
    float *x = (float *)xmalloc(n * 4u), *y = (float *)xmalloc(n * 4u);
    uint16_t *h = (uint16_t *)xmalloc(n * 2u), *hg = (uint16_t *)xmalloc(n * 2u);
    double *ref = (double *)xmalloc(n * sizeof(double));
    static const float special[] = { 1.0f, -2.0f, 65504.0f, 65520.0f, 65519.996f, 1.0009765625f,
                                     1.00048828125f, 1.00146484375f, 6.103515625e-5f, -0.0f, INFINITY,
                                     -INFINITY, 1e9f, -1e9f, 0.5f, 3.14159265f };
    fill_rand(x, n, 100.0f);
    /* Keep random inputs out of the binary16 subnormal range (GPU flushing must not matter). */
    for (size_t i = 0; i < n; ++i) {
        if (fabsf(x[i]) < 1e-3f) x[i] = (x[i] < 0.0f) ? -1e-3f : 1e-3f;
    }
    for (size_t i = 0; i < sizeof(special) / sizeof(special[0]) && i < n; ++i) x[i] = special[i];
    for (size_t i = 0; i < n; ++i) h[i] = f32_to_f16(x[i]);
    if (g_ctx) {
        uint64_t hx = gnew(x, n * 4u), h16 = gnew(NULL, n * 2u), hy = gnew(NULL, n * 4u);
        snprintf(tag, sizeof(tag), "metal_cast_f32_to_f16 n=%zu", n);
        expect_status(tag, rt_metal_cast_f32_to_f16(g_ctx, hx, h16, (uint32_t)n), RT_METAL_OK);
        gget(h16, hg, n * 2u);
        size_t bad = 0;
        for (size_t i = 0; i < n; ++i) bad += (hg[i] != h[i]) ? 1u : 0u;
        g_checks++;
        if (bad) {
            fprintf(stderr, "[FAIL] %s: %zu binary16 bit mismatches vs host RNE\n", tag, bad);
            g_failures++;
        }
        snprintf(tag, sizeof(tag), "metal_cast_f16_to_f32 n=%zu", n);
        expect_status(tag, rt_metal_cast_f16_to_f32(g_ctx, h16, hy, (uint32_t)n), RT_METAL_OK);
        gget(hy, y, n * 4u);
        for (size_t i = 0; i < n; ++i) ref[i] = (double)f16_to_f32(h[i]);
        check_arr(tag, y, ref, NULL, n, 0.0, 0.0);
        expect_status("metal_cast alias", rt_metal_cast_f32_to_f16(g_ctx, hx, hx, (uint32_t)n),
                      RT_METAL_ERR_INVALID_ARG);
        gfree(hx); gfree(h16); gfree(hy);
    }
    free(x); free(y); free(h); free(hg); free(ref);
}

/* [S, H, D] -> [H, S, D] permute plus a KV-cache append into [Hkv, Smax, D] at position p0. */
static void test_copy3d(void) {
    size_t S = 5, H = 3, D = 7, Smax = 9, p0 = 2;
    float src[5 * 3 * 7], dst[3 * 9 * 7], got[3 * 9 * 7];
    double ref[3 * 9 * 7];
    fill_rand(src, S * H * D, 1.0f);
    for (size_t i = 0; i < H * Smax * D; ++i) dst[i] = -7.0f;
    RtMetalCopy3D c = { (uint32_t)H, (uint32_t)S, (uint32_t)D, 0, D, H * D, p0 * D, Smax * D, D };
    for (size_t i = 0; i < H * Smax * D; ++i) ref[i] = -7.0;
    for (size_t h = 0; h < H; ++h) {
        for (size_t s = 0; s < S; ++s) {
            for (size_t d = 0; d < D; ++d) ref[(h * Smax + p0 + s) * D + d] = (double)src[(s * H + h) * D + d];
        }
    }
    g_checks++;
    if (rt_metal_copy3d_check(&c, S * H * D, H * Smax * D) != RT_METAL_OK) fail_msg("copy3d_check", "valid copy");
    RtMetalCopy3D bad = c;
    bad.dst_off = (Smax - S + 1u) * D; /* last row lands one past the cache */
    RtMetalCopy3D ovl = c;
    ovl.dst_s1 = D - 1u;               /* rows overlap in the destination */
    RtMetalCopy3D wrap = c;
    wrap.src_s0 = UINT64_MAX / 2u;     /* 64-bit index overflow */
    if (rt_metal_copy3d_check(&bad, S * H * D, H * Smax * D) != RT_METAL_ERR_INVALID_ARG ||
        rt_metal_copy3d_check(&ovl, S * H * D, H * Smax * D) != RT_METAL_ERR_INVALID_ARG ||
        rt_metal_copy3d_check(&wrap, S * H * D, H * Smax * D) != RT_METAL_ERR_OVERFLOW ||
        rt_metal_copy3d_check(NULL, 1, 1) != RT_METAL_ERR_INVALID_ARG) {
        fail_msg("copy3d_check", "OOB / overlapping / overflowing copies must be rejected");
    }
    if (g_ctx) {
        uint64_t hs = gnew(src, sizeof(src)), hd = gnew(dst, sizeof(dst));
        expect_status("metal_copy_strided", rt_metal_copy_strided_f32(g_ctx, hs, hd, &c), RT_METAL_OK);
        gget(hd, got, sizeof(got));
        check_arr("metal_copy_strided permute+append", got, ref, NULL, H * Smax * D, 0.0, 0.0);
        expect_status("metal_copy OOB", rt_metal_copy_strided_f32(g_ctx, hs, hd, &bad), RT_METAL_ERR_INVALID_ARG);
        expect_status("metal_copy alias", rt_metal_copy_strided_f32(g_ctx, hs, hs, &c), RT_METAL_ERR_INVALID_ARG);
        gfree(hs); gfree(hd);
    }
}

/* RoPE with pos_off reads cos/sin rows pos_off + row % S (decode at absolute positions). */
static void test_rope_pos_off(void) {
    size_t rows = 6, S = 2, D = 10, half = 5, P = 4, Smax = 8;
    float x[6 * 10], y[6 * 10], c[8 * 5], sn[8 * 5], cs[2 * 5], ss[2 * 5];
    double ref[6 * 10];
    fill_rand(x, rows * D, 1.0f);
    fill_rand(c, Smax * half, 1.0f);
    fill_rand(sn, Smax * half, 1.0f);
    memcpy(cs, c + P * half, sizeof(cs));
    memcpy(ss, sn + P * half, sizeof(ss));
    ref_rope(x, cs, ss, ref, rows, S, D, false);
    if (g_ctx) {
        uint64_t hx = gnew(x, sizeof(x)), hc = gnew(c, sizeof(c)), hs = gnew(sn, sizeof(sn));
        uint64_t hy = gnew(NULL, sizeof(y));
        expect_status("metal_rope_ex pos_off=4", rt_metal_rope_ex_f32(g_ctx, hx, hc, hs, hy, (uint32_t)rows,
                                                                      (uint32_t)S, (uint32_t)D, (uint32_t)P, false),
                      RT_METAL_OK);
        gget(hy, y, sizeof(y));
        check_arr("metal_rope_ex pos_off=4", y, ref, NULL, rows * D, 1e-6, 1e-6);
        expect_status("metal_rope_ex table OOB", rt_metal_rope_ex_f32(g_ctx, hx, hc, hs, hy, (uint32_t)rows,
                                                                      (uint32_t)S, (uint32_t)D, 7u, false),
                      RT_METAL_ERR_INVALID_ARG);
        gfree(hx); gfree(hc); gfree(hs); gfree(hy);
    }
}

/* SDPA reading the first Sk rows of a [Hkv, Skcap, D] cache equals SDPA on a packed copy. */
static void test_sdpa_strided(void) {
    SdpaShape sh = { 1, 4, 2, 3, 6, 16, 0.25f, true };
    size_t Skcap = 11, nq = sh.H * sh.Sq * sh.D, nkv = sh.Hkv * sh.Sk * sh.D, ncap = sh.Hkv * Skcap * sh.D;
    float *Q = (float *)xmalloc(nq * 4u), *K = (float *)xmalloc(nkv * 4u), *V = (float *)xmalloc(nkv * 4u);
    float *Kc = (float *)xmalloc(ncap * 4u), *Vc = (float *)xmalloc(ncap * 4u), *O = (float *)xmalloc(nq * 4u);
    double *ref = (double *)xmalloc(nq * sizeof(double));
    fill_rand(Q, nq, 1.0f);
    fill_rand(K, nkv, 1.0f);
    fill_rand(V, nkv, 1.0f);
    for (size_t i = 0; i < ncap; ++i) { Kc[i] = 1e30f; Vc[i] = NAN; } /* poison unused cache rows */
    for (size_t h = 0; h < sh.Hkv; ++h) {
        memcpy(Kc + h * Skcap * sh.D, K + h * sh.Sk * sh.D, sh.Sk * sh.D * 4u);
        memcpy(Vc + h * Skcap * sh.D, V + h * sh.Sk * sh.D, sh.Sk * sh.D * 4u);
    }
    ref_sdpa(&sh, Q, K, V, ref);
    if (g_ctx) {
        uint64_t hq = gnew(Q, nq * 4u), hk = gnew(Kc, ncap * 4u), hv = gnew(Vc, ncap * 4u);
        uint64_t ho = gnew(NULL, nq * 4u);
        static const uint32_t splits[4] = { 0u, 1u, 2u, 4u };
        for (size_t si = 0; si < 4u; ++si) {
            char tag[96];
            snprintf(tag, sizeof(tag), "metal_sdpa_strided Skcap=11 Sk=6 split=%u", splits[si]);
            expect_status(tag, rt_metal_set_sdpa_split(g_ctx, splits[si]), RT_METAL_OK);
            expect_status(tag, rt_metal_sdpa_strided_f32(g_ctx, hq, hk, hv, ho, 1, 4, 2, 3, 6,
                                                         (uint32_t)Skcap, 16, 0.25f, true), RT_METAL_OK);
            gget(ho, O, nq * 4u);
            check_arr(tag, O, ref, NULL, nq, 2e-5, 1e-4);
        }
        (void)rt_metal_set_sdpa_split(g_ctx, 0u);
        expect_status("metal_sdpa Sk>Skcap", rt_metal_sdpa_strided_f32(g_ctx, hq, hk, hv, ho, 1, 4, 2, 3, 12,
                                                                       (uint32_t)Skcap, 16, 0.25f, true),
                      RT_METAL_ERR_INVALID_ARG);
        gfree(hq); gfree(hk); gfree(hv); gfree(ho);
    }
    free(Q); free(K); free(V); free(Kc); free(Vc); free(O); free(ref);
}

static void test_decode_ops_all(void) {
    long mark = g_failures;
    test_add_n(1027);
    test_add_n(1);
    test_cast_n(4099);
    test_cast_n(3);
    section(mark, "add_f32 (in-place, Inf/NaN/overflow) + cast_f32_to_f16 bit-exact RNE + cast_f16_to_f32");
    mark = g_failures;
    test_embed_kind(RT_METAL_ID_U32, 37, 65, 101);
    test_embed_kind(RT_METAL_ID_I32, 5, 1, 3);
    test_embed_kind(RT_METAL_ID_I64, 17, 300, 1000);
    section(mark, "embed_f32 u32/i32/i64 ids (T=37 D=65 V=101, D=1, D=300 V=1000) + OOB/negative id rejection");
    mark = g_failures;
    test_copy3d();
    test_rope_pos_off();
    test_sdpa_strided();
    section(mark, "copy_strided_f32 permute+KV append, rope pos_off, SDPA over a strided [Hkv, Skcap, D] cache");
}

/* simdgroup_matrix GEMM parity across NN/NT/TN/TT, odd and large shapes, with the path forced on and off. */
static void test_sg_gemm_all(void) {
    RtMetalInfo info;
    memset(&info, 0, sizeof(info));
    if (g_ctx) (void)rt_metal_info(g_ctx, &info);
    if (g_ctx && !info.simdgroup_matrix) {
        printf("[SKIP] simdgroup_matrix GEMM: pipelines unavailable on this GPU (16x16 fallback in use)\n");
        expect_status("sg enable unavailable", rt_metal_set_simdgroup(g_ctx, true), RT_METAL_ERR_UNAVAILABLE);
        return;
    }
    static const size_t shapes[][3] = { {16, 16, 16}, {65, 63, 17}, {128, 96, 200}, {257, 129, 70},
                                        {16, 300, 33}, {300, 16, 129}, {15, 64, 64}, {64, 64, 15} };
    for (int pass = 0; pass < (g_ctx ? 2 : 1); ++pass) {
        long mark = g_failures;
        bool sg = pass == 0;
        if (g_ctx) expect_status("set_simdgroup", rt_metal_set_simdgroup(g_ctx, sg), RT_METAL_OK);
        for (size_t s = 0; s < sizeof(shapes) / sizeof(shapes[0]); ++s) {
            for (int t = 0; t < 4; ++t) {
                test_gemm_f32_shape(shapes[s][0], shapes[s][1], shapes[s][2], (t & 1) != 0, (t & 2) != 0);
                if (s < 5) test_gemm_f16_shape(shapes[s][0], shapes[s][1], shapes[s][2], (t & 1) != 0, (t & 2) != 0);
            }
        }
        section(mark, sg ? "simdgroup_matrix gemm_f32/f16 NN/NT/TN/TT (16^3, 65x63x17, 128x96x200, 257x129x70, "
                           "16x300x33, 300x16x129, 15/64 edge fallbacks)"
                         : "16x16 scalar gemm_f32/f16 on the same shapes (simdgroup path disabled)");
    }
    if (g_ctx) {
        expect_status("set_simdgroup restore", rt_metal_set_simdgroup(g_ctx, true), RT_METAL_OK);
        g_checks++;
        if (!rt_metal_simdgroup_active(g_ctx)) fail_msg("set_simdgroup", "simdgroup path not re-enabled");
    }
}

/* -------------------------------------------------------------------------
 * 8. Buffer pool, handle accounting, and error contracts
 * ------------------------------------------------------------------------- */

static void test_pool_and_errors(void) {
    if (!g_ctx) return;
    long mark = g_failures;
    RtMetalInfo info0, info1;
    uint64_t h = 0, h2 = 0;
    uint8_t buf[64] = { 0 };
    expect_status("pool_trim (baseline)", rt_metal_pool_trim(g_ctx), RT_METAL_OK);
    expect_status("info", rt_metal_info(g_ctx, &info0), RT_METAL_OK);
    expect_status("alloc 4096", rt_metal_alloc(g_ctx, 4096, &h), RT_METAL_OK);
    expect_status("free 4096", rt_metal_free(g_ctx, h), RT_METAL_OK);
    expect_status("alloc 4000 (same class)", rt_metal_alloc(g_ctx, 4000, &h2), RT_METAL_OK);
    expect_status("info", rt_metal_info(g_ctx, &info1), RT_METAL_OK);
    g_checks++;
    if (info1.pool_hits != info0.pool_hits + 1u) fail_msg("pool_reuse", "expected one pool hit on reuse");
    if (h2 == h) fail_msg("pool_reuse", "reused slot must carry a new generation");
    expect_status("stale handle upload", rt_metal_upload(g_ctx, h, buf, 1), RT_METAL_ERR_BAD_HANDLE);
    expect_status("stale handle download", rt_metal_download(g_ctx, h, buf, 1), RT_METAL_ERR_BAD_HANDLE);
    expect_status("stale handle free", rt_metal_free(g_ctx, h), RT_METAL_ERR_BAD_HANDLE);
    expect_status("stale handle op", rt_metal_swiglu_f32(g_ctx, h, h2, h2, 1), RT_METAL_ERR_BAD_HANDLE);
    expect_status("handle 0", rt_metal_upload(g_ctx, 0, buf, 1), RT_METAL_ERR_BAD_HANDLE);
    expect_status("forged high bits", rt_metal_upload(g_ctx, h2 | (1ull << 62), buf, 1), RT_METAL_ERR_BAD_HANDLE);
    expect_status("OOB upload", rt_metal_upload(g_ctx, h2, buf, 4001), RT_METAL_ERR_INVALID_ARG);
    expect_status("OOB download", rt_metal_download(g_ctx, h2, buf, 4001), RT_METAL_ERR_INVALID_ARG);
    expect_status("NULL src", rt_metal_upload(g_ctx, h2, NULL, 4), RT_METAL_ERR_INVALID_ARG);
    expect_status("undersized gemm C", rt_metal_gemm_f32(g_ctx, h2, h2, h2, 32, 32, 1, false, false),
                  RT_METAL_ERR_INVALID_ARG);
    expect_status("free reused", rt_metal_free(g_ctx, h2), RT_METAL_OK);
    expect_status("double free", rt_metal_free(g_ctx, h2), RT_METAL_ERR_BAD_HANDLE);

    uint64_t hz = 0;
    expect_status("alloc 0", rt_metal_alloc(g_ctx, 0, &hz), RT_METAL_OK);
    expect_status("zero upload", rt_metal_upload(g_ctx, hz, NULL, 0), RT_METAL_OK);
    expect_status("zero-size OOB", rt_metal_upload(g_ctx, hz, buf, 1), RT_METAL_ERR_INVALID_ARG);
    expect_status("zero-dim op", rt_metal_gemm_f32(g_ctx, hz, hz, hz, 0, 0, 0, false, false), RT_METAL_OK);
    expect_status("free zero", rt_metal_free(g_ctx, hz), RT_METAL_OK);
    expect_status("alloc NULL out", rt_metal_alloc(g_ctx, 16, NULL), RT_METAL_ERR_INVALID_ARG);
    expect_status("alloc NULL ctx", rt_metal_alloc(NULL, 16, &hz), RT_METAL_ERR_INVALID_ARG);
    expect_status("info NULL", rt_metal_info(NULL, &info1), RT_METAL_ERR_INVALID_ARG);

    /* K == 0 GEMM writes zeros; huge-dim guard reports overflow instead of wrapping. */
    {
        float c[6] = { 7, 7, 7, 7, 7, 7 };
        double zref[6] = { 0 };
        uint64_t hc = gnew(c, sizeof(c));
        expect_status("gemm K=0", rt_metal_gemm_f32(g_ctx, hc, hc, hc, 2, 3, 0, false, false), RT_METAL_OK);
        gget(hc, c, sizeof(c));
        check_arr("gemm K=0 zero fill", c, zref, NULL, 6, 0.0, 0.0);
        expect_status("swiglu n=UINT32_MAX", rt_metal_swiglu_f32(g_ctx, hc, hc, hc, UINT32_MAX),
                      RT_METAL_ERR_OVERFLOW);
        /* V * D = 2^62 elements: the table byte size (2^64) must report overflow, never wrap to 0. */
        uint64_t he = gnew(c, sizeof(c)), hid = gnew(NULL, 8u);
        expect_status("embed V=D=2^31 T=1 byte-size overflow",
                      rt_metal_embed_f32(g_ctx, he, hid, hc, 1u, 0x80000000u, 0x80000000u, RT_METAL_ID_U32),
                      RT_METAL_ERR_OVERFLOW);
        expect_status("embed V=D=2^31 T=1 i64 ids byte-size overflow",
                      rt_metal_embed_f32(g_ctx, he, hid, hc, 1u, 0x80000000u, 0x80000000u, RT_METAL_ID_I64),
                      RT_METAL_ERR_OVERFLOW);
        gfree(he);
        gfree(hid);
        gfree(hc);
    }

    /* Churn: 512 alloc/free cycles over 8 size classes must stay bounded and leak nothing. */
    uint64_t live[8];
    for (int it = 0; it < 64; ++it) {
        for (int i = 0; i < 8; ++i) live[i] = gnew(NULL, (size_t)(64u << i));
        for (int i = 0; i < 8; ++i) gfree(live[i]);
    }
    expect_status("info", rt_metal_info(g_ctx, &info1), RT_METAL_OK);
    g_checks++;
    if (info1.active_handles != 0 || info1.live_bytes != 0) fail_msg("pool_churn", "leaked live handles/bytes");
    if (info1.pool_cached_buffers == 0) fail_msg("pool_churn", "expected cached buffers before trim");
    expect_status("pool_trim", rt_metal_pool_trim(g_ctx), RT_METAL_OK);
    expect_status("info", rt_metal_info(g_ctx, &info1), RT_METAL_OK);
    g_checks++;
    if (info1.pool_cached_buffers != 0 || info1.pool_cached_bytes != 0) fail_msg("pool_trim", "pool not empty");
    expect_status("pool_trim NULL", rt_metal_pool_trim(NULL), RT_METAL_ERR_INVALID_ARG);
    section(mark, "buffer pool reuse/generations, pool_trim, stale/forged/OOB/zero-size handle contracts");
}

/* -------------------------------------------------------------------------
 * 9. Benchmarks (--bench)
 * ------------------------------------------------------------------------- */

static void bench_line(const char *what, double metal_s, double neon_s, double work, const char *unit) {
    printf("[BENCH] %-44s metal %9.3f ms %9.1f %s | neon %9.3f ms %9.1f %s | speedup %6.1fx\n",
           what, metal_s * 1e3, work / metal_s * 1e-9, unit, neon_s * 1e3, work / neon_s * 1e-9, unit,
           neon_s / metal_s);
}

static void bench_gemm(size_t n) {
    char what[64];
    float *A = (float *)xmalloc(n * n * 4u), *B = (float *)xmalloc(n * n * 4u), *C = (float *)xmalloc(n * n * 4u);
    uint16_t *Ah = (uint16_t *)xmalloc(n * n * 2u), *Bh = (uint16_t *)xmalloc(n * n * 2u);
    fill_rand(A, n * n, 1.0f);
    fill_rand(B, n * n, 1.0f);
    for (size_t i = 0; i < n * n; ++i) { Ah[i] = f32_to_f16(A[i]); Bh[i] = f32_to_f16(B[i]); }
    uint64_t ha = gnew(A, n * n * 4u), hb = gnew(B, n * n * 4u), hc = gnew(NULL, n * n * 4u);
    uint64_t ha16 = gnew(Ah, n * n * 2u), hb16 = gnew(Bh, n * n * 2u), hc16 = gnew(NULL, n * n * 2u);
    uint32_t u = (uint32_t)n;
    int iters = 10;
    double tm = 0.0, tm16 = 0.0, ts = 0.0, ts16 = 0.0;
    bool have_sg = rt_metal_set_simdgroup(g_ctx, true) == RT_METAL_OK;
    for (int pass = have_sg ? 0 : 1; pass < 2; ++pass) {
        if (pass == 1) (void)rt_metal_set_simdgroup(g_ctx, false);
        expect_status("bench gemm_f32", rt_metal_gemm_f32(g_ctx, ha, hb, hc, u, u, u, false, false), RT_METAL_OK);
        double t0 = now_s();
        for (int i = 0; i < iters; ++i) rt_metal_gemm_f32(g_ctx, ha, hb, hc, u, u, u, false, false);
        *(pass == 0 ? &tm : &ts) = (now_s() - t0) / iters;
        expect_status("bench gemm_f16", rt_metal_gemm_f16(g_ctx, ha16, hb16, hc16, u, u, u, false, false),
                      RT_METAL_OK);
        t0 = now_s();
        for (int i = 0; i < iters; ++i) rt_metal_gemm_f16(g_ctx, ha16, hb16, hc16, u, u, u, false, false);
        *(pass == 0 ? &tm16 : &ts16) = (now_s() - t0) / iters;
    }
    if (have_sg) (void)rt_metal_set_simdgroup(g_ctx, true);
    double t0;
    int niters = n >= 1024u ? 2 : 5;
    t0 = now_s();
    for (int i = 0; i < niters; ++i) rt_neon_gemm_f32(A, B, C, (int64_t)n, (int64_t)n, (int64_t)n, false, false);
    double tn = (now_s() - t0) / niters;
    double flops = 2.0 * (double)n * (double)n * (double)n;
    if (have_sg) {
        snprintf(what, sizeof(what), "gemm_f32 %zux%zux%zu simdgroup_matrix", n, n, n);
        bench_line(what, tm, tn, flops, "GFLOPS");
        snprintf(what, sizeof(what), "gemm_f16 %zux%zux%zu simdgroup_matrix", n, n, n);
        bench_line(what, tm16, tn, flops, "GFLOPS");
        printf("[BENCH] simdgroup_matrix speedup over 16x16 tiles at %zu^3: f32 %.2fx (%.1f vs %.1f GFLOPS), "
               "f16 %.2fx (%.1f vs %.1f GFLOPS)\n", n, ts / tm, flops / tm * 1e-9, flops / ts * 1e-9,
               ts16 / tm16, flops / tm16 * 1e-9, flops / ts16 * 1e-9);
    }
    snprintf(what, sizeof(what), "gemm_f32 %zux%zux%zu 16x16 tiles", n, n, n);
    bench_line(what, ts, tn, flops, "GFLOPS");
    snprintf(what, sizeof(what), "gemm_f16 %zux%zux%zu 16x16 (vs neon f32)", n, n, n);
    bench_line(what, ts16, tn, flops, "GFLOPS");
    gfree(ha); gfree(hb); gfree(hc); gfree(ha16); gfree(hb16); gfree(hc16);
    free(A); free(B); free(C); free(Ah); free(Bh);
}

static void bench_quant(size_t N, size_t K) {
    char what[64];
    size_t gs = 32, ng = K / gs;
    float *a = (float *)xmalloc(K * 4u), *s8 = (float *)xmalloc(N * 4u), *s4 = (float *)xmalloc(N * ng * 4u);
    float *y = (float *)xmalloc(N * 4u);
    int8_t *w8 = (int8_t *)xmalloc(N * K);
    uint8_t *w4 = (uint8_t *)xmalloc(N * K / 2u);
    fill_rand(a, K, 1.0f);
    fill_rand(s8, N, 0.01f);
    fill_rand(s4, N * ng, 0.01f);
    for (size_t i = 0; i < N * K; ++i) w8[i] = (int8_t)((int)((rng_next() >> 32) % 255u) - 127);
    for (size_t i = 0; i < N * K / 2u; ++i) w4[i] = (uint8_t)(rng_next() >> 56);
    uint64_t ha = gnew(a, K * 4u), hw8 = gnew(w8, N * K), hs8 = gnew(s8, N * 4u), hy = gnew(NULL, N * 4u);
    uint64_t hw4 = gnew(w4, N * K / 2u), hs4 = gnew(s4, N * ng * 4u);
    int iters = 20;
    expect_status("bench q8_0", rt_metal_q8_0_gemv(g_ctx, ha, hw8, hs8, hy, (uint32_t)N, (uint32_t)K),
                  RT_METAL_OK);
    double t0 = now_s();
    for (int i = 0; i < iters; ++i) rt_metal_q8_0_gemv(g_ctx, ha, hw8, hs8, hy, (uint32_t)N, (uint32_t)K);
    double tm8 = (now_s() - t0) / iters;
    t0 = now_s();
    for (int i = 0; i < iters; ++i) rt_neon_q8_0_gemv_f32(a, w8, s8, y, (int64_t)N, (int64_t)K);
    double tn8 = (now_s() - t0) / iters;
    expect_status("bench q4_g32", rt_metal_q4_g32_gemv(g_ctx, ha, hw4, hs4, hy, (uint32_t)N, (uint32_t)K,
                                                       (uint32_t)gs), RT_METAL_OK);
    t0 = now_s();
    for (int i = 0; i < iters; ++i) rt_metal_q4_g32_gemv(g_ctx, ha, hw4, hs4, hy, (uint32_t)N, (uint32_t)K, (uint32_t)gs);
    double tm4 = (now_s() - t0) / iters;
    t0 = now_s();
    for (int i = 0; i < iters; ++i) rt_neon_q4_g32_gemv_f32(a, w4, s4, y, (int64_t)N, (int64_t)K, (int64_t)gs);
    double tn4 = (now_s() - t0) / iters;
    snprintf(what, sizeof(what), "q8_0_gemv N=%zu K=%zu", N, K);
    bench_line(what, tm8, tn8, (double)(N * K + K * 4u + N * 8u), "GB/s");
    snprintf(what, sizeof(what), "q4_g32_gemv N=%zu K=%zu", N, K);
    bench_line(what, tm4, tn4, (double)(N * K / 2u + K * 4u + N * ng * 4u + N * 4u), "GB/s");
    gfree(ha); gfree(hw8); gfree(hs8); gfree(hy); gfree(hw4); gfree(hs4);
    free(a); free(s8); free(s4); free(y); free(w8); free(w4);
}

/* Llama-3-8B attention shapes: H=32, Hkv=8, D=128, causal, at the given Sq / Sk. */
static void bench_sdpa(size_t Sq, size_t Sk) {
    char what[64];
    SdpaShape sh = { 1, 32, 8, Sq, Sk, 128, 0.08838834764831845f, true };
    size_t nq = sh.B * sh.H * sh.Sq * sh.D, nkv = sh.B * sh.Hkv * sh.Sk * sh.D;
    float *Q = (float *)xmalloc(nq * 4u), *K = (float *)xmalloc(nkv * 4u);
    float *V = (float *)xmalloc(nkv * 4u), *O = (float *)xmalloc(nq * 4u);
    fill_rand(Q, nq, 1.0f);
    fill_rand(K, nkv, 1.0f);
    fill_rand(V, nkv, 1.0f);
    uint64_t hq = gnew(Q, nq * 4u), hk = gnew(K, nkv * 4u), hv = gnew(V, nkv * 4u), ho = gnew(NULL, nq * 4u);
    int iters = Sq == 1u ? 50 : 5;
    uint32_t sq = (uint32_t)Sq, sk = (uint32_t)Sk;
    expect_status("bench sdpa", rt_metal_causal_sdpa_f32(g_ctx, hq, hk, hv, ho, 1, 32, 8, sq, sk, 128,
                                                         sh.scale, true), RT_METAL_OK);
    double t0 = now_s();
    for (int i = 0; i < iters; ++i) rt_metal_causal_sdpa_f32(g_ctx, hq, hk, hv, ho, 1, 32, 8, sq, sk, 128, sh.scale, true);
    double tm = (now_s() - t0) / iters;
    t0 = now_s();
    neon_sdpa(&sh, Q, K, V, O);
    double tn = now_s() - t0;
    double visible = 0.0;
    for (size_t qi = 0; qi < sh.Sq; ++qi) visible += (double)sdpa_k_limit(&sh, qi);
    snprintf(what, sizeof(what), "sdpa H=32 Hkv=8 Sq=%zu Sk=%zu D=128", Sq, Sk);
    bench_line(what, tm, tn, 4.0 * (double)sh.H * visible * (double)sh.D, "GFLOPS");
    /* Decode attention is K/V-bandwidth bound: report the bytes of the visible K/V rows too. */
    if (Sq == 1u) {
        snprintf(what, sizeof(what), "sdpa decode Sq=1 Sk=%zu K/V stream", Sk);
        bench_line(what, tm, tn, 2.0 * (double)sh.Hkv * (double)Sk * (double)sh.D * 4.0, "GB/s");
    }
    gfree(hq); gfree(hk); gfree(hv); gfree(ho);
    free(Q); free(K); free(V); free(O);
}

static void run_bench(void) {
    RtMetalInfo info;
    if (rt_metal_info(g_ctx, &info) == RT_METAL_OK) {
        printf("[BENCH] device: %s (unified=%d, maxBuffer=%llu MiB, neon_dotprod=%d, simdgroup_matrix=%d)\n",
               info.device_name, info.unified_memory ? 1 : 0, (unsigned long long)(info.max_buffer_bytes >> 20),
               rt_neon_has_dotprod() ? 1 : 0, info.simdgroup_matrix ? 1 : 0);
    }
    bench_gemm(512);
    bench_gemm(1024);
    bench_gemm(2048);
    bench_quant(4096, 4096);   /* Llama-3-8B decode q/o projection */
    bench_quant(14336, 4096);  /* Llama-3-8B decode gate/up projection */
    bench_sdpa(1, 2048);       /* Llama-3-8B decode attention */
    bench_sdpa(128, 1024);     /* Llama-3-8B chunked prefill attention */
}

/* -------------------------------------------------------------------------
 * 10. Entrypoint
 * ------------------------------------------------------------------------- */

static int dump_msl(const char *path) {
    FILE *f = fopen(path, "wb");
    if (!f) {
        fprintf(stderr, "[FAIL] cannot open %s\n", path);
        return 1;
    }
    const char *src = rt_metal_msl_source();
    size_t len = strlen(src);
    int rc = (fwrite(src, 1, len, f) == len) ? 0 : 1;
    if (fclose(f) != 0) rc = 1;
    if (rc == 0) printf("MSL_DUMPED %zu bytes, %d kernels -> %s\n", len, rt_metal_kernel_count(), path);
    return rc;
}

int main(int argc, char **argv) {
    bool bench = false;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--bench") == 0) {
            bench = true;
        } else if (strcmp(argv[i], "--dump-msl") == 0 && i + 1 < argc) {
            return dump_msl(argv[++i]);
        } else {
            fprintf(stderr, "usage: %s [--bench] [--dump-msl PATH]\n", argv[0]);
            return 2;
        }
    }
    bool have_metal = rt_metal_is_available();
    if (have_metal) {
        char err[512] = { 0 };
        RtMetalStatus st = rt_metal_init(&g_ctx, err, sizeof(err));
        if (st != RT_METAL_OK || !g_ctx) die("rt_metal_init", err);
        RtMetalInfo info;
        if (rt_metal_info(g_ctx, &info) == RT_METAL_OK) {
            printf("[INFO] Metal device: %s (simdgroup_matrix=%d enabled=%d, %d kernels)\n", info.device_name,
                   info.simdgroup_matrix ? 1 : 0, info.simdgroup_enabled ? 1 : 0, rt_metal_kernel_count());
        }
    } else {
        printf("[INFO] No Metal device: running CPU reference + NEON parity checks only\n");
    }
    test_f16_host();
    test_gemm_gemv_all();
    test_quant_all();
    test_elementwise_all();
    test_sdpa_all();
    test_decode_ops_all();
    test_sg_gemm_all();
    test_pool_and_errors();
    if (g_ctx && bench && g_failures == 0) run_bench();
    if (g_ctx) {
        uint64_t live = rt_metal_active_handles(g_ctx);
        g_checks++;
        if (live != 0) {
            fprintf(stderr, "[FAIL] rt_metal_active_handles == %llu at exit\n", (unsigned long long)live);
            g_failures++;
        }
        rt_metal_destroy(g_ctx);
        g_ctx = NULL;
    }
    printf("[SUMMARY] checks=%ld failures=%ld metal=%s\n", g_checks, g_failures, have_metal ? "live" : "skipped");
    if (g_failures != 0) return 1;
    if (!have_metal) {
        printf("METAL_SKIP_NO_DEVICE: rt_metal_is_available() == false; GPU kernel checks skipped\n");
        return 0;
    }
    printf("M13_METAL_FULL_DRIVER_PASSED\n");
    return 0;
}
