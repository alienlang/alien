/*
 * bench/db_mobile/bench_w7_sqlite_ref.c -- The timed loops of the SQLite BLOB and C exact cosine reference
 * baseline for the W7 vector benchmark, whose driver is ref_w7.aln.
 *
 * This file is a baseline twice over, so it stays C11 and is built with the flags it always had. SQLite
 * stores the embeddings, and its insert and load loops make several calls per vector. The exact cosine
 * scan below is itself the compiled C rival that the Alien brute force is measured against, down to the
 * order in which its binary64 lanes add up, so porting it would delete the thing being compared. The corpus
 * and queries come from ref_leaf_s.als and everything else is in ref_w7.aln.
 *
 * A loop returns 0 when SQLite fails or a stored vector is not the size it should be, and the driver then
 * ends the run without a report.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include <sqlite3.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

int64_t ref_w7_now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        perror("clock_gettime");
        exit(1);
    }
    return (int64_t)ts.tv_sec * 1000000000 + (int64_t)ts.tv_nsec;
}

/* Insert n vectors of dim lanes as BLOBs through the reused statement, in the caller's transaction. The C
 * benchmark did not check the reset and the binds; a failed one would have inserted the wrong vector and
 * left the parity hash to notice, so they are checked now, at the cost of a predicted branch each. */
int32_t ref_w7_insert(sqlite3_stmt *st, const float *src, int64_t n, int64_t dim) {
    int blob_bytes = (int)(dim * (int64_t)sizeof(float));
    for (int64_t i = 0; i < n; i++) {
        if (sqlite3_reset(st) != SQLITE_OK || sqlite3_bind_int64(st, 1, i + 1) != SQLITE_OK ||
            sqlite3_bind_blob(st, 2, src + i * dim, blob_bytes, SQLITE_STATIC) != SQLITE_OK ||
            sqlite3_step(st) != SQLITE_DONE) return 0;
    }
    return 1;
}

/* Load exactly n vectors of dim lanes, in key order, into one contiguous slab with their keys beside it. */
int32_t ref_w7_load(sqlite3_stmt *st, float *slab, int64_t *pks, int64_t n, int64_t dim) {
    int blob_bytes = (int)(dim * (int64_t)sizeof(float));
    int64_t loaded = 0;
    int rc;
    while ((rc = sqlite3_step(st)) == SQLITE_ROW) {
        if (loaded >= n) return 0;
        pks[loaded] = sqlite3_column_int64(st, 0);
        const void *bp = sqlite3_column_blob(st, 1);
        int bn = sqlite3_column_bytes(st, 1);
        if (bp == NULL || bn != blob_bytes) return 0;
        memcpy(slab + loaded * dim, bp, (size_t)blob_bytes);
        loaded++;
    }
    return rc == SQLITE_DONE && loaded == n;
}

/* The exact cosine scan, as it was: binary64 dot products of the f32 lanes, with ties going to the smaller
 * key, and no approximation anywhere. */
typedef struct TopHit {
    double dist;
    int64_t pk;
} TopHit;

#if defined(__AVX2__)
#include <immintrin.h>
#endif

static inline double dot_f64(const float * restrict a, const float * restrict b, int dim) {
    int j = 0;
#if defined(__AVX2__)
    __m256d acc0 = _mm256_setzero_pd();
    __m256d acc1 = _mm256_setzero_pd();
    for (; j + 8 <= dim; j += 8) {
        __m256d va0 = _mm256_cvtps_pd(_mm_loadu_ps(a + j));
        __m256d vb0 = _mm256_cvtps_pd(_mm_loadu_ps(b + j));
        __m256d va1 = _mm256_cvtps_pd(_mm_loadu_ps(a + j + 4));
        __m256d vb1 = _mm256_cvtps_pd(_mm_loadu_ps(b + j + 4));
#if defined(__FMA__)
        acc0 = _mm256_fmadd_pd(va0, vb0, acc0);
        acc1 = _mm256_fmadd_pd(va1, vb1, acc1);
#else
        acc0 = _mm256_add_pd(acc0, _mm256_mul_pd(va0, vb0));
        acc1 = _mm256_add_pd(acc1, _mm256_mul_pd(va1, vb1));
#endif
    }
    acc0 = _mm256_add_pd(acc0, acc1);
    for (; j + 4 <= dim; j += 4) {
        __m256d va = _mm256_cvtps_pd(_mm_loadu_ps(a + j));
        __m256d vb = _mm256_cvtps_pd(_mm_loadu_ps(b + j));
#if defined(__FMA__)
        acc0 = _mm256_fmadd_pd(va, vb, acc0);
#else
        acc0 = _mm256_add_pd(acc0, _mm256_mul_pd(va, vb));
#endif
    }
    __m128d hi = _mm256_extractf128_pd(acc0, 1);
    __m128d lo = _mm256_castpd256_pd128(acc0);
    __m128d sum = _mm_add_pd(lo, hi);
    double s = _mm_cvtsd_f64(_mm_add_sd(sum, _mm_unpackhi_pd(sum, sum)));
    for (; j < dim; j++) s += (double)a[j] * (double)b[j];
    return s;
#else
    double s0 = 0.0, s1 = 0.0, s2 = 0.0, s3 = 0.0;
    for (; j + 4 <= dim; j += 4) {
        s0 += (double)a[j]     * (double)b[j];
        s1 += (double)a[j + 1] * (double)b[j + 1];
        s2 += (double)a[j + 2] * (double)b[j + 2];
        s3 += (double)a[j + 3] * (double)b[j + 3];
    }
    double s = (s0 + s1) + (s2 + s3);
    for (; j < dim; j++) s += (double)a[j] * (double)b[j];
    return s;
#endif
}

static void exact_top10(const float *slab, const int64_t *pks, int n, int dim,
                        const float *q, TopHit out[10]) {
    int count = 0;
    double worst = 1e300;
    for (int i = 0; i < n; i++) {
        double d = -dot_f64(q, slab + (size_t)i * (size_t)dim, dim);
        int64_t pk = pks[i];
        if (count < 10) {
            int pos = count++;
            while (pos > 0 && (d < out[pos - 1].dist ||
                               (d == out[pos - 1].dist && pk < out[pos - 1].pk))) {
                out[pos] = out[pos - 1];
                pos--;
            }
            out[pos].dist = d;
            out[pos].pk = pk;
            worst = out[count - 1].dist;
        } else if (d < worst || (d == worst && pk < out[9].pk)) {
            int pos = 9;
            while (pos > 0 && (d < out[pos - 1].dist ||
                               (d == out[pos - 1].dist && pk < out[pos - 1].pk))) {
                out[pos] = out[pos - 1];
                pos--;
            }
            out[pos].dist = d;
            out[pos].pk = pk;
            worst = out[9].dist;
        }
    }
}

/* The warmup scans, which nobody times. */
int32_t ref_w7_warm(const float *slab, const int64_t *pks, int64_t n, int64_t dim, const float *qs, int64_t warm) {
    TopHit hits[10];
    for (int64_t i = 0; i < warm; i++) {
        exact_top10(slab, pks, (int)n, (int)dim, qs + i * dim, hits);
    }
    return 1;
}

/* One timed exact scan for q, in nanoseconds, with the ten winning keys in out. The keys are copied after
 * the clock stops, where the C benchmark hashed them. */
int64_t ref_w7_query(const float *slab, const int64_t *pks, int64_t n, int64_t dim, const float *q, int64_t *out) {
    TopHit hits[10];
    int64_t t0 = ref_w7_now_ns();
    exact_top10(slab, pks, (int)n, (int)dim, q, hits);
    int64_t dt = ref_w7_now_ns() - t0;
    for (int k = 0; k < 10; k++) out[k] = hits[k].pk;
    return dt;
}
