/*
 * bench/db_mobile/bench_w7_sqlite_ref.c -- Matched C11 (-O3 -march=native) + SQLite3 BLOB
 * exact cosine vector search reference baseline for AlienDB Mobile W7 benchmark.
 *
 * Uses the EXACT same deterministic 30-bit LCG + 64-cluster corpus and query generator as
 * bench/db_mobile/bench_w7_vector.aln, stores L2-normalized f32 embeddings as SQLite3 BLOBs,
 * measures SQLite3 insert + cold reopen/BLOB-load latency, runs exact C11 SIMD cosine top-10
 * scans over all N vectors, and emits a 64-bit FNV-1a parity hash of all top-10 PKs for exact
 * oracle verification.
 *
 * Usage: bench_w7_sqlite_ref <db_path> <n_vectors> <dim> <n_queries>
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include <errno.h>
#include <inttypes.h>
#include <limits.h>
#include <math.h>
#include <sqlite3.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static uint64_t read_vmhwm_kb(void) {
    FILE *f = fopen("/proc/self/status", "r");
    if (f == NULL) return 0u;
    char line[256];
    uint64_t kb = 0u;
    while (fgets(line, sizeof(line), f) != NULL) {
        if (strncmp(line, "VmHWM:", 6u) == 0) {
            unsigned long long v = 0ull;
            if (sscanf(line + 6, "%llu", &v) == 1) kb = (uint64_t)v;
            break;
        }
    }
    fclose(f);
    return kb;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a;
    uint64_t y = *(const uint64_t *)b;
    return (x < y) ? -1 : ((x > y) ? 1 : 0);
}

static uint64_t percentile_ns(uint64_t *arr, size_t n, int pct) {
    if (n == 0u) return 0u;
    qsort(arr, n, sizeof(uint64_t), cmp_u64);
    size_t idx = ((n - 1u) * (size_t)pct) / 100u;
    if (idx >= n) idx = n - 1u;
    return arr[idx];
}

static uint64_t fnv1a_u64(uint64_t h, uint64_t v) {
    for (int i = 0; i < 8; i++) {
        h ^= (v >> (i * 8)) & 0xffu;
        h *= UINT64_C(1099511628211);
    }
    return h;
}

static int64_t lcg_step(int64_t st) {
    return (st * INT64_C(1103515245) + INT64_C(12345)) & INT64_C(1073741823);
}

static int64_t fill_canon_vec(int64_t seed, int dim, int cid, double *tmp, float *out) {
    double n2 = 0.0;
    for (int j = 0; j < dim; j++) {
        seed = lcg_step(seed);
        double noise = (double)(seed % 2001) / 1000.0 - 1.0;
        double boost = ((j % 16) == (cid % 16)) ? 2.5 : 0.0;
        double x = boost + noise;
        tmp[j] = x;
        n2 += x * x;
    }
    double inv = 1.0 / sqrt(n2);
    for (int j = 0; j < dim; j++) {
        float f = (float)(tmp[j] * inv);
        out[j] = (f == 0.0f) ? 0.0f : f;
    }
    return seed;
}

typedef struct TopHit {
    double dist;
    int64_t pk;
} TopHit;

#if defined(__AVX2__)
#include <immintrin.h>
#endif

static bool parse_int_range(const char *s, int min_v, int max_v, int *out) {
    if (s == NULL || s[0] == '\0') return false;
    errno = 0;
    char *end = NULL;
    long v = strtol(s, &end, 10);
    if (errno != 0 || end == s || *end != '\0' || v < (long)min_v || v > (long)max_v) {
        return false;
    }
    *out = (int)v;
    return true;
}

static bool mul_size_ok(size_t a, size_t b, size_t *out) {
    if (a != 0u && b > SIZE_MAX / a) return false;
    *out = a * b;
    return true;
}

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

int main(int argc, char **argv) {
    if (argc < 5) {
        fprintf(stderr, "usage: bench_w7_sqlite_ref <db_path> <n_vectors> <dim> <n_queries>\n");
        return 2;
    }
    const char *db_path = argv[1];
    int n = 0, dim = 0, nq = 0;
    if (!parse_int_range(argv[2], 10, 10000000, &n) ||
        !parse_int_range(argv[3], 1, 4096, &dim) ||
        !parse_int_range(argv[4], 1, 1000000, &nq)) {
        fprintf(stderr, "bench_w7_sqlite_ref: invalid numeric argument\n");
        return 2;
    }

    size_t n_dim = 0u, nq_dim = 0u, slab_bytes = 0u, q_bytes = 0u, tmp_bytes = 0u,
           pk_bytes = 0u, lat_bytes = 0u, blob_sz = 0u;
    if (!mul_size_ok((size_t)n, (size_t)dim, &n_dim) ||
        !mul_size_ok(n_dim, sizeof(float), &slab_bytes) ||
        !mul_size_ok((size_t)nq, (size_t)dim, &nq_dim) ||
        !mul_size_ok(nq_dim, sizeof(float), &q_bytes) ||
        !mul_size_ok((size_t)dim, sizeof(double), &tmp_bytes) ||
        !mul_size_ok((size_t)n, sizeof(int64_t), &pk_bytes) ||
        !mul_size_ok((size_t)nq, sizeof(uint64_t), &lat_bytes) ||
        !mul_size_ok((size_t)dim, sizeof(float), &blob_sz) ||
        blob_sz > (size_t)INT_MAX) {
        fprintf(stderr, "bench_w7_sqlite_ref: allocation size overflow\n");
        return 2;
    }

    int exit_code = 1;
    double *tmp = (double *)malloc(tmp_bytes);
    float *src = (float *)malloc(slab_bytes);
    float *qs = (float *)malloc(q_bytes);
    float *slab = NULL;
    int64_t *pks = NULL;
    uint64_t *lats = NULL;
    sqlite3 *db = NULL;
    sqlite3_stmt *ins = NULL;
    sqlite3_stmt *sel = NULL;
    if (!tmp || !src || !qs) goto cleanup;

    int64_t seed = 10007 + dim;
    for (int i = 0; i < n; i++) {
        seed = fill_canon_vec(seed, dim, i % 64, tmp, src + (size_t)i * (size_t)dim);
    }
    for (int i = 0; i < nq; i++) {
        seed = fill_canon_vec(seed, dim, i % 64, tmp, qs + (size_t)i * (size_t)dim);
    }

    /* 1. Build SQLite3 WAL database storing normalized f32 BLOBs. */
    uint64_t t_ins0 = now_ns();
    if (sqlite3_open(db_path, &db) != SQLITE_OK) goto cleanup;
    if (sqlite3_exec(db, "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;"
                         "CREATE TABLE vecs (id INTEGER PRIMARY KEY, emb BLOB NOT NULL);"
                         "BEGIN;", NULL, NULL, NULL) != SQLITE_OK) goto cleanup;
    if (sqlite3_prepare_v2(db, "INSERT INTO vecs(id, emb) VALUES(?, ?);", -1, &ins, NULL) != SQLITE_OK) {
        goto cleanup;
    }
    int blob_bytes = (int)blob_sz;
    for (int i = 0; i < n; i++) {
        sqlite3_reset(ins);
        sqlite3_bind_int64(ins, 1, (int64_t)(i + 1));
        sqlite3_bind_blob(ins, 2, src + (size_t)i * (size_t)dim, blob_bytes, SQLITE_STATIC);
        if (sqlite3_step(ins) != SQLITE_DONE) goto cleanup;
    }
    sqlite3_finalize(ins);
    ins = NULL;
    if (sqlite3_exec(db, "COMMIT; PRAGMA wal_checkpoint(TRUNCATE);", NULL, NULL, NULL) != SQLITE_OK) goto cleanup;
    sqlite3_close(db);
    db = NULL;
    uint64_t ins_ns = now_ns() - t_ins0;

    /* Free source corpus & scratch before allocating reopen slab so peak RSS reflects reopen fairly. */
    free(src);
    src = NULL;
    free(tmp);
    tmp = NULL;

    slab = (float *)malloc(slab_bytes);
    pks = (int64_t *)malloc(pk_bytes);
    lats = (uint64_t *)malloc(lat_bytes);
    if (!slab || !pks || !lats) goto cleanup;

    /* 2. Reopen read-only (uncontrolled page cache) + load all SQLite3 BLOBs into contiguous C11 float slab. */
    uint64_t t_ld0 = now_ns();
    if (sqlite3_open_v2(db_path, &db, SQLITE_OPEN_READONLY, NULL) != SQLITE_OK) goto cleanup;
    if (sqlite3_prepare_v2(db, "SELECT id, emb FROM vecs ORDER BY id ASC;", -1, &sel, NULL) != SQLITE_OK) {
        goto cleanup;
    }
    int loaded = 0;
    int rc;
    while ((rc = sqlite3_step(sel)) == SQLITE_ROW) {
        if (loaded >= n) goto cleanup;
        pks[loaded] = sqlite3_column_int64(sel, 0);
        const void *bp = sqlite3_column_blob(sel, 1);
        int bn = sqlite3_column_bytes(sel, 1);
        if (bp == NULL || bn != blob_bytes) goto cleanup;
        memcpy(slab + (size_t)loaded * (size_t)dim, bp, blob_sz);
        loaded++;
    }
    if (rc != SQLITE_DONE || loaded != n) goto cleanup;
    sqlite3_finalize(sel);
    sel = NULL;
    sqlite3_close(db);
    db = NULL;
    uint64_t load_ns = now_ns() - t_ld0;

    /* 3. Warmup + timed exact cosine scans (binary64 -dot ranking key matching Alien oracle). */
    TopHit hits[10];
    int warm = (nq < 5) ? nq : 5;
    for (int i = 0; i < warm; i++) {
        exact_top10(slab, pks, n, dim, qs + (size_t)i * (size_t)dim, hits);
    }

    uint64_t tot_ns = 0u;
    uint64_t hash = UINT64_C(14695981039346656037);
    for (int i = 0; i < nq; i++) {
        uint64_t t0 = now_ns();
        exact_top10(slab, pks, n, dim, qs + (size_t)i * (size_t)dim, hits);
        uint64_t dt = now_ns() - t0;
        lats[i] = dt;
        tot_ns += dt;
        for (int k = 0; k < 10; k++) {
            hash = fnv1a_u64(hash, (uint64_t)hits[k].pk);
        }
    }

    uint64_t p50_ns = percentile_ns(lats, (size_t)nq, 50);
    uint64_t p99_ns = percentile_ns(lats, (size_t)nq, 99);
    double qps = (tot_ns > 0u) ? ((double)nq * 1.0e9 / (double)tot_ns) : 0.0;
    uint64_t hwm = read_vmhwm_kb();

    printf("{\"n_vectors\":%d,\"dim\":%d,\"metric\":\"cosine\",\"ranking_key\":\"neg_dot_f64\","
           "\"reopen_page_cache\":\"uncontrolled_warm\",\"n_queries\":%d,"
           "\"sqlite_insert_ms\":%.3f,\"sqlite_reopen_load_ms\":%.3f,"
           "\"query_p50_ms\":%.3f,\"query_p99_ms\":%.3f,\"query_qps\":%.2f,"
           "\"top10_hash\":\"%016" PRIx64 "\",\"vmhwm_kb\":%" PRIu64 "}\n",
           n, dim, nq, (double)ins_ns / 1e6, (double)load_ns / 1e6,
           (double)p50_ns / 1e6, (double)p99_ns / 1e6, qps, hash, hwm);
    exit_code = 0;

cleanup:
    if (sel != NULL) sqlite3_finalize(sel);
    if (ins != NULL) sqlite3_finalize(ins);
    if (db != NULL) sqlite3_close(db);
    free(lats);
    free(pks);
    free(slab);
    free(qs);
    free(src);
    free(tmp);
    return exit_code;
}
