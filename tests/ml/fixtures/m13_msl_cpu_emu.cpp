/* -------------------------------------------------------------------------
 * CPU emulator for the embedded Metal Shading Language kernels in
 * ext/ml/rt_metal_ops.h, so their logic is executed and checked on hosts
 * without an Apple GPU.
 *
 * The rt_metal_msl_source() text is compiled as C++17 against a small MSL
 * shim (threadgroup arrays lowered to static storage, scalar and SIMD matrix types,
 * barriers). The exercised kernels run on real threads with real barriers
 * and mirror the dispatch geometry of ext/ml/rt_metal_ops.m (checked in
 * tests/ml/m13_metal_msl_emu_test.aln, which also requires every one of the
 * 18 kernels to be dispatched here). Each kernel is checked against an FP64
 * or bit-exact reference, including the decode kernels (residual add, token
 * embedding, both casts, strided copy and RoPE at a position offset). The
 * numerical checks run once with IEEE-754
 * denormals and once with flush-to-zero + denormals-are-zero, because the MSL
 * specification allows GPUs to flush single-precision denormals, so no
 * kernel may depend on a subnormal intermediate. A threadgroup barrier or
 * simd_sum reached by only part of its group, and a stuck barrier, fail too.
 *
 * Built in two steps by tests/ml/m13_metal_msl_emu_test.aln:
 *   c++ -std=c++17 -DM13_EMU_DUMP -I. m13_msl_cpu_emu.cpp -o dump && ./dump k.metal
 *   c++ -std=c++17 -O1 -fsigned-char -ffp-contract=off -fno-fast-math -pthread
 *       -Wno-attributes -I<dir with both Metal stub headers> -DMSL_FILE='"k.metal"'
 *       m13_msl_cpu_emu.cpp -o emu
 * where the second step adds -fsanitize=undefined,float-divide-by-zero with a trap-on-error flag
 * whenever the compiler links it, so undefined behavior or a float division by zero traps.
 * Prints M13_MSL_CPU_EMU_PASSED on success; exits 1 on any mismatch.
 * ------------------------------------------------------------------------- */

#ifdef M13_EMU_DUMP

#include <cstdio>
#include <regex>
#include <string>

#include "ext/ml/rt_metal_ops.h"

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    /* Arrays are shared by CPU lanes, while pointers need no qualifier.
     * Leave unrecognized declarations alone so the C++ build fails closed. */
    const std::regex array_decl(R"((^|\n)([ \t]*)threadgroup([ \t]+[a-zA-Z_]\w*[ \t]+[a-zA-Z_]\w*[ \t]*\[))");
    const std::regex pointer_decl(R"(\bthreadgroup[ \t]+([a-zA-Z_]\w*[ \t]*\*))");
    const std::string arrays = std::regex_replace(std::string(rt_metal_msl_source()), array_decl, "$1$2static$3");
    const std::string msl = std::regex_replace(arrays, pointer_decl, "$1");
    FILE *f = std::fopen(argv[1], "wb");
    if (!f) return 1;
    int rc = std::fputs(msl.c_str(), f) < 0 ? 1 : 0;
    if (std::fclose(f) != 0) rc = 1;
    return rc;
}

#else /* emulator */

#include <algorithm>
#include <atomic>
#include <cfloat>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <memory>
#include <mutex>
#include <thread>
#include <vector>

#include "../../../ext/ml/rt_metal_ops.h"

#ifndef MSL_FILE
#error "define MSL_FILE as the quoted path of the dumped rt_metal_msl_source() text"
#endif

/* -------------------------------------------------------------------------
 * 1. Threadgroup execution model
 * ------------------------------------------------------------------------- */

namespace emu {

enum FpMode { FP_IEEE = 0, FP_FTZ = 1 };

static std::atomic<long> g_nonuniform{0};

/* Selects IEEE denormals or flush-to-zero + denormals-are-zero for the calling thread. */
static bool set_fp_mode(FpMode mode) {
#if defined(__x86_64__) || defined(__i386__)
    unsigned csr = 0;
    __asm__ volatile("stmxcsr %0" : "=m"(csr));
    csr = (mode == FP_FTZ) ? (csr | 0x8040u) : (csr & ~0x8040u);
    __asm__ volatile("ldmxcsr %0" : : "m"(csr));
    return true;
#elif defined(__aarch64__)
    uint64_t fpcr = 0;
    __asm__ volatile("mrs %0, fpcr" : "=r"(fpcr));
    fpcr = (mode == FP_FTZ) ? (fpcr | (UINT64_C(1) << 24)) : (fpcr & ~(UINT64_C(1) << 24));
    __asm__ volatile("msr fpcr, %0" : : "r"(fpcr));
    return true;
#else
    return mode == FP_IEEE;
#endif
}

/* Reusable barrier; a thread that returns drops out, and a later wait by the rest is non-uniform. */
class Barrier {
  public:
    explicit Barrier(unsigned n) : full_(n), expected_(n) {}

    void wait() {
        std::unique_lock<std::mutex> lk(mu_);
        if (expected_ != full_) g_nonuniform++;
        unsigned long gen = gen_;
        if (++arrived_ >= expected_) {
            release();
            return;
        }
        if (!cv_.wait_for(lk, std::chrono::seconds(120), [&] { return gen_ != gen; })) {
            std::fprintf(stderr, "[FAIL] emulator: barrier deadlock (%u of %u arrived)\n", arrived_, expected_);
            std::fflush(stderr);
            std::_Exit(3);
        }
    }

    void drop() {
        std::lock_guard<std::mutex> lk(mu_);
        if (expected_ > 0) expected_--;
        if (arrived_ > 0 && arrived_ >= expected_) {
            g_nonuniform++;
            release();
        }
    }

  private:
    void release() {
        arrived_ = 0;
        gen_++;
        cv_.notify_all();
    }

    std::mutex mu_;
    std::condition_variable cv_;
    unsigned full_;
    unsigned expected_;
    unsigned arrived_ = 0;
    unsigned long gen_ = 0;
};

/* One threadgroup: its barrier, one barrier per 32-lane simdgroup, and the simd_sum lane slots. */
struct Group {
    explicit Group(unsigned n) : n_threads(n), tg(n), lane_vals(n, 0.0f) {
        for (unsigned base = 0; base < n; base += 32u) {
            sg.emplace_back(new Barrier(std::min(32u, n - base)));
        }
    }
    unsigned n_threads;
    Barrier tg;
    std::vector<std::unique_ptr<Barrier>> sg;
    std::vector<float> lane_vals;
};

static thread_local Group *t_group = nullptr;
static thread_local unsigned t_tid = 0;

/* Publishes x to the caller's simdgroup, applies op to the lane values (lane order) once every
 * lane has arrived, and waits again so the slots can be reused; each lane gets the same result. */
template <class Op> static float simd_collective(float x, Op op) {
    Group *g = t_group;
    unsigned base = (t_tid / 32u) * 32u;
    unsigned lanes = std::min(32u, g->n_threads - base);
    g->lane_vals[t_tid] = x;
    g->sg[t_tid / 32u]->wait();
    float r = op(&g->lane_vals[base], lanes);
    g->sg[t_tid / 32u]->wait();
    return r;
}

/* simd_sum over the caller's simdgroup (lane order; every lane gets the same total). */
static float simd_sum(float x) {
    return simd_collective(x, [](const float *v, unsigned n) {
        float s = 0.0f;
        for (unsigned l = 0; l < n; ++l) s += v[l];
        return s;
    });
}

/* simd_max: the largest lane value (NaN lanes are ignored unless every lane is NaN, as fmax). */
static float simd_max(float x) {
    return simd_collective(x, [](const float *v, unsigned n) {
        float m = v[0];
        for (unsigned l = 1; l < n; ++l) m = std::fmax(m, v[l]);
        return m;
    });
}

/* simd_broadcast: the value of lane `src` (which must be dynamically uniform and in range). */
static float simd_broadcast(float x, unsigned src) {
    return simd_collective(x, [src](const float *v, unsigned n) {
        if (src >= n) {
            std::fprintf(stderr, "[FAIL] emulator: simd_broadcast lane %u of %u\n", src, n);
            std::fflush(stderr);
            std::_Exit(3);
        }
        return v[src];
    });
}

static void tg_barrier() { t_group->tg.wait(); }
static void sg_barrier() { t_group->sg[t_tid / 32u]->wait(); }

using Job = std::function<void(unsigned tid)>;

/* Persistent worker threads; run() executes one threadgroup on workers 0..n-1 and waits for all. */
class Pool {
  public:
    explicit Pool(unsigned n) {
        for (unsigned i = 0; i < n; ++i) workers_.emplace_back([this, i] { loop(i); });
    }

    ~Pool() {
        {
            std::lock_guard<std::mutex> lk(mu_);
            stop_ = true;
            gen_++;
        }
        cv_.notify_all();
        for (std::thread &t : workers_) t.join();
    }

    void run(unsigned n, FpMode mode, const Job &job) {
        std::unique_lock<std::mutex> lk(mu_);
        job_ = &job;
        mode_ = mode;
        active_ = n;
        pending_ = n;
        gen_++;
        cv_.notify_all();
        done_.wait(lk, [&] { return pending_ == 0; });
        job_ = nullptr;
    }

  private:
    void loop(unsigned tid) {
        unsigned long seen = 0;
        for (;;) {
            const Job *job = nullptr;
            FpMode mode = FP_IEEE;
            {
                std::unique_lock<std::mutex> lk(mu_);
                cv_.wait(lk, [&] { return gen_ != seen; });
                seen = gen_;
                if (stop_) return;
                if (tid >= active_) continue;
                job = job_;
                mode = mode_;
            }
            set_fp_mode(mode);
            (*job)(tid);
            std::lock_guard<std::mutex> lk(mu_);
            if (--pending_ == 0) done_.notify_one();
        }
    }

    std::mutex mu_;
    std::condition_variable cv_;
    std::condition_variable done_;
    std::vector<std::thread> workers_;
    const Job *job_ = nullptr;
    FpMode mode_ = FP_IEEE;
    unsigned active_ = 0;
    unsigned pending_ = 0;
    unsigned long gen_ = 0;
    bool stop_ = false;
};

static Pool *g_pool = nullptr;

using Body = std::function<void(unsigned gx, unsigned gy, unsigned lx, unsigned ly)>;
using Body3 = std::function<void(unsigned gx, unsigned gy, unsigned gz, unsigned lx, unsigned ly)>;

/* Runs a ngx x ngy x ngz grid of tx x ty threadgroups, one group at a time (threadgroup memory is static). */
static void dispatch3(unsigned ngx, unsigned ngy, unsigned ngz, unsigned tx, unsigned ty, FpMode mode,
                      const Body3 &body) {
    unsigned n = tx * ty;
    for (unsigned gz = 0; gz < ngz; ++gz) {
        for (unsigned gy = 0; gy < ngy; ++gy) {
            for (unsigned gx = 0; gx < ngx; ++gx) {
                Group g(n);
                g_pool->run(n, mode, [&](unsigned tid) {
                    t_group = &g;
                    t_tid = tid;
                    body(gx, gy, gz, tid % tx, tid / tx);
                    g.sg[tid / 32u]->drop();
                    g.tg.drop();
                });
            }
        }
    }
}

/* Two-dimensional grid of tx x ty threadgroups. */
static void dispatch(unsigned ngx, unsigned ngy, unsigned tx, unsigned ty, FpMode mode, const Body &body) {
    dispatch3(ngx, ngy, 1, tx, ty, mode,
              [&](unsigned gx, unsigned gy, unsigned, unsigned lx, unsigned ly) { body(gx, gy, lx, ly); });
}

}  // namespace emu

/* -------------------------------------------------------------------------
 * 2. MSL shim + the embedded kernels
 * ------------------------------------------------------------------------- */

namespace metal {}

namespace mslk {

typedef uint32_t uint;
typedef uint64_t ulong;
typedef uint8_t uchar;
typedef uint16_t ushort;

struct uint2 {
    uint x;
    uint y;
};

struct uint3 {
    uint x;
    uint y;
    uint z;
};

/* MSL char4 / float4 subset: lane members plus the explicit element-wise conversion constructor.
 * Kernels cast suitably aligned device pointers to these, as MSL allows. */
struct alignas(4) char4 {
    signed char x, y, z, w;
};

struct alignas(16) float4 {
    float x, y, z, w;
    float4() = default;
    explicit float4(const char4 &v) : x((float)v.x), y((float)v.y), z((float)v.z), w((float)v.w) {}
};

/* MSL bit reinterpretation, not numeric conversion. */
template <class To, class From>
inline To as_type(From value) {
    static_assert(sizeof(To) == sizeof(From), "as_type requires equal sizes");
    To bits;
    std::memcpy(&bits, &value, sizeof(bits));
    return bits;
}

/* IEEE-754 binary32 -> binary16, round to nearest even (subnormals, Inf, NaN). */
static inline uint16_t f32_to_f16_bits(float f) {
    uint32_t x;
    std::memcpy(&x, &f, sizeof(x));
    uint32_t sign = (x >> 16) & 0x8000u, ax = x & 0x7fffffffu;
    if (ax > 0x7f800000u) return (uint16_t)(sign | 0x7e00u | ((ax >> 13) & 0x3ffu));
    if (ax >= 0x477ff000u) return (uint16_t)(sign | 0x7c00u);
    if (ax < 0x38800000u) {
        if (ax < 0x33000000u) return (uint16_t)sign;
        uint32_t m = (ax & 0x7fffffu) | 0x800000u, shift = 126u - (ax >> 23);
        uint32_t q = m >> shift, rem = m & ((1u << shift) - 1u), halfv = 1u << (shift - 1u);
        if (rem > halfv || (rem == halfv && (q & 1u) != 0u)) q++;
        return (uint16_t)(sign | q);
    }
    uint32_t h = (ax - 0x38000000u) >> 13, rem = ax & 0x1fffu;
    if (rem > 0x1000u || (rem == 0x1000u && (h & 1u) != 0u)) h++;
    return (uint16_t)(sign | h);
}

static inline float f16_bits_to_f32(uint16_t h) {
    uint32_t sign = ((uint32_t)h & 0x8000u) << 16, e = ((uint32_t)h >> 10) & 0x1fu, m = (uint32_t)h & 0x3ffu;
    if (e == 0u) {
        float v = (float)m * 5.9604644775390625e-8f;
        return sign ? -v : v;
    }
    uint32_t bits = (e == 31u) ? (sign | 0x7f800000u | (m << 13)) : (sign | ((e + 112u) << 23) | (m << 13));
    float out;
    std::memcpy(&out, &bits, sizeof(out));
    return out;
}

struct half {
    uint16_t bits = 0;
    half() = default;
    explicit half(float f) : bits(f32_to_f16_bits(f)) {}
    operator float() const { return f16_bits_to_f32(bits); }
};

struct mem_flags {
    static constexpr int mem_none = 0;
    static constexpr int mem_device = 1;
    static constexpr int mem_threadgroup = 2;
};

inline float fma(float a, float b, float c) { return std::fma(a, b, c); }
inline float exp(float x) { return std::exp(x); }
/* 1 / sqrt(x) with sqrt(+-0) = +-0 mapped to +-Inf explicitly (the IEEE quotient), so a zero sum of squares
 * (eps = 0) does not divide by zero, which traps under -fsanitize=float-divide-by-zero. */
inline float rsqrt(float x) {
    float s = std::sqrt(x);
    return s == 0.0f ? std::copysign(INFINITY, s) : 1.0f / s;
}
inline float fmax(float a, float b) { return std::fmax(a, b); }
inline float fmin(float a, float b) { return std::fmin(a, b); }
inline float fabs(float x) { return std::fabs(x); }
inline float copysign(float a, float b) { return std::copysign(a, b); }
inline bool isnan(float x) { return std::isnan(x); }
inline bool isinf(float x) { return std::isinf(x); }
inline bool isfinite(float x) { return std::isfinite(x); }
template <class T> inline T min(T a, T b) { return b < a ? b : a; }
template <class T> inline T max(T a, T b) { return a < b ? b : a; }
template <class T> inline T clamp(T x, T lo, T hi) { return min(max(x, lo), hi); }
inline float simd_sum(float x) { return emu::simd_sum(x); }
inline float simd_max(float x) { return emu::simd_max(x); }
inline float simd_broadcast(float x, ushort lane) { return emu::simd_broadcast(x, lane); }
inline void threadgroup_barrier(int) { emu::tg_barrier(); }
inline void simdgroup_barrier(int) { emu::sg_barrier(); }

/* Model the numerical operation, not Metal's hardware lane layout. Each lane
 * reads the staged input tiles and owns two accumulator elements. Rotate the
 * owner relative to the kernel's scratch reader to exercise cross-lane synchronization. */
inline unsigned simdgroup_matrix_slot() { return (emu::t_tid + 1u) % 32u; }
template <class T, unsigned Rows, unsigned Cols>
struct simdgroup_matrix {
    T cells[Rows][Cols];
};

using simdgroup_float8x8 = simdgroup_matrix<float, 8, 8>;
using simdgroup_half8x8 = simdgroup_matrix<half, 8, 8>;

template <class T, unsigned Rows, unsigned Cols>
inline simdgroup_matrix<T, Rows, Cols> make_filled_simdgroup_matrix(T value) {
    simdgroup_matrix<T, Rows, Cols> tile;
    for (auto &row : tile.cells) std::fill_n(row, Cols, value);
    return tile;
}

template <class T>
inline void simdgroup_load(simdgroup_matrix<T, 8, 8> &tile, const T *src, ulong stride) {
    for (unsigned r = 0; r < 8; ++r) std::copy_n(src + r * stride, 8, tile.cells[r]);
}

template <class T>
inline void simdgroup_store(const simdgroup_matrix<T, 8, 8> &tile, T *dst, ulong stride) {
    for (unsigned e = simdgroup_matrix_slot(); e < 64u; e += 32u) {
        dst[(e / 8u) * stride + e % 8u] = tile.cells[e / 8u][e % 8u];
    }
}

template <class T>
inline void simdgroup_multiply_accumulate(simdgroup_float8x8 &out,
                                         const simdgroup_matrix<T, 8, 8> &a,
                                         const simdgroup_matrix<T, 8, 8> &b,
                                         const simdgroup_float8x8 &acc) {
    for (unsigned e = simdgroup_matrix_slot(); e < 64u; e += 32u) {
        unsigned r = e / 8u, c = e % 8u;
        float sum = acc.cells[r][c];
        for (unsigned k = 0; k < 8; ++k) sum = std::fma(float(a.cells[r][k]), float(b.cells[k][c]), sum);
        out.cells[r][c] = sum;
    }
}

#if defined(__GNUC__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-parameter"
#endif
#define kernel
#define device
#define constant const
#include MSL_FILE
#undef constant
#undef device
#undef kernel
#if defined(__GNUC__)
#pragma GCC diagnostic pop
#endif

}  // namespace mslk

/* -------------------------------------------------------------------------
 * 3. Host dispatch mirroring ext/ml/rt_metal_ops.m (threadgroup sizes and grids)
 * ------------------------------------------------------------------------- */

using mslk::half;
using mslk::uint2;
using mslk::uint3;

static emu::FpMode g_mode = emu::FP_IEEE;

/* Mirrors rt_metal_gemm_impl's routing: the simdgroup_matrix kernels take M, N, K >= 16. */
static bool gemm_uses_sg(size_t M, size_t N, size_t K) { return M >= 16u && N >= 16u && K >= 16u; }

static void run_gemm(bool f16, const void *A, const void *B, void *C, uint32_t M, uint32_t N, uint32_t K,
                     bool ta, bool tb, bool use_sg) {
    mslk::GemmParams p = {M, N, K, ta ? 1u : 0u, tb ? 1u : 0u};
    unsigned tile = use_sg ? 64u : 16u;
    emu::dispatch((N - 1u) / tile + 1u, (M - 1u) / tile + 1u, use_sg ? 128 : 16, use_sg ? 1 : 16, g_mode,
                  [&](unsigned gx, unsigned gy, unsigned lx, unsigned ly) {
        if (use_sg) {
            unsigned sid = lx / 32u, lane = lx % 32u;
            if (f16) {
                mslk::alien_gemm_f16_sg((const half *)A, (const half *)B, (half *)C, p, uint2{gx, gy}, lx, sid, lane);
            } else {
                mslk::alien_gemm_f32_sg((const float *)A, (const float *)B, (float *)C, p, uint2{gx, gy}, lx, sid, lane);
            }
        } else if (f16) {
            mslk::alien_gemm_f16((const half *)A, (const half *)B, (half *)C, p, uint2{lx, ly}, uint2{gx, gy});
        } else {
            mslk::alien_gemm_f32((const float *)A, (const float *)B, (float *)C, p, uint2{lx, ly}, uint2{gx, gy});
        }
    });
}

/* kind: 0 gemv_f32, 1 gemv_f16, 2 q8_0, 3 q4_g32 (4 simdgroups of 32 lanes per 128-thread group;
 * one row per simdgroup for gemv, ALIEN_QV_ROWS = 2 rows per simdgroup for the quantized kernels). */
static void run_gemv(int kind, const void *A, const void *W, const float *S, void *Y, uint32_t N, uint32_t K,
                     bool tb, uint32_t gs) {
    mslk::GemvParams p = {N, K, (kind >= 2 || tb) ? 1u : 0u, kind == 3 ? gs : 0u};
    unsigned rows_per_tg = kind >= 2 ? 8u : 4u;
    emu::dispatch((N - 1u) / rows_per_tg + 1u, 1, 128, 1, g_mode, [&](unsigned gx, unsigned, unsigned lx, unsigned) {
        unsigned sid = lx / 32u, lane = lx % 32u;
        switch (kind) {
        case 0: mslk::alien_gemv_f32((const float *)A, (const float *)W, (float *)Y, p, gx, sid, lane, 4u); break;
        case 1: mslk::alien_gemv_f16((const half *)A, (const half *)W, (half *)Y, p, gx, sid, lane, 4u); break;
        case 2:
            mslk::alien_q8_0_gemv((const float *)A, (const char *)W, S, (float *)Y, p, gx, sid, lane, 4u);
            break;
        default:
            mslk::alien_q4_g32_gemv((const float *)A, (const uint8_t *)W, S, (float *)Y, p, gx, sid, lane, 4u);
            break;
        }
    });
}

static void run_rmsnorm(const float *X, const float *W, float *Y, uint32_t rows, uint32_t D, float eps) {
    static const float dummy[4] = {0, 0, 0, 0};
    mslk::RmsNormParams p = {rows, D, eps, W ? 1u : 0u};
    emu::dispatch(rows, 1, 256, 1, g_mode, [&](unsigned gx, unsigned, unsigned lx, unsigned) {
        mslk::alien_rmsnorm_f32(X, W ? W : dummy, Y, p, gx, lx, 256u);
    });
}

static void run_rope(const float *X, const float *Cs, const float *Sn, float *Y, uint32_t rows, uint32_t S,
                     uint32_t D, bool bwd, uint32_t pos_off = 0u) {
    mslk::RopeParams p = {rows, S, D, bwd ? 1u : 0u, pos_off};
    uint64_t total = (uint64_t)rows * (D / 2u);
    emu::dispatch((unsigned)((total - 1u) / 256u + 1u), 1, 256, 1, g_mode,
                  [&](unsigned gx, unsigned, unsigned lx, unsigned) {
        mslk::alien_rope_f32(X, Cs, Sn, Y, p, gx * 256u + lx);
    });
}

static void run_softmax(const float *X, float *Y, uint32_t rows, uint32_t D) {
    mslk::SoftmaxParams p = {rows, D};
    emu::dispatch(rows, 1, 256, 1, g_mode, [&](unsigned gx, unsigned, unsigned lx, unsigned) {
        mslk::alien_softmax_f32(X, Y, p, gx, lx, 256u);
    });
}

/* split 0 takes the host's rt_metal_sdpa_auto_split choice; grid (rows / (4 / split), B * Hkv). */
static void run_sdpa(const float *Q, const float *K, const float *V, float *O, uint32_t B, uint32_t H,
                     uint32_t Hkv, uint32_t Sq, uint32_t Sk, uint32_t Skcap, uint32_t D, float scale, bool causal,
                     uint32_t split) {
    uint64_t nrows = (uint64_t)(H / Hkv) * Sq, bh_kv = (uint64_t)B * Hkv;
    if (split == 0u) split = rt_metal_sdpa_auto_split(nrows, bh_kv);
    unsigned rows_per_tg = 4u / split;
    mslk::SdpaParams p = {B, H, Hkv, Sq, Sk, D, scale, causal ? 1u : 0u, Skcap, split};
    emu::dispatch((unsigned)((nrows - 1u) / rows_per_tg + 1u), (unsigned)bh_kv, 128, 1, g_mode,
                  [&](unsigned gx, unsigned gy, unsigned lx, unsigned) {
        mslk::alien_causal_sdpa_f32(Q, K, V, O, p, uint2{gx, gy}, lx / 32u, lx % 32u);
    });
}

static void run_swiglu(const float *G, const float *U, float *O, uint32_t n) {
    mslk::ElemParams p = {n};
    emu::dispatch((n - 1u) / 256u + 1u, 1, 256, 1, g_mode, [&](unsigned gx, unsigned, unsigned lx, unsigned) {
        mslk::alien_swiglu_f32(G, U, O, p, gx * 256u + lx);
    });
}

/* rt_metal_encode's 1D launches (add, casts, embed): rt_metal_grid_1d(n) groups of 256 threads. */
static void run_1d(uint64_t n, const std::function<void(uint32_t gid)> &body) {
    emu::dispatch((unsigned)((n - 1u) / 256u + 1u), 1, 256, 1, g_mode,
                  [&](unsigned gx, unsigned, unsigned lx, unsigned) { body(gx * 256u + lx); });
}

static void run_add(const float *A, const float *B, float *O, uint32_t n) {
    mslk::ElemParams p = {n};
    run_1d(n, [&](uint32_t gid) { mslk::alien_add_f32(A, B, O, p, gid); });
}

/* kind: 0 u32, 1 i32, 2 i64 ids (RtMetalIdKind). */
static void run_embed(const float *table, const void *ids, float *O, uint32_t T, uint32_t D, uint32_t V,
                      uint32_t kind) {
    mslk::EmbedParams p = {T, D, V, kind};
    run_1d((uint64_t)T * D, [&](uint32_t gid) { mslk::alien_embed_f32(table, (const uint32_t *)ids, O, p, gid); });
}

static void run_cast_f32_to_f16(const float *X, half *Y, uint32_t n) {
    mslk::ElemParams p = {n};
    run_1d(n, [&](uint32_t gid) { mslk::alien_cast_f32_to_f16(X, Y, p, gid); });
}

static void run_cast_f16_to_f32(const half *X, float *Y, uint32_t n) {
    mslk::ElemParams p = {n};
    run_1d(n, [&](uint32_t gid) { mslk::alien_cast_f16_to_f32(X, Y, p, gid); });
}

/* rt_metal_copy_strided_f32: ((n2 - 1) / 32 + 1, (n1 - 1) / 4 + 1, n0) groups of 32 x 4 threads. */
static void run_copy(const float *src, float *dst, const mslk::CopyParams &p) {
    emu::dispatch3((p.n2 - 1u) / 32u + 1u, (p.n1 - 1u) / 4u + 1u, p.n0, 32, 4, g_mode,
                   [&](unsigned gx, unsigned gy, unsigned gz, unsigned lx, unsigned ly) {
        mslk::alien_copy_strided_f32(src, dst, p, uint3{gx * 32u + lx, gy * 4u + ly, gz});
    });
}

/* -------------------------------------------------------------------------
 * 4. Checking helpers and FP64 references
 * ------------------------------------------------------------------------- */

static long g_checks = 0;
static long g_failures = 0;
static uint64_t g_rng = 0x9E3779B97F4A7C15ull;

static uint64_t rng_next() {
    g_rng ^= g_rng << 13;
    g_rng ^= g_rng >> 7;
    g_rng ^= g_rng << 17;
    return g_rng;
}

/* Uniform float in [-1, 1) with 23 random bits (never subnormal unless zero). */
static float frand() { return (float)((double)(rng_next() >> 40) / (double)(1ull << 23) - 1.0); }

static void fill(std::vector<float> &x, float scale) {
    for (float &v : x) v = frand() * scale;
}

static double gam(size_t n) { return 2.0 * (double)(n + 2u) * 5.9604644775390625e-8; }

static const char *mode_name() { return g_mode == emu::FP_FTZ ? "ftz" : "ieee"; }

/* NaN must match NaN and Inf the same Inf; otherwise |got - ref| <= atol + rtol |ref| + bound[i]. */
static void check(const char *tag, const float *got, const double *ref, const double *bound, size_t n,
                  double atol, double rtol) {
    size_t bad = 0, first = 0;
    for (size_t i = 0; i < n; ++i) {
        double g = (double)got[i], r = ref[i];
        bool ok;
        if (std::isnan(r)) {
            ok = std::isnan(g);
        } else if (std::isinf(r)) {
            ok = (g == r);
        } else {
            ok = std::isfinite(g) && std::fabs(g - r) <= atol + rtol * std::fabs(r) + (bound ? bound[i] : 0.0);
        }
        if (!ok && bad++ == 0) first = i;
    }
    g_checks++;
    if (bad != 0) {
        std::fprintf(stderr, "[FAIL] %s [%s]: %zu/%zu mismatches (first idx=%zu got=%.9g ref=%.9g)\n", tag,
                     mode_name(), bad, n, first, (double)got[first], ref[first]);
        g_failures++;
    }
}

static void ref_gemm(const float *A, const float *B, size_t M, size_t N, size_t K, bool ta, bool tb,
                     std::vector<double> &ref, std::vector<double> &bnd) {
    ref.assign(M * N, 0.0);
    bnd.assign(M * N, 0.0);
    for (size_t m = 0; m < M; ++m) {
        for (size_t n = 0; n < N; ++n) {
            double s = 0.0, as = 0.0;
            for (size_t k = 0; k < K; ++k) {
                double a = ta ? A[k * M + m] : A[m * K + k], b = tb ? B[n * K + k] : B[k * N + n];
                s += a * b;
                as += std::fabs(a * b);
            }
            ref[m * N + n] = s;
            bnd[m * N + n] = gam(K) * as;
        }
    }
}

/* -------------------------------------------------------------------------
 * 5. Kernel checks
 * ------------------------------------------------------------------------- */

/* specials puts +Inf in the first and NaN in the last element of A (propagation through the tiles). */
static void test_gemm(size_t M, size_t N, size_t K, bool ta, bool tb, bool f16, bool specials = false,
                      bool use_sg = false) {
    char tag[96];
    std::vector<float> A(M * K), B(K * N), C(M * N, NAN);
    std::vector<half> Ah(M * K), Bh(K * N), Ch(M * N, half(NAN));
    std::vector<double> ref, bnd;
    fill(A, 2.0f);
    fill(B, 2.0f);
    if (specials) {
        A.front() = INFINITY;
        A.back() = NAN;
    }
    if (f16) {
        for (size_t i = 0; i < A.size(); ++i) { Ah[i] = half(A[i]); A[i] = (float)Ah[i]; }
        for (size_t i = 0; i < B.size(); ++i) { Bh[i] = half(B[i]); B[i] = (float)Bh[i]; }
    }
    ref_gemm(A.data(), B.data(), M, N, K, ta, tb, ref, bnd);
    if (f16) {
        for (size_t i = 0; i < M * N; ++i) bnd[i] += std::fabs(ref[i]) * 4.8828125e-4 + 6.103515625e-5;
        run_gemm(true, Ah.data(), Bh.data(), Ch.data(), (uint32_t)M, (uint32_t)N, (uint32_t)K, ta, tb, use_sg);
        for (size_t i = 0; i < M * N; ++i) C[i] = (float)Ch[i];
    } else {
        run_gemm(false, A.data(), B.data(), C.data(), (uint32_t)M, (uint32_t)N, (uint32_t)K, ta, tb, use_sg);
    }
    std::snprintf(tag, sizeof(tag), "gemm_%s%s %zux%zux%zu ta=%d tb=%d%s", f16 ? "f16" : "f32",
                  use_sg ? "_sg" : "", M, N, K, ta, tb, specials ? " Inf/NaN" : "");
    check(tag, C.data(), ref.data(), bnd.data(), M * N, 1e-6, 0.0);
}

static void test_gemv(size_t N, size_t K, bool tb, bool f16) {
    char tag[96];
    std::vector<float> a(K), B(N * K), y(N, NAN);
    std::vector<half> ah(K), Bh(N * K), yh(N);
    std::vector<double> ref, bnd;
    fill(a, 1.0f);
    fill(B, 1.0f);
    if (f16) {
        for (size_t i = 0; i < K; ++i) { ah[i] = half(a[i]); a[i] = (float)ah[i]; }
        for (size_t i = 0; i < N * K; ++i) { Bh[i] = half(B[i]); B[i] = (float)Bh[i]; }
    }
    ref_gemm(a.data(), B.data(), 1, N, K, false, tb, ref, bnd);
    if (f16) {
        for (size_t i = 0; i < N; ++i) bnd[i] += std::fabs(ref[i]) * 4.8828125e-4 + 6.103515625e-5;
        run_gemv(1, ah.data(), Bh.data(), nullptr, yh.data(), (uint32_t)N, (uint32_t)K, tb, 0);
        for (size_t i = 0; i < N; ++i) y[i] = (float)yh[i];
    } else {
        run_gemv(0, a.data(), B.data(), nullptr, y.data(), (uint32_t)N, (uint32_t)K, tb, 0);
    }
    std::snprintf(tag, sizeof(tag), "gemv_%s N=%zu K=%zu tb=%d", f16 ? "f16" : "f32", N, K, tb);
    check(tag, y.data(), ref.data(), bnd.data(), N, 1e-6, 0.0);
}

/* gs == 0 selects Q8_0 (int8 rows + one scale per row); otherwise Q4 with group size gs. */
static void test_quant(size_t N, size_t K, size_t gs) {
    char tag[96];
    size_t ng = gs ? K / gs : 1u;
    std::vector<float> a(K), s(N * ng), y(N, NAN);
    std::vector<int8_t> q(N * K);
    std::vector<uint8_t> w4(N * K / 2u);
    std::vector<double> ref(N), bnd(N);
    fill(a, 1.0f);
    for (size_t i = 0; i < N * K; ++i) {
        q[i] = gs ? (int8_t)((int)(rng_next() % 16u) - 8) : (int8_t)((int)(rng_next() % 256u) - 128);
    }
    for (float &v : s) v = 0.01f + 0.02f * (frand() + 1.0f);
    for (size_t i = 0; gs && i < N * K; i += 2u) w4[i / 2u] = (uint8_t)((q[i] + 8) | ((q[i + 1u] + 8) << 4));
    for (size_t n = 0; n < N; ++n) {
        double tot = 0.0, as = 0.0;
        for (size_t g = 0; g < ng; ++g) {
            double acc = 0.0, abs_acc = 0.0, sc = s[n * ng + g];
            for (size_t k = g * (gs ? gs : K); k < (g + 1u) * (gs ? gs : K); ++k) {
                acc += (double)a[k] * q[n * K + k];
                abs_acc += std::fabs((double)a[k] * q[n * K + k]);
            }
            tot += acc * sc;
            as += abs_acc * sc;
        }
        ref[n] = tot;
        bnd[n] = gam(K + ng) * as;
    }
    if (gs) {
        run_gemv(3, a.data(), w4.data(), s.data(), y.data(), (uint32_t)N, (uint32_t)K, true, (uint32_t)gs);
    } else {
        run_gemv(2, a.data(), q.data(), s.data(), y.data(), (uint32_t)N, (uint32_t)K, true, 0);
    }
    std::snprintf(tag, sizeof(tag), "%s N=%zu K=%zu gs=%zu", gs ? "q4_g32_gemv" : "q8_0_gemv", N, K, gs);
    check(tag, y.data(), ref.data(), bnd.data(), N, 1e-6, 0.0);
}

/* specials: row 5 gets a NaN and row 6 an Inf; mag scales whole rows (FP32 sum-of-squares over/underflow). */
static void test_rmsnorm(size_t rows, size_t D, bool weighted, float mag, float eps, bool specials,
                         const char *what) {
    char tag[128];
    std::vector<float> x(rows * D), w(D), y(rows * D, NAN);
    std::vector<double> ref(rows * D);
    fill(x, mag);
    for (float &v : w) v = 1.0f + 0.5f * frand();
    for (size_t i = 0; mag < 1e-30f && i < x.size(); ++i) {
        x[i] = std::copysign(mag * (0.75f + 0.25f * frand()), x[i]); /* keep tiny rows out of the subnormals */
    }
    if (specials && rows >= 7u) {
        x[5u * D + 3u % D] = NAN;
        x[6u * D + 1u % D] = INFINITY;
    }
    if (mag >= FLT_MAX) {
        for (size_t i = 0; i < x.size(); ++i) x[i] = (i & 1u) ? -FLT_MAX : FLT_MAX;
    }
    for (size_t r = 0; r < rows; ++r) {
        double ss = 0.0;
        for (size_t j = 0; j < D; ++j) ss += (double)x[r * D + j] * (double)x[r * D + j];
        /* An all-zero row with eps = 0 has den = 0: take rsqrt(0) = +Inf like ext/ml/rt_metal_dispatch.h. */
        double den = std::sqrt(ss / (double)D + (double)eps);
        double inv = den == 0.0 ? INFINITY : 1.0 / den;
        for (size_t j = 0; j < D; ++j) ref[r * D + j] = (double)x[r * D + j] * inv * (weighted ? w[j] : 1.0);
    }
    run_rmsnorm(x.data(), weighted ? w.data() : nullptr, y.data(), (uint32_t)rows, (uint32_t)D, eps);
    std::snprintf(tag, sizeof(tag), "rmsnorm rows=%zu D=%zu w=%d %s", rows, D, weighted, what);
    check(tag, y.data(), ref.data(), nullptr, rows * D, 1e-6, 1e-5);
}

/* Tables hold pos_off + S rows; rows r reads table row pos_off + r % S (decode at an absolute position). */
static void test_rope(size_t rows, size_t S, size_t D, size_t pos_off = 0) {
    char tag[96];
    size_t half_d = D / 2u, P = pos_off + S;
    std::vector<float> x(rows * D), c(P * half_d), sn(P * half_d), y(rows * D, NAN);
    std::vector<double> ref(rows * D);
    fill(x, 1.0f);
    for (size_t p = 0; p < P; ++p) {
        for (size_t k = 0; k < half_d; ++k) {
            double th = (double)p * std::pow(10000.0, -2.0 * (double)k / (double)D);
            c[p * half_d + k] = (float)std::cos(th);
            sn[p * half_d + k] = (float)std::sin(th);
        }
    }
    for (int bwd = 0; bwd < 2; ++bwd) {
        for (size_t r = 0; r < rows; ++r) {
            for (size_t k = 0; k < half_d; ++k) {
                double x1 = x[r * D + k], x2 = x[r * D + half_d + k];
                double cc = c[(pos_off + r % S) * half_d + k], ss = sn[(pos_off + r % S) * half_d + k];
                ref[r * D + k] = bwd ? x1 * cc + x2 * ss : x1 * cc - x2 * ss;
                ref[r * D + half_d + k] = bwd ? x2 * cc - x1 * ss : x1 * ss + x2 * cc;
            }
        }
        run_rope(x.data(), c.data(), sn.data(), y.data(), (uint32_t)rows, (uint32_t)S, (uint32_t)D, bwd != 0,
                 (uint32_t)pos_off);
        std::snprintf(tag, sizeof(tag), "rope rows=%zu S=%zu D=%zu pos_off=%zu bwd=%d", rows, S, D, pos_off, bwd);
        check(tag, y.data(), ref.data(), nullptr, rows * D, 1e-6, 1e-6);
    }
}

static void test_softmax(size_t rows, size_t D) {
    char tag[96];
    std::vector<float> x(rows * D), y(rows * D, NAN);
    std::vector<double> ref(rows * D);
    for (size_t r = 0; r < rows; ++r) {
        for (size_t j = 0; j < D; ++j) {
            float v = frand();
            static const float shift[5] = {0.0f, 1000.0f, -1000.0f, 0.0f, 88.0f};
            x[r * D + j] = (r % 7u == 3u) ? v * 80.0f : (r % 7u == 4u && j % 3u == 1u) ? -INFINITY : v + shift[r % 5u];
        }
    }
    if (rows >= 9u) {
        x[6u * D] = NAN;
        x[7u * D + D / 2u] = INFINITY;
        for (size_t j = 0; j < D; ++j) x[8u * D + j] = -INFINITY;
    }
    for (size_t r = 0; r < rows; ++r) {
        double m = -INFINITY;
        bool nan_row = false;
        for (size_t j = 0; j < D; ++j) {
            if (std::isnan(x[r * D + j])) nan_row = true;
            else m = std::max(m, (double)x[r * D + j]);
        }
        double sum = 0.0;
        for (size_t j = 0; j < D; ++j) sum += std::exp((double)x[r * D + j] - m);
        for (size_t j = 0; j < D; ++j) {
            ref[r * D + j] = (nan_row || !std::isfinite(m)) ? NAN : std::exp((double)x[r * D + j] - m) / sum;
        }
    }
    run_softmax(x.data(), y.data(), (uint32_t)rows, (uint32_t)D);
    std::snprintf(tag, sizeof(tag), "softmax rows=%zu D=%zu", rows, D);
    check(tag, y.data(), ref.data(), nullptr, rows * D, 1e-7, 2e-5);
}

struct SdpaCase {
    size_t B, H, Hkv, Sq, Sk, D;
    float scale;
    bool causal;
};

static size_t sdpa_k_limit(const SdpaCase &c, size_t qi) {
    if (!c.causal) return c.Sk;
    size_t lim = qi + c.Sk + 1u;
    return lim <= c.Sq ? 0u : std::min(lim - c.Sq, c.Sk);
}

/* Exact FP64 row softmax attention (bottom-right causal mask, GQA head h -> h / (H / Hkv)); the K/V
 * rows of kv head j start at j * cap (cap >= Sk, the [Hkv, Skcap, D] KV-cache layout). bnd gets the
 * FP32 rounding allowance gam(kl + 8) * sum_j p_j |V[j, d]| / l of the weighted V sum, which matters
 * when +/-FLT_MAX rows cancel to a result far below the magnitude of the terms. */
static void ref_sdpa(const SdpaCase &c, size_t cap, const std::vector<float> &Q, const std::vector<float> &K,
                     const std::vector<float> &V, std::vector<double> &O, std::vector<double> &bnd) {
    size_t D = c.D, gqa = c.H / c.Hkv;
    std::vector<double> sc(c.Sk + 1u);
    for (size_t bh = 0; bh < c.B * c.H; ++bh) {
        size_t bkv = (bh / c.H) * c.Hkv + (bh % c.H) / gqa;
        for (size_t qi = 0; qi < c.Sq; ++qi) {
            double *o = &O[(bh * c.Sq + qi) * D];
            double *ob = &bnd[(bh * c.Sq + qi) * D];
            size_t kl = sdpa_k_limit(c, qi);
            double m = -INFINITY, l = 0.0;
            bool bad = false;
            for (size_t j = 0; j < kl; ++j) {
                double dot = 0.0;
                for (size_t d = 0; d < D; ++d) dot += (double)Q[(bh * c.Sq + qi) * D + d] * K[(bkv * cap + j) * D + d];
                sc[j] = dot * (double)c.scale;
                if (std::isnan(sc[j])) bad = true;
                else m = std::max(m, sc[j]);
            }
            for (size_t d = 0; d < D; ++d) o[d] = (kl == 0) ? 0.0 : (bad || !std::isfinite(m)) ? NAN : 0.0;
            for (size_t d = 0; d < D; ++d) ob[d] = 0.0;
            if (kl == 0 || bad || !std::isfinite(m)) continue;
            for (size_t j = 0; j < kl; ++j) {
                double p = std::exp(sc[j] - m);
                l += p;
                for (size_t d = 0; d < D; ++d) {
                    o[d] += p * (double)V[(bkv * cap + j) * D + d];
                    ob[d] += p * std::fabs((double)V[(bkv * cap + j) * D + d]);
                }
            }
            for (size_t d = 0; d < D; ++d) {
                o[d] /= l;
                ob[d] = gam(kl + 8u) * ob[d] / l;
            }
        }
    }
}

/* vmode: 0 random V, 1 V = vmag everywhere, 2 V rows alternating +vmag / -vmag, 3 random V with key 0 = vmag.
 * pad > 0 lays K/V out as a [Hkv, Sk + pad, D] cache whose unused rows hold NaN (they must never be
 * read). Every case runs with the automatic split and with each forced split 1 / 2 / 4. */
static void test_sdpa(const SdpaCase &c, int vmode, float vmag, bool nan_q, const char *what, size_t pad = 0) {
    char tag[160];
    size_t cap = c.Sk + pad;
    size_t nq = c.B * c.H * c.Sq * c.D, nkv = c.B * c.Hkv * cap * c.D;
    std::vector<float> Q(nq), K(nkv), V(nkv);
    std::vector<double> ref(nq), bnd(nq);
    fill(Q, 1.0f);
    fill(K, 1.0f);
    fill(V, 1.0f);
    for (size_t i = 0; i < nkv; ++i) {
        size_t key = (i / c.D) % cap;
        if (key >= c.Sk) {
            K[i] = NAN;
            V[i] = NAN;
        } else if (vmode != 0 && (vmode != 3 || key == 0)) {
            V[i] = (vmode == 2 && key % 2u) ? -vmag : vmag;
        }
    }
    if (nan_q) Q[3] = NAN;
    ref_sdpa(c, cap, Q, K, V, ref, bnd);
    static const uint32_t splits[4] = {0u, 1u, 2u, 4u};
    for (uint32_t split : splits) {
        std::vector<float> O(nq, -7.0f);
        run_sdpa(Q.data(), K.data(), V.data(), O.data(), (uint32_t)c.B, (uint32_t)c.H, (uint32_t)c.Hkv,
                 (uint32_t)c.Sq, (uint32_t)c.Sk, (uint32_t)cap, (uint32_t)c.D, c.scale, c.causal, split);
        std::snprintf(tag, sizeof(tag), "sdpa %s %s split=%u%s", what, c.causal ? "causal" : "full", split,
                      split == 0u ? "(auto)" : "");
        check(tag, O.data(), ref.data(), bnd.data(), nq, 2e-5, 1e-4);
    }
}

static void test_swiglu(size_t n) {
    char tag[64];
    static const float special[] = {0.0f, -0.0f, 100.0f, -100.0f, 1e30f, -1e30f, INFINITY, -INFINITY,
                                    NAN, 88.7f, -88.7f, 3e38f, -3e38f, 1e-30f, -1e-30f, 15.5f, -15.5f};
    std::vector<float> g(n), u(n), y(n, NAN);
    std::vector<double> ref(n);
    fill(g, 20.0f);
    for (size_t i = 0; i < n; ++i) u[i] = 0.25f + 0.75f * (frand() + 1.0f) * ((i & 1u) ? -1.0f : 1.0f);
    for (size_t i = 0; i < sizeof(special) / sizeof(special[0]) && i < n; ++i) {
        g[i] = special[i];
        u[i] = (i & 1u) ? -0.5f : 0.75f;
    }
    for (size_t i = 0; i < n; ++i) {
        double x = g[i], s;
        if (std::isnan(x) || std::isinf(x)) s = std::isnan(x) ? x : (x < 0.0 ? 0.0 : x);
        else s = x >= 0.0 ? x / (1.0 + std::exp(-x)) : x * std::exp(x) / (1.0 + std::exp(x));
        ref[i] = s * (double)u[i];
    }
    run_swiglu(g.data(), u.data(), y.data(), (uint32_t)n);
    std::snprintf(tag, sizeof(tag), "swiglu n=%zu", n);
    check(tag, y.data(), ref.data(), nullptr, n, 1e-6, 1e-5);
}

/* Residual add, out of place and in place (out aliases a), with Inf, NaN and an FP32 overflow. */
static void test_add(size_t n) {
    char tag[64];
    std::vector<float> a(n), b(n), y(n, NAN);
    std::vector<double> ref(n);
    fill(a, 10.0f);
    fill(b, 10.0f);
    if (n > 3u) {
        a[0] = INFINITY;
        b[1] = NAN;
        a[2] = 3e38f;
        b[2] = 3e38f;
    }
    for (size_t i = 0; i < n; ++i) ref[i] = (double)(a[i] + b[i]);
    run_add(a.data(), b.data(), y.data(), (uint32_t)n);
    std::snprintf(tag, sizeof(tag), "add n=%zu", n);
    check(tag, y.data(), ref.data(), nullptr, n, 0.0, 0.0);
    run_add(a.data(), b.data(), a.data(), (uint32_t)n);
    std::snprintf(tag, sizeof(tag), "add in-place n=%zu", n);
    check(tag, a.data(), ref.data(), nullptr, n, 0.0, 0.0);
}

/* Token gather for u32 / i32 / i64 ids (kind 0 / 1 / 2): out-of-range ids (>= V, negative, or an i64 with
 * its high word set) give zero rows, the kernel's contract behind the host-side id check; table row V is a
 * poison guard row, so an off-by-one bound reads 777 instead of 0. */
static void test_embed(uint32_t kind, size_t T, size_t D, size_t V) {
    char tag[96];
    std::vector<float> table((V + 1u) * D, 777.0f), y(T * D, NAN); /* row V is a poison guard row */
    std::vector<int64_t> ids(T);
    std::vector<uint32_t> raw(T * 2u);
    std::vector<double> ref(T * D, 0.0);
    for (size_t i = 0; i < V * D; ++i) table[i] = frand();
    for (size_t t = 0; t < T; ++t) ids[t] = (int64_t)(rng_next() % V);
    ids[0] = (int64_t)V - 1;
    if (T > 3u) {
        ids[1] = (int64_t)V;
        ids[2] = kind == 0u ? (int64_t)UINT32_MAX : -1;
        ids[3] = kind == 2u ? (INT64_C(1) << 32) : (int64_t)V + 7;
    }
    for (size_t t = 0; t < T; ++t) {
        if (kind == 2u) std::memcpy(&raw[t * 2u], &ids[t], 8u);
        else raw[t] = (uint32_t)ids[t];
        bool ok = ids[t] >= 0 && ids[t] < (int64_t)V;
        for (size_t d = 0; ok && d < D; ++d) ref[t * D + d] = (double)table[(size_t)ids[t] * D + d];
    }
    run_embed(table.data(), raw.data(), y.data(), (uint32_t)T, (uint32_t)D, (uint32_t)V, kind);
    std::snprintf(tag, sizeof(tag), "embed kind=%u T=%zu D=%zu V=%zu", kind, T, D, V);
    check(tag, y.data(), ref.data(), nullptr, T * D, 0.0, 0.0);
}

/* Independent IEEE binary16 encoder (FP64 scaling + nearbyint, ties to even, overflow to Inf). */
static uint16_t ref_f16_bits(float x) {
    uint16_t sign = std::signbit(x) ? 0x8000u : 0u;
    double a = std::fabs((double)x);
    if (std::isnan(x)) return (uint16_t)(sign | 0x7e00u);
    if (a >= 65520.0) return (uint16_t)(sign | 0x7c00u);
    if (a < 6.103515625e-05) return (uint16_t)(sign | (uint16_t)std::nearbyint(a * 16777216.0));
    int e = 0;
    double m = std::frexp(a, &e); /* a = m * 2^e, m in [0.5, 1) */
    double q = std::nearbyint((m * 2.0 - 1.0) * 1024.0);
    if (q >= 1024.0) {
        q = 0.0;
        e++;
    }
    return (uint16_t)(sign | (uint16_t)((e + 14) << 10) | (uint16_t)q);
}

/* f32 -> f16 bit-exact against the independent encoder (ties, overflow, half subnormals), then every one of
 * the 65,536 binary16 patterns through f16 -> f32 against ldexp. */
static void test_cast() {
    static const float special[] = {1.0f, -2.0f, 65504.0f, 65519.996f, 65520.0f, -65520.0f, 1.0009765625f,
                                    1.00048828125f, 1.00146484375f, 6.103515625e-5f, 6.0975552e-5f,
                                    2.98023224e-8f, 8.94069672e-8f, 5.96046448e-8f, -0.0f, INFINITY,
                                    -INFINITY, NAN, 1e-30f, 1e9f, 3.14159265f};
    std::vector<float> x(4099), y(65536, NAN);
    fill(x, 70000.0f);
    for (size_t i = 0; i < 600u; ++i) x[100u + i] *= 1e-9f; /* the binary16 subnormal range */
    std::copy(std::begin(special), std::end(special), x.begin());
    std::vector<half> h(x.size()), all(65536);
    run_cast_f32_to_f16(x.data(), h.data(), (uint32_t)x.size());
    size_t bad = 0, first = 0;
    for (size_t i = 0; i < x.size(); ++i) {
        uint16_t want = ref_f16_bits(x[i]);
        bool ok = std::isnan(x[i]) ? ((h[i].bits & 0x7c00u) == 0x7c00u && (h[i].bits & 0x3ffu) != 0u) : h[i].bits == want;
        if (!ok && bad++ == 0) first = i;
    }
    g_checks++;
    if (bad != 0) {
        std::fprintf(stderr, "[FAIL] cast_f32_to_f16 [%s]: %zu/%zu bit mismatches (first x=%.9g got=0x%04x want=0x%04x)\n",
                     mode_name(), bad, x.size(), (double)x[first], h[first].bits, ref_f16_bits(x[first]));
        g_failures++;
    }
    std::vector<double> ref(65536);
    for (uint32_t b = 0; b < 65536u; ++b) {
        all[b].bits = (uint16_t)b;
        uint32_t e = (b >> 10) & 0x1fu, m = b & 0x3ffu;
        double v = e == 0u ? std::ldexp((double)m, -24) : e == 31u ? (m ? NAN : INFINITY) : std::ldexp(1024.0 + m, (int)e - 25);
        ref[b] = (b & 0x8000u) ? -v : v;
    }
    run_cast_f16_to_f32(all.data(), y.data(), 65536u);
    check("cast_f16_to_f32 all 65536 patterns", y.data(), ref.data(), nullptr, 65536u, 0.0, 0.0);
}

/* [S, H, D] -> [H, S, D] permute written as a KV-cache append into [H, Smax, D] at row p0 (other rows keep
 * their -7 fill), then a single-row copy at a non-zero source offset. */
static void test_copy3d() {
    const uint32_t S = 5, H = 3, D = 37, Smax = 9, p0 = 2;
    std::vector<float> src(S * H * D), dst(H * Smax * D, -7.0f);
    std::vector<double> ref(dst.size(), -7.0);
    fill(src, 1.0f);
    for (uint32_t h = 0; h < H; ++h) {
        for (uint32_t s = 0; s < S; ++s) {
            for (uint32_t d = 0; d < D; ++d) ref[(h * Smax + p0 + s) * D + d] = (double)src[(s * H + h) * D + d];
        }
    }
    mslk::CopyParams p = {H, S, D, 0u, 0u, D, (uint64_t)H * D, (uint64_t)p0 * D, (uint64_t)Smax * D, D};
    run_copy(src.data(), dst.data(), p);
    check("copy_strided permute + KV append", dst.data(), ref.data(), nullptr, dst.size(), 0.0, 0.0);
    std::vector<float> row(D, NAN);
    std::vector<double> rref(src.begin() + 2 * D, src.begin() + 3 * D);
    mslk::CopyParams q = {1u, 1u, D, 0u, 2u * (uint64_t)D, 0u, 0u, 0u, 0u, 0u};
    run_copy(src.data(), row.data(), q);
    check("copy_strided single row at an offset", row.data(), rref.data(), nullptr, D, 0.0, 0.0);
}

/* -------------------------------------------------------------------------
 * 6. Entrypoint
 * ------------------------------------------------------------------------- */

static void run_matmul_suite() {
    static const size_t g32[][3] = {{17, 33, 65}, {1, 1, 1}, {33, 16, 17}};
    for (const auto &s : g32) {
        for (int t = 0; t < 4; ++t) test_gemm(s[0], s[1], s[2], (t & 1) != 0, (t & 2) != 0, false);
    }
    for (int t = 0; t < 4; ++t) test_gemm(19, 29, 47, (t & 1) != 0, (t & 2) != 0, true);
    test_gemm(17, 33, 65, false, true, false, true);
    static const size_t gv[][2] = {{37, 131}, {130, 33}, {1, 1}};
    for (const auto &s : gv) {
        for (int t = 0; t < 2; ++t) {
            test_gemv(s[0], s[1], t != 0, false);
            test_gemv(s[0], s[1], t != 0, true);
        }
    }
    test_quant(33, 160, 0);
    test_quant(5, 33, 0);
    test_quant(33, 160, 32);
    test_quant(17, 192, 64);
    test_quant(3, 64, 2);
    /* Cooperative 2-rows-per-simdgroup edges: K % 4 != 0 scalar rows, 16-element chunks + tails,
     * odd N (duplicate second row), and Q4 chunk / per-word scales / word tails / per-byte groups.
     * Preserve the input sequence of the pre-existing numerical suites. */
    uint64_t saved_quant_rng = g_rng;
    static const size_t q8[][2] = {{1, 1}, {1, 4}, {2, 4}, {7, 20}, {9, 4096}, {3, 515}, {8, 48}, {17, 1028}};
    for (const auto &q : q8) test_quant(q[0], q[1], 0);
    static const size_t q4[][3] = {{9, 4096, 32}, {5, 40, 8},  {7, 104, 8}, {3, 48, 16}, {11, 96, 24},
                                   {4, 6, 6},     {6, 36, 6},  {1, 2, 2},   {2, 64, 64}, {3, 1056, 32}};
    for (const auto &q : q4) test_quant(q[0], q[1], q[2]);
    g_rng = saved_quant_rng;
    /* All four SIMD quadrants, a second output tile and a partial K tile.
     * Preserve the input sequence of the pre-existing numerical suites. */
    uint64_t saved_rng = g_rng;
    for (int t = 0; t < 4; ++t) {
        test_gemm(33, 65, 19, (t & 1) != 0, (t & 2) != 0, false, false, true);
        test_gemm(33, 65, 19, (t & 1) != 0, (t & 2) != 0, true, false, true);
    }
    test_gemm(17, 33, 19, false, true, false, true, true);
    g_rng = saved_rng;
}

static void run_norm_suite() {
    test_rmsnorm(7, 255, true, 1.0f, 1e-5f, true, "NaN/Inf rows");
    test_rmsnorm(3, 513, false, 1.0f, 1e-5f, false, "unweighted");
    test_rmsnorm(3, 1, true, 1.0f, 1e-5f, false, "D=1");
    test_rmsnorm(4, 300, true, 3e20f, 1e-5f, false, "|x|~3e20 (sum of squares overflows)");
    test_rmsnorm(4, 300, true, 3e38f, 1e-5f, false, "|x|~3e38 (1/max|x| subnormal)");
    test_rmsnorm(2, 8, false, FLT_MAX, 1e-5f, false, "|x|=FLT_MAX");
    test_rmsnorm(3, 300, true, 1e-12f, 1e-5f, false, "|x|~1e-12 (eps dominates)");
    test_rmsnorm(3, 300, true, 1e-25f, 0.0f, false, "eps=0 |x|~1e-25 (sum of squares underflows)");
    test_rmsnorm(3, 5, false, 3e-37f, 0.0f, false, "eps=0 |x|~3e-37");
    test_rmsnorm(2, 64, true, 1e-14f, 1e-30f, false, "eps=1e-30 |x|~1e-14");
    uint64_t saved_rng = g_rng; /* keep the inputs of the checks below unchanged */
    test_rmsnorm(3, 16, true, 0.0f, 0.0f, false, "all-zero rows eps=0 (0 * rsqrt(0) = NaN)");
    g_rng = saved_rng;
    test_rope(15, 5, 34);
    test_rope(3, 1, 2);
    test_softmax(9, 255);
    test_softmax(9, 513);
    test_softmax(2, 1);
    test_swiglu(1027);
    test_swiglu(1);
}

/* simdgroup_matrix GEMMs on the shapes m13_metal_full_driver.m runs on a live GPU (all transposes, odd edges
 * on every tile side, K not a multiple of BK = 16), plus Inf/NaN propagation through the 8x8 tiles. */
static void run_sg_gemm_suite() {
    static const size_t sg[][3] = {{16, 16, 16}, {65, 63, 17}, {128, 96, 200}, {257, 129, 70},
                                   {16, 300, 33}, {300, 16, 129}};
    uint64_t saved_rng = g_rng;
    for (size_t s = 0; s < sizeof(sg) / sizeof(sg[0]); ++s) {
        if (!gemm_uses_sg(sg[s][0], sg[s][1], sg[s][2])) continue;
        for (int t = 0; t < 4; ++t) {
            test_gemm(sg[s][0], sg[s][1], sg[s][2], (t & 1) != 0, (t & 2) != 0, false, false, true);
            if (s < 4) test_gemm(sg[s][0], sg[s][1], sg[s][2], (t & 1) != 0, (t & 2) != 0, true, false, true);
        }
    }
    test_gemm(65, 63, 17, false, true, false, true, true);
    test_gemm(65, 63, 17, true, false, true, true, true);
    g_rng = saved_rng;
}

/* Transformer decode kernels: residual add, token embedding, casts, strided copy and RoPE at a position
 * offset (the strided-KV SDPA cases live in run_sdpa_suite). */
static void run_decode_suite() {
    uint64_t saved_rng = g_rng;
    test_add(1027);
    test_add(1);
    test_embed(0, 37, 65, 101);
    test_embed(1, 5, 1, 3);
    test_embed(2, 17, 300, 1000);
    test_cast();
    test_copy3d();
    test_rope(6, 2, 10, 4);
    test_rope(16, 16, 16, 7);
    g_rng = saved_rng;
}

static void run_sdpa_suite() {
    for (int causal = 0; causal < 2; ++causal) {
        bool cz = causal != 0;
        test_sdpa({2, 4, 2, 13, 19, 64, 0.125f, cz}, 0, 0.0f, false, "GQA H=4 Hkv=2 Sq=13 Sk=19 D=64");
        test_sdpa({1, 4, 4, 19, 13, 33, 0.17f, cz}, 0, 0.0f, false, "MHA Sq=19>Sk=13 D=33");
        test_sdpa({1, 6, 1, 5, 7, 300, 0.05f, cz}, 0, 0.0f, false, "MQA H=6 Hkv=1 D=300");
        test_sdpa({1, 2, 1, 4, 9, 16, 0.25f, cz}, 0, 0.0f, true, "NaN query");
        test_sdpa({1, 2, 1, 4, 9, 16, 0.25f, cz}, 1, 3e38f, false, "V=3e38");
        test_sdpa({1, 2, 1, 6, 33, 40, 2.0f, cz}, 1, FLT_MAX, false, "V=FLT_MAX");
        test_sdpa({1, 2, 1, 6, 33, 40, 2.0f, cz}, 2, FLT_MAX, false, "V=+/-FLT_MAX rows");
        test_sdpa({1, 2, 1, 6, 33, 40, 0.5f, cz}, 3, INFINITY, false, "V key 0 = +Inf");
        test_sdpa({1, 4, 2, 3, 6, 8, 0.3f, cz}, 0, 0.0f, false, "strided KV cache Skcap=11 Sk=6", 5);
        test_sdpa({1, 8, 2, 1, 133, 128, 0.0883883f, cz}, 0, 0.0f, false, "decode Sq=1 Sk=133 D=128 (5 tiles)", 3);
        test_sdpa({2, 8, 2, 40, 70, 32, 0.17f, cz}, 0, 0.0f, false, "prefill Sq=40 Sk=70 D=32 (auto split=1)");
        test_sdpa({1, 3, 3, 9, 65, 7, 0.4f, cz}, 0, 0.0f, false, "MHA D=7 (scalar dot) Sk=65");
        test_sdpa({1, 1, 1, 1, 1, 1, 1.0f, cz}, 0, 0.0f, false, "H=1 Sq=Sk=D=1");
    }
}

int main() {
    bool ftz_ok = emu::set_fp_mode(emu::FP_FTZ);
    emu::set_fp_mode(emu::FP_IEEE);
    emu::Pool pool(256);
    emu::g_pool = &pool;
    for (int m = 0; m < 2; ++m) {
        g_mode = (m == 0) ? emu::FP_IEEE : emu::FP_FTZ;
        if (g_mode == emu::FP_FTZ && !ftz_ok) {
            std::printf("[SKIP] flush-to-zero pass: no FTZ/DAZ control on this architecture\n");
            continue;
        }
        long mark = g_failures;
        run_matmul_suite();
        std::printf("%s gemm f32/f16 (scalar and simdgroup), gemv f32/f16, q8_0, q4_g32 [%s]\n",
                    g_failures == mark ? "[PASS]" : "[FAIL]", mode_name());
        mark = g_failures;
        run_norm_suite();
        std::printf("%s rmsnorm (incl. |x| up to FLT_MAX), rope, softmax, swiglu [%s]\n",
                    g_failures == mark ? "[PASS]" : "[FAIL]", mode_name());
        mark = g_failures;
        run_sdpa_suite();
        std::printf("%s causal_sdpa (GQA/MHA/MQA, NaN, V up to +/-FLT_MAX) [%s]\n",
                    g_failures == mark ? "[PASS]" : "[FAIL]", mode_name());
        mark = g_failures;
        run_sg_gemm_suite();
        std::printf("%s simdgroup_matrix gemm f32/f16 (64x64 tiles, NN/NT/TN/TT, odd edges, Inf/NaN) [%s]\n",
                    g_failures == mark ? "[PASS]" : "[FAIL]", mode_name());
        mark = g_failures;
        run_decode_suite();
        std::printf("%s add, embed u32/i32/i64, casts (bit-exact, all f16 patterns), strided copy, rope pos_off [%s]\n",
                    g_failures == mark ? "[PASS]" : "[FAIL]", mode_name());
    }
    long nonuniform = emu::g_nonuniform.load();
    if (nonuniform != 0) {
        std::fprintf(stderr, "[FAIL] %ld barrier/simd_sum calls reached by only part of a group\n", nonuniform);
        g_failures++;
    }
    std::printf("[SUMMARY] checks=%ld failures=%ld nonuniform=%ld\n", g_checks, g_failures, nonuniform);
    if (g_failures != 0) return 1;
    std::printf("M13_MSL_CPU_EMU_PASSED\n");
    return 0;
}

#endif /* M13_EMU_DUMP */
