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

#include <inttypes.h>
#include <math.h>
#include <sqlite3.h>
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
    float dist;
    int64_t pk;
} TopHit;

#if defined(__AVX2__)
#include <immintrin.h>
#endif

static inline float dot_f32(const float * restrict a, const float * restrict b, int dim) {
    int j = 0;
#if defined(__AVX2__)
    __m256 acc0 = _mm256_setzero_ps();
    __m256 acc1 = _mm256_setzero_ps();
    for (; j + 16 <= dim; j += 16) {
        __m256 va0 = _mm256_loadu_ps(a + j);
        __m256 vb0 = _mm256_loadu_ps(b + j);
        __m256 va1 = _mm256_loadu_ps(a + j + 8);
        __m256 vb1 = _mm256_loadu_ps(b + j + 8);
#if defined(__FMA__)
        acc0 = _mm256_fmadd_ps(va0, vb0, acc0);
        acc1 = _mm256_fmadd_ps(va1, vb1, acc1);
#else
        acc0 = _mm256_add_ps(acc0, _mm256_mul_ps(va0, vb0));
        acc1 = _mm256_add_ps(acc1, _mm256_mul_ps(va1, vb1));
#endif
    }
    acc0 = _mm256_add_ps(acc0, acc1);
    for (; j + 8 <= dim; j += 8) {
        __m256 va = _mm256_loadu_ps(a + j);
        __m256 vb = _mm256_loadu_ps(b + j);
#if defined(__FMA__)
        acc0 = _mm256_fmadd_ps(va, vb, acc0);
#else
        acc0 = _mm256_add_ps(acc0, _mm256_mul_ps(va, vb));
#endif
    }
    __m128 hi = _mm256_extractf128_ps(acc0, 1);
    __m128 lo = _mm256_castps256_ps128(acc0);
    __m128 sum = _mm_add_ps(lo, hi);
    sum = _mm_hadd_ps(sum, sum);
    sum = _mm_hadd_ps(sum, sum);
    float s = _mm_cvtss_f32(sum);
    for (; j < dim; j++) s += a[j] * b[j];
    return s;
#else
    float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f, s3 = 0.0f;
    for (; j + 4 <= dim; j += 4) {
        s0 += a[j]     * b[j];
        s1 += a[j + 1] * b[j + 1];
        s2 += a[j + 2] * b[j + 2];
        s3 += a[j + 3] * b[j + 3];
    }
    float s = (s0 + s1) + (s2 + s3);
    for (; j < dim; j++) s += a[j] * b[j];
    return s;
#endif
}

static void exact_top10(const float *slab, const int64_t *pks, int n, int dim,
                        const float *q, TopHit out[10]) {
    int count = 0;
    float worst = 1e30f;
    for (int i = 0; i < n; i++) {
        float d = 1.0f - dot_f32(q, slab + (size_t)i * (size_t)dim, dim);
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
    int n = atoi(argv[2]);
    int dim = atoi(argv[3]);
    int nq = atoi(argv[4]);
    if (n < 10 || dim < 1 || dim > 4096 || nq < 1) return 2;

    double *tmp = (double *)malloc((size_t)dim * sizeof(double));
    float *src = (float *)malloc((size_t)n * (size_t)dim * sizeof(float));
    float *qs = (float *)malloc((size_t)nq * (size_t)dim * sizeof(float));
    float *slab = (float *)malloc((size_t)n * (size_t)dim * sizeof(float));
    int64_t *pks = (int64_t *)malloc((size_t)n * sizeof(int64_t));
    uint64_t *lats = (uint64_t *)malloc((size_t)nq * sizeof(uint64_t));
    if (!tmp || !src || !qs || !slab || !pks || !lats) return 1;

    int64_t seed = 10007 + dim;
    for (int i = 0; i < n; i++) {
        seed = fill_canon_vec(seed, dim, i % 64, tmp, src + (size_t)i * (size_t)dim);
    }
    for (int i = 0; i < nq; i++) {
        seed = fill_canon_vec(seed, dim, i % 64, tmp, qs + (size_t)i * (size_t)dim);
    }

    /* 1. Build SQLite3 WAL database storing normalized f32 BLOBs. */
    sqlite3 *db = NULL;
    uint64_t t_ins0 = now_ns();
    if (sqlite3_open(db_path, &db) != SQLITE_OK) return 1;
    if (sqlite3_exec(db, "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;"
                         "CREATE TABLE vecs (id INTEGER PRIMARY KEY, emb BLOB NOT NULL);"
                         "BEGIN;", NULL, NULL, NULL) != SQLITE_OK) return 1;
    sqlite3_stmt *ins = NULL;
    if (sqlite3_prepare_v2(db, "INSERT INTO vecs(id, emb) VALUES(?, ?);", -1, &ins, NULL) != SQLITE_OK) {
        return 1;
    }
    int blob_bytes = dim * (int)sizeof(float);
    for (int i = 0; i < n; i++) {
        sqlite3_reset(ins);
        sqlite3_bind_int64(ins, 1, (int64_t)(i + 1));
        sqlite3_bind_blob(ins, 2, src + (size_t)i * (size_t)dim, blob_bytes, SQLITE_STATIC);
        if (sqlite3_step(ins) != SQLITE_DONE) return 1;
    }
    sqlite3_finalize(ins);
    if (sqlite3_exec(db, "COMMIT; PRAGMA wal_checkpoint(TRUNCATE);", NULL, NULL, NULL) != SQLITE_OK) return 1;
    sqlite3_close(db);
    db = NULL;
    uint64_t ins_ns = now_ns() - t_ins0;

    /* 2. Cold reopen read-only + load all SQLite3 BLOBs into contiguous C11 float slab. */
    uint64_t t_ld0 = now_ns();
    if (sqlite3_open_v2(db_path, &db, SQLITE_OPEN_READONLY, NULL) != SQLITE_OK) return 1;
    sqlite3_stmt *sel = NULL;
    if (sqlite3_prepare_v2(db, "SELECT id, emb FROM vecs ORDER BY id ASC;", -1, &sel, NULL) != SQLITE_OK) {
        return 1;
    }
    int loaded = 0;
    int rc;
    while ((rc = sqlite3_step(sel)) == SQLITE_ROW) {
        if (loaded >= n) return 1;
        pks[loaded] = sqlite3_column_int64(sel, 0);
        const void *bp = sqlite3_column_blob(sel, 1);
        int bn = sqlite3_column_bytes(sel, 1);
        if (bp == NULL || bn != blob_bytes) return 1;
        memcpy(slab + (size_t)loaded * (size_t)dim, bp, (size_t)blob_bytes);
        loaded++;
    }
    if (rc != SQLITE_DONE || loaded != n) return 1;
    sqlite3_finalize(sel);
    sqlite3_close(db);
    db = NULL;
    uint64_t load_ns = now_ns() - t_ld0;

    /* 3. Warmup + timed exact cosine scans. */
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

    printf("{\"n_vectors\":%d,\"dim\":%d,\"metric\":\"cosine\",\"n_queries\":%d,"
           "\"sqlite_insert_ms\":%.3f,\"sqlite_reopen_load_ms\":%.3f,"
           "\"query_p50_ms\":%.3f,\"query_p99_ms\":%.3f,\"query_qps\":%.2f,"
           "\"top10_hash\":\"%016" PRIx64 "\",\"vmhwm_kb\":%" PRIu64 "}\n",
           n, dim, nq, (double)ins_ns / 1e6, (double)load_ns / 1e6,
           (double)p50_ns / 1e6, (double)p99_ns / 1e6, qps, hash, hwm);

    free(lats);
    free(pks);
    free(slab);
    free(qs);
    free(src);
    free(tmp);
    return 0;
}
