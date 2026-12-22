/* Thin C++17 MSL language shim + threadgroup barrier/pool + 18 kernel trampolines for ext/ml/rt_metal_ops.h.
 * All test suites, FP64 reference oracles, and IEEE/FTZ sweeps live in Pure Alien:
 *   tests/ml/fixtures/m13_msl_cpu_emu_driver.aln */
#ifdef M13_EMU_DUMP
#include <cstdio>
#include <regex>
#include <string>
#include "ext/ml/rt_metal_ops.h"
int main(int argc, char **argv) {
    if (argc != 2) return 2;
    const std::regex arr(R"((^|\n)([ \t]*)threadgroup([ \t]+[a-zA-Z_]\w*[ \t]+[a-zA-Z_]\w*[ \t]*\[))");
    const std::regex ptr(R"(\bthreadgroup[ \t]+([a-zA-Z_]\w*[ \t]*\*))");
    const std::string msl = std::regex_replace(std::regex_replace(std::string(rt_metal_msl_source()), arr, "$1$2static$3"), ptr, "$1");
    FILE *f = std::fopen(argv[1], "wb");
    if (!f) return 1;
    int rc = std::fputs(msl.c_str(), f) < 0 ? 1 : 0;
    return std::fclose(f) != 0 ? 1 : rc;
}
#else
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

namespace emu {
enum FpMode { FP_IEEE = 0, FP_FTZ = 1 };
static std::atomic<long> g_nonuniform{0};
static bool set_fp_mode(FpMode mode) {
#if defined(__x86_64__) || defined(__i386__)
    unsigned csr = 0; __asm__ volatile("stmxcsr %0" : "=m"(csr));
    csr = (mode == FP_FTZ) ? (csr | 0x8040u) : (csr & ~0x8040u);
    __asm__ volatile("ldmxcsr %0" : : "m"(csr)); return true;
#elif defined(__aarch64__)
    uint64_t fpcr = 0; __asm__ volatile("mrs %0, fpcr" : "=r"(fpcr));
    fpcr = (mode == FP_FTZ) ? (fpcr | (UINT64_C(1) << 24)) : (fpcr & ~(UINT64_C(1) << 24));
    __asm__ volatile("msr fpcr, %0" : : "r"(fpcr)); return true;
#else
    return mode == FP_IEEE;
#endif
}
class Barrier {
  public:
    explicit Barrier(unsigned n) : full_(n), expected_(n) {}
    void wait() {
        std::unique_lock<std::mutex> lk(mu_);
        if (expected_ != full_) g_nonuniform++;
        unsigned long gen = gen_;
        if (++arrived_ >= expected_) { release(); return; }
        if (!cv_.wait_for(lk, std::chrono::seconds(120), [&] { return gen_ != gen; })) {
            std::fprintf(stderr, "[FAIL] emulator: barrier deadlock (%u of %u arrived)\n", arrived_, expected_);
            std::fflush(stderr); std::_Exit(3);
        }
    }
    void drop() {
        std::lock_guard<std::mutex> lk(mu_);
        if (expected_ > 0) expected_--;
        if (arrived_ > 0 && arrived_ >= expected_) { g_nonuniform++; release(); }
    }
  private:
    void release() { arrived_ = 0; gen_++; cv_.notify_all(); }
    std::mutex mu_; std::condition_variable cv_;
    unsigned full_, expected_, arrived_ = 0; unsigned long gen_ = 0;
};
struct Group {
    explicit Group(unsigned n) : n_threads(n), tg(n), lane_vals(n, 0.0f) {
        for (unsigned b = 0; b < n; b += 32u) sg.emplace_back(new Barrier(std::min(32u, n - b)));
    }
    unsigned n_threads; Barrier tg; std::vector<std::unique_ptr<Barrier>> sg; std::vector<float> lane_vals;
};
static thread_local Group *t_group = nullptr;
static thread_local unsigned t_tid = 0;
template <class Op> static float simd_collective(float x, Op op) {
    Group *g = t_group; unsigned base = (t_tid / 32u) * 32u, lanes = std::min(32u, g->n_threads - base);
    g->lane_vals[t_tid] = x; g->sg[t_tid / 32u]->wait();
    float r = op(&g->lane_vals[base], lanes); g->sg[t_tid / 32u]->wait(); return r;
}
static float simd_sum(float x) { return simd_collective(x, [](const float *v, unsigned n) { float s = 0.0f; for (unsigned l = 0; l < n; ++l) s += v[l]; return s; }); }
static float simd_max(float x) { return simd_collective(x, [](const float *v, unsigned n) { float m = v[0]; for (unsigned l = 1; l < n; ++l) m = std::fmax(m, v[l]); return m; }); }
static float simd_broadcast(float x, unsigned src) {
    return simd_collective(x, [src](const float *v, unsigned n) {
        if (src >= n) { std::fprintf(stderr, "[FAIL] emulator: simd_broadcast lane %u of %u\n", src, n); std::fflush(stderr); std::_Exit(3); }
        return v[src];
    });
}
static void tg_barrier() { t_group->tg.wait(); }
static void sg_barrier() { t_group->sg[t_tid / 32u]->wait(); }
using Job = std::function<void(unsigned)>;
class Pool {
  public:
    explicit Pool(unsigned n) { for (unsigned i = 0; i < n; ++i) workers_.emplace_back([this, i] { loop(i); }); }
    ~Pool() { { std::lock_guard<std::mutex> lk(mu_); stop_ = true; gen_++; } cv_.notify_all(); for (std::thread &t : workers_) t.join(); }
    void run(unsigned n, FpMode mode, const Job &job) {
        std::unique_lock<std::mutex> lk(mu_);
        job_ = &job; mode_ = mode; active_ = n; pending_ = n; gen_++;
        cv_.notify_all(); done_.wait(lk, [&] { return pending_ == 0; }); job_ = nullptr;
    }
  private:
    void loop(unsigned tid) {
        unsigned long seen = 0;
        for (;;) {
            const Job *job = nullptr; FpMode mode = FP_IEEE;
            { std::unique_lock<std::mutex> lk(mu_); cv_.wait(lk, [&] { return gen_ != seen; }); seen = gen_;
              if (stop_) { return; } else if (tid >= active_) { continue; } else { job = job_; mode = mode_; } }
            set_fp_mode(mode); (*job)(tid);
            std::lock_guard<std::mutex> lk(mu_); if (--pending_ == 0) done_.notify_one();
        }
    }
    std::mutex mu_; std::condition_variable cv_, done_; std::vector<std::thread> workers_;
    const Job *job_ = nullptr; FpMode mode_ = FP_IEEE; unsigned active_ = 0, pending_ = 0; unsigned long gen_ = 0; bool stop_ = false;
};
static Pool *g_pool = nullptr;
using Body = std::function<void(unsigned, unsigned, unsigned, unsigned)>;
using Body3 = std::function<void(unsigned, unsigned, unsigned, unsigned, unsigned)>;
static void dispatch3(unsigned ngx, unsigned ngy, unsigned ngz, unsigned tx, unsigned ty, FpMode mode, const Body3 &body) {
    unsigned n = tx * ty;
    for (unsigned gz = 0; gz < ngz; ++gz) for (unsigned gy = 0; gy < ngy; ++gy) for (unsigned gx = 0; gx < ngx; ++gx) {
        Group g(n);
        g_pool->run(n, mode, [&](unsigned tid) {
            t_group = &g; t_tid = tid; body(gx, gy, gz, tid % tx, tid / tx);
            g.sg[tid / 32u]->drop(); g.tg.drop();
        });
    }
}
static void dispatch(unsigned ngx, unsigned ngy, unsigned tx, unsigned ty, FpMode mode, const Body &body) {
    dispatch3(ngx, ngy, 1, tx, ty, mode, [&](unsigned gx, unsigned gy, unsigned, unsigned lx, unsigned ly) { body(gx, gy, lx, ly); });
}
}  // namespace emu

namespace metal {}
namespace mslk {
typedef uint32_t uint; typedef uint64_t ulong; typedef uint8_t uchar; typedef uint16_t ushort;
struct uint2 { uint x, y; };
struct uint3 { uint x, y, z; };
struct alignas(4) char4 { signed char x, y, z, w; };
struct alignas(16) float4 {
    float x, y, z, w; float4() = default;
    explicit float4(const char4 &v) : x((float)v.x), y((float)v.y), z((float)v.z), w((float)v.w) {}
};
template <class To, class From> inline To as_type(From value) {
    static_assert(sizeof(To) == sizeof(From), "as_type requires equal sizes");
    To bits; std::memcpy(&bits, &value, sizeof(bits)); return bits;
}
static inline uint16_t f32_to_f16_bits(float f) {
    uint32_t x; std::memcpy(&x, &f, 4); uint32_t sign = (x >> 16) & 0x8000u, ax = x & 0x7fffffffu;
    if (ax > 0x7f800000u) return (uint16_t)(sign | 0x7e00u | ((ax >> 13) & 0x3ffu));
    if (ax >= 0x477ff000u) return (uint16_t)(sign | 0x7c00u);
    if (ax < 0x38800000u) {
        if (ax < 0x33000000u) return (uint16_t)sign;
        uint32_t m = (ax & 0x7fffffu) | 0x800000u, sh = 126u - (ax >> 23);
        uint32_t q = m >> sh, rem = m & ((1u << sh) - 1u), hv = 1u << (sh - 1u);
        if (rem > hv || (rem == hv && (q & 1u))) q++;
        return (uint16_t)(sign | q);
    }
    uint32_t h = (ax - 0x38000000u) >> 13, rem = ax & 0x1fffu;
    if (rem > 0x1000u || (rem == 0x1000u && (h & 1u))) h++;
    return (uint16_t)(sign | h);
}
static inline float f16_bits_to_f32(uint16_t h) {
    uint32_t sign = ((uint32_t)h & 0x8000u) << 16, e = ((uint32_t)h >> 10) & 0x1fu, m = (uint32_t)h & 0x3ffu;
    if (e == 0u) { float v = (float)m * 5.9604644775390625e-8f; return sign ? -v : v; }
    uint32_t bits = (e == 31u) ? (sign | 0x7f800000u | (m << 13)) : (sign | ((e + 112u) << 23) | (m << 13));
    float out; std::memcpy(&out, &bits, 4); return out;
}
struct half { uint16_t bits = 0; half() = default; explicit half(float f) : bits(f32_to_f16_bits(f)) {} operator float() const { return f16_bits_to_f32(bits); } };
struct mem_flags { static constexpr int mem_none = 0, mem_device = 1, mem_threadgroup = 2; };
inline float fma(float a, float b, float c) { return std::fma(a, b, c); }
inline float exp(float x) { return std::exp(x); }
inline float rsqrt(float x) { float s = std::sqrt(x); return s == 0.0f ? std::copysign(INFINITY, s) : 1.0f / s; }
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
inline unsigned simdgroup_matrix_slot() { return (emu::t_tid + 1u) % 32u; }
template <class T, unsigned R, unsigned C> struct simdgroup_matrix { T cells[R][C]; };
using simdgroup_float8x8 = simdgroup_matrix<float, 8, 8>;
using simdgroup_half8x8 = simdgroup_matrix<half, 8, 8>;
template <class T, unsigned R, unsigned C> inline simdgroup_matrix<T, R, C> make_filled_simdgroup_matrix(T v) {
    simdgroup_matrix<T, R, C> t; for (auto &row : t.cells) std::fill_n(row, C, v); return t;
}
template <class T> inline void simdgroup_load(simdgroup_matrix<T, 8, 8> &t, const T *s, ulong st) {
    for (unsigned r = 0; r < 8; ++r) std::copy_n(s + r * st, 8, t.cells[r]);
}
template <class T> inline void simdgroup_store(const simdgroup_matrix<T, 8, 8> &t, T *d, ulong st) {
    for (unsigned e = simdgroup_matrix_slot(); e < 64u; e += 32u) d[(e / 8u) * st + e % 8u] = t.cells[e / 8u][e % 8u];
}
template <class T> inline void simdgroup_multiply_accumulate(simdgroup_float8x8 &o, const simdgroup_matrix<T, 8, 8> &a,
                                                             const simdgroup_matrix<T, 8, 8> &b, const simdgroup_float8x8 &acc) {
    for (unsigned e = simdgroup_matrix_slot(); e < 64u; e += 32u) {
        unsigned r = e / 8u, c = e % 8u; float sum = acc.cells[r][c];
        for (unsigned k = 0; k < 8; ++k) sum = std::fma(float(a.cells[r][k]), float(b.cells[k][c]), sum);
        o.cells[r][c] = sum;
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

static emu::FpMode g_mode = emu::FP_IEEE;
extern "C" {
int32_t msl_emu_init(void) { bool f = emu::set_fp_mode(emu::FP_FTZ); emu::set_fp_mode(emu::FP_IEEE); emu::g_pool = new emu::Pool(256); return f ? 1 : 0; }
void msl_emu_shutdown(void) { delete emu::g_pool; emu::g_pool = nullptr; }
void msl_emu_set_mode(int32_t m) { g_mode = m ? emu::FP_FTZ : emu::FP_IEEE; }
int64_t msl_emu_nonuniform(void) { return (int64_t)emu::g_nonuniform.load(); }
uint32_t msl_f32_to_f16_bits(float f) { return mslk::f32_to_f16_bits(f); }
float msl_f16_bits_to_f32(uint32_t h) { return mslk::f16_bits_to_f32((uint16_t)h); }
void msl_run_gemm(int32_t f16, const void *A, const void *B, void *C, uint32_t M, uint32_t N, uint32_t K, int32_t ta, int32_t tb, int32_t sg) {
    mslk::GemmParams p = {M, N, K, ta ? 1u : 0u, tb ? 1u : 0u}; unsigned tile = sg ? 64u : 16u;
    emu::dispatch((N - 1u) / tile + 1u, (M - 1u) / tile + 1u, sg ? 128 : 16, sg ? 1 : 16, g_mode, [&](unsigned gx, unsigned gy, unsigned lx, unsigned ly) {
        if (sg) { if (f16) mslk::alien_gemm_f16_sg((const mslk::half *)A, (const mslk::half *)B, (mslk::half *)C, p, mslk::uint2{gx, gy}, lx, lx / 32u, lx % 32u);
                  else mslk::alien_gemm_f32_sg((const float *)A, (const float *)B, (float *)C, p, mslk::uint2{gx, gy}, lx, lx / 32u, lx % 32u); }
        else if (f16) mslk::alien_gemm_f16((const mslk::half *)A, (const mslk::half *)B, (mslk::half *)C, p, mslk::uint2{lx, ly}, mslk::uint2{gx, gy});
        else mslk::alien_gemm_f32((const float *)A, (const float *)B, (float *)C, p, mslk::uint2{lx, ly}, mslk::uint2{gx, gy});
    });
}
void msl_run_gemv(int32_t kind, const void *A, const void *W, const float *S, void *Y, uint32_t N, uint32_t K, int32_t tb, uint32_t gs) {
    mslk::GemvParams p = {N, K, (kind >= 2 || tb) ? 1u : 0u, kind == 3 ? gs : 0u};
    emu::dispatch((N - 1u) / (kind >= 2 ? 8u : 4u) + 1u, 1, 128, 1, g_mode, [&](unsigned gx, unsigned, unsigned lx, unsigned) {
        unsigned sid = lx / 32u, lane = lx % 32u;
        if (kind == 0) mslk::alien_gemv_f32((const float *)A, (const float *)W, (float *)Y, p, gx, sid, lane, 4u);
        else if (kind == 1) mslk::alien_gemv_f16((const mslk::half *)A, (const mslk::half *)W, (mslk::half *)Y, p, gx, sid, lane, 4u);
        else if (kind == 2) mslk::alien_q8_0_gemv((const float *)A, (const char *)W, S, (float *)Y, p, gx, sid, lane, 4u);
        else mslk::alien_q4_g32_gemv((const float *)A, (const uint8_t *)W, S, (float *)Y, p, gx, sid, lane, 4u);
    });
}
void msl_run_rmsnorm(const float *X, const float *W, float *Y, uint32_t rows, uint32_t D, float eps) {
    static const float dummy[4] = {0, 0, 0, 0}; mslk::RmsNormParams p = {rows, D, eps, W ? 1u : 0u};
    emu::dispatch(rows, 1, 256, 1, g_mode, [&](unsigned gx, unsigned, unsigned lx, unsigned) { mslk::alien_rmsnorm_f32(X, W ? W : dummy, Y, p, gx, lx, 256u); });
}
void msl_run_rope(const float *X, const float *Cs, const float *Sn, float *Y, uint32_t rows, uint32_t S, uint32_t D, int32_t bwd, uint32_t poff) {
    mslk::RopeParams p = {rows, S, D, bwd ? 1u : 0u, poff}; uint64_t total = (uint64_t)rows * (D / 2u);
    emu::dispatch((unsigned)((total - 1u) / 256u + 1u), 1, 256, 1, g_mode, [&](unsigned gx, unsigned, unsigned lx, unsigned) { mslk::alien_rope_f32(X, Cs, Sn, Y, p, gx * 256u + lx); });
}
void msl_run_softmax(const float *X, float *Y, uint32_t rows, uint32_t D) {
    mslk::SoftmaxParams p = {rows, D};
    emu::dispatch(rows, 1, 256, 1, g_mode, [&](unsigned gx, unsigned, unsigned lx, unsigned) { mslk::alien_softmax_f32(X, Y, p, gx, lx, 256u); });
}
void msl_run_sdpa(const float *Q, const float *K, const float *V, float *O, const uint32_t *u, float scale) {
    uint32_t B = u[0], H = u[1], Hkv = u[2], Sq = u[3], Sk = u[4], Skcap = u[5], D = u[6], causal = u[7], split = u[8];
    uint64_t nrows = (uint64_t)(H / Hkv) * Sq, bh_kv = (uint64_t)B * Hkv;
    if (split == 0u) split = rt_metal_sdpa_auto_split(nrows, bh_kv);
    mslk::SdpaParams p = {B, H, Hkv, Sq, Sk, D, scale, causal, Skcap, split};
    emu::dispatch((unsigned)((nrows - 1u) / (4u / split) + 1u), (unsigned)bh_kv, 128, 1, g_mode, [&](unsigned gx, unsigned gy, unsigned lx, unsigned) {
        mslk::alien_causal_sdpa_f32(Q, K, V, O, p, mslk::uint2{gx, gy}, lx / 32u, lx % 32u);
    });
}
void msl_run_1d(int32_t kind, const void *A, const void *B, void *O, uint32_t n, uint32_t T, uint32_t D, uint32_t V, uint32_t ik) {
    uint64_t total = (kind == 2) ? (uint64_t)T * D : (uint64_t)n;
    emu::dispatch((unsigned)((total - 1u) / 256u + 1u), 1, 256, 1, g_mode, [&](unsigned gx, unsigned, unsigned lx, unsigned) {
        uint32_t gid = gx * 256u + lx;
        if (kind == 0) mslk::alien_swiglu_f32((const float *)A, (const float *)B, (float *)O, mslk::ElemParams{n}, gid);
        else if (kind == 1) mslk::alien_add_f32((const float *)A, (const float *)B, (float *)O, mslk::ElemParams{n}, gid);
        else if (kind == 2) mslk::alien_embed_f32((const float *)A, (const uint32_t *)B, (float *)O, mslk::EmbedParams{T, D, V, ik}, gid);
        else if (kind == 3) mslk::alien_cast_f32_to_f16((const float *)A, (mslk::half *)O, mslk::ElemParams{n}, gid);
        else mslk::alien_cast_f16_to_f32((const mslk::half *)A, (float *)O, mslk::ElemParams{n}, gid);
    });
}
void msl_run_copy(const float *src, float *dst, const uint64_t *u) {
    mslk::CopyParams p = {(uint32_t)u[0], (uint32_t)u[1], (uint32_t)u[2], (uint32_t)u[3], u[4], u[5], u[6], u[7], u[8], u[9]};
    emu::dispatch3((p.n2 - 1u) / 32u + 1u, (p.n1 - 1u) / 4u + 1u, p.n0, 32, 4, g_mode, [&](unsigned gx, unsigned gy, unsigned gz, unsigned lx, unsigned ly) {
        mslk::alien_copy_strided_f32(src, dst, p, mslk::uint3{gx * 32u + lx, gy * 4u + ly, gz});
    });
}
}  // extern "C"
#endif
