/* -------------------------------------------------------------------------
 * Standalone C11 parity, edge-case, guard-page OOB, and MSL static audit
 * driver for ext/ml/rt_neon_ops.h and ext/ml/rt_metal_ops.h.
 *
 * Compiles and passes on:
 *   - x86-64 Linux (gcc / clang, -Wall -Wextra -Werror -ffp-contract=off)
 *   - x86-64 Linux with ASan + UBSan
 *   - AArch64 Linux (-march=armv8-a and -march=armv8.2-a+dotprod)
 * ------------------------------------------------------------------------- */

#define _GNU_SOURCE
#include <errno.h>
#include <float.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include "ext/ml/rt_neon_ops.h"
#include "ext/ml/rt_metal_ops.h"

static uint64_t g_rng_state = UINT64_C(0x9e3779b97f4a7c15);

static uint32_t rng_u32(void) {
    uint64_t x = g_rng_state;
    x ^= x >> 12;
    x ^= x << 25;
    x ^= x >> 27;
    g_rng_state = x;
    return (uint32_t)((x * UINT64_C(2685821657736338717)) >> 32);
}

static float rng_f32(float lo, float hi) {
    double u = (double)(rng_u32() & 0xFFFFFFu) / (double)0x1000000u;
    return (float)((double)lo + u * ((double)hi - (double)lo));
}

static int8_t rng_i8(void) {
    return (int8_t)((int32_t)(rng_u32() % 255u) - 127);
}

static void fail_msg(const char *tag, const char *detail) {
    fprintf(stderr, "[FAIL] %s: %s\n", tag, detail);
    exit(1);
}

static bool float_close(float got, float ref, float atol, float rtol) {
    if (isnan(ref)) return isnan(got);
    if (isinf(ref)) return isinf(got) && (signbit(got) == signbit(ref));
    if (!isfinite(got)) return false;
    float diff = fabsf(got - ref);
    float tol = atol + rtol * fabsf(ref);
    return diff <= tol;
}

static void check_array_close(const char *tag, const float *got, const float *ref,
                              int64_t n, float atol, float rtol) {
    for (int64_t i = 0; i < n; ++i) {
        if (!float_close(got[i], ref[i], atol, rtol)) {
            fprintf(stderr, "[FAIL] %s idx=%lld got=%.9g (0x%08x) ref=%.9g (0x%08x)\n",
                    tag, (long long)i, (double)got[i], rt_neon_f32_bits(got[i]),
                    (double)ref[i], rt_neon_f32_bits(ref[i]));
            exit(1);
        }
    }
}

/* Guard-page backed buffer: exact nbytes placed flush against a PROT_NONE page
 * so any 1-byte over-read or over-write triggers immediate SIGSEGV. */
typedef struct {
    void *map_base;
    size_t map_len;
    void *ptr;
} GuardBuf;

static GuardBuf guard_alloc(size_t nbytes) {
    long ps = sysconf(_SC_PAGESIZE);
    size_t page = (ps > 0) ? (size_t)ps : 4096u;
    size_t data_pages = (nbytes + page - 1u) / page;
    if (data_pages == 0) data_pages = 1;
    size_t map_len = (data_pages + 1u) * page;
    void *base = mmap(NULL, map_len, PROT_READ | PROT_WRITE,
                      MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (base == MAP_FAILED) fail_msg("guard_alloc", "mmap failed");
    if (mprotect((uint8_t *)base + data_pages * page, page, PROT_NONE) != 0) {
        munmap(base, map_len);
        fail_msg("guard_alloc", "mprotect failed");
    }
    GuardBuf g;
    g.map_base = base;
    g.map_len = map_len;
    g.ptr = (uint8_t *)base + data_pages * page - nbytes;
    return g;
}

static void guard_free(GuardBuf g) {
    if (g.map_base) munmap(g.map_base, g.map_len);
}

/* -------------------------------------------------------------------------
 * Independent FP64 scalar references for every kernel
 * ------------------------------------------------------------------------- */

static void ref_gemm(const float *A, const float *B, float *C,
                     int64_t M, int64_t N, int64_t K, bool ta, bool tb) {
    for (int64_t m = 0; m < M; ++m) {
        for (int64_t n = 0; n < N; ++n) {
            double acc = 0.0;
            for (int64_t k = 0; k < K; ++k) {
                double av = ta ? (double)A[k * M + m] : (double)A[m * K + k];
                double bv = tb ? (double)B[n * K + k] : (double)B[k * N + n];
                acc += av * bv;
            }
            C[m * N + n] = (float)acc;
        }
    }
}

static void ref_q8_0_gemm(const float *A, const int8_t *W, const float *S,
                          float *C, int64_t M, int64_t N, int64_t K) {
    for (int64_t m = 0; m < M; ++m) {
        for (int64_t n = 0; n < N; ++n) {
            double acc = 0.0;
            for (int64_t k = 0; k < K; ++k) {
                acc += (double)A[m * K + k] * (double)W[n * K + k];
            }
            C[m * N + n] = (float)(acc * (double)S[n]);
        }
    }
}

static void ref_q4_g32_gemm(const float *A, const uint8_t *W, const float *S,
                            float *C, int64_t M, int64_t N, int64_t K, int64_t gsz) {
    int64_t ng = K / gsz;
    int64_t half_k = K / 2;
    int64_t half_g = gsz / 2;
    for (int64_t m = 0; m < M; ++m) {
        for (int64_t n = 0; n < N; ++n) {
            double total = 0.0;
            for (int64_t g = 0; g < ng; ++g) {
                double gd = 0.0;
                const float *ag = A + m * K + g * gsz;
                const uint8_t *wg = W + n * half_k + g * half_g;
                for (int64_t j = 0; j < gsz; j += 2) {
                    uint8_t b = wg[j >> 1];
                    gd += (double)ag[j]     * (double)((int)(b & 0x0Fu) - 8);
                    gd += (double)ag[j + 1] * (double)((int)((b >> 4) & 0x0Fu) - 8);
                }
                total += gd * (double)S[n * ng + g];
            }
            C[m * N + n] = (float)total;
        }
    }
}

static void ref_rmsnorm(const float *X, const float *W, float *Y,
                        int64_t rows, int64_t D, float eps) {
    for (int64_t r = 0; r < rows; ++r) {
        double ss = 0.0;
        for (int64_t j = 0; j < D; ++j) {
            double v = (double)X[r * D + j];
            ss += v * v;
        }
        double inv = 1.0 / sqrt(ss / (double)D + (double)eps);
        for (int64_t j = 0; j < D; ++j) {
            double v = (double)X[r * D + j] * inv;
            if (W) v *= (double)W[j];
            Y[r * D + j] = (float)v;
        }
    }
}

static void ref_layernorm(const float *X, const float *W, const float *B, float *Y,
                          int64_t rows, int64_t D, float eps) {
    for (int64_t r = 0; r < rows; ++r) {
        double sum = 0.0;
        for (int64_t j = 0; j < D; ++j) sum += (double)X[r * D + j];
        double mean = sum / (double)D;
        double var = 0.0;
        for (int64_t j = 0; j < D; ++j) {
            double d = (double)X[r * D + j] - mean;
            var += d * d;
        }
        double inv = 1.0 / sqrt(var / (double)D + (double)eps);
        for (int64_t j = 0; j < D; ++j) {
            double v = ((double)X[r * D + j] - mean) * inv;
            if (W) v *= (double)W[j];
            if (B) v += (double)B[j];
            Y[r * D + j] = (float)v;
        }
    }
}

static void ref_softmax(const float *X, float *Y, int64_t rows, int64_t D) {
    for (int64_t r = 0; r < rows; ++r) {
        const float *xr = X + r * D;
        float *yr = Y + r * D;
        float m = -INFINITY;
        bool has_nan = false;
        for (int64_t j = 0; j < D; ++j) {
            if (isnan(xr[j])) has_nan = true;
            else if (xr[j] > m) m = xr[j];
        }
        if (has_nan || !isfinite(m)) {
            for (int64_t j = 0; j < D; ++j) yr[j] = (float)NAN;
            continue;
        }
        double sum = 0.0;
        for (int64_t j = 0; j < D; ++j) {
            double e = exp((double)xr[j] - (double)m);
            yr[j] = (float)e;
            sum += e;
        }
        for (int64_t j = 0; j < D; ++j) yr[j] = (float)((double)yr[j] / sum);
    }
}

static void ref_rope(const float *X, const float *C, const float *S, float *Y,
                     int64_t rows, int64_t seq, int64_t D, bool bwd, bool interleaved) {
    int64_t half = D / 2;
    for (int64_t r = 0; r < rows; ++r) {
        int64_t s = r % seq;
        for (int64_t k = 0; k < half; ++k) {
            float c = C[s * half + k], sn = S[s * half + k];
            if (!interleaved) {
                float x1 = X[r * D + k], x2 = X[r * D + half + k];
                if (!bwd) {
                    Y[r * D + k]        = x1 * c - x2 * sn;
                    Y[r * D + half + k] = x1 * sn + x2 * c;
                } else {
                    Y[r * D + k]        = x1 * c + x2 * sn;
                    Y[r * D + half + k] = x2 * c - x1 * sn;
                }
            } else {
                float x0 = X[r * D + 2 * k], x1 = X[r * D + 2 * k + 1];
                if (!bwd) {
                    Y[r * D + 2 * k]     = x0 * c - x1 * sn;
                    Y[r * D + 2 * k + 1] = x0 * sn + x1 * c;
                } else {
                    Y[r * D + 2 * k]     = x0 * c + x1 * sn;
                    Y[r * D + 2 * k + 1] = x1 * c - x0 * sn;
                }
            }
        }
        if ((D & 1) != 0) Y[r * D + D - 1] = X[r * D + D - 1];
    }
}

static void ref_paged_attn(const float *q, const float *kp, const float *vp,
                           const int32_t *bt, int64_t n_kv, int64_t kv_h,
                           int64_t bsz, int64_t D, int64_t k_lim, float scale, float *out) {
    if (k_lim <= 0) {
        for (int64_t d = 0; d < D; ++d) out[d] = 0.0f;
        return;
    }
    double *scores = (double *)malloc((size_t)k_lim * sizeof(double));
    double m = -INFINITY;
    bool has_nan = false;
    for (int64_t t = 0; t < k_lim; ++t) {
        int64_t phys = (int64_t)bt[t / bsz];
        int64_t off = ((phys * n_kv + kv_h) * bsz + (t % bsz)) * D;
        double dot = 0.0;
        for (int64_t d = 0; d < D; ++d) dot += (double)q[d] * (double)kp[off + d];
        double s = dot * (double)scale;
        scores[t] = s;
        if (isnan(s) || s == INFINITY) has_nan = true;
        else if (s > m) m = s;
    }
    if (has_nan) {
        for (int64_t d = 0; d < D; ++d) out[d] = (float)NAN;
        free(scores);
        return;
    }
    if (m == -INFINITY) {
        for (int64_t d = 0; d < D; ++d) out[d] = 0.0f;
        free(scores);
        return;
    }
    double *acc = (double *)calloc((size_t)D, sizeof(double));
    double l = 0.0;
    for (int64_t t = 0; t < k_lim; ++t) {
        if (scores[t] == -INFINITY) continue;
        double p = exp(scores[t] - m);
        l += p;
        int64_t phys = (int64_t)bt[t / bsz];
        int64_t off = ((phys * n_kv + kv_h) * bsz + (t % bsz)) * D;
        for (int64_t d = 0; d < D; ++d) acc[d] += p * (double)vp[off + d];
    }
    for (int64_t d = 0; d < D; ++d) out[d] = (float)(acc[d] / l);
    free(acc);
    free(scores);
}

/* -------------------------------------------------------------------------
 * Test cases
 * ------------------------------------------------------------------------- */

static void test_gemv_gemm(void) {
    const int64_t dims[] = {0, 1, 2, 3, 4, 5, 7, 8, 9, 15, 16, 17, 31, 32, 33, 65};
    const size_t nd = sizeof(dims) / sizeof(dims[0]);
    for (size_t in = 0; in < nd; ++in) {
        for (size_t ik = 0; ik < nd; ++ik) {
            int64_t N = dims[in], K = dims[ik];
            if (N > 33 && K > 33 && (N != 65 || K != 65)) continue;
            float *A = (float *)malloc((size_t)(K > 0 ? K : 1) * sizeof(float));
            float *B = (float *)malloc((size_t)(N * K > 0 ? N * K : 1) * sizeof(float));
            float *got = (float *)malloc((size_t)(N > 0 ? N : 1) * sizeof(float));
            float *ref = (float *)malloc((size_t)(N > 0 ? N : 1) * sizeof(float));
            for (int64_t i = 0; i < K; ++i) A[i] = rng_f32(-2.0f, 2.0f);
            for (int64_t i = 0; i < N * K; ++i) B[i] = rng_f32(-2.0f, 2.0f);
            for (int tb = 0; tb <= 1; ++tb) {
                rt_neon_gemv_f32(A, B, got, N, K, tb != 0);
                ref_gemm(A, B, ref, 1, N, K, false, tb != 0);
                check_array_close("gemv_f32", got, ref, N, 1e-4f, 1e-5f);
            }
            free(A); free(B); free(got); free(ref);
        }
    }

    const int64_t m_vals[] = {0, 1, 3, 4, 5, 7, 8, 9, 13, 17};
    const int64_t n_vals[] = {0, 1, 3, 4, 5, 7, 9, 17, 33};
    const int64_t k_vals[] = {0, 1, 3, 7, 17, 65, 131}; /* 131 crosses KC=128 */
    for (size_t im = 0; im < sizeof(m_vals) / sizeof(m_vals[0]); ++im) {
        for (size_t in = 0; in < sizeof(n_vals) / sizeof(n_vals[0]); ++in) {
            int64_t M = m_vals[im], N = n_vals[in];
            int64_t K = k_vals[(im + in) % (sizeof(k_vals) / sizeof(k_vals[0]))];
            size_t asz = (size_t)(M * K > 0 ? M * K : 1);
            size_t bsz = (size_t)(K * N > 0 ? K * N : 1);
            size_t csz = (size_t)(M * N > 0 ? M * N : 1);
            float *A = (float *)malloc(asz * sizeof(float));
            float *B = (float *)malloc(bsz * sizeof(float));
            float *got = (float *)malloc(csz * sizeof(float));
            float *ref = (float *)malloc(csz * sizeof(float));
            for (size_t i = 0; i < asz; ++i) A[i] = rng_f32(-1.5f, 1.5f);
            for (size_t i = 0; i < bsz; ++i) B[i] = rng_f32(-1.5f, 1.5f);
            for (int ta = 0; ta <= 1; ++ta) {
                for (int tb = 0; tb <= 1; ++tb) {
                    rt_neon_gemm_f32(A, B, got, M, N, K, ta != 0, tb != 0);
                    ref_gemm(A, B, ref, M, N, K, ta != 0, tb != 0);
                    check_array_close("gemm_f32", got, ref, M * N, 5e-4f, 1e-5f);
                }
            }
            free(A); free(B); free(got); free(ref);
        }
    }
    printf("[PASS] FP32 GEMV & GEMM odd shapes (including KC=128 crossing)\n");
}

static void test_q8_and_sdot(void) {
    const int64_t ks[] = {0, 1, 2, 3, 7, 15, 16, 17, 31, 32, 33, 47, 63, 64, 65};
    const int64_t ns[] = {1, 3, 4, 5, 9, 17};
    for (size_t ik = 0; ik < sizeof(ks) / sizeof(ks[0]); ++ik) {
        int64_t K = ks[ik];
        int64_t N = ns[ik % (sizeof(ns) / sizeof(ns[0]))];
        int64_t M = (ik % 4) + 1;
        float *A = (float *)malloc((size_t)(M * K > 0 ? M * K : 1) * sizeof(float));
        int8_t *Aq = (int8_t *)malloc((size_t)(M * K > 0 ? M * K : 1));
        int8_t *W = (int8_t *)malloc((size_t)(N * K > 0 ? N * K : 1));
        float *Sa = (float *)malloc((size_t)M * sizeof(float));
        float *Sw = (float *)malloc((size_t)N * sizeof(float));
        float *got = (float *)malloc((size_t)(M * N) * sizeof(float));
        float *ref = (float *)malloc((size_t)(M * N) * sizeof(float));
        for (int64_t i = 0; i < M * K; ++i) {
            A[i] = rng_f32(-3.0f, 3.0f);
            Aq[i] = rng_i8();
        }
        for (int64_t i = 0; i < N * K; ++i) W[i] = (i % 19 == 0) ? (int8_t)-128 : rng_i8();
        for (int64_t i = 0; i < M; ++i) Sa[i] = rng_f32(0.01f, 0.5f);
        for (int64_t i = 0; i < N; ++i) Sw[i] = rng_f32(0.01f, 0.5f);

        rt_neon_q8_0_gemm_f32(A, W, Sw, got, M, N, K);
        ref_q8_0_gemm(A, W, Sw, ref, M, N, K);
        check_array_close("q8_0_gemm_f32", got, ref, M * N, 1e-3f, 1e-5f);

        /* Bit-exact int32 SDOT check */
        for (int64_t m = 0; m < M; ++m) {
            for (int64_t n = 0; n < N; ++n) {
                int32_t d_got = rt_neon_sdot_i8_row(Aq + m * K, W + n * K, K);
                int32_t d_ref = 0;
                for (int64_t j = 0; j < K; ++j) {
                    d_ref += (int32_t)Aq[m * K + j] * (int32_t)W[n * K + j];
                }
                if (d_got != d_ref) fail_msg("sdot_i8_row", "bit-exact int32 mismatch");
            }
        }
        rt_neon_q8_sdot_gemm_f32(Aq, Sa, W, Sw, got, M, N, K);
        for (int64_t m = 0; m < M; ++m) {
            for (int64_t n = 0; n < N; ++n) {
                int32_t d = 0;
                for (int64_t j = 0; j < K; ++j) d += (int32_t)Aq[m * K + j] * (int32_t)W[n * K + j];
                ref[m * N + n] = (float)((double)d * (double)Sa[m] * (double)Sw[n]);
            }
        }
        check_array_close("q8_sdot_gemm_f32", got, ref, M * N, 0.0f, 0.0f);

        free(A); free(Aq); free(W); free(Sa); free(Sw); free(got); free(ref);
    }

    /* Overflow recovery test for Q8_0: huge activation dot * tiny scale -> finite! */
    float a_big[33];
    int8_t w_big[33];
    for (int i = 0; i < 33; ++i) { a_big[i] = 1e37f; w_big[i] = 100; }
    float sc_tiny[1] = {1e-37f};
    float out_rec[1] = {0.0f};
    rt_neon_q8_0_gemv_f32(a_big, w_big, sc_tiny, out_rec, 1, 33);
    if (!float_close(out_rec[0], 3300.0f, 1e-2f, 1e-5f)) {
        fail_msg("q8_0_overflow_recovery", "expected finite recovered value 3300.0");
    }

    /* L4: Large-K (> 131072, non-multiple of 32) SDOT overflow check.
     * 140003 * (-128) * (-128) = 2,293,809,152 > INT32_MAX: must not overflow int32! */
    const int64_t big_k = 140003;
    const int64_t big_n = 5;
    int8_t *big_a = (int8_t *)malloc((size_t)big_k);
    int8_t *big_w = (int8_t *)malloc((size_t)(big_n * big_k));
    float big_sw[5] = {1e-6f, 2e-6f, 0.5e-6f, -1e-6f, 1.5e-6f};
    float big_out[5] = {0};
    memset(big_a, (uint8_t)(int8_t)-128, (size_t)big_k);
    memset(big_w, (uint8_t)(int8_t)-128, (size_t)(big_n * big_k));
    int64_t expect_big_dot = big_k * 128 * 128;
    int64_t got_big_dot = rt_neon_sdot_i8_row_i64(big_a, big_w, big_k);
    if (got_big_dot != expect_big_dot) {
        fprintf(stderr, "[FAIL] sdot_large_k: got %lld expected %lld\n",
                (long long)got_big_dot, (long long)expect_big_dot);
        exit(1);
    }
    rt_neon_q8_sdot_gemv_f32(big_a, 1e-3f, big_w, big_sw, big_out, big_n, big_k);
    for (int64_t ni = 0; ni < big_n; ++ni) {
        float exp_val = (float)((double)expect_big_dot * (double)1e-3f * (double)big_sw[ni]);
        if (!float_close(big_out[ni], exp_val, 0.0f, 0.0f)) {
            fail_msg("q8_sdot_large_k", "large-K SDOT GEMV mismatch or int32 overflow");
        }
    }
    free(big_a);
    free(big_w);

    /* Dynamic quantization checks: finite, zero, NaN rejection */
    float qin[17] = {0};
    int8_t qout[17];
    float qsc = -1.0f;
    if (!rt_neon_quantize_row_q8_s8(qin, qout, 17, &qsc) || qsc != 0.0f) {
        fail_msg("quantize_row_q8_s8", "zero row failed");
    }
    qin[5] = (float)NAN;
    if (rt_neon_quantize_row_q8_s8(qin, qout, 17, &qsc)) {
        fail_msg("quantize_row_q8_s8", "failed to reject NaN");
    }
    printf("[PASS] Q8_0 dequant-GEMM, bit-exact SDOT (including K=140003), overflow recovery\n");
}

static void test_q4_g32(void) {
    const int64_t ks[] = {32, 64, 96, 128};
    const int64_t gszs[] = {32, 64};
    for (size_t ig = 0; ig < 2; ++ig) {
        int64_t gsz = gszs[ig];
        for (size_t ik = 0; ik < 4; ++ik) {
            int64_t K = ks[ik];
            if ((K % gsz) != 0) continue;
            int64_t M = 3, N = 9, ng = K / gsz;
            float *A = (float *)malloc((size_t)(M * K) * sizeof(float));
            uint8_t *W = (uint8_t *)malloc((size_t)(N * (K / 2)));
            float *S = (float *)malloc((size_t)(N * ng) * sizeof(float));
            float *got = (float *)malloc((size_t)(M * N) * sizeof(float));
            float *ref = (float *)malloc((size_t)(M * N) * sizeof(float));
            for (int64_t i = 0; i < M * K; ++i) A[i] = rng_f32(-2.0f, 2.0f);
            for (int64_t i = 0; i < N * (K / 2); ++i) W[i] = (uint8_t)(rng_u32() & 0xFFu);
            for (int64_t i = 0; i < N * ng; ++i) S[i] = rng_f32(0.01f, 0.5f);

            rt_neon_q4_g32_gemm_f32(A, W, S, got, M, N, K, gsz);
            ref_q4_g32_gemm(A, W, S, ref, M, N, K, gsz);
            check_array_close("q4_g32_gemm_f32", got, ref, M * N, 1e-3f, 1e-5f);

            if (gsz == 32) {
                int8_t *Aq = (int8_t *)malloc((size_t)K);
                float *Asc = (float *)malloc((size_t)ng * sizeof(float));
                for (int64_t i = 0; i < K; ++i) Aq[i] = rng_i8();
                for (int64_t g = 0; g < ng; ++g) Asc[g] = rng_f32(0.01f, 0.25f);
                rt_neon_q4_g32_sdot_gemv_f32(Aq, Asc, W, S, got, N, K);
                for (int64_t n = 0; n < N; ++n) {
                    double acc = 0.0;
                    for (int64_t g = 0; g < ng; ++g) {
                        int32_t gd = 0;
                        const uint8_t *wg = W + n * (K / 2) + g * 16;
                        for (int64_t j = 0; j < 32; j += 2) {
                            uint8_t b = wg[j >> 1];
                            gd += (int32_t)Aq[g * 32 + j]     * ((int32_t)(b & 0x0Fu) - 8);
                            gd += (int32_t)Aq[g * 32 + j + 1] * ((int32_t)((b >> 4) & 0x0Fu) - 8);
                        }
                        acc += (double)gd * (double)Asc[g] * (double)S[n * ng + g];
                    }
                    ref[n] = (float)acc;
                }
                check_array_close("q4_g32_sdot_gemv_f32", got, ref, N, 0.0f, 0.0f);
                free(Aq); free(Asc);
            }
            free(A); free(W); free(S); free(got); free(ref);
        }
    }

    /* Q4 overflow recovery check */
    float a_big[32];
    uint8_t w_big[16];
    for (int i = 0; i < 32; ++i) a_big[i] = 1e38f;
    memset(w_big, 0xFF, sizeof(w_big)); /* nibbles 15 -> +7 */
    float s_tiny[1] = {1e-38f};
    float y_rec[1] = {0.0f};
    rt_neon_q4_g32_gemv_f32(a_big, w_big, s_tiny, y_rec, 1, 32, 32);
    if (!float_close(y_rec[0], 32.0f * 7.0f, 1e-3f, 1e-5f)) {
        fail_msg("q4_g32_overflow_recovery", "expected finite recovered 224.0");
    }
    printf("[PASS] Q4_G32 dequant-GEMM, bit-exact SDOT, overflow recovery\n");
}

static void test_norms_softmax_acts_rope(void) {
    const int64_t ds[] = {0, 1, 2, 3, 4, 5, 7, 8, 9, 15, 16, 17, 31, 32, 33, 65};
    for (size_t id = 0; id < sizeof(ds) / sizeof(ds[0]); ++id) {
        int64_t D = ds[id];
        int64_t rows = 3;
        size_t sz = (size_t)(rows * D > 0 ? rows * D : 1);
        size_t dsz = (size_t)(D > 0 ? D : 1);
        float *X = (float *)malloc(sz * sizeof(float));
        float *W = (float *)malloc(dsz * sizeof(float));
        float *B = (float *)malloc(dsz * sizeof(float));
        float *got = (float *)malloc(sz * sizeof(float));
        float *ref = (float *)malloc(sz * sizeof(float));
        for (size_t i = 0; i < sz; ++i) X[i] = rng_f32(-5.0f, 5.0f);
        for (size_t i = 0; i < dsz; ++i) {
            W[i] = rng_f32(0.5f, 1.5f);
            B[i] = rng_f32(-0.5f, 0.5f);
        }

        rt_neon_rmsnorm_f32(X, W, got, rows, D, 1e-5f);
        ref_rmsnorm(X, W, ref, rows, D, 1e-5f);
        check_array_close("rmsnorm_w", got, ref, rows * D, 1e-6f, 1e-6f);

        rt_neon_rmsnorm_f32(X, NULL, got, rows, D, 1e-5f);
        ref_rmsnorm(X, NULL, ref, rows, D, 1e-5f);
        check_array_close("rmsnorm_now", got, ref, rows * D, 1e-6f, 1e-6f);

        rt_neon_layernorm_f32(X, W, B, got, rows, D, 1e-5f);
        ref_layernorm(X, W, B, ref, rows, D, 1e-5f);
        check_array_close("layernorm_wb", got, ref, rows * D, 1e-6f, 1e-6f);

        rt_neon_softmax_f32(X, got, rows, D);
        ref_softmax(X, ref, rows, D);
        check_array_close("softmax", got, ref, rows * D, 1e-6f, 1e-5f);

        /* Activations */
        rt_neon_silu_f32(X, got, rows * D);
        for (int64_t i = 0; i < rows * D; ++i) ref[i] = rt_neon_silu_scalar_f32(X[i]);
        check_array_close("silu", got, ref, rows * D, 1e-6f, 1e-5f);

        rt_neon_silu_mul_f32(X, X, got, rows * D);
        for (int64_t i = 0; i < rows * D; ++i) ref[i] = rt_neon_silu_scalar_f32(X[i]) * X[i];
        check_array_close("swiglu", got, ref, rows * D, 1e-5f, 1e-5f);

        rt_neon_gelu_f32(X, got, rows * D);
        for (int64_t i = 0; i < rows * D; ++i) ref[i] = rt_neon_gelu_scalar_f32(X[i]);
        check_array_close("gelu_erf", got, ref, rows * D, 2e-5f, 2e-5f);

        rt_neon_gelu_tanh_f32(X, got, rows * D);
        for (int64_t i = 0; i < rows * D; ++i) ref[i] = rt_neon_gelu_tanh_scalar_f32(X[i]);
        check_array_close("gelu_tanh", got, ref, rows * D, 2e-5f, 2e-5f);

        /* RoPE (both NeoX half-split and interleaved, fwd + bwd + in-place) */
        if (D >= 2 && (D & 1) == 0) {
            int64_t S = 2, half = D / 2;
            float *C = (float *)malloc((size_t)(S * half) * sizeof(float));
            float *Sn = (float *)malloc((size_t)(S * half) * sizeof(float));
            for (int64_t s = 0; s < S; ++s) {
                for (int64_t k = 0; k < half; ++k) {
                    double theta = (double)(s + 1) * pow(10000.0, -2.0 * (double)k / (double)D);
                    C[s * half + k] = (float)cos(theta);
                    Sn[s * half + k] = (float)sin(theta);
                }
            }
            for (int bwd = 0; bwd <= 1; ++bwd) {
                rt_neon_rope_f32(X, C, Sn, got, rows, S, D, bwd != 0);
                ref_rope(X, C, Sn, ref, rows, S, D, bwd != 0, false);
                check_array_close("rope_neox", got, ref, rows * D, 1e-6f, 1e-6f);

                rt_neon_rope_interleaved_f32(X, C, Sn, got, rows, S, D, bwd != 0);
                ref_rope(X, C, Sn, ref, rows, S, D, bwd != 0, true);
                check_array_close("rope_interleaved", got, ref, rows * D, 1e-6f, 1e-6f);
            }
            /* Round-trip bwd(fwd(x)) in-place */
            memcpy(got, X, sz * sizeof(float));
            rt_neon_rope_f32(got, C, Sn, got, rows, S, D, false);
            rt_neon_rope_f32(got, C, Sn, got, rows, S, D, true);
            check_array_close("rope_roundtrip_inplace", got, X, rows * D, 1e-5f, 1e-5f);
            free(C); free(Sn);
        }

        free(X); free(W); free(B); free(got); free(ref);
    }

    /* Special IEEE-754 edge values: NaN, +Inf, -Inf, +0.0f, -0.0f, +/-100.0f */
    const float edges[11] = {
        (float)NAN, (float)INFINITY, (float)-INFINITY,
        0.0f, -0.0f, -100.0f, 100.0f, -0.01f, 0.01f, 1e-30f, -1e-30f
    };
    float y_act[11], r_act[11];
    rt_neon_silu_f32(edges, y_act, 11);
    for (int i = 0; i < 11; ++i) r_act[i] = rt_neon_silu_scalar_f32(edges[i]);
    check_array_close("silu_edges", y_act, r_act, 11, 1e-6f, 1e-5f);
    if (!signbit(y_act[4])) fail_msg("silu_neg_zero", "lost -0.0f sign bit");

    rt_neon_gelu_f32(edges, y_act, 11);
    for (int i = 0; i < 11; ++i) r_act[i] = rt_neon_gelu_scalar_f32(edges[i]);
    check_array_close("gelu_edges", y_act, r_act, 11, 2e-5f, 2e-5f);

    rt_neon_gelu_tanh_f32(edges, y_act, 11);
    for (int i = 0; i < 11; ++i) r_act[i] = rt_neon_gelu_tanh_scalar_f32(edges[i]);
    check_array_close("gelu_tanh_edges", y_act, r_act, 11, 2e-5f, 2e-5f);

    /* Softmax edge rows: NaN, +Inf, all -Inf, mixed -Inf + finite, extreme shift */
    float sm_cases[5][5] = {
        {1.0f, (float)NAN, 2.0f, 3.0f, 4.0f},
        {1.0f, (float)INFINITY, 2.0f, 3.0f, 4.0f},
        {(float)-INFINITY, (float)-INFINITY, (float)-INFINITY, (float)-INFINITY, (float)-INFINITY},
        {(float)-INFINITY, 0.0f, -1000.0f, (float)-INFINITY, 0.0f},
        {10000.0f, 10001.0f, 9999.0f, 10000.5f, 9998.0f}
    };
    for (int c = 0; c < 5; ++c) {
        float sg[5], sr[5];
        rt_neon_softmax_f32(sm_cases[c], sg, 1, 5);
        ref_softmax(sm_cases[c], sr, 1, 5);
        check_array_close("softmax_edges", sg, sr, 5, 1e-6f, 1e-5f);
    }
    printf("[PASS] RMSNorm, LayerNorm, Softmax, SiLU/SwiGLU, GELU(erf+tanh), RoPE + IEEE edges\n");
}

static void test_paged_attn(void) {
    const int64_t dims[] = {1, 3, 4, 5, 15, 16, 17, 33, 64, 65};
    const int64_t n_blocks = 6, n_kv = 2, kv_h = 1, bsz = 4;
    const int32_t bt[4] = {4, 1, 5, 0}; /* non-contiguous physical page map */
    for (size_t id = 0; id < sizeof(dims) / sizeof(dims[0]); ++id) {
        int64_t D = dims[id];
        int64_t pool_elems = n_blocks * n_kv * bsz * D;
        float *Q = (float *)malloc((size_t)D * sizeof(float));
        float *Kp = (float *)malloc((size_t)pool_elems * sizeof(float));
        float *Vp = (float *)malloc((size_t)pool_elems * sizeof(float));
        float *got = (float *)malloc((size_t)D * sizeof(float));
        float *ref = (float *)malloc((size_t)D * sizeof(float));
        for (int64_t i = 0; i < D; ++i) Q[i] = rng_f32(-1.0f, 1.0f);
        for (int64_t i = 0; i < pool_elems; ++i) {
            Kp[i] = rng_f32(-1.0f, 1.0f);
            Vp[i] = rng_f32(-2.0f, 2.0f);
        }
        float scale = 1.0f / sqrtf((float)D);
        /* L5: verify single-key dot matches dot4 bit-for-bit (group vs tail parity). */
        float d0, d1, d2, d3;
        rt_neon_paged_attn_dot4_f32(Q, Kp + 0 * D, Kp + 1 * D, Kp + 2 * D, Kp + 3 * D,
                                    D, &d0, &d1, &d2, &d3);
        float ds[4] = {d0, d1, d2, d3};
        for (int j = 0; j < 4; ++j) {
            float dj = rt_neon_paged_attn_dot_f32(Q, Kp + j * D, D);
            if (rt_neon_f32_bits(dj) != rt_neon_f32_bits(ds[j])) {
                fail_msg("paged_attn_dot_vs_dot4", "single-key dot != dot4 bit-for-bit");
            }
        }
        const int64_t lims[] = {0, 1, 3, 4, 5, 9, 13};
        for (size_t il = 0; il < sizeof(lims) / sizeof(lims[0]); ++il) {
            int64_t kl = lims[il];
            rt_neon_paged_attn_head_f32(Q, Kp, Vp, bt, n_kv, kv_h, bsz, D, kl, scale, got);
            ref_paged_attn(Q, Kp, Vp, bt, n_kv, kv_h, bsz, D, kl, scale, ref);
            check_array_close("paged_attn", got, ref, D, 1e-5f, 1e-5f);
        }
        free(Q); free(Kp); free(Vp); free(got); free(ref);
    }

    /* Overflow recovery in PagedAttention: large Q*K dot scaled back to normal range */
    int64_t D = 17;
    int64_t pe = 2 * 1 * 4 * D;
    float *Q = (float *)malloc((size_t)D * sizeof(float));
    float *Kp = (float *)malloc((size_t)pe * sizeof(float));
    float *Vp = (float *)malloc((size_t)pe * sizeof(float));
    float *got = (float *)malloc((size_t)D * sizeof(float));
    float *ref = (float *)malloc((size_t)D * sizeof(float));
    int32_t bt2[2] = {1, 0};
    for (int64_t i = 0; i < D; ++i) Q[i] = 1e20f;
    for (int64_t i = 0; i < pe; ++i) { Kp[i] = 1e20f; Vp[i] = (float)(i % 7) - 3.0f; }
    rt_neon_paged_attn_head_f32(Q, Kp, Vp, bt2, 1, 0, 4, D, 5, 1e-40f, got);
    ref_paged_attn(Q, Kp, Vp, bt2, 1, 0, 4, D, 5, 1e-40f, ref);
    check_array_close("paged_attn_overflow_recovery", got, ref, D, 1e-4f, 1e-5f);
    free(Q); free(Kp); free(Vp); free(got); free(ref);
    printf("[PASS] PagedAttention odd head dims, non-contiguous blocks, FP64 recovery\n");
}

static void test_guard_page_oob(void) {
    /* Place every input & output flush against a PROT_NONE guard page with odd sizes. */
    const int64_t M = 5, N = 7, K = 33, D = 33;
    GuardBuf gA = guard_alloc((size_t)(M * K) * sizeof(float));
    GuardBuf gB = guard_alloc((size_t)(K * N) * sizeof(float));
    GuardBuf gC = guard_alloc((size_t)(M * N) * sizeof(float));
    GuardBuf gW8 = guard_alloc((size_t)(N * K));
    GuardBuf gAq = guard_alloc((size_t)(M * K));
    GuardBuf gS = guard_alloc((size_t)N * sizeof(float));
    GuardBuf gSa = guard_alloc((size_t)M * sizeof(float));
    GuardBuf gX = guard_alloc((size_t)(3 * D) * sizeof(float));
    GuardBuf gY = guard_alloc((size_t)(3 * D) * sizeof(float));
    GuardBuf gW = guard_alloc((size_t)D * sizeof(float));
    GuardBuf gBias = guard_alloc((size_t)D * sizeof(float));

    float *A = (float *)gA.ptr, *B = (float *)gB.ptr, *C = (float *)gC.ptr;
    int8_t *W8 = (int8_t *)gW8.ptr, *Aq = (int8_t *)gAq.ptr;
    float *S = (float *)gS.ptr, *Sa = (float *)gSa.ptr;
    float *X = (float *)gX.ptr, *Y = (float *)gY.ptr, *W = (float *)gW.ptr, *Bias = (float *)gBias.ptr;
    for (int64_t i = 0; i < M * K; ++i) { A[i] = 0.25f; Aq[i] = 3; }
    for (int64_t i = 0; i < K * N; ++i) B[i] = 0.5f;
    for (int64_t i = 0; i < N * K; ++i) W8[i] = -5;
    for (int64_t i = 0; i < N; ++i) S[i] = 0.125f;
    for (int64_t i = 0; i < M; ++i) Sa[i] = 0.25f;
    for (int64_t i = 0; i < 3 * D; ++i) X[i] = 0.1f * (float)(i % 11);
    for (int64_t i = 0; i < D; ++i) { W[i] = 1.0f; Bias[i] = 0.0f; }

    rt_neon_gemv_f32(A, B, C, N, K, false);
    rt_neon_gemv_f32(A, B, C, N, K, true);
    rt_neon_gemm_f32(A, B, C, M, N, K, false, false);
    rt_neon_gemm_f32(A, B, C, M, N, K, false, true);
    rt_neon_q8_0_gemm_f32(A, W8, S, C, M, N, K);
    rt_neon_q8_sdot_gemm_f32(Aq, Sa, W8, S, C, M, N, K);
    rt_neon_rmsnorm_f32(X, W, Y, 3, D, 1e-5f);
    rt_neon_layernorm_f32(X, W, Bias, Y, 3, D, 1e-5f);
    rt_neon_softmax_f32(X, Y, 3, D);
    rt_neon_silu_f32(X, Y, 3 * D);
    rt_neon_silu_mul_f32(X, X, Y, 3 * D);
    rt_neon_gelu_f32(X, Y, 3 * D);
    rt_neon_gelu_tanh_f32(X, Y, 3 * D);

    /* Q4_G32 guard-page test (K=64, N=5) */
    GuardBuf gAq4 = guard_alloc(64 * sizeof(float));
    GuardBuf gWq4 = guard_alloc(5 * 32);
    GuardBuf gSq4 = guard_alloc(5 * 2 * sizeof(float));
    GuardBuf gYq4 = guard_alloc(5 * sizeof(float));
    for (int i = 0; i < 64; ++i) ((float *)gAq4.ptr)[i] = 0.5f;
    memset(gWq4.ptr, 0x97, 5 * 32);
    for (int i = 0; i < 10; ++i) ((float *)gSq4.ptr)[i] = 0.25f;
    rt_neon_q4_g32_gemv_f32((const float *)gAq4.ptr, (const uint8_t *)gWq4.ptr,
                            (const float *)gSq4.ptr, (float *)gYq4.ptr, 5, 64, 32);

    /* RoPE guard-page test (D=34 -> half=17, odd!) */
    GuardBuf gRx = guard_alloc(3 * 34 * sizeof(float));
    GuardBuf gRy = guard_alloc(3 * 34 * sizeof(float));
    GuardBuf gRc = guard_alloc(2 * 17 * sizeof(float));
    GuardBuf gRs = guard_alloc(2 * 17 * sizeof(float));
    memset(gRx.ptr, 0, 3 * 34 * sizeof(float));
    memset(gRc.ptr, 0, 2 * 17 * sizeof(float));
    memset(gRs.ptr, 0, 2 * 17 * sizeof(float));
    rt_neon_rope_f32((const float *)gRx.ptr, (const float *)gRc.ptr,
                     (const float *)gRs.ptr, (float *)gRy.ptr, 3, 2, 34, false);
    rt_neon_rope_interleaved_f32((const float *)gRx.ptr, (const float *)gRc.ptr,
                                 (const float *)gRs.ptr, (float *)gRy.ptr, 3, 2, 34, true);

    guard_free(gA); guard_free(gB); guard_free(gC); guard_free(gW8); guard_free(gAq);
    guard_free(gS); guard_free(gSa); guard_free(gX); guard_free(gY); guard_free(gW);
    guard_free(gBias); guard_free(gAq4); guard_free(gWq4); guard_free(gSq4); guard_free(gYq4);
    guard_free(gRx); guard_free(gRy); guard_free(gRc); guard_free(gRs);
    printf("[PASS] Guard-page OOB tail checks (zero over-reads / over-writes)\n");
}

static void test_metal_contract_and_msl_audit(void) {
    const char *src = rt_metal_msl_source();
    if (!src || src[0] == '\0') fail_msg("msl_audit", "empty MSL source");
    if (!strstr(src, "#include <metal_stdlib>")) fail_msg("msl_check", "missing <metal_stdlib>");
    if (!strstr(src, "using namespace metal;")) fail_msg("msl_check", "missing using namespace metal");
    if (strstr(src, "fast::") != NULL) fail_msg("msl_check", "forbidden fast:: math found");
    /* H1 regression guard: softmax must keep separate ssum[256] + barrier after row_max. */
    if (!strstr(src, "threadgroup float ssum[256];")) {
        fail_msg("msl_check", "alien_softmax_f32 missing dedicated ssum[256] buffer");
    }

    int braces = 0, parens = 0, brackets = 0;
    for (const char *p = src; *p; ++p) {
        if (*p == '{') braces++;
        else if (*p == '}') braces--;
        else if (*p == '(') parens++;
        else if (*p == ')') parens--;
        else if (*p == '[') brackets++;
        else if (*p == ']') brackets--;
        if (braces < 0 || parens < 0 || brackets < 0) {
            fail_msg("msl_check", "unbalanced delimiters in MSL source");
        }
    }
    if (braces != 0 || parens != 0 || brackets != 0) {
        fail_msg("msl_check", "unclosed delimiters in MSL source");
    }

    int nk = rt_metal_kernel_count();
    if (nk != 18) fail_msg("msl_check", "expected 18 Metal kernels");
    for (int i = 0; i < nk; ++i) {
        const char *kname = rt_metal_kernel_name(i);
        if (!kname) fail_msg("msl_check", "NULL kernel name");
        char needle[128];
        snprintf(needle, sizeof(needle), "kernel void %s(", kname);
        if (!strstr(src, needle)) {
            fprintf(stderr, "[FAIL] msl_check: missing kernel '%s'\n", needle);
            exit(1);
        }
    }

#ifdef __APPLE__
    /* Live Apple Silicon Metal GPU probe (including H1 softmax D=255, 256, 511 regression). */
    if (rt_metal_is_available()) {
        RtMetalCtx *mctx = NULL;
        char merr[256] = {0};
        if (rt_metal_init(&mctx, merr, sizeof(merr)) != RT_METAL_OK || !mctx) {
            fail_msg("metal_live_init", merr);
        }
        const uint32_t sm_ds[3] = {255u, 256u, 511u};
        for (int ci = 0; ci < 3; ++ci) {
            uint32_t D = sm_ds[ci];
            uint32_t rows = 16u;
            size_t n = (size_t)rows * (size_t)D;
            float *hx = (float *)malloc(n * sizeof(float));
            float *hy = (float *)malloc(n * sizeof(float));
            float *href = (float *)malloc(n * sizeof(float));
            for (size_t i = 0; i < n; ++i) hx[i] = rng_f32(-4.0f, 4.0f);
            ref_softmax(hx, href, (int64_t)rows, (int64_t)D);
            uint64_t gx = 0, gy = 0;
            if (rt_metal_alloc(mctx, n * sizeof(float), &gx) != RT_METAL_OK ||
                rt_metal_alloc(mctx, n * sizeof(float), &gy) != RT_METAL_OK ||
                rt_metal_upload(mctx, gx, hx, n * sizeof(float)) != RT_METAL_OK ||
                rt_metal_softmax_f32(mctx, gx, gy, rows, D) != RT_METAL_OK ||
                rt_metal_download(mctx, gy, hy, n * sizeof(float)) != RT_METAL_OK) {
                fail_msg("metal_live_softmax", rt_metal_last_error(mctx));
            }
            check_array_close("metal_live_softmax", hy, href, (int64_t)n, 1e-5f, 1e-5f);
            if (rt_metal_free(mctx, gx) != RT_METAL_OK || rt_metal_free(mctx, gy) != RT_METAL_OK) {
                fail_msg("metal_live_free", "failed to free Metal buffers");
            }
            free(hx); free(hy); free(href);
        }
        if (rt_metal_active_handles(mctx) != 0) {
            fail_msg("metal_live_handles", "active_handles != 0 after freeing all buffers");
        }
        rt_metal_destroy(mctx);
        printf("[PASS] Live Apple Metal GPU probe (softmax D=255/256/511, active_handles==0)\n");
    }
#else
    if (rt_metal_is_available()) fail_msg("metal_stub", "expected unavailable on Linux");
    RtMetalCtx *ctx = (RtMetalCtx *)(uintptr_t)0x1;
    char err[128] = {0};
    if (rt_metal_init(&ctx, err, sizeof(err)) != RT_METAL_ERR_UNAVAILABLE || ctx != NULL) {
        fail_msg("metal_stub", "rt_metal_init must return RT_METAL_ERR_UNAVAILABLE and NULL ctx");
    }
    if (rt_metal_active_handles(NULL) != 0) {
        fail_msg("metal_stub", "active_handles(NULL) != 0");
    }
    uint64_t h = 99;
    if (rt_metal_alloc(NULL, 64, &h) != RT_METAL_ERR_UNAVAILABLE || h != 0) {
        fail_msg("metal_stub", "rt_metal_alloc stub mismatch");
    }
    if (rt_metal_gemm_f32(NULL, 0, 0, 0, 1, 1, 1, false, false) != RT_METAL_ERR_UNAVAILABLE ||
        rt_metal_q8_0_gemv(NULL, 0, 0, 0, 0, 1, 1) != RT_METAL_ERR_UNAVAILABLE ||
        rt_metal_q4_g32_gemv(NULL, 0, 0, 0, 0, 1, 32, 32) != RT_METAL_ERR_UNAVAILABLE ||
        rt_metal_rmsnorm_f32(NULL, 0, 0, 0, 1, 1, 1e-5f) != RT_METAL_ERR_UNAVAILABLE ||
        rt_metal_rope_f32(NULL, 0, 0, 0, 0, 1, 1, 2, false) != RT_METAL_ERR_UNAVAILABLE ||
        rt_metal_softmax_f32(NULL, 0, 0, 1, 1) != RT_METAL_ERR_UNAVAILABLE ||
        rt_metal_causal_sdpa_f32(NULL, 0, 0, 0, 0, 1, 1, 1, 1, 1, 4, 0.5f, true) != RT_METAL_ERR_UNAVAILABLE ||
        rt_metal_swiglu_f32(NULL, 0, 0, 0, 1) != RT_METAL_ERR_UNAVAILABLE) {
        fail_msg("metal_stub", "Metal op stub did not return RT_METAL_ERR_UNAVAILABLE");
    }
#endif
    printf("[PASS] Metal stub contract & MSL source structure check (%d kernels)\n", nk);
}

int main(void) {
#if defined(__aarch64__)
    printf("M13 NEON parity driver: target=aarch64 dotprod=%d\n",
           (int)rt_neon_has_dotprod());
#else
    printf("M13 NEON parity driver: target=scalar-host dotprod=%d\n",
           (int)rt_neon_has_dotprod());
#endif
    test_gemv_gemm();
    test_q8_and_sdot();
    test_q4_g32();
    test_norms_softmax_acts_rope();
    test_paged_attn();
    test_guard_page_oob();
    test_metal_contract_and_msl_audit();
    printf("M13_NEON_PARITY_DRIVER_PASSED\n");
    return 0;
}
