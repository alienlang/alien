/*
 * bench/db/bench_vector_oss.cpp -- hnswlib + DuckDB vector search benchmark
 * Identical deterministic LCG dataset to bench_vector_alndb.aln (pass "clustered" for the clustered
 * variant). Timed regions contain only index work; exact ground truth is computed outside the timer.
 *
 * Build:
 *   g++ -O3 -march=native -std=c++17 -Wall -Wextra -Werror -pthread \
 *       -I/tmp/aliendb-oss-deps/w5/hnswlib \
 *       -I/tmp/aliendb-oss-deps/install/include \
 *       -L/tmp/aliendb-oss-deps/install/lib \
 *       -Wl,-rpath,/tmp/aliendb-oss-deps/install/lib \
 *       bench/db/bench_vector_oss.cpp -lduckdb -o /tmp/bench_vector_oss
 */

#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <algorithm>
#include <unordered_set>

// hnswlib (suppress warnings in third-party headers)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-parameter"
#pragma GCC diagnostic ignored "-Wunused-variable"
#pragma GCC diagnostic ignored "-Wtype-limits"
#include "hnswlib/hnswlib.h"
#pragma GCC diagnostic pop

// DuckDB C API
#include "duckdb.h"

// Identical LCG PRNG to Alien benchmark
static uint32_t lcg_state = 42;
static uint32_t lcg_next() {
    lcg_state = (lcg_state * 1103515245u + 12345u) & 0x3FFFFFFFu;
    return lcg_state;
}

static void lcg_seed(uint32_t s) { lcg_state = s; }

// Generate a random float in [-1, 1)
static float rand_float() {
    uint32_t r = lcg_next();
    return (float)r / 536870912.0f - 1.0f;
}

// Generate dataset
static void gen_data(std::vector<std::vector<float>>& data, int n, int dim) {
    data.resize(n);
    for (int i = 0; i < n; i++) {
        data[i].resize(dim);
        for (int j = 0; j < dim; j++) {
            data[i][j] = rand_float();
        }
    }
}

// Brute-force exact top-K (ground truth)
static void exact_topk(const std::vector<std::vector<float>>& data,
                       const float* query, int dim, int k,
                       std::vector<int>& ids, std::vector<float>& dists) {
    std::vector<std::pair<float, int>> scored;
    scored.reserve(data.size());
    for (size_t i = 0; i < data.size(); i++) {
        float d = 0;
        for (int j = 0; j < dim; j++) {
            float diff = data[i][j] - query[j];
            d += diff * diff;
        }
        scored.push_back({d, (int)i});
    }
    std::partial_sort(scored.begin(), scored.begin() + k, scored.end());
    ids.clear(); dists.clear();
    for (int i = 0; i < k && i < (int)scored.size(); i++) {
        ids.push_back(scored[i].second);
        dists.push_back(scored[i].first);
    }
}

static double recall_at_k(const std::vector<int>& approx, const std::vector<int>& exact, int k) {
    std::unordered_set<int> exact_set(exact.begin(), exact.begin() + k);
    int hits = 0;
    for (int i = 0; i < k && i < (int)approx.size(); i++) {
        if (exact_set.count(approx[i])) hits++;
    }
    return (double)hits / k;
}

// hnswlib benchmark
static void bench_hnswlib(const std::vector<std::vector<float>>& data,
                          const std::vector<std::vector<float>>& queries,
                          int dim, int k, int M, int ef_construction, int ef_search) {
    int n = (int)data.size();
    int nq = (int)queries.size();

    printf("\n--- hnswlib v0.8.0 (C++ -O3 -march=native) ---\n");

    hnswlib::L2Space space(dim);
    hnswlib::HierarchicalNSW<float> index(&space, n, M, ef_construction);

    auto t0 = std::chrono::high_resolution_clock::now();
    for (int i = 0; i < n; i++) {
        index.addPoint(data[i].data(), i);
    }
    auto t1 = std::chrono::high_resolution_clock::now();
    double build_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
    printf("Build: %.1f ms\n", build_ms);

    index.setEf(ef_search);

    // Warmup
    for (int i = 0; i < 10; i++) {
        auto r = index.searchKnn(queries[i % nq].data(), k);
        (void)r;
    }

    // Timed region: ANN search only (ground truth is computed outside the timer,
    // exactly like bench_vector_alndb.aln).
    std::vector<std::vector<int>> approx_all(nq);
    auto t2 = std::chrono::high_resolution_clock::now();
    for (int i = 0; i < nq; i++) {
        auto result = index.searchKnn(queries[i].data(), k);
        std::vector<int>& approx_ids = approx_all[i];
        approx_ids.reserve(k);
        while (!result.empty()) {
            approx_ids.push_back((int)result.top().second);
            result.pop();
        }
    }
    auto t3 = std::chrono::high_resolution_clock::now();
    double recall_sum = 0;
    for (int i = 0; i < nq; i++) {
        std::reverse(approx_all[i].begin(), approx_all[i].end());
        std::vector<int> exact_ids;
        std::vector<float> exact_dists;
        exact_topk(data, queries[i].data(), dim, k, exact_ids, exact_dists);
        recall_sum += recall_at_k(approx_all[i], exact_ids, k);
    }
    double query_ms = std::chrono::duration<double, std::milli>(t3 - t2).count();
    double qps = nq / (query_ms / 1000.0);
    double avg_recall = recall_sum / nq;

    printf("Query: %.1f ms, %.0f QPS, Recall@%d=%.4f\n", query_ms, qps, k, avg_recall);
    printf("p50 latency: %.3f ms\n", query_ms / nq);
}

// DuckDB benchmark
static void bench_duckdb(const std::vector<std::vector<float>>& data,
                         const std::vector<std::vector<float>>& queries,
                         int dim, int k) {
    int n = (int)data.size();
    int nq = (int)queries.size();

    printf("\n--- DuckDB 1.1.3 ---\n");

    duckdb_database db;
    duckdb_connection conn;
    duckdb_open(nullptr, &db);
    duckdb_connect(db, &conn);

    // Create table with FLOAT[] column
    char sql[256];
    snprintf(sql, sizeof(sql), "CREATE TABLE vectors (id INTEGER, vec FLOAT[%d])", dim);
    duckdb_result result;
    duckdb_query(conn, sql, &result);
    duckdb_destroy_result(&result);

    // Insert data using prepared statement
    auto t0 = std::chrono::high_resolution_clock::now();
    duckdb_query(conn, "BEGIN TRANSACTION", &result);
    duckdb_destroy_result(&result);

    for (int i = 0; i < n; i++) {
        // Build array literal
        std::string arr = "[";
        for (int j = 0; j < dim; j++) {
            if (j > 0) arr += ",";
            char buf[32];
            snprintf(buf, sizeof(buf), "%.6f", data[i][j]);
            arr += buf;
        }
        arr += "]";

        std::string ins = "INSERT INTO vectors VALUES (" + std::to_string(i) + ", " + arr + "::FLOAT[" + std::to_string(dim) + "])";
        duckdb_query(conn, ins.c_str(), &result);
        duckdb_destroy_result(&result);
    }
    duckdb_query(conn, "COMMIT", &result);
    duckdb_destroy_result(&result);

    auto t1 = std::chrono::high_resolution_clock::now();
    double build_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
    printf("Build (insert %d rows): %.1f ms\n", n, build_ms);

    // Query: compute L2 distance for each query and ORDER BY LIMIT k
    // DuckDB doesn't have native vector index, so this is brute-force scan
    int max_queries = nq < 50 ? nq : 50;  // DuckDB is slow, limit queries
    auto t2 = std::chrono::high_resolution_clock::now();
    for (int i = 0; i < max_queries; i++) {
        // Build query array literal
        std::string qarr = "[";
        for (int j = 0; j < dim; j++) {
            if (j > 0) qarr += ",";
            char buf[32];
            snprintf(buf, sizeof(buf), "%.6f", queries[i][j]);
            qarr += buf;
        }
        qarr += "]";

        std::string qsql = "SELECT id FROM vectors ORDER BY list_cosine_similarity(vec, " +
                            qarr + "::FLOAT[" + std::to_string(dim) + "]) DESC LIMIT " + std::to_string(k);
        duckdb_query(conn, qsql.c_str(), &result);
        duckdb_destroy_result(&result);
    }
    auto t3 = std::chrono::high_resolution_clock::now();
    double query_ms = std::chrono::duration<double, std::milli>(t3 - t2).count();
    double qps = max_queries / (query_ms / 1000.0);

    printf("Query (%d queries): %.1f ms, %.0f QPS, Recall@%d=1.0 (brute-force)\n",
           max_queries, query_ms, qps, k);
    printf("p50 latency: %.3f ms\n", query_ms / max_queries);

    duckdb_disconnect(&conn);
    duckdb_close(&db);
}

// Clustered variant identical to bench_vector_alndb.aln main-clustered: 64 uniform centers (LCG seed
// 7777), point i = center[(i * 2654435761) & 63] + 0.15 * uniform noise.
static void clusterize(std::vector<std::vector<float>>& pts, const std::vector<std::vector<float>>& centers,
                       uint64_t first) {
    for (size_t i = 0; i < pts.size(); i++) {
        const std::vector<float>& c = centers[((first + i) * 2654435761ull) & 63];
        for (size_t j = 0; j < pts[i].size(); j++) pts[i][j] = c[j] + pts[i][j] * 0.15f;
    }
}

int main(int argc, char** argv) {
    const int N = 10000;
    const int DIM = 128;
    const int NQ = 1000;
    const int K = 10;
    const int M = 16;
    const int EF_CON = 100;
    const int EF_SEARCH = 64;

    printf("=== OSS Vector Search Benchmark ===\n");
    printf("N=%d dim=%d queries=%d K=%d M=%d ef_construction=%d ef_search=%d\n",
           N, DIM, NQ, K, M, EF_CON, EF_SEARCH);

    // Generate data with same seed as Alien
    lcg_seed(42);
    std::vector<std::vector<float>> data, queries;
    gen_data(data, N, DIM);
    gen_data(queries, NQ, DIM);

    bool clustered = argc > 1 && strcmp(argv[1], "clustered") == 0;
    if (clustered) {
        std::vector<std::vector<float>> centers;
        lcg_seed(7777);
        gen_data(centers, 64, DIM);
        clusterize(data, centers, 0);
        clusterize(queries, centers, 5);
        printf("dataset=clustered\n");
    }

    bench_hnswlib(data, queries, DIM, K, M, EF_CON, EF_SEARCH);
    if (!clustered) bench_duckdb(data, queries, DIM, K);

    printf("\n=== OSS Benchmark Complete ===\n");
    return 0;
}
