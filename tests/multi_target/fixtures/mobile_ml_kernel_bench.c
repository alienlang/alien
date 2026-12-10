/*
 * tests/multi_target/fixtures/mobile_ml_kernel_bench.c
 * Self-contained C11 + ext/ml/rt_neon_ops.h mobile ML parity & benchmark harness
 * with optional Alien C-ABI sampler linkage (-DMOBILE_ML_WITH_ALIEN) and
 * optional JNI bridge exports (-DMOBILE_ML_JNI).
 *
 * Usage: mobile_ml_kernel_bench [--bench] [--threads N|auto]
 *   --threads (default 1, deterministic) adds pthreads row-split runs of the GEMM / Q8_0 / Q4_G32
 *   GEMV benchmarks over N threads (auto = online cores, capped at MT_MAX_THREADS); each threaded
 *   result must be bit-identical to the single-thread one, which counts as a parity failure otherwise.
 */

#if !defined(__APPLE__) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include <float.h>
#include <math.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include "../../../ext/ml/rt_neon_ops.h"

#ifdef MOBILE_ML_JNI
#include <jni.h>
#endif

#ifdef MOBILE_ML_WITH_ALIEN
extern uint32_t alien_abi_version(void);
extern int32_t alien_lib_init(void);
extern int32_t alien_lib_thread_detach(void);
extern int32_t alien_lib_shutdown(void);
extern const char *alien_last_error(void);
extern int64_t ml_sample_argmax(void *logits, int64_t vocab_size, double temp);
extern double ml_score_checksum(void *logits, int64_t vocab_size, int64_t top_k);
extern double ml_par_reduce(void *logits, int64_t vocab_size);
#endif

/* -------------------------------------------------------------------------
 * Guard-banded allocator & deterministic PRNG
 * ------------------------------------------------------------------------- */

enum { GUARD_BYTES = 64, GUARD_MAGIC = 0xA5 };

typedef struct {
    uint8_t *raw;
    void *ptr;
    size_t payload_bytes;
} GuardBuf;

static _Atomic int g_guard_errors = 0;

static GuardBuf guard_alloc(size_t bytes) {
    GuardBuf gb;
    size_t alloc_sz = bytes + 2u * GUARD_BYTES;
    gb.raw = (uint8_t *)malloc(alloc_sz);
    gb.payload_bytes = bytes;
    if (!gb.raw) {
        gb.ptr = NULL;
        atomic_fetch_add_explicit(&g_guard_errors, 1, memory_order_relaxed);
        return gb;
    }
    memset(gb.raw, GUARD_MAGIC, GUARD_BYTES);
    memset(gb.raw + GUARD_BYTES + bytes, GUARD_MAGIC, GUARD_BYTES);
    memset(gb.raw + GUARD_BYTES, 0, bytes);
    gb.ptr = (void *)(gb.raw + GUARD_BYTES);
    return gb;
}

static bool guard_verify(const GuardBuf *gb) {
    if (!gb->raw) return false;
    for (size_t i = 0; i < GUARD_BYTES; ++i) {
        if (gb->raw[i] != (uint8_t)GUARD_MAGIC) return false;
        if (gb->raw[GUARD_BYTES + gb->payload_bytes + i] != (uint8_t)GUARD_MAGIC) return false;
    }
    return true;
}

static void guard_free(GuardBuf *gb) {
    if (!gb->raw) return;
    if (!guard_verify(gb)) {
        atomic_fetch_add_explicit(&g_guard_errors, 1, memory_order_relaxed);
    }
    free(gb->raw);
    gb->raw = NULL;
    gb->ptr = NULL;
    gb->payload_bytes = 0;
}

typedef struct {
    uint64_t state;
} Prng;

static uint64_t prng_next_u64(Prng *p) {
    uint64_t z = (p->state += 0x9e3779b97f4a7c15ULL);
    z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ULL;
    z = (z ^ (z >> 27)) * 0x94d049bb133111ebULL;
    return z ^ (z >> 31);
}

static float prng_f32(Prng *p, float lo, float hi) {
    uint32_t u = (uint32_t)(prng_next_u64(p) >> 40);
    double t = (double)u / (double)(1u << 24);
    return (float)((double)lo + t * ((double)hi - (double)lo));
}

static void fill_f32(Prng *p, float *dst, int64_t n, float lo, float hi) {
    for (int64_t i = 0; i < n; ++i) dst[i] = prng_f32(p, lo, hi);
}

static double now_sec(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

#ifndef MOBILE_ML_NO_MAIN
static const char *detect_arch_name(void) {
#if defined(__aarch64__)
    return "aarch64";
#elif defined(__x86_64__)
    return "x86_64";
#else
    return "unknown";
#endif
}
#endif

/* -------------------------------------------------------------------------
 * Quantization helpers (Q8_0 per-row and Q4_G32 per-group-32)
 * ------------------------------------------------------------------------- */

static void quantize_mat_q8_0(const float *w, int8_t *wq, float *scales, int64_t N, int64_t K) {
    for (int64_t n = 0; n < N; ++n) {
        (void)rt_neon_quantize_row_q8_s8(w + n * K, wq + n * K, K, &scales[n]);
    }
}

static void quantize_mat_q4_g32(const float *w, uint8_t *wq, float *scales, int64_t N, int64_t K) {
    int64_t ng = K / 32;
    int64_t row_bytes = K / 2;
    for (int64_t n = 0; n < N; ++n) {
        const float *wrow = w + n * K;
        uint8_t *qrow = wq + n * row_bytes;
        float *srow = scales + n * ng;
        for (int64_t g = 0; g < ng; ++g) {
            const float *wg = wrow + g * 32;
            float max_abs = 0.0f;
            for (int64_t j = 0; j < 32; ++j) {
                float ax = fabsf(wg[j]);
                if (ax > max_abs) max_abs = ax;
            }
            float sc = (max_abs > 0.0f) ? (max_abs / 7.0f) : 0.0f;
            srow[g] = sc;
            for (int64_t j = 0; j < 32; j += 2) {
                int32_t q0 = 0;
                int32_t q1 = 0;
                if (sc > 0.0f) {
                    q0 = rt_neon_rne_i32(wg[j] / sc);
                    q1 = rt_neon_rne_i32(wg[j + 1] / sc);
                    if (q0 < -8) q0 = -8;
                    if (q0 > 7) q0 = 7;
                    if (q1 < -8) q1 = -8;
                    if (q1 > 7) q1 = 7;
                }
                uint8_t lo = (uint8_t)((q0 + 8) & 0x0F);
                uint8_t hi = (uint8_t)((q1 + 8) & 0x0F);
                qrow[g * 16 + (j >> 1)] = (uint8_t)(lo | (uint8_t)(hi << 4));
            }
        }
    }
}

static void quantize_act_g32(const float *a, int8_t *aq, float *a_scales, int64_t K) {
    int64_t ng = K / 32;
    for (int64_t g = 0; g < ng; ++g) {
        (void)rt_neon_quantize_row_q8_s8(a + g * 32, aq + g * 32, 32, &a_scales[g]);
    }
}

/* -------------------------------------------------------------------------
 * Independent FP64 reference kernels
 * ------------------------------------------------------------------------- */

static double max_abs_diff_f32_f64(const float *got, const double *ref, int64_t n) {
    double mx = 0.0;
    for (int64_t i = 0; i < n; ++i) {
        if (!isfinite(got[i]) || !isfinite(ref[i])) return INFINITY;
        double d = fabs((double)got[i] - ref[i]);
        if (d > mx) mx = d;
    }
    return mx;
}

static double cosine_sim_f32_f64(const float *a, const double *b, int64_t n) {
    double dot = 0.0, na = 0.0, nb = 0.0;
    for (int64_t i = 0; i < n; ++i) {
        double av = (double)a[i];
        double bv = b[i];
        dot += av * bv;
        na += av * av;
        nb += bv * bv;
    }
    if (na == 0.0 || nb == 0.0) return 0.0;
    return dot / (sqrt(na) * sqrt(nb));
}

static void ref_gemm_f64(const float *A, const float *B, double *C,
                         int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b) {
    for (int64_t m = 0; m < M; ++m) {
        for (int64_t n = 0; n < N; ++n) {
            double acc = 0.0;
            for (int64_t k = 0; k < K; ++k) {
                double av = trans_a ? (double)A[k * M + m] : (double)A[m * K + k];
                double bv = trans_b ? (double)B[n * K + k] : (double)B[k * N + n];
                acc += av * bv;
            }
            C[m * N + n] = acc;
        }
    }
}

static void ref_q8_0_gemm_f64(const float *A, const int8_t *W, const float *scales,
                              double *C, int64_t M, int64_t N, int64_t K) {
    for (int64_t m = 0; m < M; ++m) {
        for (int64_t n = 0; n < N; ++n) {
            double acc = 0.0;
            for (int64_t k = 0; k < K; ++k) {
                acc += (double)A[m * K + k] * (double)W[n * K + k];
            }
            C[m * N + n] = acc * (double)scales[n];
        }
    }
}

static void ref_q8_sdot_gemm_f64(const int8_t *Aq, const float *a_scales,
                                 const int8_t *Wq, const float *w_scales,
                                 double *C, int64_t M, int64_t N, int64_t K) {
    for (int64_t m = 0; m < M; ++m) {
        for (int64_t n = 0; n < N; ++n) {
            int64_t dot = 0;
            for (int64_t k = 0; k < K; ++k) {
                dot += (int64_t)Aq[m * K + k] * (int64_t)Wq[n * K + k];
            }
            C[m * N + n] = (double)dot * (double)a_scales[m] * (double)w_scales[n];
        }
    }
}

static void ref_q4_g32_gemm_f64(const float *A, const uint8_t *W, const float *scales,
                                double *C, int64_t M, int64_t N, int64_t K, int64_t gsz) {
    int64_t ng = K / gsz;
    int64_t row_bytes = K / 2;
    int64_t half_g = gsz / 2;
    for (int64_t m = 0; m < M; ++m) {
        for (int64_t n = 0; n < N; ++n) {
            double total = 0.0;
            for (int64_t g = 0; g < ng; ++g) {
                const float *ag = A + m * K + g * gsz;
                const uint8_t *wg = W + n * row_bytes + g * half_g;
                double gd = 0.0;
                for (int64_t j = 0; j < gsz; j += 2) {
                    uint8_t b = wg[j >> 1];
                    gd += (double)ag[j] * (double)((int)(b & 0x0Fu) - 8);
                    gd += (double)ag[j + 1] * (double)((int)((b >> 4) & 0x0Fu) - 8);
                }
                total += gd * (double)scales[n * ng + g];
            }
            C[m * N + n] = total;
        }
    }
}

static void ref_q4_g32_sdot_gemv_f64(const int8_t *aq, const float *a_scales,
                                     const uint8_t *W, const float *w_scales,
                                     double *C, int64_t N, int64_t K) {
    int64_t ng = K / 32;
    int64_t row_bytes = K / 2;
    for (int64_t n = 0; n < N; ++n) {
        double total = 0.0;
        for (int64_t g = 0; g < ng; ++g) {
            const int8_t *ag = aq + g * 32;
            const uint8_t *wg = W + n * row_bytes + g * 16;
            int64_t dot = 0;
            for (int64_t j = 0; j < 32; j += 2) {
                uint8_t b = wg[j >> 1];
                int64_t q0 = (int64_t)(b & 0x0Fu) - 8;
                int64_t q1 = (int64_t)((b >> 4) & 0x0Fu) - 8;
                dot += (int64_t)ag[j] * q0 + (int64_t)ag[j + 1] * q1;
            }
            total += (double)dot * (double)a_scales[g] * (double)w_scales[n * ng + g];
        }
        C[n] = total;
    }
}

static void ref_rmsnorm_f64(const double *x, const double *w, double *y,
                            int64_t rows, int64_t D, double eps) {
    for (int64_t r = 0; r < rows; ++r) {
        double ss = 0.0;
        for (int64_t d = 0; d < D; ++d) {
            double v = x[r * D + d];
            ss += v * v;
        }
        double inv = 1.0 / sqrt(ss / (double)D + eps);
        for (int64_t d = 0; d < D; ++d) {
            double v = x[r * D + d] * inv;
            if (w) v *= w[d];
            y[r * D + d] = v;
        }
    }
}

static void ref_rope_f64(const double *x, const double *cos_tab, const double *sin_tab,
                         double *y, int64_t rows, int64_t S, int64_t D, bool bwd) {
    int64_t half = D / 2;
    for (int64_t r = 0; r < rows; ++r) {
        int64_t s = r % S;
        const double *xr = x + r * D;
        double *yr = y + r * D;
        const double *c = cos_tab + s * half;
        const double *sn = sin_tab + s * half;
        for (int64_t k = 0; k < half; ++k) {
            double x1 = xr[k];
            double x2 = xr[half + k];
            if (!bwd) {
                yr[k] = x1 * c[k] - x2 * sn[k];
                yr[half + k] = x1 * sn[k] + x2 * c[k];
            } else {
                yr[k] = x1 * c[k] + x2 * sn[k];
                yr[half + k] = x2 * c[k] - x1 * sn[k];
            }
        }
        if ((D & 1) != 0) yr[D - 1] = xr[D - 1];
    }
}

static void ref_softmax_f64(const float *x, double *y, int64_t rows, int64_t D) {
    for (int64_t r = 0; r < rows; ++r) {
        double m = -INFINITY;
        for (int64_t d = 0; d < D; ++d) {
            double v = (double)x[r * D + d];
            if (v > m) m = v;
        }
        double sum = 0.0;
        for (int64_t d = 0; d < D; ++d) {
            double e = exp((double)x[r * D + d] - m);
            y[r * D + d] = e;
            sum += e;
        }
        for (int64_t d = 0; d < D; ++d) y[r * D + d] /= sum;
    }
}

static void ref_swiglu_f64(const double *gate, const double *up, double *y, int64_t n) {
    for (int64_t i = 0; i < n; ++i) {
        double g = gate[i];
        double sig = 1.0 / (1.0 + exp(-g));
        y[i] = (g * sig) * up[i];
    }
}

static void ref_paged_attn_head_f64(const double *q_row,
                                    const double *k_pool, const double *v_pool,
                                    const int32_t *bt_row,
                                    int64_t n_kv_heads, int64_t kv_h,
                                    int64_t block_size, int64_t D,
                                    int64_t k_limit, double scale,
                                    double *out_row) {
    double *scores = (double *)malloc((size_t)k_limit * sizeof(double));
    if (!scores) {
        for (int64_t d = 0; d < D; ++d) out_row[d] = NAN;
        return;
    }
    double mx = -INFINITY;
    for (int64_t kp = 0; kp < k_limit; ++kp) {
        int64_t blk = kp / block_size;
        int64_t slot = kp % block_size;
        int64_t phys = (int64_t)bt_row[blk];
        int64_t off = ((phys * n_kv_heads + kv_h) * block_size + slot) * D;
        double dot = 0.0;
        for (int64_t d = 0; d < D; ++d) dot += q_row[d] * k_pool[off + d];
        scores[kp] = dot * scale;
        if (scores[kp] > mx) mx = scores[kp];
    }
    double sum = 0.0;
    for (int64_t kp = 0; kp < k_limit; ++kp) {
        scores[kp] = exp(scores[kp] - mx);
        sum += scores[kp];
    }
    for (int64_t d = 0; d < D; ++d) out_row[d] = 0.0;
    for (int64_t kp = 0; kp < k_limit; ++kp) {
        double w = scores[kp] / sum;
        int64_t blk = kp / block_size;
        int64_t slot = kp % block_size;
        int64_t phys = (int64_t)bt_row[blk];
        int64_t off = ((phys * n_kv_heads + kv_h) * block_size + slot) * D;
        for (int64_t d = 0; d < D; ++d) out_row[d] += w * v_pool[off + d];
    }
    free(scores);
}

/* -------------------------------------------------------------------------
 * Part 1: Kernel parity suite against independent FP64 references
 * ------------------------------------------------------------------------- */

static int test_gemm_parity(Prng *rng) {
    const int64_t shapes[][3] = {
        {1, 1, 1}, {3, 5, 7}, {17, 19, 33}, {32, 32, 32}, {64, 48, 64}
    };
    int fails = 0;
    for (size_t s = 0; s < sizeof(shapes) / sizeof(shapes[0]); ++s) {
        int64_t M = shapes[s][0], N = shapes[s][1], K = shapes[s][2];
        GuardBuf gA = guard_alloc((size_t)(M * K) * sizeof(float));
        GuardBuf gB = guard_alloc((size_t)(K * N) * sizeof(float));
        GuardBuf gC = guard_alloc((size_t)(M * N) * sizeof(float));
        double *ref = (double *)malloc((size_t)(M * N) * sizeof(double));
        if (!gA.ptr || !gB.ptr || !gC.ptr || !ref) {
            fprintf(stderr, "FAIL gemm OOM\n");
            free(ref);
            guard_free(&gA);
            guard_free(&gB);
            guard_free(&gC);
            return fails + 1;
        }
        fill_f32(rng, (float *)gA.ptr, M * K, -1.0f, 1.0f);
        fill_f32(rng, (float *)gB.ptr, K * N, -1.0f, 1.0f);

        for (int tb = 0; tb <= 1; ++tb) {
            bool trans_b = (tb != 0);
            rt_neon_gemm_f32((const float *)gA.ptr, (const float *)gB.ptr, (float *)gC.ptr,
                             M, N, K, false, trans_b);
            ref_gemm_f64((const float *)gA.ptr, (const float *)gB.ptr, ref, M, N, K, false, trans_b);
            double err = max_abs_diff_f32_f64((const float *)gC.ptr, ref, M * N);
            if (!(err < 1e-4)) {
                fprintf(stderr, "FAIL gemm M=%lld N=%lld K=%lld tb=%d err=%.6g\n",
                        (long long)M, (long long)N, (long long)K, tb, err);
                fails++;
            }
        }
        free(ref);
        guard_free(&gA);
        guard_free(&gB);
        guard_free(&gC);
    }
    return fails;
}

static int test_q8_0_parity(Prng *rng) {
    const int64_t shapes[][3] = {
        {1, 1, 1}, {1, 5, 7}, {3, 17, 33}, {5, 64, 128}
    };
    int fails = 0;
    for (size_t s = 0; s < sizeof(shapes) / sizeof(shapes[0]); ++s) {
        int64_t M = shapes[s][0], N = shapes[s][1], K = shapes[s][2];
        GuardBuf gA = guard_alloc((size_t)(M * K) * sizeof(float));
        GuardBuf gW = guard_alloc((size_t)(N * K) * sizeof(float));
        GuardBuf gWq = guard_alloc((size_t)(N * K) * sizeof(int8_t));
        GuardBuf gWs = guard_alloc((size_t)N * sizeof(float));
        GuardBuf gAq = guard_alloc((size_t)(M * K) * sizeof(int8_t));
        GuardBuf gAs = guard_alloc((size_t)M * sizeof(float));
        GuardBuf gOut = guard_alloc((size_t)(M * N) * sizeof(float));
        double *ref = (double *)malloc((size_t)(M * N) * sizeof(double));
        if (!gA.ptr || !gW.ptr || !gWq.ptr || !gWs.ptr || !gAq.ptr || !gAs.ptr || !gOut.ptr || !ref) {
            fprintf(stderr, "FAIL q8_0 OOM\n");
            free(ref);
            guard_free(&gA); guard_free(&gW); guard_free(&gWq); guard_free(&gWs);
            guard_free(&gAq); guard_free(&gAs); guard_free(&gOut);
            return fails + 1;
        }

        fill_f32(rng, (float *)gA.ptr, M * K, -1.0f, 1.0f);
        fill_f32(rng, (float *)gW.ptr, N * K, -1.0f, 1.0f);
        quantize_mat_q8_0((const float *)gW.ptr, (int8_t *)gWq.ptr, (float *)gWs.ptr, N, K);
        for (int64_t m = 0; m < M; ++m) {
            (void)rt_neon_quantize_row_q8_s8((const float *)gA.ptr + m * K,
                                             (int8_t *)gAq.ptr + m * K, K, (float *)gAs.ptr + m);
        }

        /* FP32-activation Q8_0 GEMV/GEMM */
        rt_neon_q8_0_gemm_f32((const float *)gA.ptr, (const int8_t *)gWq.ptr,
                              (const float *)gWs.ptr, (float *)gOut.ptr, M, N, K);
        ref_q8_0_gemm_f64((const float *)gA.ptr, (const int8_t *)gWq.ptr,
                          (const float *)gWs.ptr, ref, M, N, K);
        double err_deq = max_abs_diff_f32_f64((const float *)gOut.ptr, ref, M * N);
        if (!(err_deq < 1e-4)) {
            fprintf(stderr, "FAIL q8_0_gemm M=%lld N=%lld K=%lld err=%.6g\n",
                    (long long)M, (long long)N, (long long)K, err_deq);
            fails++;
        }

        /* Int8xInt8 SDOT Q8_0 GEMV/GEMM */
        rt_neon_q8_sdot_gemm_f32((const int8_t *)gAq.ptr, (const float *)gAs.ptr,
                                 (const int8_t *)gWq.ptr, (const float *)gWs.ptr,
                                 (float *)gOut.ptr, M, N, K);
        ref_q8_sdot_gemm_f64((const int8_t *)gAq.ptr, (const float *)gAs.ptr,
                             (const int8_t *)gWq.ptr, (const float *)gWs.ptr, ref, M, N, K);
        double err_sdot = max_abs_diff_f32_f64((const float *)gOut.ptr, ref, M * N);
        if (!(err_sdot < 1e-5)) {
            fprintf(stderr, "FAIL q8_sdot_gemm M=%lld N=%lld K=%lld err=%.6g\n",
                    (long long)M, (long long)N, (long long)K, err_sdot);
            fails++;
        }

        free(ref);
        guard_free(&gA);
        guard_free(&gW);
        guard_free(&gWq);
        guard_free(&gWs);
        guard_free(&gAq);
        guard_free(&gAs);
        guard_free(&gOut);
    }
    return fails;
}

static int test_q4_g32_parity(Prng *rng) {
    const int64_t shapes[][3] = {
        {1, 1, 32}, {1, 5, 64}, {3, 19, 96}, {4, 64, 128}
    };
    int fails = 0;
    for (size_t s = 0; s < sizeof(shapes) / sizeof(shapes[0]); ++s) {
        int64_t M = shapes[s][0], N = shapes[s][1], K = shapes[s][2];
        int64_t ng = K / 32;
        GuardBuf gA = guard_alloc((size_t)(M * K) * sizeof(float));
        GuardBuf gW = guard_alloc((size_t)(N * K) * sizeof(float));
        GuardBuf gWq = guard_alloc((size_t)(N * (K / 2)) * sizeof(uint8_t));
        GuardBuf gWs = guard_alloc((size_t)(N * ng) * sizeof(float));
        GuardBuf gAq = guard_alloc((size_t)K * sizeof(int8_t));
        GuardBuf gAs = guard_alloc((size_t)ng * sizeof(float));
        GuardBuf gOut = guard_alloc((size_t)(M * N) * sizeof(float));
        double *ref = (double *)malloc((size_t)(M * N) * sizeof(double));
        if (!gA.ptr || !gW.ptr || !gWq.ptr || !gWs.ptr || !gAq.ptr || !gAs.ptr || !gOut.ptr || !ref) {
            fprintf(stderr, "FAIL q4_g32 OOM\n");
            free(ref);
            guard_free(&gA); guard_free(&gW); guard_free(&gWq); guard_free(&gWs);
            guard_free(&gAq); guard_free(&gAs); guard_free(&gOut);
            return fails + 1;
        }

        fill_f32(rng, (float *)gA.ptr, M * K, -1.0f, 1.0f);
        fill_f32(rng, (float *)gW.ptr, N * K, -1.0f, 1.0f);
        quantize_mat_q4_g32((const float *)gW.ptr, (uint8_t *)gWq.ptr, (float *)gWs.ptr, N, K);

        /* FP32-activation Q4_G32 GEMM */
        rt_neon_q4_g32_gemm_f32((const float *)gA.ptr, (const uint8_t *)gWq.ptr,
                                (const float *)gWs.ptr, (float *)gOut.ptr, M, N, K, 32);
        ref_q4_g32_gemm_f64((const float *)gA.ptr, (const uint8_t *)gWq.ptr,
                            (const float *)gWs.ptr, ref, M, N, K, 32);
        double err_deq = max_abs_diff_f32_f64((const float *)gOut.ptr, ref, M * N);
        if (!(err_deq < 1e-4)) {
            fprintf(stderr, "FAIL q4_g32_gemm M=%lld N=%lld K=%lld err=%.6g\n",
                    (long long)M, (long long)N, (long long)K, err_deq);
            fails++;
        }

        /* Int8xInt4 SDOT Q4_G32 GEMV on row 0 */
        quantize_act_g32((const float *)gA.ptr, (int8_t *)gAq.ptr, (float *)gAs.ptr, K);
        rt_neon_q4_g32_sdot_gemv_f32((const int8_t *)gAq.ptr, (const float *)gAs.ptr,
                                     (const uint8_t *)gWq.ptr, (const float *)gWs.ptr,
                                     (float *)gOut.ptr, N, K);
        ref_q4_g32_sdot_gemv_f64((const int8_t *)gAq.ptr, (const float *)gAs.ptr,
                                 (const uint8_t *)gWq.ptr, (const float *)gWs.ptr, ref, N, K);
        double err_sdot = max_abs_diff_f32_f64((const float *)gOut.ptr, ref, N);
        if (!(err_sdot < 1e-5)) {
            fprintf(stderr, "FAIL q4_g32_sdot_gemv N=%lld K=%lld err=%.6g\n",
                    (long long)N, (long long)K, err_sdot);
            fails++;
        }

        free(ref);
        guard_free(&gA);
        guard_free(&gW);
        guard_free(&gWq);
        guard_free(&gWs);
        guard_free(&gAq);
        guard_free(&gAs);
        guard_free(&gOut);
    }
    return fails;
}

static int test_elementwise_and_norm_parity(Prng *rng) {
    int fails = 0;
    const int64_t dims[] = {1, 7, 33, 64, 256};

    /* RMSNorm */
    for (size_t i = 0; i < sizeof(dims) / sizeof(dims[0]); ++i) {
        int64_t rows = 3, D = dims[i];
        GuardBuf gX = guard_alloc((size_t)(rows * D) * sizeof(float));
        GuardBuf gW = guard_alloc((size_t)D * sizeof(float));
        GuardBuf gY = guard_alloc((size_t)(rows * D) * sizeof(float));
        double *xd = (double *)malloc((size_t)(rows * D) * sizeof(double));
        double *wd = (double *)malloc((size_t)D * sizeof(double));
        double *ref = (double *)malloc((size_t)(rows * D) * sizeof(double));
        if (!gX.ptr || !gW.ptr || !gY.ptr || !xd || !wd || !ref) {
            fprintf(stderr, "FAIL rmsnorm OOM\n");
            free(xd); free(wd); free(ref);
            guard_free(&gX); guard_free(&gW); guard_free(&gY);
            return fails + 1;
        }
        fill_f32(rng, (float *)gX.ptr, rows * D, -2.0f, 2.0f);
        fill_f32(rng, (float *)gW.ptr, D, 0.5f, 1.5f);
        for (int64_t j = 0; j < rows * D; ++j) xd[j] = (double)((float *)gX.ptr)[j];
        for (int64_t j = 0; j < D; ++j) wd[j] = (double)((float *)gW.ptr)[j];
        rt_neon_rmsnorm_f32((const float *)gX.ptr, (const float *)gW.ptr, (float *)gY.ptr, rows, D, 1e-5f);
        ref_rmsnorm_f64(xd, wd, ref, rows, D, 1e-5);
        double err = max_abs_diff_f32_f64((const float *)gY.ptr, ref, rows * D);
        if (!(err < 1e-5)) {
            fprintf(stderr, "FAIL rmsnorm D=%lld err=%.6g\n", (long long)D, err);
            fails++;
        }
        free(xd); free(wd); free(ref);
        guard_free(&gX); guard_free(&gW); guard_free(&gY);
    }

    /* Softmax */
    for (size_t i = 0; i < sizeof(dims) / sizeof(dims[0]); ++i) {
        int64_t rows = 4, D = dims[i];
        GuardBuf gX = guard_alloc((size_t)(rows * D) * sizeof(float));
        GuardBuf gY = guard_alloc((size_t)(rows * D) * sizeof(float));
        double *ref = (double *)malloc((size_t)(rows * D) * sizeof(double));
        if (!gX.ptr || !gY.ptr || !ref) {
            fprintf(stderr, "FAIL softmax OOM\n");
            free(ref);
            guard_free(&gX); guard_free(&gY);
            return fails + 1;
        }
        fill_f32(rng, (float *)gX.ptr, rows * D, -4.0f, 4.0f);
        rt_neon_softmax_f32((const float *)gX.ptr, (float *)gY.ptr, rows, D);
        ref_softmax_f64((const float *)gX.ptr, ref, rows, D);
        double err = max_abs_diff_f32_f64((const float *)gY.ptr, ref, rows * D);
        if (!(err < 1e-5)) {
            fprintf(stderr, "FAIL softmax D=%lld err=%.6g\n", (long long)D, err);
            fails++;
        }
        free(ref);
        guard_free(&gX); guard_free(&gY);
    }

    /* SwiGLU */
    for (size_t i = 0; i < sizeof(dims) / sizeof(dims[0]); ++i) {
        int64_t n = dims[i];
        GuardBuf gG = guard_alloc((size_t)n * sizeof(float));
        GuardBuf gU = guard_alloc((size_t)n * sizeof(float));
        GuardBuf gY = guard_alloc((size_t)n * sizeof(float));
        double *gd = (double *)malloc((size_t)n * sizeof(double));
        double *ud = (double *)malloc((size_t)n * sizeof(double));
        double *ref = (double *)malloc((size_t)n * sizeof(double));
        if (!gG.ptr || !gU.ptr || !gY.ptr || !gd || !ud || !ref) {
            fprintf(stderr, "FAIL swiglu OOM\n");
            free(gd); free(ud); free(ref);
            guard_free(&gG); guard_free(&gU); guard_free(&gY);
            return fails + 1;
        }
        fill_f32(rng, (float *)gG.ptr, n, -5.0f, 5.0f);
        fill_f32(rng, (float *)gU.ptr, n, -2.0f, 2.0f);
        for (int64_t j = 0; j < n; ++j) {
            gd[j] = (double)((float *)gG.ptr)[j];
            ud[j] = (double)((float *)gU.ptr)[j];
        }
        rt_neon_silu_mul_f32((const float *)gG.ptr, (const float *)gU.ptr, (float *)gY.ptr, n);
        ref_swiglu_f64(gd, ud, ref, n);
        double err = max_abs_diff_f32_f64((const float *)gY.ptr, ref, n);
        if (!(err < 1e-5)) {
            fprintf(stderr, "FAIL swiglu n=%lld err=%.6g\n", (long long)n, err);
            fails++;
        }
        free(gd); free(ud); free(ref);
        guard_free(&gG); guard_free(&gU); guard_free(&gY);
    }

    /* RoPE (fwd + bwd) */
    const int64_t rope_dims[] = {8, 32, 64};
    for (size_t i = 0; i < sizeof(rope_dims) / sizeof(rope_dims[0]); ++i) {
        int64_t rows = 6, S = 3, D = rope_dims[i], half = D / 2;
        GuardBuf gX = guard_alloc((size_t)(rows * D) * sizeof(float));
        GuardBuf gY = guard_alloc((size_t)(rows * D) * sizeof(float));
        GuardBuf gC = guard_alloc((size_t)(S * half) * sizeof(float));
        GuardBuf gS = guard_alloc((size_t)(S * half) * sizeof(float));
        double *xd = (double *)malloc((size_t)(rows * D) * sizeof(double));
        double *cd = (double *)malloc((size_t)(S * half) * sizeof(double));
        double *sd = (double *)malloc((size_t)(S * half) * sizeof(double));
        double *ref = (double *)malloc((size_t)(rows * D) * sizeof(double));
        if (!gX.ptr || !gY.ptr || !gC.ptr || !gS.ptr || !xd || !cd || !sd || !ref) {
            fprintf(stderr, "FAIL rope OOM\n");
            free(xd); free(cd); free(sd); free(ref);
            guard_free(&gX); guard_free(&gY); guard_free(&gC); guard_free(&gS);
            return fails + 1;
        }
        fill_f32(rng, (float *)gX.ptr, rows * D, -2.0f, 2.0f);
        for (int64_t s = 0; s < S; ++s) {
            for (int64_t k = 0; k < half; ++k) {
                double theta = (double)(s + 1) * pow(10000.0, -2.0 * (double)k / (double)D);
                ((float *)gC.ptr)[s * half + k] = (float)cos(theta);
                ((float *)gS.ptr)[s * half + k] = (float)sin(theta);
                cd[s * half + k] = (double)((float *)gC.ptr)[s * half + k];
                sd[s * half + k] = (double)((float *)gS.ptr)[s * half + k];
            }
        }
        for (int64_t j = 0; j < rows * D; ++j) xd[j] = (double)((float *)gX.ptr)[j];
        for (int bwd = 0; bwd <= 1; ++bwd) {
            rt_neon_rope_f32((const float *)gX.ptr, (const float *)gC.ptr, (const float *)gS.ptr,
                             (float *)gY.ptr, rows, S, D, bwd != 0);
            ref_rope_f64(xd, cd, sd, ref, rows, S, D, bwd != 0);
            double err = max_abs_diff_f32_f64((const float *)gY.ptr, ref, rows * D);
            if (!(err < 1e-5)) {
                fprintf(stderr, "FAIL rope D=%lld bwd=%d err=%.6g\n", (long long)D, bwd, err);
                fails++;
            }
        }
        free(xd); free(cd); free(sd); free(ref);
        guard_free(&gX); guard_free(&gY); guard_free(&gC); guard_free(&gS);
    }

    return fails;
}

static int test_paged_attention_parity(Prng *rng) {
    int fails = 0;
    const int64_t cfgs[][4] = {
        /* {n_heads, n_kv_heads, head_dim, k_limit} */
        {4, 2, 64, 16},
        {4, 2, 19, 11}
    };
    const int64_t block_size = 4;
    const int64_t n_phys_blocks = 6;
    const int32_t bt_row[4] = {3, 1, 5, 0};

    for (size_t c = 0; c < sizeof(cfgs) / sizeof(cfgs[0]); ++c) {
        int64_t H = cfgs[c][0], Hkv = cfgs[c][1], D = cfgs[c][2], k_limit = cfgs[c][3];
        int64_t pool_sz = n_phys_blocks * Hkv * block_size * D;
        GuardBuf gQ = guard_alloc((size_t)(H * D) * sizeof(float));
        GuardBuf gK = guard_alloc((size_t)pool_sz * sizeof(float));
        GuardBuf gV = guard_alloc((size_t)pool_sz * sizeof(float));
        GuardBuf gO = guard_alloc((size_t)(H * D) * sizeof(float));
        double *qd = (double *)malloc((size_t)(H * D) * sizeof(double));
        double *kd = (double *)malloc((size_t)pool_sz * sizeof(double));
        double *vd = (double *)malloc((size_t)pool_sz * sizeof(double));
        double *ref = (double *)malloc((size_t)D * sizeof(double));
        if (!gQ.ptr || !gK.ptr || !gV.ptr || !gO.ptr || !qd || !kd || !vd || !ref) {
            fprintf(stderr, "FAIL paged_attn OOM\n");
            free(qd); free(kd); free(vd); free(ref);
            guard_free(&gQ); guard_free(&gK); guard_free(&gV); guard_free(&gO);
            return fails + 1;
        }

        fill_f32(rng, (float *)gQ.ptr, H * D, -1.0f, 1.0f);
        fill_f32(rng, (float *)gK.ptr, pool_sz, -1.0f, 1.0f);
        fill_f32(rng, (float *)gV.ptr, pool_sz, -1.0f, 1.0f);
        for (int64_t j = 0; j < H * D; ++j) qd[j] = (double)((float *)gQ.ptr)[j];
        for (int64_t j = 0; j < pool_sz; ++j) {
            kd[j] = (double)((float *)gK.ptr)[j];
            vd[j] = (double)((float *)gV.ptr)[j];
        }

        float scale = 1.0f / sqrtf((float)D);
        for (int64_t h = 0; h < H; ++h) {
            int64_t kv_h = h / (H / Hkv);
            rt_neon_paged_attn_head_f32((const float *)gQ.ptr + h * D,
                                        (const float *)gK.ptr, (const float *)gV.ptr,
                                        bt_row, Hkv, kv_h, block_size, D, k_limit, scale,
                                        (float *)gO.ptr + h * D);
            ref_paged_attn_head_f64(qd + h * D, kd, vd, bt_row, Hkv, kv_h,
                                    block_size, D, k_limit, (double)scale, ref);
            double err = max_abs_diff_f32_f64((const float *)gO.ptr + h * D, ref, D);
            if (!(err < 1e-5)) {
                fprintf(stderr, "FAIL paged_attn H=%lld D=%lld h=%lld err=%.6g\n",
                        (long long)H, (long long)D, (long long)h, err);
                fails++;
            }
        }
        free(qd); free(kd); free(vd); free(ref);
        guard_free(&gQ); guard_free(&gK); guard_free(&gV); guard_free(&gO);
    }
    return fails;
}

/* -------------------------------------------------------------------------
 * Part 2: 2-Layer Tiny Llama-Style Transformer Decode E2E
 * Config: L=2, D=256, H=4, Hkv=2, head_dim=64, FFN=512, seq=16, vocab=256
 * ------------------------------------------------------------------------- */

enum {
    LLAMA_L = 2,
    LLAMA_D = 256,
    LLAMA_H = 4,
    LLAMA_HKV = 2,
    LLAMA_HD = 64,
    LLAMA_FFN = 512,
    LLAMA_SEQ = 16,
    LLAMA_BLK = 4,
    LLAMA_NBLK = 4,
    LLAMA_VOCAB = 256
};

typedef struct {
    float *f32;
    int8_t *q8;
    float *q8_s;
    uint8_t *q4;
    float *q4_s;
    int64_t N;
    int64_t K;
} QuantLinear;

static void linear_free(QuantLinear *lin) {
    free(lin->f32);
    free(lin->q8);
    free(lin->q8_s);
    free(lin->q4);
    free(lin->q4_s);
    memset(lin, 0, sizeof(*lin));
}

static bool linear_init(Prng *rng, QuantLinear *lin, int64_t N, int64_t K, float scale_std) {
    memset(lin, 0, sizeof(*lin));
    lin->N = N;
    lin->K = K;
    lin->f32 = (float *)malloc((size_t)(N * K) * sizeof(float));
    lin->q8 = (int8_t *)malloc((size_t)(N * K) * sizeof(int8_t));
    lin->q8_s = (float *)malloc((size_t)N * sizeof(float));
    lin->q4 = (uint8_t *)malloc((size_t)(N * (K / 2)) * sizeof(uint8_t));
    lin->q4_s = (float *)malloc((size_t)(N * (K / 32)) * sizeof(float));
    if (!lin->f32 || !lin->q8 || !lin->q8_s || !lin->q4 || !lin->q4_s) {
        linear_free(lin);
        return false;
    }
    fill_f32(rng, lin->f32, N * K, -scale_std, scale_std);
    quantize_mat_q8_0(lin->f32, lin->q8, lin->q8_s, N, K);
    quantize_mat_q4_g32(lin->f32, lin->q4, lin->q4_s, N, K);
    return true;
}

typedef struct {
    float norm_attn[LLAMA_D];
    float norm_ffn[LLAMA_D];
    QuantLinear wq;
    QuantLinear wk;
    QuantLinear wv;
    QuantLinear wo;
    QuantLinear w_gate;
    QuantLinear w_up;
    QuantLinear w_down;
    float *k_pool_init;
    float *v_pool_init;
} TinyLlamaLayer;

typedef struct {
    TinyLlamaLayer layers[LLAMA_L];
    float norm_out[LLAMA_D];
    QuantLinear lm_head;
    float cos_tab[LLAMA_SEQ * (LLAMA_HD / 2)];
    float sin_tab[LLAMA_SEQ * (LLAMA_HD / 2)];
    float x_in[LLAMA_D];
    int32_t bt_row[LLAMA_NBLK];
} TinyLlama;

static void tiny_llama_free(TinyLlama *m) {
    for (int l = 0; l < LLAMA_L; ++l) {
        linear_free(&m->layers[l].wq);
        linear_free(&m->layers[l].wk);
        linear_free(&m->layers[l].wv);
        linear_free(&m->layers[l].wo);
        linear_free(&m->layers[l].w_gate);
        linear_free(&m->layers[l].w_up);
        linear_free(&m->layers[l].w_down);
        free(m->layers[l].k_pool_init);
        free(m->layers[l].v_pool_init);
    }
    linear_free(&m->lm_head);
    memset(m, 0, sizeof(*m));
}

static bool tiny_llama_init(TinyLlama *m, uint64_t seed) {
    Prng rng = {seed};
    const int64_t kv_dim = LLAMA_HKV * LLAMA_HD;
    const int64_t pool_sz = LLAMA_NBLK * LLAMA_HKV * LLAMA_BLK * LLAMA_HD;
    memset(m, 0, sizeof(*m));

    m->bt_row[0] = 2;
    m->bt_row[1] = 0;
    m->bt_row[2] = 3;
    m->bt_row[3] = 1;

    fill_f32(&rng, m->x_in, LLAMA_D, -0.5f, 0.5f);
    fill_f32(&rng, m->norm_out, LLAMA_D, 0.8f, 1.2f);
    for (int64_t s = 0; s < LLAMA_SEQ; ++s) {
        for (int64_t k = 0; k < LLAMA_HD / 2; ++k) {
            double theta = (double)s * pow(10000.0, -2.0 * (double)k / (double)LLAMA_HD);
            m->cos_tab[s * (LLAMA_HD / 2) + k] = (float)cos(theta);
            m->sin_tab[s * (LLAMA_HD / 2) + k] = (float)sin(theta);
        }
    }

    for (int l = 0; l < LLAMA_L; ++l) {
        TinyLlamaLayer *ly = &m->layers[l];
        fill_f32(&rng, ly->norm_attn, LLAMA_D, 0.8f, 1.2f);
        fill_f32(&rng, ly->norm_ffn, LLAMA_D, 0.8f, 1.2f);
        if (!linear_init(&rng, &ly->wq, LLAMA_D, LLAMA_D, 0.12f) ||
            !linear_init(&rng, &ly->wk, kv_dim, LLAMA_D, 0.12f) ||
            !linear_init(&rng, &ly->wv, kv_dim, LLAMA_D, 0.12f) ||
            !linear_init(&rng, &ly->wo, LLAMA_D, LLAMA_D, 0.12f) ||
            !linear_init(&rng, &ly->w_gate, LLAMA_FFN, LLAMA_D, 0.10f) ||
            !linear_init(&rng, &ly->w_up, LLAMA_FFN, LLAMA_D, 0.10f) ||
            !linear_init(&rng, &ly->w_down, LLAMA_D, LLAMA_FFN, 0.10f)) {
            tiny_llama_free(m);
            return false;
        }
        ly->k_pool_init = (float *)malloc((size_t)pool_sz * sizeof(float));
        ly->v_pool_init = (float *)malloc((size_t)pool_sz * sizeof(float));
        if (!ly->k_pool_init || !ly->v_pool_init) {
            tiny_llama_free(m);
            return false;
        }
        fill_f32(&rng, ly->k_pool_init, pool_sz, -0.4f, 0.4f);
        fill_f32(&rng, ly->v_pool_init, pool_sz, -0.4f, 0.4f);
    }

    if (!linear_init(&rng, &m->lm_head, LLAMA_VOCAB, LLAMA_D, 0.12f)) {
        tiny_llama_free(m);
        return false;
    }
    return true;
}

static void apply_linear_mode(const float *x, const QuantLinear *lin, float *out, int mode) {
    if (mode == 0) {
        rt_neon_gemv_f32(x, lin->f32, out, lin->N, lin->K, true);
    } else if (mode == 1) {
        int8_t aq[LLAMA_FFN];
        float a_scale = 0.0f;
        (void)rt_neon_quantize_row_q8_s8(x, aq, lin->K, &a_scale);
        rt_neon_q8_sdot_gemv_f32(aq, a_scale, lin->q8, lin->q8_s, out, lin->N, lin->K);
    } else {
        int8_t aq[LLAMA_FFN];
        float a_scales[LLAMA_FFN / 32];
        quantize_act_g32(x, aq, a_scales, lin->K);
        rt_neon_q4_g32_sdot_gemv_f32(aq, a_scales, lin->q4, lin->q4_s, out, lin->N, lin->K);
    }
}

/* mode: 0 = FP32 NEON, 1 = Q8_0 SDOT, 2 = Q4_G32 SDOT */
static bool tiny_llama_decode_neon(const TinyLlama *m, int mode, float *logits_out) {
    const int64_t pos = LLAMA_SEQ - 1;
    const int64_t pool_sz = LLAMA_NBLK * LLAMA_HKV * LLAMA_BLK * LLAMA_HD;
    const float attn_scale = 1.0f / sqrtf((float)LLAMA_HD);
    const float *cos_p = m->cos_tab + pos * (LLAMA_HD / 2);
    const float *sin_p = m->sin_tab + pos * (LLAMA_HD / 2);

    GuardBuf gX = guard_alloc(LLAMA_D * sizeof(float));
    GuardBuf gNorm = guard_alloc(LLAMA_D * sizeof(float));
    GuardBuf gQ = guard_alloc(LLAMA_D * sizeof(float));
    GuardBuf gK = guard_alloc((LLAMA_HKV * LLAMA_HD) * sizeof(float));
    GuardBuf gV = guard_alloc((LLAMA_HKV * LLAMA_HD) * sizeof(float));
    GuardBuf gAttn = guard_alloc(LLAMA_D * sizeof(float));
    GuardBuf gProj = guard_alloc(LLAMA_D * sizeof(float));
    GuardBuf gGate = guard_alloc(LLAMA_FFN * sizeof(float));
    GuardBuf gUp = guard_alloc(LLAMA_FFN * sizeof(float));
    GuardBuf gSwi = guard_alloc(LLAMA_FFN * sizeof(float));
    GuardBuf gKpool = guard_alloc((size_t)pool_sz * sizeof(float));
    GuardBuf gVpool = guard_alloc((size_t)pool_sz * sizeof(float));

    if (!gX.ptr || !gNorm.ptr || !gQ.ptr || !gK.ptr || !gV.ptr || !gAttn.ptr ||
        !gProj.ptr || !gGate.ptr || !gUp.ptr || !gSwi.ptr || !gKpool.ptr || !gVpool.ptr) {
        guard_free(&gX); guard_free(&gNorm); guard_free(&gQ); guard_free(&gK);
        guard_free(&gV); guard_free(&gAttn); guard_free(&gProj); guard_free(&gGate);
        guard_free(&gUp); guard_free(&gSwi); guard_free(&gKpool); guard_free(&gVpool);
        return false;
    }

    float *x = (float *)gX.ptr;
    float *norm = (float *)gNorm.ptr;
    float *q = (float *)gQ.ptr;
    float *k = (float *)gK.ptr;
    float *v = (float *)gV.ptr;
    float *attn = (float *)gAttn.ptr;
    float *proj = (float *)gProj.ptr;
    float *gate = (float *)gGate.ptr;
    float *up = (float *)gUp.ptr;
    float *swi = (float *)gSwi.ptr;
    float *k_pool = (float *)gKpool.ptr;
    float *v_pool = (float *)gVpool.ptr;

    memcpy(x, m->x_in, LLAMA_D * sizeof(float));

    for (int l = 0; l < LLAMA_L; ++l) {
        const TinyLlamaLayer *ly = &m->layers[l];
        memcpy(k_pool, ly->k_pool_init, (size_t)pool_sz * sizeof(float));
        memcpy(v_pool, ly->v_pool_init, (size_t)pool_sz * sizeof(float));

        rt_neon_rmsnorm_f32(x, ly->norm_attn, norm, 1, LLAMA_D, 1e-5f);
        apply_linear_mode(norm, &ly->wq, q, mode);
        apply_linear_mode(norm, &ly->wk, k, mode);
        apply_linear_mode(norm, &ly->wv, v, mode);

        /* Apply RoPE at decode position pos to Q heads and K heads */
        rt_neon_rope_f32(q, cos_p, sin_p, q, LLAMA_H, 1, LLAMA_HD, false);
        rt_neon_rope_f32(k, cos_p, sin_p, k, LLAMA_HKV, 1, LLAMA_HD, false);

        /* Write new K/V into paged cache at position pos */
        int64_t blk = pos / LLAMA_BLK;
        int64_t slot = pos % LLAMA_BLK;
        int64_t phys = (int64_t)m->bt_row[blk];
        for (int64_t kh = 0; kh < LLAMA_HKV; ++kh) {
            int64_t off = ((phys * LLAMA_HKV + kh) * LLAMA_BLK + slot) * LLAMA_HD;
            memcpy(k_pool + off, k + kh * LLAMA_HD, LLAMA_HD * sizeof(float));
            memcpy(v_pool + off, v + kh * LLAMA_HD, LLAMA_HD * sizeof(float));
        }

        /* GQA PagedAttention over [0..LLAMA_SEQ) */
        for (int64_t h = 0; h < LLAMA_H; ++h) {
            int64_t kv_h = h / (LLAMA_H / LLAMA_HKV);
            rt_neon_paged_attn_head_f32(q + h * LLAMA_HD, k_pool, v_pool, m->bt_row,
                                        LLAMA_HKV, kv_h, LLAMA_BLK, LLAMA_HD,
                                        LLAMA_SEQ, attn_scale, attn + h * LLAMA_HD);
        }

        apply_linear_mode(attn, &ly->wo, proj, mode);
        for (int64_t d = 0; d < LLAMA_D; ++d) x[d] += proj[d];

        /* FFN with SwiGLU */
        rt_neon_rmsnorm_f32(x, ly->norm_ffn, norm, 1, LLAMA_D, 1e-5f);
        apply_linear_mode(norm, &ly->w_gate, gate, mode);
        apply_linear_mode(norm, &ly->w_up, up, mode);
        rt_neon_silu_mul_f32(gate, up, swi, LLAMA_FFN);
        apply_linear_mode(swi, &ly->w_down, proj, mode);
        for (int64_t d = 0; d < LLAMA_D; ++d) x[d] += proj[d];
    }

    rt_neon_rmsnorm_f32(x, m->norm_out, norm, 1, LLAMA_D, 1e-5f);
    apply_linear_mode(norm, &m->lm_head, logits_out, mode);

    guard_free(&gX);
    guard_free(&gNorm);
    guard_free(&gQ);
    guard_free(&gK);
    guard_free(&gV);
    guard_free(&gAttn);
    guard_free(&gProj);
    guard_free(&gGate);
    guard_free(&gUp);
    guard_free(&gSwi);
    guard_free(&gKpool);
    guard_free(&gVpool);
    return true;
}

static void ref_linear_f64(const double *x, const float *w, double *out, int64_t N, int64_t K) {
    for (int64_t n = 0; n < N; ++n) {
        double acc = 0.0;
        for (int64_t k = 0; k < K; ++k) acc += x[k] * (double)w[n * K + k];
        out[n] = acc;
    }
}

static bool tiny_llama_decode_f64_ref(const TinyLlama *m, double *logits_out) {
    const int64_t pos = LLAMA_SEQ - 1;
    const int64_t pool_sz = LLAMA_NBLK * LLAMA_HKV * LLAMA_BLK * LLAMA_HD;
    const double attn_scale = 1.0 / sqrt((double)LLAMA_HD);

    double x[LLAMA_D], norm[LLAMA_D], nw[LLAMA_D];
    double q[LLAMA_D], k[LLAMA_HKV * LLAMA_HD], v[LLAMA_HKV * LLAMA_HD];
    double attn[LLAMA_D], proj[LLAMA_D];
    double gate[LLAMA_FFN], up[LLAMA_FFN], swi[LLAMA_FFN];
    double cos_p[LLAMA_HD / 2], sin_p[LLAMA_HD / 2];
    double *k_pool = (double *)malloc((size_t)pool_sz * sizeof(double));
    double *v_pool = (double *)malloc((size_t)pool_sz * sizeof(double));
    if (!k_pool || !v_pool) {
        free(k_pool);
        free(v_pool);
        return false;
    }

    for (int64_t d = 0; d < LLAMA_D; ++d) x[d] = (double)m->x_in[d];
    for (int64_t i = 0; i < LLAMA_HD / 2; ++i) {
        cos_p[i] = (double)m->cos_tab[pos * (LLAMA_HD / 2) + i];
        sin_p[i] = (double)m->sin_tab[pos * (LLAMA_HD / 2) + i];
    }

    for (int l = 0; l < LLAMA_L; ++l) {
        const TinyLlamaLayer *ly = &m->layers[l];
        for (int64_t i = 0; i < pool_sz; ++i) {
            k_pool[i] = (double)ly->k_pool_init[i];
            v_pool[i] = (double)ly->v_pool_init[i];
        }
        for (int64_t d = 0; d < LLAMA_D; ++d) nw[d] = (double)ly->norm_attn[d];
        ref_rmsnorm_f64(x, nw, norm, 1, LLAMA_D, 1e-5);
        ref_linear_f64(norm, ly->wq.f32, q, LLAMA_D, LLAMA_D);
        ref_linear_f64(norm, ly->wk.f32, k, LLAMA_HKV * LLAMA_HD, LLAMA_D);
        ref_linear_f64(norm, ly->wv.f32, v, LLAMA_HKV * LLAMA_HD, LLAMA_D);

        ref_rope_f64(q, cos_p, sin_p, q, LLAMA_H, 1, LLAMA_HD, false);
        ref_rope_f64(k, cos_p, sin_p, k, LLAMA_HKV, 1, LLAMA_HD, false);

        int64_t blk = pos / LLAMA_BLK;
        int64_t slot = pos % LLAMA_BLK;
        int64_t phys = (int64_t)m->bt_row[blk];
        for (int64_t kh = 0; kh < LLAMA_HKV; ++kh) {
            int64_t off = ((phys * LLAMA_HKV + kh) * LLAMA_BLK + slot) * LLAMA_HD;
            for (int64_t d = 0; d < LLAMA_HD; ++d) {
                k_pool[off + d] = k[kh * LLAMA_HD + d];
                v_pool[off + d] = v[kh * LLAMA_HD + d];
            }
        }
        for (int64_t h = 0; h < LLAMA_H; ++h) {
            int64_t kv_h = h / (LLAMA_H / LLAMA_HKV);
            ref_paged_attn_head_f64(q + h * LLAMA_HD, k_pool, v_pool, m->bt_row,
                                    LLAMA_HKV, kv_h, LLAMA_BLK, LLAMA_HD,
                                    LLAMA_SEQ, attn_scale, attn + h * LLAMA_HD);
        }
        ref_linear_f64(attn, ly->wo.f32, proj, LLAMA_D, LLAMA_D);
        for (int64_t d = 0; d < LLAMA_D; ++d) x[d] += proj[d];

        for (int64_t d = 0; d < LLAMA_D; ++d) nw[d] = (double)ly->norm_ffn[d];
        ref_rmsnorm_f64(x, nw, norm, 1, LLAMA_D, 1e-5);
        ref_linear_f64(norm, ly->w_gate.f32, gate, LLAMA_FFN, LLAMA_D);
        ref_linear_f64(norm, ly->w_up.f32, up, LLAMA_FFN, LLAMA_D);
        ref_swiglu_f64(gate, up, swi, LLAMA_FFN);
        ref_linear_f64(swi, ly->w_down.f32, proj, LLAMA_D, LLAMA_FFN);
        for (int64_t d = 0; d < LLAMA_D; ++d) x[d] += proj[d];
    }

    for (int64_t d = 0; d < LLAMA_D; ++d) nw[d] = (double)m->norm_out[d];
    ref_rmsnorm_f64(x, nw, norm, 1, LLAMA_D, 1e-5);
    ref_linear_f64(norm, m->lm_head.f32, logits_out, LLAMA_VOCAB, LLAMA_D);

    free(k_pool);
    free(v_pool);
    return true;
}

static int64_t argmax_f64(const double *v, int64_t n) {
    int64_t best = 0;
    for (int64_t i = 1; i < n; ++i) {
        if (v[i] > v[best]) best = i;
    }
    return best;
}

static int64_t argmax_f32(const float *v, int64_t n) {
    int64_t best = 0;
    for (int64_t i = 1; i < n; ++i) {
        if (v[i] > v[best]) best = i;
    }
    return best;
}

#ifdef MOBILE_ML_WITH_ALIEN
static double ref_topk_sum_f64(const double *v, int64_t n, int64_t k) {
    bool used[LLAMA_VOCAB];
    memset(used, 0, sizeof(used));
    double sum = 0.0;
    for (int64_t step = 0; step < k && step < n; ++step) {
        int64_t best = -1;
        for (int64_t i = 0; i < n; ++i) {
            if (!used[i] && (best < 0 || v[i] > v[best])) best = i;
        }
        if (best >= 0) {
            used[best] = true;
            sum += v[best];
        }
    }
    return sum;
}
#endif

static int test_llama_2layer_e2e(void) {
    int fails = 0;
    TinyLlama model;
    if (!tiny_llama_init(&model, 0x5A17C0DE2026ULL)) {
        fprintf(stderr, "FAIL llama_init OOM\n");
        return 1;
    }

    double ref_logits[LLAMA_VOCAB];
    GuardBuf gFp32 = guard_alloc(LLAMA_VOCAB * sizeof(float));
    GuardBuf gQ8 = guard_alloc(LLAMA_VOCAB * sizeof(float));
    GuardBuf gQ4 = guard_alloc(LLAMA_VOCAB * sizeof(float));
    if (!gFp32.ptr || !gQ8.ptr || !gQ4.ptr) {
        fprintf(stderr, "FAIL llama_logits OOM\n");
        guard_free(&gFp32); guard_free(&gQ8); guard_free(&gQ4);
        tiny_llama_free(&model);
        return 1;
    }
    float *l_fp32 = (float *)gFp32.ptr;
    float *l_q8 = (float *)gQ8.ptr;
    float *l_q4 = (float *)gQ4.ptr;

    if (!tiny_llama_decode_f64_ref(&model, ref_logits) ||
        !tiny_llama_decode_neon(&model, 0, l_fp32) ||
        !tiny_llama_decode_neon(&model, 1, l_q8) ||
        !tiny_llama_decode_neon(&model, 2, l_q4)) {
        fprintf(stderr, "FAIL llama_decode OOM\n");
        guard_free(&gFp32); guard_free(&gQ8); guard_free(&gQ4);
        tiny_llama_free(&model);
        return 1;
    }

    double err_fp32 = max_abs_diff_f32_f64(l_fp32, ref_logits, LLAMA_VOCAB);
    double cos_q8 = cosine_sim_f32_f64(l_q8, ref_logits, LLAMA_VOCAB);
    double cos_q4 = cosine_sim_f32_f64(l_q4, ref_logits, LLAMA_VOCAB);
    int64_t top_ref = argmax_f64(ref_logits, LLAMA_VOCAB);
    int64_t top_fp32 = argmax_f32(l_fp32, LLAMA_VOCAB);
    int64_t top_q8 = argmax_f32(l_q8, LLAMA_VOCAB);
    int64_t top_q4 = argmax_f32(l_q4, LLAMA_VOCAB);

    if (!(err_fp32 < 1e-3)) {
        fprintf(stderr, "FAIL llama_fp32 max_err=%.6g\n", err_fp32);
        fails++;
    }
    if (!(cos_q8 > 0.995)) {
        fprintf(stderr, "FAIL llama_q8 cos=%.6f\n", cos_q8);
        fails++;
    }
    if (!(cos_q4 > 0.95)) {
        fprintf(stderr, "FAIL llama_q4 cos=%.6f\n", cos_q4);
        fails++;
    }
    if (top_fp32 != top_ref || top_q8 != top_ref || top_q4 != top_ref) {
        fprintf(stderr, "FAIL llama_top1 ref=%lld fp32=%lld q8=%lld q4=%lld\n",
                (long long)top_ref, (long long)top_fp32, (long long)top_q8, (long long)top_q4);
        fails++;
    }

    printf("llama_e2e top1=%lld fp32_err=%.3e q8_cos=%.6f q4_cos=%.6f\n",
           (long long)top_ref, err_fp32, cos_q8, cos_q4);

#ifdef MOBILE_ML_WITH_ALIEN
    {
        double q8_d[LLAMA_VOCAB];
        double ref_sum = 0.0;
        for (int64_t i = 0; i < LLAMA_VOCAB; ++i) {
            q8_d[i] = (double)l_q8[i];
            ref_sum += q8_d[i];
        }
        uint32_t abi = alien_abi_version();
        int32_t init_rc = alien_lib_init();
        if (abi != 1u || init_rc != 0) {
            fprintf(stderr, "FAIL alien_lib_init abi=%u rc=%d err=%s\n",
                    abi, init_rc, alien_last_error() ? alien_last_error() : "none");
            fails++;
        } else {
            int64_t a_greedy = ml_sample_argmax((void *)q8_d, LLAMA_VOCAB, 0.0);
            int64_t a_temp = ml_sample_argmax((void *)q8_d, LLAMA_VOCAB, 0.7);
            double a_topk = ml_score_checksum((void *)q8_d, LLAMA_VOCAB, 5);
            double a_red = ml_par_reduce((void *)q8_d, LLAMA_VOCAB);
            double exp_topk = ref_topk_sum_f64(q8_d, LLAMA_VOCAB, 5);
            if (a_greedy != top_q8 || a_temp != top_q8) {
                fprintf(stderr, "FAIL alien_sampler argmax greedy=%lld temp=%lld exp=%lld\n",
                        (long long)a_greedy, (long long)a_temp, (long long)top_q8);
                fails++;
            }
            if (!(fabs(a_topk - exp_topk) < 1e-9)) {
                fprintf(stderr, "FAIL alien_sampler topk got=%.9f exp=%.9f\n", a_topk, exp_topk);
                fails++;
            }
            if (!(fabs(a_red - ref_sum) < 1e-9)) {
                fprintf(stderr, "FAIL alien_sampler par_reduce got=%.9f exp=%.9f\n", a_red, ref_sum);
                fails++;
            }
            /* Release only this thread's Alien context. alien_lib_shutdown() is final for the whole process
             * (a later alien_lib_init() fails with "library has been shut down"), so this exported, re-callable
             * entry point leaves it to main() or the embedding app. */
            int32_t det_rc = alien_lib_thread_detach();
            if (det_rc != 0) {
                fprintf(stderr, "FAIL alien_thread_detach=%d\n", det_rc);
                fails++;
            }
            printf("alien_sampler top1=%lld top5_sum=%.6f par_sum=%.6f alien_detach=%d\n",
                   (long long)a_greedy, a_topk, a_red, det_rc);
        }
    }
#endif

    guard_free(&gFp32);
    guard_free(&gQ8);
    guard_free(&gQ4);
    tiny_llama_free(&model);
    return fails;
}

/* -------------------------------------------------------------------------
 * Part 3 & 4: Exported C ABI + Benchmark + Optional JNI bridge
 * ------------------------------------------------------------------------- */

int mobile_ml_run_parity(void) {
    Prng rng = {0x123456789ABCDEF0ULL};
    int err_before = atomic_load_explicit(&g_guard_errors, memory_order_relaxed);
    int fails = 0;
    fails += test_gemm_parity(&rng);
    fails += test_q8_0_parity(&rng);
    fails += test_q4_g32_parity(&rng);
    fails += test_elementwise_and_norm_parity(&rng);
    fails += test_paged_attention_parity(&rng);
    fails += test_llama_2layer_e2e();
    int err_after = atomic_load_explicit(&g_guard_errors, memory_order_relaxed);
    fails += (err_after - err_before);
    return fails;
}

int mobile_ml_decode_step_q8(int32_t seed, int32_t *out_top1, double *out_top1_logit) {
    if (!out_top1 || !out_top1_logit) return -1;
    TinyLlama model;
    if (!tiny_llama_init(&model, (uint64_t)(uint32_t)seed + 0x1000ULL)) return -3;
    float logits[LLAMA_VOCAB];
    if (!tiny_llama_decode_neon(&model, 1, logits)) {
        tiny_llama_free(&model);
        return -3;
    }
    int64_t top = argmax_f32(logits, LLAMA_VOCAB);
    *out_top1 = (int32_t)top;
    *out_top1_logit = (double)logits[top];
    tiny_llama_free(&model);
    return isfinite(*out_top1_logit) ? 0 : -2;
}

double mobile_ml_bench_decode_tok_per_sec(int32_t mode, int32_t iters) {
    if (iters <= 0) iters = 10;
    TinyLlama model;
    if (!tiny_llama_init(&model, 0xCAFEBABE2026ULL)) return 0.0;
    float logits[LLAMA_VOCAB];
    if (!tiny_llama_decode_neon(&model, mode, logits)) { /* warmup */
        tiny_llama_free(&model);
        return 0.0;
    }
    volatile float sink = 0.0f;
    double t0 = now_sec();
    for (int32_t i = 0; i < iters; ++i) {
        if (!tiny_llama_decode_neon(&model, mode, logits)) {
            tiny_llama_free(&model);
            return 0.0;
        }
        sink += logits[i & 15];
    }
    double dt = now_sec() - t0;
    (void)sink;
    tiny_llama_free(&model);
    if (!(dt > 0.0)) return 0.0;
    return (double)iters / dt;
}

#ifndef MOBILE_ML_NO_MAIN
/* -------------------------------------------------------------------------
 * Optional multi-threaded row-split dispatch (--threads N | auto)
 *
 * A persistent pthreads pool: run() hands rows [0, rows) to nthreads workers (the caller computes
 * chunk 0) in `align`-row chunks so every row is computed by exactly the same single-thread kernel
 * code path, and waits for all of them. Mutex + condition variables only (no pthread_barrier,
 * which macOS lacks).
 * ------------------------------------------------------------------------- */

enum { MT_MAX_THREADS = 16 };

typedef void (*MtRowFn)(const void *arg, int64_t r0, int64_t r1);

typedef struct {
    pthread_mutex_t mu;
    pthread_cond_t cv_work;
    pthread_cond_t cv_done;
    pthread_t tids[MT_MAX_THREADS];
    int nthreads;
    int pending;
    unsigned long gen;
    bool stop;
    MtRowFn fn;
    const void *arg;
    int64_t rows;
    int64_t align;
} MtPool;

typedef struct {
    MtPool *pool;
    int idx;
} MtWorkerArg;

static MtPool g_mt;
static MtWorkerArg g_mt_args[MT_MAX_THREADS];
static int g_threads = 1;

/* Rows of chunk idx: equal align-multiple chunks, the last one clipped (possibly empty). */
static void mt_chunk(const MtPool *p, int idx, int64_t *r0, int64_t *r1) {
    int64_t units = (p->rows + p->align - 1) / p->align;
    int64_t per = ((units + p->nthreads - 1) / p->nthreads) * p->align;
    int64_t a = (int64_t)idx * per, b = a + per;
    *r0 = a < p->rows ? a : p->rows;
    *r1 = b < p->rows ? b : p->rows;
}

static void *mt_worker(void *raw) {
    MtWorkerArg *wa = (MtWorkerArg *)raw;
    MtPool *p = wa->pool;
    unsigned long seen = 0;
    pthread_mutex_lock(&p->mu);
    for (;;) {
        while (p->gen == seen && !p->stop) pthread_cond_wait(&p->cv_work, &p->mu);
        if (p->stop) break;
        seen = p->gen;
        int64_t r0, r1;
        mt_chunk(p, wa->idx, &r0, &r1);
        MtRowFn fn = p->fn;
        const void *arg = p->arg;
        pthread_mutex_unlock(&p->mu);
        if (r0 < r1) fn(arg, r0, r1);
        pthread_mutex_lock(&p->mu);
        if (--p->pending == 0) pthread_cond_signal(&p->cv_done);
    }
    pthread_mutex_unlock(&p->mu);
    return NULL;
}

/* Starts nthreads - 1 workers; returns the thread count actually available (>= 1). */
static int mt_start(int nthreads) {
    MtPool *p = &g_mt;
    memset(p, 0, sizeof(*p));
    p->nthreads = 1;
    if (nthreads <= 1) return 1;
    if (pthread_mutex_init(&p->mu, NULL) != 0) return 1;
    if (pthread_cond_init(&p->cv_work, NULL) != 0) {
        pthread_mutex_destroy(&p->mu);
        return 1;
    }
    if (pthread_cond_init(&p->cv_done, NULL) != 0) {
        pthread_cond_destroy(&p->cv_work);
        pthread_mutex_destroy(&p->mu);
        return 1;
    }
    for (int i = 1; i < nthreads; ++i) {
        g_mt_args[i].pool = p;
        g_mt_args[i].idx = i;
        if (pthread_create(&p->tids[i], NULL, mt_worker, &g_mt_args[i]) != 0) break;
        p->nthreads = i + 1;
    }
    return p->nthreads;
}

static void mt_stop(void) {
    MtPool *p = &g_mt;
    if (p->nthreads <= 1) return;
    pthread_mutex_lock(&p->mu);
    p->stop = true;
    pthread_cond_broadcast(&p->cv_work);
    pthread_mutex_unlock(&p->mu);
    for (int i = 1; i < p->nthreads; ++i) pthread_join(p->tids[i], NULL);
    pthread_cond_destroy(&p->cv_done);
    pthread_cond_destroy(&p->cv_work);
    pthread_mutex_destroy(&p->mu);
    p->nthreads = 1;
}

/* Runs fn over rows [0, rows) split across the pool (inline when the pool has one thread). */
static void mt_run(MtRowFn fn, const void *arg, int64_t rows, int64_t align) {
    MtPool *p = &g_mt;
    if (p->nthreads <= 1) {
        if (rows > 0) fn(arg, 0, rows);
        return;
    }
    pthread_mutex_lock(&p->mu);
    p->fn = fn;
    p->arg = arg;
    p->rows = rows;
    p->align = align > 0 ? align : 1;
    p->pending = p->nthreads - 1;
    p->gen++;
    pthread_cond_broadcast(&p->cv_work);
    int64_t r0, r1;
    mt_chunk(p, 0, &r0, &r1);
    pthread_mutex_unlock(&p->mu);
    if (r0 < r1) fn(arg, r0, r1);
    pthread_mutex_lock(&p->mu);
    while (p->pending > 0) pthread_cond_wait(&p->cv_done, &p->mu);
    pthread_mutex_unlock(&p->mu);
}

typedef struct {
    const float *A, *B;
    float *C;
    int64_t M, N, K;
} MtGemmArg;

static void mt_gemm_rows(const void *raw, int64_t r0, int64_t r1) {
    const MtGemmArg *g = (const MtGemmArg *)raw;
    rt_neon_gemm_f32_tile(g->A, g->B, g->C, g->M, g->N, g->K, false, false, r0, r1, 0, g->N);
}

typedef struct {
    const int8_t *aq;
    const float *a_scales;
    float a_scale;
    const void *wq;
    const float *ws;
    float *out;
    int64_t K;
} MtGemvArg;

static void mt_q8_rows(const void *raw, int64_t r0, int64_t r1) {
    const MtGemvArg *g = (const MtGemvArg *)raw;
    rt_neon_q8_sdot_gemv_f32(g->aq, g->a_scale, (const int8_t *)g->wq + r0 * g->K, g->ws + r0, g->out + r0,
                             r1 - r0, g->K);
}

static void mt_q4_rows(const void *raw, int64_t r0, int64_t r1) {
    const MtGemvArg *g = (const MtGemvArg *)raw;
    int64_t ng = g->K / 32;
    rt_neon_q4_g32_sdot_gemv_f32(g->aq, g->a_scales, (const uint8_t *)g->wq + r0 * (g->K / 2), g->ws + r0 * ng,
                                 g->out + r0, r1 - r0, g->K);
}

/* Times fn over the pool (same >= 20 iterations / >= 5 ms rule as the single-thread loops), checks
 * the result is bit-identical to ref, prints `<name> threads=N <unit>=... speedup=...x bitexact=B`
 * and returns 1 on a parity mismatch. work is the per-iteration flop or byte count. */
static int mt_bench(const char *name, const char *unit, double work, double st_rate, MtRowFn fn,
                    const void *arg, int64_t rows, float *out, const float *ref, size_t out_elems) {
    memset(out, 0, out_elems * sizeof(float));
    mt_run(fn, arg, rows, 8);
    bool exact = memcmp(out, ref, out_elems * sizeof(float)) == 0;
    volatile float sink = 0.0f;
    int iters = 0;
    double t0 = now_sec(), dt = 0.0;
    do {
        mt_run(fn, arg, rows, 8);
        sink += out[iters & 15];
        iters++;
        dt = now_sec() - t0;
    } while ((iters < 20 || dt < 0.005) && iters < 100000);
    (void)sink;
    double rate = (dt > 0.0) ? (work * (double)iters) / (dt * 1e9) : 0.0;
    printf("%s threads=%d %s=%.3f speedup=%.2fx bitexact=%d\n", name, g_mt.nthreads, unit, rate,
           st_rate > 0.0 ? rate / st_rate : 0.0, exact ? 1 : 0);
    if (!exact) fprintf(stderr, "FAIL %s threads=%d: result differs from the single-thread run\n", name, g_mt.nthreads);
    return exact ? 0 : 1;
}
#endif

#ifndef MOBILE_ML_NO_MAIN
/* Runs the single-thread benchmarks (and, with --threads > 1, their row-split pthreads variants);
 * returns the number of threaded-vs-single-thread parity failures. */
static int run_bench_suite(void) {
    long page_size = sysconf(_SC_PAGESIZE);
    int dotprod = rt_neon_has_dotprod() ? 1 : 0;
    int mt_fails = 0;
    printf("bench arch=%s dotprod=%d page_size=%ld\n", detect_arch_name(), dotprod, page_size);
    if (g_threads > 1) {
        int got = mt_start(g_threads);
        printf("bench threads requested=%d active=%d\n", g_threads, got);
    }

    Prng rng = {0xBEEF2026ULL};

    /* 1. gemm_f32 256x256 */
    {
        const int64_t N = 256;
        float *A = (float *)malloc((size_t)(N * N) * sizeof(float));
        float *B = (float *)malloc((size_t)(N * N) * sizeof(float));
        float *C = (float *)malloc((size_t)(N * N) * sizeof(float));
        if (!A || !B || !C) {
            fprintf(stderr, "FAIL bench gemm_f32 OOM\n");
            free(A); free(B); free(C);
            mt_stop();
            return mt_fails + 1;
        }
        fill_f32(&rng, A, N * N, -1.0f, 1.0f);
        fill_f32(&rng, B, N * N, -1.0f, 1.0f);
        rt_neon_gemm_f32(A, B, C, N, N, N, false, false);
        volatile float sink = 0.0f;
        int iters = 0;
        double t0 = now_sec();
        double dt = 0.0;
        do {
            rt_neon_gemm_f32(A, B, C, N, N, N, false, false);
            sink += C[iters & 15];
            iters++;
            dt = now_sec() - t0;
        } while ((iters < 20 || dt < 0.005) && iters < 100000);
        (void)sink;
        double gflops = (dt > 0.0) ? ((2.0 * (double)N * (double)N * (double)N * (double)iters) / (dt * 1e9)) : 0.0;
        printf("gemm_f32 256x256 gflops=%.3f\n", gflops);
        if (g_mt.nthreads > 1) {
            float *Cref = (float *)malloc((size_t)(N * N) * sizeof(float));
            if (!Cref) {
                mt_fails++;
            } else {
                memcpy(Cref, C, (size_t)(N * N) * sizeof(float));
                MtGemmArg ga = {A, B, C, N, N, N};
                mt_fails += mt_bench("gemm_f32 256x256", "gflops", 2.0 * (double)N * (double)N * (double)N, gflops,
                                     mt_gemm_rows, &ga, N, C, Cref, (size_t)(N * N));
                free(Cref);
            }
        }
        free(A); free(B); free(C);
    }

    /* 2. q8_0_gemv 2048x2048 (SDOT path) */
    {
        const int64_t N = 2048, K = 2048;
        int8_t *aq = (int8_t *)malloc((size_t)K * sizeof(int8_t));
        int8_t *wq = (int8_t *)malloc((size_t)(N * K) * sizeof(int8_t));
        float *ws = (float *)malloc((size_t)N * sizeof(float));
        float *out = (float *)malloc((size_t)N * sizeof(float));
        if (!aq || !wq || !ws || !out) {
            fprintf(stderr, "FAIL bench q8_0_gemv OOM\n");
            free(aq); free(wq); free(ws); free(out);
            mt_stop();
            return mt_fails + 1;
        }
        for (int64_t i = 0; i < K; ++i) aq[i] = (int8_t)((i % 127) - 63);
        for (int64_t i = 0; i < N * K; ++i) wq[i] = (int8_t)((i * 7 % 127) - 63);
        for (int64_t i = 0; i < N; ++i) ws[i] = 0.01f;
        rt_neon_q8_sdot_gemv_f32(aq, 0.01f, wq, ws, out, N, K);
        volatile float sink = 0.0f;
        int iters = 0;
        double t0 = now_sec();
        double dt = 0.0;
        do {
            rt_neon_q8_sdot_gemv_f32(aq, 0.01f, wq, ws, out, N, K);
            sink += out[iters & 15];
            iters++;
            dt = now_sec() - t0;
        } while ((iters < 20 || dt < 0.005) && iters < 100000);
        (void)sink;
        double bytes = (double)(N * K + N * (int64_t)sizeof(float) + K);
        double gbs = (dt > 0.0) ? ((bytes * (double)iters) / (dt * 1e9)) : 0.0;
        printf("q8_0_gemv 2048x2048 gbs=%.3f\n", gbs);
        if (g_mt.nthreads > 1) {
            float *ref = (float *)malloc((size_t)N * sizeof(float));
            if (!ref) {
                mt_fails++;
            } else {
                memcpy(ref, out, (size_t)N * sizeof(float));
                MtGemvArg qa = {aq, NULL, 0.01f, wq, ws, out, K};
                mt_fails += mt_bench("q8_0_gemv 2048x2048", "gbs", bytes, gbs, mt_q8_rows, &qa, N, out, ref, (size_t)N);
                free(ref);
            }
        }
        free(aq); free(wq); free(ws); free(out);
    }

    /* 3. q4_g32_gemv 2048x2048 (SDOT path) */
    {
        const int64_t N = 2048, K = 2048, ng = K / 32;
        int8_t *aq = (int8_t *)malloc((size_t)K * sizeof(int8_t));
        float *as = (float *)malloc((size_t)ng * sizeof(float));
        uint8_t *wq = (uint8_t *)malloc((size_t)(N * (K / 2)) * sizeof(uint8_t));
        float *ws = (float *)malloc((size_t)(N * ng) * sizeof(float));
        float *out = (float *)malloc((size_t)N * sizeof(float));
        if (!aq || !as || !wq || !ws || !out) {
            fprintf(stderr, "FAIL bench q4_g32_gemv OOM\n");
            free(aq); free(as); free(wq); free(ws); free(out);
            mt_stop();
            return mt_fails + 1;
        }
        for (int64_t i = 0; i < K; ++i) aq[i] = (int8_t)((i % 127) - 63);
        for (int64_t i = 0; i < ng; ++i) as[i] = 0.01f;
        for (int64_t i = 0; i < N * (K / 2); ++i) wq[i] = (uint8_t)(i & 0xFFu);
        for (int64_t i = 0; i < N * ng; ++i) ws[i] = 0.02f;
        rt_neon_q4_g32_sdot_gemv_f32(aq, as, wq, ws, out, N, K);
        volatile float sink = 0.0f;
        int iters = 0;
        double t0 = now_sec();
        double dt = 0.0;
        do {
            rt_neon_q4_g32_sdot_gemv_f32(aq, as, wq, ws, out, N, K);
            sink += out[iters & 15];
            iters++;
            dt = now_sec() - t0;
        } while ((iters < 20 || dt < 0.005) && iters < 100000);
        (void)sink;
        double bytes = (double)(N * (K / 2) + N * ng * (int64_t)sizeof(float) + K);
        double gbs = (dt > 0.0) ? ((bytes * (double)iters) / (dt * 1e9)) : 0.0;
        printf("q4_g32_gemv 2048x2048 gbs=%.3f\n", gbs);
        if (g_mt.nthreads > 1) {
            float *ref = (float *)malloc((size_t)N * sizeof(float));
            if (!ref) {
                mt_fails++;
            } else {
                memcpy(ref, out, (size_t)N * sizeof(float));
                MtGemvArg qa = {aq, as, 0.0f, wq, ws, out, K};
                mt_fails += mt_bench("q4_g32_gemv 2048x2048", "gbs", bytes, gbs, mt_q4_rows, &qa, N, out, ref, (size_t)N);
                free(ref);
            }
        }
        free(aq); free(as); free(wq); free(ws); free(out);
    }

    /* 4. 2-layer Llama decode FP32 / Q8_0 / Q4_G32 */
    const char *names[3] = {"llama_2layer_decode_fp32", "llama_2layer_decode_q8_0", "llama_2layer_decode_q4_g32"};
    for (int mode = 0; mode < 3; ++mode) {
        double tok_s = mobile_ml_bench_decode_tok_per_sec(mode, 10);
        double ms_tok = (tok_s > 0.0) ? (1000.0 / tok_s) : 0.0;
        printf("%s ms_per_tok=%.3f tok_per_sec=%.2f\n", names[mode], ms_tok, tok_s);
    }
    mt_stop();
    return mt_fails;
}

/* Parses --threads N|auto (also --threads=N); returns false on a malformed or out-of-range value. */
static bool parse_threads(const char *v, int *out) {
    if (strcmp(v, "auto") == 0) {
        long n = sysconf(_SC_NPROCESSORS_ONLN);
        *out = n < 1 ? 1 : (n > MT_MAX_THREADS ? MT_MAX_THREADS : (int)n);
        return true;
    }
    char *end = NULL;
    long n = strtol(v, &end, 10);
    if (end == v || *end != '\0' || n < 1 || n > MT_MAX_THREADS) return false;
    *out = (int)n;
    return true;
}
#endif

#ifdef MOBILE_ML_JNI
JNIEXPORT jint JNICALL Java_dev_alien_ml_MobileMlBridge_runParity(JNIEnv *env, jclass cls) {
    (void)env;
    (void)cls;
    return (jint)mobile_ml_run_parity();
}

JNIEXPORT jdouble JNICALL Java_dev_alien_ml_MobileMlBridge_benchDecodeTokPerSec(
    JNIEnv *env, jclass cls, jint mode, jint iters) {
    (void)env;
    (void)cls;
    return (jdouble)mobile_ml_bench_decode_tok_per_sec((int32_t)mode, (int32_t)iters);
}
#endif

#ifndef MOBILE_ML_NO_MAIN
int main(int argc, char **argv) {
    bool do_bench = false;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--bench") == 0) {
            do_bench = true;
        } else if (strcmp(argv[i], "--threads") == 0 || strncmp(argv[i], "--threads=", 10) == 0) {
            const char *v = argv[i][9] == '=' ? argv[i] + 10 : (i + 1 < argc ? argv[++i] : "");
            if (!parse_threads(v, &g_threads)) {
                fprintf(stderr, "usage: %s [--bench] [--threads N|auto] (1 <= N <= %d)\n", argv[0], MT_MAX_THREADS);
                return 2;
            }
        }
    }
    int fails = mobile_ml_run_parity();
    if (do_bench) {
        fails += run_bench_suite();
    }
#ifdef MOBILE_ML_WITH_ALIEN
    /* Process exit is the one place that ends the Alien library lifecycle (shutdown cannot be undone). */
    int32_t shut_rc = alien_lib_shutdown();
    printf("alien_shutdown=%d\n", shut_rc);
    if (shut_rc != 0) fails++;
#endif
    printf("RESULT %s arch=%s dotprod=%d page_size=%ld failures=%d\n",
           (fails == 0) ? "PASS" : "FAIL",
           detect_arch_name(),
           rt_neon_has_dotprod() ? 1 : 0,
           sysconf(_SC_PAGESIZE),
           fails);
    return (fails == 0) ? 0 : 1;
}
#endif
