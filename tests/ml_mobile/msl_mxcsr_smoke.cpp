/* Linux CI Secondary Hardware-MXCSR Smoke Test (docs/ALIEN-ML-MOBILE-METAL-FTZ-ADDENDUM.md, Section 6.3).
 * Dedicated -frounding-math -fno-lto translation unit (plus -mfma when supported) running the EXACT
 * verbatim MSL kernels (MSL_FILE) on worker threads pinned to hardware MXCSR = 0x9FC0 (FTZ+DAZ) and
 * MXCSR = 0x9F80 (FTZ only), exporting ONLY raw uint32_t bits back to the strict verifier (0x1F80). */

#include <atomic>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <thread>
#include <vector>

#if defined(__x86_64__) || defined(_M_X64)
#include <immintrin.h>
#define AMPK_HAS_X64_MXCSR 1
#endif

extern "C" {
#include "ampk_math.h"
#include "ampk_metal.h"
#include "ampk_metal_abi.h"
#include "ampk_rt_internal.h"
}

#if !defined(AMPK_HAS_X64_MXCSR)
int main() {
    std::printf("[SKIP] metal mxcsr smoke: x86-64 SSE MXCSR unavailable on this architecture\n");
    return 0;
}
#else

namespace mx_rt {

struct TgState {
    std::mutex mu;
    std::condition_variable cv;
    uint32_t total = 0, arrived = 0, exited = 0, gen = 0;
    bool diverged = false;
    uint32_t simd_arr[8] = {}, simd_gen[8] = {}, simd_exited[8] = {};
    float simd_vals[256] = {};
    float simd_res[8] = {};
    int simd_ivals[256] = {};
};

static thread_local TgState *tl_tg = nullptr;
static thread_local uint32_t tl_tid = 0;
static std::atomic<uint32_t> g_divergences{0};

static inline void set_hw_mxcsr(uint32_t val) {
    _mm_setcsr(val);
    asm volatile("" ::: "memory");
}

static void barrier_wait(TgState *st) {
    std::unique_lock<std::mutex> lk(st->mu);
    if (st->diverged) return;
    if (st->exited > 0u) { st->diverged = true; g_divergences++; st->cv.notify_all(); return; }
    uint32_t my_gen = st->gen;
    if (++st->arrived == st->total) { st->arrived = 0u; st->gen++; st->cv.notify_all(); }
    else {
        st->cv.wait(lk, [&] { return st->gen != my_gen || st->diverged || st->exited > 0u; });
        if (st->exited > 0u && !st->diverged && st->gen == my_gen) { st->diverged = true; g_divergences++; st->cv.notify_all(); }
    }
}

static void simd_barrier_wait(TgState *st, uint32_t sg) {
    if ((sg + 1u) * 32u > st->total) {
        std::fprintf(stderr, "[FAIL] mxcsr simd_barrier_wait on partial simdgroup sg=%u total=%u\n", sg, st->total);
        std::abort();
    }
    std::unique_lock<std::mutex> lk(st->mu);
    if (st->diverged) return;
    if (st->simd_exited[sg] > 0u) { st->diverged = true; g_divergences++; st->cv.notify_all(); return; }
    uint32_t my_gen = st->simd_gen[sg];
    if (++st->simd_arr[sg] == 32u) { st->simd_arr[sg] = 0u; st->simd_gen[sg]++; st->cv.notify_all(); }
    else {
        st->cv.wait(lk, [&] { return st->simd_gen[sg] != my_gen || st->diverged || st->simd_exited[sg] > 0u; });
        if (st->simd_exited[sg] > 0u && !st->diverged && st->simd_gen[sg] == my_gen) { st->diverged = true; g_divergences++; st->cv.notify_all(); }
    }
}

static void lane_exit(TgState *st, uint32_t sg) {
    std::unique_lock<std::mutex> lk(st->mu);
    st->exited++; st->simd_exited[sg]++;
    if (st->arrived > 0u || st->simd_arr[sg] > 0u) { st->diverged = true; g_divergences++; }
    st->cv.notify_all();
}

static float do_simd_shuffle_xor(float v, uint16_t mask) {
    TgState *st = tl_tg;
    uint32_t sg = tl_tid >> 5, lane = tl_tid & 31u;
    st->simd_vals[sg * 32u + lane] = v;
    simd_barrier_wait(st, sg);
    float r = st->simd_vals[sg * 32u + (lane ^ (mask & 31u))];
    simd_barrier_wait(st, sg);
    return r;
}

static int do_simd_shuffle_xor_i(int v, uint16_t mask) {
    TgState *st = tl_tg;
    uint32_t sg = tl_tid >> 5, lane = tl_tid & 31u;
    st->simd_ivals[sg * 32u + lane] = v;
    simd_barrier_wait(st, sg);
    int r = st->simd_ivals[sg * 32u + (lane ^ (mask & 31u))];
    simd_barrier_wait(st, sg);
    return r;
}

static float do_simd_sum(float v) {
    TgState *st = tl_tg;
    uint32_t sg = tl_tid >> 5, lane = tl_tid & 31u;
    st->simd_vals[sg * 32u + lane] = v;
    simd_barrier_wait(st, sg);
    if (lane == 0u) {
        float buf[32];
        for (int i = 0; i < 32; i++) buf[i] = st->simd_vals[sg * 32u + (uint32_t)i];
        for (int step = 16; step >= 1; step >>= 1) {
            for (int i = 0; i < step; i++) buf[i] = buf[i] + buf[i + step];
        }
        st->simd_res[sg] = buf[0];
    }
    simd_barrier_wait(st, sg);
    return st->simd_res[sg];
}

template <typename Fn>
__attribute__((noinline))
static void dispatch_1d(uint32_t mxcsr, uint32_t gx, uint32_t tx, Fn fn) {
    for (uint32_t g = 0u; g < gx; g++) {
        TgState st; st.total = tx;
        std::vector<std::thread> ths; ths.reserve(tx);
        for (uint32_t t = 0u; t < tx; t++) {
            ths.emplace_back([&, g, t]() {
                set_hw_mxcsr(mxcsr);
                tl_tg = &st; tl_tid = t;
                fn(g, t, tx);
                lane_exit(&st, t >> 5);
            });
        }
        for (auto &th : ths) th.join();
    }
}

template <typename Fn>
__attribute__((noinline))
static void dispatch_2d(uint32_t mxcsr, uint32_t gx, uint32_t gy, uint32_t tx, Fn fn) {
    for (uint32_t y = 0u; y < gy; y++) {
        for (uint32_t x = 0u; x < gx; x++) {
            TgState st; st.total = tx;
            std::vector<std::thread> ths; ths.reserve(tx);
            for (uint32_t t = 0u; t < tx; t++) {
                ths.emplace_back([&, x, y, t]() {
                    set_hw_mxcsr(mxcsr);
                    tl_tg = &st; tl_tid = t;
                    fn(x, y, t, t >> 5, t & 31u, tx);
                    lane_exit(&st, t >> 5);
                });
            }
            for (auto &th : ths) th.join();
        }
    }
}

} /* namespace mx_rt */

namespace msl_hw_ns {

using uchar = uint8_t;
using ushort = uint16_t;
using uint = uint32_t;
using ulong = uint64_t;
using atomic_uint = std::atomic<uint32_t>;
struct uint2 { uint x, y; };

template <typename To, typename From>
static inline To as_type(From v) {
    static_assert(sizeof(To) == sizeof(From), "as_type size mismatch");
    To out; std::memcpy(&out, &v, sizeof(To)); return out;
}
static inline float fma(float a, float b, float c) { return std::fmaf(a, b, c); }
enum class mem_flags { mem_none = 0, mem_device = 1, mem_threadgroup = 2 };
constexpr std::memory_order memory_order_relaxed = std::memory_order_relaxed;
static inline uint atomic_load_explicit(const atomic_uint *p, std::memory_order mo) { return p->load(mo); }
static inline void atomic_store_explicit(atomic_uint *p, uint v, std::memory_order mo) { p->store(v, mo); }
static inline bool atomic_compare_exchange_weak_explicit(atomic_uint *p, uint *exp, uint des,
                                                         std::memory_order s, std::memory_order f) {
    return p->compare_exchange_weak(*exp, des, s, f);
}
static inline void threadgroup_barrier(mem_flags) { mx_rt::barrier_wait(mx_rt::tl_tg); }
static inline void simdgroup_barrier(mem_flags) { mx_rt::simd_barrier_wait(mx_rt::tl_tg, mx_rt::tl_tid >> 5); }
static inline float simd_sum(float v) { return mx_rt::do_simd_sum(v); }
static inline float simd_shuffle_xor(float v, ushort mask) { return mx_rt::do_simd_shuffle_xor(v, mask); }
static inline int simd_shuffle_xor(int v, ushort mask) { return mx_rt::do_simd_shuffle_xor_i(v, mask); }
struct simdgroup_float8x8 { float v[64]; };
template <typename T, int R, int C>
static inline simdgroup_float8x8 make_filled_simdgroup_matrix(T val) {
    simdgroup_float8x8 m; for (int i = 0; i < R * C; i++) m.v[i] = val; return m;
}
static inline void simdgroup_load(simdgroup_float8x8 &m, const float *src, ulong stride) {
    for (int r = 0; r < 8; r++) for (int c = 0; c < 8; c++) m.v[r * 8 + c] = src[(size_t)r * stride + (size_t)c];
}
static inline void simdgroup_multiply_accumulate(simdgroup_float8x8 &d, const simdgroup_float8x8 &a,
                                                 const simdgroup_float8x8 &b, const simdgroup_float8x8 &c) {
    simdgroup_float8x8 out = c;
    for (int r = 0; r < 8; r++) {
        for (int col = 0; col < 8; col++) {
            float acc = out.v[r * 8 + col];
            for (int k = 0; k < 8; k++) acc = acc + (a.v[r * 8 + k] * b.v[k * 8 + col]);
            out.v[r * 8 + col] = acc;
        }
    }
    d = out;
}
static inline void simdgroup_store(const simdgroup_float8x8 &m, float *dst, ulong stride) {
    if ((mx_rt::tl_tid & 31u) == 0u) {
        for (int r = 0; r < 8; r++) for (int c = 0; c < 8; c++) dst[(size_t)r * stride + (size_t)c] = m.v[r * 8 + c];
    }
}

#define device
#define constant
#define thread
#define kernel
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-parameter"
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC diagnostic ignored "-Wmisleading-indentation"
#endif
#ifndef MSL_FILE
#error "define MSL_FILE"
#endif
#include MSL_FILE
#pragma GCC diagnostic pop
#undef device
#undef constant
#undef thread
#undef kernel

} /* namespace msl_hw_ns */

static int run_hw_div_sqrt_sweep(uint32_t mxcsr) {
    const uint32_t ndiv = 50000u, nsqrt = 131072u;
    std::vector<uint32_t> div_in(2u * ndiv), div_out(ndiv), sq_in(nsqrt), sq_out(nsqrt);
    uint32_t rng = 0xCAFEBABEu ^ mxcsr;
    auto nxt = [&]() -> uint32_t { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; };
    div_in[0] = 0x00000001u; div_in[1] = 0x3F2AAAABu;
    div_in[2] = 0x00000001u; div_in[3] = 0x3F800001u;
    for (uint32_t i = 2u; i < ndiv; i++) {
        uint32_t ua = nxt(), ub = nxt();
        if ((i & 3u) == 0u) { ua &= 0x80FFFFFFu; ub = 0x3F000000u | (ub & 0x01FFFFFFu); }
        div_in[2u * i] = ua; div_in[2u * i + 1u] = ub;
    }
    for (uint32_t i = 0u; i < nsqrt; i++) {
        sq_in[i] = (i < 32768u) ? i : (i < 65536u ? (0x007F8000u + (i - 32768u)) : nxt());
    }
    std::thread worker([&]() {
        mx_rt::set_hw_mxcsr(mxcsr);
        for (uint32_t i = 0u; i < ndiv; i++) {
            float r = msl_hw_ns::ampk_f32_div(ampk_bits_f32(div_in[2u * i]), ampk_bits_f32(div_in[2u * i + 1u]));
            div_out[i] = ampk_f32_bits(r);
        }
        for (uint32_t i = 0u; i < nsqrt; i++) {
            float r = msl_hw_ns::ampk_f32_sqrt(ampk_bits_f32(sq_in[i]));
            sq_out[i] = ampk_f32_bits(r);
        }
    });
    worker.join();
    if ((_mm_getcsr() & 0xFFC0u) != 0x1F80u) { std::fprintf(stderr, "[FAIL] host MXCSR mutated\n"); return 1; }
    for (uint32_t i = 0u; i < ndiv; i++) {
        volatile float va = ampk_bits_f32(div_in[2u * i]), vb = ampk_bits_f32(div_in[2u * i + 1u]);
        uint32_t rb = ampk_f32_bits(va / vb), gb = div_out[i];
        bool rn = (rb & 0x7FFFFFFFu) > 0x7F800000u, gn = (gb & 0x7FFFFFFFu) > 0x7F800000u;
        if (rn != gn || (!rn && rb != gb)) {
            std::fprintf(stderr, "[FAIL] hw mxcsr=0x%x div[%u] %08x/%08x got %08x want %08x\n",
                         mxcsr, i, div_in[2u * i], div_in[2u * i + 1u], gb, rb);
            return 1;
        }
    }
    for (uint32_t i = 0u; i < nsqrt; i++) {
        uint32_t want = ampk_f32_bits(ampk_sqrt_f32(ampk_bits_f32(sq_in[i])));
        if (sq_out[i] != want) {
            std::fprintf(stderr, "[FAIL] hw mxcsr=0x%x sqrt[%u] %08x got %08x want %08x\n", mxcsr, i, sq_in[i], sq_out[i], want);
            return 1;
        }
    }
    return 0;
}

static int run_hw_mode(uint32_t mxcsr, bool expect_daz) {
    /* 1. Hardware 5-tuple pin + pure float round-trip (copied via volatile runtime buffer so
     * an inlining compiler can never constant-fold operands before MXCSR takes effect). */
    uint32_t p5_src[24];
    ampk_metal_probe_ftz_p5(p5_src);
    volatile uint32_t p5_vol[24];
    for (uint32_t i = 0u; i < 24u; i++) p5_vol[i] = p5_src[i];
    uint32_t p5[24];
    for (uint32_t i = 0u; i < 24u; i++) p5[i] = p5_vol[i];
    asm volatile("" : "+m"(p5) :: "memory");
    uint8_t ctrl[64] = {};
    uint32_t ou[12] = {};
    std::memset(ou, 0x5A, sizeof(ou));
    ampk_mtl_probe_args pa = {AMPK_MTL_PROBE_FTZ_PARAMS, 24u, 0u, 0u, 0u, 0u, 0u, 0u};
    mx_rt::dispatch_1d(mxcsr, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
        msl_hw_ns::ampk_k_probe_math(ctrl, p5, ou, pa, g, t, p);
    });
    bool ok = ou[0] == 0x00800000u && ou[1] == 0x00800000u && ou[2] == 0x00800000u &&
              ou[3] == 0x80000000u && ou[4] == 0x80000000u &&
              ou[5] == 0x00000000u && ou[6] == 0x00800000u && /* after_rounding_ieee */
              ou[7] == (expect_daz ? 0x00000000u : 0x3F800000u) &&
              ou[8] == (expect_daz ? 0x00800000u : 0x00800001u) &&
              ou[10] == (expect_daz ? 0u : 1u) && ou[11] == (expect_daz ? 0u : 1u);
    if (expect_daz) ok = ok && (ou[9] == 0x80000000u);
    if (!ok) {
        std::fprintf(stderr, "[FAIL] hw mxcsr=0x%x mode 6 mismatch: %08x %08x %08x %08x %08x %08x %08x %08x %08x %u %u\n",
                     mxcsr, ou[0], ou[3], ou[4], ou[5], ou[6], ou[7], ou[8], ou[9], ou[10], ou[11], (unsigned)expect_daz);
        return 1;
    }

    /* 2. Pure float round-trip under hardware MXCSR. */
    static const uint32_t rt_bits[6] = {0x00000001u, 0x80000001u, 0x00400000u, 0x807FFFFFu, 0x80000000u, 0x00000000u};
    uint32_t rti[32] = {}, rto[32] = {};
    for (int i = 0; i < 6; i++) rti[i] = rt_bits[i];
    asm volatile("" : "+m"(rti) :: "memory");
    std::memset(rto, 0x5A, sizeof(rto));
    pa = {AMPK_MTL_PROBE_FLOAT_RT, 6u, 0u, 0u, 0u, 0u, 0u, 0u};
    mx_rt::dispatch_1d(mxcsr, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
        msl_hw_ns::ampk_k_probe_math(ctrl, rti, rto, pa, g, t, p);
    });
    for (int i = 0; i < 6; i++) {
        if (rto[i] != rt_bits[i]) { std::fprintf(stderr, "[FAIL] hw mxcsr=0x%x float_rt[%d]\n", mxcsr, i); return 1; }
    }

    /* 3. Production ELEM MUL(0x80000001, 0x7E800000), HEAD_RMSNORM 2^-127, ARGMAX & fused KV_WRITE F16. */
    std::vector<uint8_t> sb(32768u, 0u), wb(2048u, 0u);
    ampk_store_u32(sb.data() + 256u, 0x80000001u); ampk_store_u32(sb.data() + 512u, 0x7E800000u);
    ampk_mtl_op_args a = {};
    a.in0_off = 256u; a.in1_off = 512u; a.out_off = 1024u; a.in0_stride = 16u; a.in1_stride = 16u; a.out_stride = 16u;
    a.op = AMPK_OP_MUL; a.n_rows = 1u; a.dim0 = 1u;
    mx_rt::dispatch_1d(mxcsr, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_hw_ns::ampk_k_elem(sb.data(), wb.data(), wb.data(), a, g, t, p); });
    uint32_t want_mul = expect_daz ? 0x80000000u : 0xB4000000u;
    if (ampk_le32(sb.data() + 1024u) != want_mul) {
        std::fprintf(stderr, "[FAIL] hw mxcsr=0x%x elem mul got %08x want %08x\n", mxcsr, ampk_le32(sb.data() + 1024u), want_mul);
        return 1;
    }
    std::memset(sb.data(), 0, 4096u);
    ampk_store_u32(sb.data() + 256u, 0x00400000u);
    for (uint32_t i = 0; i < 32u; i++) ampk_store_u32(wb.data() + 4u * i, 0x3F800000u);
    a = {}; a.in0_off = 256u; a.out_off = 1024u; a.in0_stride = 128u; a.out_stride = 128u;
    a.op = AMPK_OP_HEAD_RMSNORM; a.n_rows = 1u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u;
    a.f0 = ampk_bits_f32(0x2B800000u);
    mx_rt::dispatch_1d(mxcsr, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_hw_ns::ampk_k_head_rmsnorm(sb.data(), wb.data(), wb.data(), a, g, t, p); });
    if (ampk_le32(sb.data() + 1024u) != 0x0A000000u) {
        std::fprintf(stderr, "[FAIL] hw mxcsr=0x%x head_rmsnorm got %08x\n", mxcsr, ampk_le32(sb.data() + 1024u));
        return 1;
    }
    /* Cross-lane ARGMAX subnormal ordering under hardware DAZ/FTZ ([1e-40f, 2*1e-40f]). */
    std::memset(sb.data(), 0, 64u);
    for (uint32_t i = 0; i < 64u; i++) ampk_store_u32(sb.data() + 256u + 4u * i, 0xBF800000u);
    ampk_store_u32(sb.data() + 256u, 0x000116C2u);
    ampk_store_u32(sb.data() + 256u + 4u * 33u, 0x00022D84u);
    a = {}; a.in0_off = 256u; a.dim0 = 64u;
    mx_rt::dispatch_1d(mxcsr, 1u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_hw_ns::ampk_k_argmax(sb.data(), wb.data(), wb.data(), a, g, t, p); });
    if (ampk_le32(sb.data() + 4u) != 33u || ampk_le32(sb.data() + 8u) != 0x00022D84u) {
        std::fprintf(stderr, "[FAIL] hw mxcsr=0x%x argmax subnormal failed\n", mxcsr); return 1;
    }
    /* Fused-ROPE F16 KV_WRITE with trace-normal K and negative-subnormal V[0] = 0x80000001 -> 0x8000. */
    std::memset(sb.data(), 0, 64u);
    float *kf = (float *)(void *)(sb.data() + 8192u);
    float *ct = (float *)(void *)(wb.data() + 1536u), *st = (float *)(void *)(wb.data() + 1792u);
    for (uint32_t i = 0u; i < 16u; i++) { ct[i] = 0.8f; st[i] = 0.6f; }
    for (uint32_t i = 0u; i < 32u; i++) {
        kf[i] = (i & 1u) ? -0.5f : 0.75f;
        ampk_store_u32(sb.data() + 8448u + 4u * i, (i == 0u) ? 0x80000001u : ampk_f32_bits(0.25f));
    }
    a = {}; a.in0_off = 8192u; a.in1_off = 8448u; a.in0_stride = 128u; a.in1_stride = 128u;
    a.wq_off = 1536u; a.aux_off = 1792u;
    a.kv_base_off = 16384u; a.kv_side_stride = 64u; a.kv_head_stride = 64u; a.kv_row_bytes = 64u;
    a.op = AMPK_OP_KV_WRITE; a.flags = AMPK_OPF_FUSED_ROPE; a.layout = AMPK_ROPE_NORMAL;
    a.n_rows = 1u; a.pos = 0u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u; a.dt = AMPK_DT_F16;
    mx_rt::dispatch_1d(mxcsr, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_hw_ns::ampk_k_kv_write(sb.data(), wb.data(), wb.data(), a, g, t, p); });
    if (ampk_le32(sb.data()) != 0u || ampk_load_u16(sb.data() + 16448u) != 0x8000u) {
        std::fprintf(stderr, "[FAIL] hw mxcsr=0x%x fused kv_write f16 v0=%04x\n", mxcsr, ampk_load_u16(sb.data() + 16448u));
        return 1;
    }
    for (uint32_t j = 0u; j < 16u; j++) {
        float k0 = kf[2u * j] * 0.8f - kf[2u * j + 1u] * 0.6f;
        float k1 = kf[2u * j] * 0.6f + kf[2u * j + 1u] * 0.8f;
        if (ampk_load_u16(sb.data() + 16384u + 4u * j) != ampk_f32_to_f16(k0) ||
            ampk_load_u16(sb.data() + 16384u + 4u * j + 2u) != ampk_f32_to_f16(k1)) {
            std::fprintf(stderr, "[FAIL] hw mxcsr=0x%x fused kv_write f16 K[%u]\n", mxcsr, j);
            return 1;
        }
    }
    return run_hw_div_sqrt_sweep(mxcsr);
}

int main() {
    mx_rt::set_hw_mxcsr(0x1F80u);
    if (run_hw_mode(0x9FC0u, true) != 0) return 1;
    if (run_hw_mode(0x9F80u, false) != 0) return 1;
    if (mx_rt::g_divergences.load() != 0u) { std::fprintf(stderr, "[FAIL] hw mxcsr barrier divergence\n"); return 1; }
    std::printf("AMPK_MSL_MXCSR_SMOKE_PASSED (hw MXCSR 0x9FC0 FTZ+DAZ & 0x9F80 FTZ-only: 5-tuple+float_rt+div50k+sqrt131k+elem+head_rmsnorm+argmax+fused_kv)\n");
    return 0;
}

#endif /* AMPK_HAS_X64_MXCSR */
