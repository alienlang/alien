/*
 * bench/db/bench_vector_1m_oss.cpp -- Honest C++ hnswlib v0.8.0 head-to-head benchmark:
 *   1) 1,000,000 x 128-d clustered dataset (identical LCG PRNG to bench_vector_1m.aln):
 *      build time (8T), peak RSS (VmHWM from /proc/self/status), Recall@10, QPS 1T & 8T,
 *      true median p50 and mean latency at both efS=64 and efS=256 (matched-recall).
 *   2) 100,000 x 128-d filtered search at 1% & 5% selectivity via hnswlib::BaseFilterFunctor.
 *
 * Build:
 *   /usr/bin/g++ -O3 -march=native -std=c++17 -pthread \
 *       -I<hnswlib-dir> \
 *       bench/db/bench_vector_1m_oss.cpp -o /tmp/bench_vector_1m_oss
 *
 * Run:
 *   taskset -c 0-7 /tmp/bench_vector_1m_oss 1m
 *   taskset -c 0-7 /tmp/bench_vector_1m_oss filtered
 */

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <string>
#include <thread>
#include <unordered_set>
#include <vector>

#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-parameter"
#pragma GCC diagnostic ignored "-Wunused-variable"
#pragma GCC diagnostic ignored "-Wtype-limits"
#include "hnswlib/hnswlib.h"
#pragma GCC diagnostic pop

static uint64_t lcg_state = 42;
static inline uint64_t lcg_next() {
    lcg_state = (lcg_state * 1103515245ULL + 12345ULL) & 0x3FFFFFFFULL;
    return lcg_state;
}

static inline float rand_float() {
    return static_cast<float>(static_cast<double>(lcg_next()) / 536870912.0 - 1.0);
}

static long read_vmhwm_kib() {
    std::ifstream f("/proc/self/status");
    std::string line;
    while (std::getline(f, line)) {
        if (line.rfind("VmHWM:", 0) == 0) {
            long kb = 0;
            std::sscanf(line.c_str() + 6, "%ld", &kb);
            return kb;
        }
    }
    return 0;
}

static double median_ms(std::vector<double> lats) {
    if (lats.empty()) return 0.0;
    std::sort(lats.begin(), lats.end());
    return lats[lats.size() / 2];
}

static void gen_centers(std::vector<float>& centers, int nc, int dim) {
    uint64_t saved = lcg_state;
    lcg_state = 7777;
    centers.resize(static_cast<size_t>(nc) * dim);
    for (int i = 0; i < nc * dim; ++i) {
        centers[i] = rand_float();
    }
    lcg_state = saved;
}

static void gen_clustered_vec(const std::vector<float>& centers, int dim, uint64_t idx, float* out) {
    int c = static_cast<int>((idx * 2654435761ULL) & 63ULL);
    const float* cp = centers.data() + static_cast<size_t>(c) * dim;
    for (int d = 0; d < dim; ++d) {
        out[d] = cp[d] + 0.15f * rand_float();
    }
}

struct ModFilter : public hnswlib::BaseFilterFunctor {
    int mod;
    explicit ModFilter(int m) : mod(m) {}
    bool operator()(hnswlib::labeltype id) override {
        return ((static_cast<uint64_t>(id) >> 6) % static_cast<uint64_t>(mod)) == 0;
    }
};

static double calc_recall(const std::vector<int>& got, const std::vector<int>& gt, int nq, int k) {
    int hits = 0;
    for (int q = 0; q < nq; ++q) {
        std::unordered_set<int> s(gt.begin() + q * k, gt.begin() + (q + 1) * k);
        for (int j = 0; j < k; ++j) {
            if (s.count(got[q * k + j])) ++hits;
        }
    }
    return static_cast<double>(hits) / static_cast<double>(nq * k);
}

static void run_1m_ef(hnswlib::HierarchicalNSW<float>& index,
                      const std::vector<float>& queries,
                      const std::vector<int>& gt,
                      int nq, int dim, int k, int nthreads, int ef_search) {
    index.setEf(ef_search);
    // Warmup
    for (int i = 0; i < 10; ++i) {
        auto r = index.searchKnn(queries.data() + static_cast<size_t>(i % nq) * dim, k);
        (void)r;
    }

    // 1T search with per-query latencies for true median p50
    std::vector<int> res1(nq * k, -1);
    std::vector<double> lats1(nq, 0.0);
    auto t2 = std::chrono::high_resolution_clock::now();
    for (int qi = 0; qi < nq; ++qi) {
        auto qs_t = std::chrono::high_resolution_clock::now();
        auto r = index.searchKnn(queries.data() + static_cast<size_t>(qi) * dim, k);
        auto qe_t = std::chrono::high_resolution_clock::now();
        lats1[qi] = std::chrono::duration<double, std::milli>(qe_t - qs_t).count();
        int j = k - 1;
        while (!r.empty() && j >= 0) {
            res1[qi * k + j] = static_cast<int>(r.top().second);
            r.pop();
            --j;
        }
    }
    auto t3 = std::chrono::high_resolution_clock::now();
    double ms1 = std::chrono::duration<double, std::milli>(t3 - t2).count();
    std::printf("1T Search (efS=%d): %.2f ms, %.0f QPS, p50=%.3f ms, mean=%.3f ms, Recall@10=%.4f\n",
                ef_search, ms1, nq / (ms1 / 1000.0), median_ms(lats1), ms1 / nq, calc_recall(res1, gt, nq, k));

    // 8T search
    std::vector<int> res8(nq * k, -1);
    auto t4 = std::chrono::high_resolution_clock::now();
    {
        std::vector<std::thread> sthreads;
        for (int t = 0; t < nthreads; ++t) {
            int lo = (t * nq) / nthreads;
            int hi = ((t + 1) * nq) / nthreads;
            sthreads.emplace_back([&, lo, hi]() {
                for (int qi = lo; qi < hi; ++qi) {
                    auto r = index.searchKnn(queries.data() + static_cast<size_t>(qi) * dim, k);
                    int j = k - 1;
                    while (!r.empty() && j >= 0) {
                        res8[qi * k + j] = static_cast<int>(r.top().second);
                        r.pop();
                        --j;
                    }
                }
            });
        }
        for (auto& th : sthreads) th.join();
    }
    auto t5 = std::chrono::high_resolution_clock::now();
    double ms8 = std::chrono::duration<double, std::milli>(t5 - t4).count();
    long hwm_end = read_vmhwm_kib();
    std::printf("8T Search (efS=%d): %.2f ms, %.0f QPS, mean=%.3f ms, Recall@10=%.4f, Peak VmHWM=%.1f MiB (%ld KiB)\n",
                ef_search, ms8, nq / (ms8 / 1000.0), ms8 / nq, calc_recall(res8, gt, nq, k), hwm_end / 1024.0, hwm_end);
}

static void bench_1m() {
    const int n = 1000000;
    const int dim = 128;
    const int nq = 200;
    const int k = 10;
    const int M = 16;
    const int ef_con = 100;
    const int nthreads = 8;

    std::printf("=== hnswlib v0.8.0 (C++ -O3 -march=native) 1M x 128-d Benchmark ===\n");
    std::vector<float> centers;
    gen_centers(centers, 64, dim);

    lcg_state = 42;
    std::vector<float> data(static_cast<size_t>(n) * dim);
    for (int i = 0; i < n; ++i) {
        gen_clustered_vec(centers, dim, static_cast<uint64_t>(i), data.data() + static_cast<size_t>(i) * dim);
    }
    std::vector<float> queries(static_cast<size_t>(nq) * dim);
    for (int i = 0; i < nq; ++i) {
        gen_clustered_vec(centers, dim, static_cast<uint64_t>(5 + i), queries.data() + static_cast<size_t>(i) * dim);
    }

    hnswlib::L2Space space(dim);
    hnswlib::HierarchicalNSW<float> index(&space, n, M, ef_con);

    auto t0 = std::chrono::high_resolution_clock::now();
    std::atomic<int> cur(0);
    std::vector<std::thread> bthreads;
    for (int t = 0; t < nthreads; ++t) {
        bthreads.emplace_back([&]() {
            while (true) {
                int i = cur.fetch_add(1);
                if (i >= n) break;
                index.addPoint(data.data() + static_cast<size_t>(i) * dim, static_cast<hnswlib::labeltype>(i));
            }
        });
    }
    for (auto& th : bthreads) th.join();
    auto t1 = std::chrono::high_resolution_clock::now();
    double build_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
    long hwm_build = read_vmhwm_kib();
    std::printf("Build (8T): %.1f ms, Process VmHWM=%.1f MiB (%ld KiB)\n", build_ms, hwm_build / 1024.0, hwm_build);

    // Exact ground truth (untimed)
    std::vector<int> gt(nq * k, -1);
    {
        std::vector<std::thread> gthreads;
        std::atomic<int> qcur(0);
        for (int t = 0; t < nthreads; ++t) {
            gthreads.emplace_back([&]() {
                while (true) {
                    int qi = qcur.fetch_add(1);
                    if (qi >= nq) break;
                    const float* q = queries.data() + static_cast<size_t>(qi) * dim;
                    std::vector<std::pair<float, int>> best(k, {1e30f, -1});
                    for (int i = 0; i < n; ++i) {
                        const float* v = data.data() + static_cast<size_t>(i) * dim;
                        float d = 0.0f;
                        for (int d0 = 0; d0 < dim; ++d0) {
                            float diff = q[d0] - v[d0];
                            d += diff * diff;
                        }
                        if (d < best[k - 1].first) {
                            best[k - 1] = {d, i};
                            for (int j = k - 1; j > 0 && best[j].first < best[j - 1].first; --j) {
                                std::swap(best[j], best[j - 1]);
                            }
                        }
                    }
                    for (int j = 0; j < k; ++j) gt[qi * k + j] = best[j].second;
                }
            });
        }
        for (auto& th : gthreads) th.join();
    }

    run_1m_ef(index, queries, gt, nq, dim, k, nthreads, 64);
    run_1m_ef(index, queries, gt, nq, dim, k, nthreads, 256);
}

static void bench_filtered() {
    const int n = 100000;
    const int dim = 128;
    const int nq = 200;
    const int k = 10;
    const int M = 16;
    const int ef_con = 100;
    const int ef_search = 64;

    std::printf("=== hnswlib v0.8.0 (C++ -O3 -march=native) 100k x 128-d Filtered Search (1%% & 5%%) ===\n");
    std::vector<float> centers;
    gen_centers(centers, 64, dim);

    lcg_state = 42;
    std::vector<float> data(static_cast<size_t>(n) * dim);
    for (int i = 0; i < n; ++i) {
        gen_clustered_vec(centers, dim, static_cast<uint64_t>(i), data.data() + static_cast<size_t>(i) * dim);
    }
    std::vector<float> queries(static_cast<size_t>(nq) * dim);
    for (int i = 0; i < nq; ++i) {
        gen_clustered_vec(centers, dim, static_cast<uint64_t>(5 + i), queries.data() + static_cast<size_t>(i) * dim);
    }

    hnswlib::L2Space space(dim);
    hnswlib::HierarchicalNSW<float> index(&space, n, M, ef_con);
    auto t0 = std::chrono::high_resolution_clock::now();
    for (int i = 0; i < n; ++i) {
        index.addPoint(data.data() + static_cast<size_t>(i) * dim, static_cast<hnswlib::labeltype>(i));
    }
    auto t1 = std::chrono::high_resolution_clock::now();
    std::printf("HNSW 100k build (1T): %.1f ms\n", std::chrono::duration<double, std::milli>(t1 - t0).count());
    index.setEf(ef_search);

    const int mods[2] = {100, 20};
    const char* labels[2] = {"1% selectivity", "5% selectivity"};
    for (int s = 0; s < 2; ++s) {
        ModFilter filt(mods[s]);
        std::vector<int> gt(nq * k, -1);
        for (int qi = 0; qi < nq; ++qi) {
            const float* q = queries.data() + static_cast<size_t>(qi) * dim;
            std::vector<std::pair<float, int>> best(k, {1e30f, -1});
            for (int i = 0; i < n; ++i) {
                if (!filt(static_cast<hnswlib::labeltype>(i))) continue;
                const float* v = data.data() + static_cast<size_t>(i) * dim;
                float d = 0.0f;
                for (int d0 = 0; d0 < dim; ++d0) {
                    float diff = q[d0] - v[d0];
                    d += diff * diff;
                }
                if (d < best[k - 1].first) {
                    best[k - 1] = {d, i};
                    for (int j = k - 1; j > 0 && best[j].first < best[j - 1].first; --j) {
                        std::swap(best[j], best[j - 1]);
                    }
                }
            }
            for (int j = 0; j < k; ++j) gt[qi * k + j] = best[j].second;
        }

        std::vector<int> got(nq * k, -1);
        std::vector<double> lats(nq, 0.0);
        auto ts = std::chrono::high_resolution_clock::now();
        for (int qi = 0; qi < nq; ++qi) {
            auto qs_t = std::chrono::high_resolution_clock::now();
            auto r = index.searchKnn(queries.data() + static_cast<size_t>(qi) * dim, k, &filt);
            auto qe_t = std::chrono::high_resolution_clock::now();
            lats[qi] = std::chrono::duration<double, std::milli>(qe_t - qs_t).count();
            int j = k - 1;
            while (!r.empty() && j >= 0) {
                got[qi * k + j] = static_cast<int>(r.top().second);
                r.pop();
                --j;
            }
        }
        auto te = std::chrono::high_resolution_clock::now();
        double ms = std::chrono::duration<double, std::milli>(te - ts).count();
        std::printf("%s: %.2f ms, %.0f QPS, p50=%.3f ms, mean=%.3f ms, Recall@10=%.4f\n",
                    labels[s], ms, nq / (ms / 1000.0), median_ms(lats), ms / nq, calc_recall(got, gt, nq, k));
    }
}

int main(int argc, char** argv) {
    if (argc > 1 && std::strcmp(argv[1], "filtered") == 0) {
        bench_filtered();
    } else if (argc > 1 && std::strcmp(argv[1], "1m") == 0) {
        bench_1m();
    } else {
        bench_filtered();
        bench_1m();
    }
    return 0;
}
