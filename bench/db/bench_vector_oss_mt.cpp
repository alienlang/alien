/*
 * bench/db/bench_vector_oss_mt.cpp -- multi-threaded hnswlib baseline at 100k scale
 * Identical deterministic LCG dataset to bench/db/bench_vector_acr.aln (N=100000, dim=128, 10000 queries; pass
 * "clustered" for the 64-blob variant). For T in {1, 4, 8} threads it builds one index with addPoint spread over T
 * threads (an atomic work counter, the hnswlib ParallelFor pattern) and runs the queries over T threads; each thread
 * count is timed separately. Exact ground truth is computed outside every timer with T threads.
 *
 * Build:
 *   g++ -O3 -march=native -std=c++17 -Wall -Wextra -Werror -pthread \
 *       -I/tmp/aliendb-oss-deps/w5/hnswlib bench/db/bench_vector_oss_mt.cpp -o /tmp/bench_vector_oss_mt
 * Run pinned to 8 cores, e.g.: taskset -c 100-107 /tmp/bench_vector_oss_mt [clustered]
 */

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <thread>
#include <unordered_set>
#include <vector>

#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-parameter"
#pragma GCC diagnostic ignored "-Wunused-variable"
#pragma GCC diagnostic ignored "-Wtype-limits"
#include "hnswlib/hnswlib.h"
#pragma GCC diagnostic pop

static uint32_t lcg_state = 42;
static uint32_t lcg_next() {
    lcg_state = (lcg_state * 1103515245u + 12345u) & 0x3FFFFFFFu;
    return lcg_state;
}

static void gen(std::vector<float>& out, int n, int dim) {
    out.resize((size_t)n * dim);
    for (size_t i = 0; i < out.size(); i++) out[i] = (float)lcg_next() / 536870912.0f - 1.0f;
}

// Point i = center[((first + i) * 2654435761) & 63] + 0.15 * uniform noise (as bench_vector_acr.aln).
static void clusterize(std::vector<float>& pts, const std::vector<float>& centers, int dim, uint64_t first) {
    size_t n = pts.size() / dim;
    for (size_t i = 0; i < n; i++) {
        const float* c = &centers[(((first + i) * 2654435761ull) & 63) * dim];
        for (int j = 0; j < dim; j++) pts[i * dim + j] = c[j] + pts[i * dim + j] * 0.15f;
    }
}

template <class F>
static void parallel_for(int n, int threads, F fn) {
    std::atomic<int> next(0);
    std::vector<std::thread> ts;
    for (int t = 0; t < threads; t++)
        ts.emplace_back([&]() {
            for (;;) {
                int i = next.fetch_add(1);
                if (i >= n) break;
                fn(i);
            }
        });
    for (auto& t : ts) t.join();
}

static double ms_since(std::chrono::high_resolution_clock::time_point t0) {
    return std::chrono::duration<double, std::milli>(std::chrono::high_resolution_clock::now() - t0).count();
}

int main(int argc, char** argv) {
    const int N = 100000, DIM = 128, NQ = 10000, K = 10, M = 16, EF_CON = 100, EF = 64;
    bool clustered = argc > 1 && strcmp(argv[1], "clustered") == 0;
    std::vector<float> data, qs, centers;
    lcg_state = 42;
    gen(data, N, DIM);
    gen(qs, NQ, DIM);
    if (clustered) {
        lcg_state = 7777;
        gen(centers, 64, DIM);
        clusterize(data, centers, DIM, 0);
        clusterize(qs, centers, DIM, 5);
    }
    printf("=== hnswlib v0.8.0 multi-threaded (C++ -O3 -march=native) ===\n");
    printf("dataset=%s N=%d dim=%d queries=%d K=%d M=%d ef_con=%d ef_search=%d\n", clustered ? "clustered" : "uniform", N,
           DIM, NQ, K, M, EF_CON, EF);

    // Exact ground truth (untimed).
    std::vector<int> gt((size_t)NQ * K);
    parallel_for(NQ, 8, [&](int q) {
        std::vector<std::pair<float, int>> sc(N);
        for (int i = 0; i < N; i++) {
            float d = 0;
            for (int j = 0; j < DIM; j++) {
                float t = data[(size_t)i * DIM + j] - qs[(size_t)q * DIM + j];
                d += t * t;
            }
            sc[i] = {d, i};
        }
        std::partial_sort(sc.begin(), sc.begin() + K, sc.end());
        for (int j = 0; j < K; j++) gt[(size_t)q * K + j] = sc[j].second;
    });

    hnswlib::L2Space space(DIM);
    for (int threads : {1, 4, 8}) {
        hnswlib::HierarchicalNSW<float> index(&space, N, M, EF_CON);
        auto t0 = std::chrono::high_resolution_clock::now();
        index.addPoint(&data[0], 0);
        parallel_for(N - 1, threads, [&](int i) { index.addPoint(&data[(size_t)(i + 1) * DIM], i + 1); });
        double build_ms = ms_since(t0);
        index.setEf(EF);
        std::vector<int> got((size_t)NQ * K, -1);
        auto t1 = std::chrono::high_resolution_clock::now();
        parallel_for(NQ, threads, [&](int q) {
            auto r = index.searchKnn(&qs[(size_t)q * DIM], K);
            int j = (int)r.size() - 1;
            while (!r.empty()) {
                got[(size_t)q * K + j--] = (int)r.top().second;
                r.pop();
            }
        });
        double q_ms = ms_since(t1);
        long hits = 0;
        for (int q = 0; q < NQ; q++) {
            std::unordered_set<int> s(gt.begin() + (size_t)q * K, gt.begin() + (size_t)q * K + K);
            for (int j = 0; j < K; j++) hits += s.count(got[(size_t)q * K + j]);
        }
        printf("threads=%d build=%.1f ms query=%.1f ms QPS=%.0f Recall@10=%.4f\n", threads, build_ms, q_ms,
               NQ / (q_ms / 1000.0), (double)hits / ((double)NQ * K));
    }
    return 0;
}
