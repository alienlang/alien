/* Linux CI Primary Parameterized Software fl_ftz Oracle and Bounded-FTZ Conformance Suite
 * (docs/ALIEN-ML-MOBILE-METAL-FTZ-ADDENDUM.md, Sections 3, 4, 5, 6.1, 6.2 and 6.3).
 *
 * Compiles the EXACT verbatim MSL source from ampk_metal_msl_source() (dumped to MSL_FILE)
 * with binary32 arithmetic replaced by FtzF32 governed by the 5-tuple:
 *   (input_daz, tininess_rule, compare_daz, daz_sign, ftz_sign)
 * and verifies all 36 valid 5-tuple configurations plus exact binary64 pre-rounding trace-normal
 * checking against the strict IEEE-754 CPU oracle. */

#include <algorithm>
#include <atomic>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <thread>
#include <type_traits>
#include <vector>

extern "C" {
#include "ampk_math.h"
#include "ampk_metal.h"
#include "ampk_metal_abi.h"
#include "ampk_rt_internal.h"
}

namespace ftz_rt {

struct FtzCfg {
    bool strict_ieee;
    bool check_trace_normal;
    bool input_daz;
    uint8_t tininess_rule; /* AMPK_FTZ_TINY_* */
    bool compare_daz;
    uint8_t daz_sign;      /* AMPK_FTZ_SIGN_* */
    uint8_t ftz_sign;      /* AMPK_FTZ_SIGN_* */
};

static thread_local FtzCfg tl_cfg = {true, false, false, 0u, false, 0u, 1u};
static thread_local uint64_t tl_subnormal_events = 0u;
static std::atomic<uint64_t> g_subnormal_events{0u};

static inline uint32_t f2u(float f) { uint32_t u = 0u; std::memcpy(&u, &f, 4u); return u; }
static inline float u2f(uint32_t u) { float f = 0.0f; std::memcpy(&f, &u, 4u); return f; }
static inline bool is_subnorm_u(uint32_t u) { uint32_t a = u & 0x7FFFFFFFu; return a != 0u && a < 0x00800000u; }
static inline bool is_nonfin_u(uint32_t u) { return (u & 0x7F800000u) == 0x7F800000u; }

static inline uint32_t apply_daz(uint32_t u, const FtzCfg &c) {
    if (c.strict_ieee || !c.input_daz || !is_subnorm_u(u)) return u;
    return (c.daz_sign == AMPK_FTZ_SIGN_SIGNED) ? (u & 0x80000000u) : 0x00000000u;
}

static inline uint32_t apply_cmp_daz(uint32_t u, const FtzCfg &c) {
    if (c.strict_ieee || !c.compare_daz || !is_subnorm_u(u)) return u;
    return u & 0x80000000u;
}

static inline uint32_t apply_ftz_exact(double exact, bool exact_neg, float fl_val, const FtzCfg &c) {
    uint32_t fu = f2u(fl_val);
    if (c.strict_ieee) return fu;
    if (exact == 0.0) return fu;
    const double eta = 0x1p-126;
    const double mid_ieee = 0x1p-126 - 0x1p-151;
    double ae = std::fabs(exact);
    bool flush = false;
    if (c.tininess_rule == AMPK_FTZ_TINY_BEFORE_ROUNDING) {
        flush = (ae < eta);
    } else if (c.tininess_rule == AMPK_FTZ_TINY_AFTER_ROUNDING_IEEE) {
        flush = (ae < mid_ieee);
    } else {
        uint32_t fa = fu & 0x7FFFFFFFu;
        flush = (fa < 0x00800000u);
    }
    if (!flush) return fu;
    return (c.ftz_sign == AMPK_FTZ_SIGN_SIGNED && exact_neg) ? 0x80000000u : 0x00000000u;
}

static inline uint32_t fl_binop(uint32_t ua, uint32_t ub, int op) {
    const FtzCfg &c = tl_cfg;
    if (c.check_trace_normal && (is_subnorm_u(ua) || is_subnorm_u(ub))) tl_subnormal_events++;
    uint32_t da = apply_daz(ua, c), db = apply_daz(ub, c);
    float fa = u2f(da), fb = u2f(db);
    volatile float va = fa, vb = fb;
    float r = (op == 0) ? (va + vb) : (op == 1 ? (va - vb) : (va * vb));
    if (is_nonfin_u(da) || is_nonfin_u(db) || is_nonfin_u(f2u(r))) return f2u(r);
    double ex = (op == 0) ? ((double)fa + (double)fb)
              : (op == 1 ? ((double)fa - (double)fb) : ((double)fa * (double)fb));
    if (c.check_trace_normal && ex != 0.0 && std::fabs(ex) < 0x1p-126) tl_subnormal_events++;
    return apply_ftz_exact(ex, ex < 0.0, r, c);
}

static inline uint32_t fl_fma(uint32_t ua, uint32_t ub, uint32_t uc) {
    const FtzCfg &c = tl_cfg;
    if (c.check_trace_normal && (is_subnorm_u(ua) || is_subnorm_u(ub) || is_subnorm_u(uc))) tl_subnormal_events++;
    uint32_t da = apply_daz(ua, c), db = apply_daz(ub, c), dc = apply_daz(uc, c);
    float fa = u2f(da), fb = u2f(db), fc = u2f(dc);
    float r = std::fmaf(fa, fb, fc);
    if (c.strict_ieee || is_nonfin_u(da) || is_nonfin_u(db) || is_nonfin_u(dc) || is_nonfin_u(f2u(r))) return f2u(r);
    /* Dekker/Knuth error-free TwoSum of exact product (double)fa*(double)fb and (double)fc. */
    double p = (double)fa * (double)fb;
    double cd = (double)fc;
    volatile double sv = p + cd;
    double s = sv;
    double v = s - p;
    double err = (p - (s - v)) + (cd - v);
    if (s == 0.0 && err == 0.0) return f2u(r);
    bool neg = (s != 0.0) ? (s < 0.0) : (err < 0.0);
    double as = std::fabs(s);
    double signed_err = neg ? -err : err;
    const double eta = 0x1p-126;
    const double mid_ieee = 0x1p-126 - 0x1p-151;
    if (c.check_trace_normal && (as < eta || (as == eta && signed_err < 0.0))) tl_subnormal_events++;
    bool flush = false;
    if (c.tininess_rule == AMPK_FTZ_TINY_BEFORE_ROUNDING) {
        flush = (as < eta) || (as == eta && signed_err < 0.0);
    } else if (c.tininess_rule == AMPK_FTZ_TINY_AFTER_ROUNDING_IEEE) {
        flush = (as < mid_ieee) || (as == mid_ieee && signed_err < 0.0);
    } else {
        flush = ((f2u(r) & 0x7FFFFFFFu) < 0x00800000u);
    }
    if (!flush) return f2u(r);
    return (c.ftz_sign == AMPK_FTZ_SIGN_SIGNED && neg) ? 0x80000000u : 0x00000000u;
}

struct FtzF32 {
    uint32_t bits;
    FtzF32() = default;
    FtzF32(float f) : bits(f2u(f)) {}
    FtzF32(int i) : bits(f2u((float)i)) {}
    FtzF32(uint32_t u) : bits(f2u((float)u)) {}
    static FtzF32 from_bits(uint32_t u) { FtzF32 v; v.bits = u; return v; }
    explicit operator int() const { return (int)u2f(bits); }
    FtzF32 operator-() const { return from_bits(bits ^ 0x80000000u); }
};

static_assert(sizeof(FtzF32) == 4u && std::is_trivially_copyable<FtzF32>::value, "FtzF32 must be 4-byte POD");

static inline FtzF32 operator+(FtzF32 a, FtzF32 b) { return FtzF32::from_bits(fl_binop(a.bits, b.bits, 0)); }
static inline FtzF32 operator-(FtzF32 a, FtzF32 b) { return FtzF32::from_bits(fl_binop(a.bits, b.bits, 1)); }
static inline FtzF32 operator*(FtzF32 a, FtzF32 b) { return FtzF32::from_bits(fl_binop(a.bits, b.bits, 2)); }
static inline FtzF32 operator+(FtzF32 a, float b) { return a + FtzF32(b); }
static inline FtzF32 operator+(float a, FtzF32 b) { return FtzF32(a) + b; }
static inline FtzF32 operator-(FtzF32 a, float b) { return a - FtzF32(b); }
static inline FtzF32 operator-(float a, FtzF32 b) { return FtzF32(a) - b; }
static inline FtzF32 operator*(FtzF32 a, float b) { return a * FtzF32(b); }
static inline FtzF32 operator*(float a, FtzF32 b) { return FtzF32(a) * b; }

static inline void note_cmp(uint32_t ua, uint32_t ub) {
    if (tl_cfg.check_trace_normal && (is_subnorm_u(ua) || is_subnorm_u(ub))) tl_subnormal_events++;
}
static inline bool operator<(FtzF32 a, FtzF32 b) { note_cmp(a.bits, b.bits); return u2f(apply_cmp_daz(a.bits, tl_cfg)) < u2f(apply_cmp_daz(b.bits, tl_cfg)); }
static inline bool operator>(FtzF32 a, FtzF32 b) { note_cmp(a.bits, b.bits); return u2f(apply_cmp_daz(a.bits, tl_cfg)) > u2f(apply_cmp_daz(b.bits, tl_cfg)); }
static inline bool operator<=(FtzF32 a, FtzF32 b) { note_cmp(a.bits, b.bits); return u2f(apply_cmp_daz(a.bits, tl_cfg)) <= u2f(apply_cmp_daz(b.bits, tl_cfg)); }
static inline bool operator>=(FtzF32 a, FtzF32 b) { note_cmp(a.bits, b.bits); return u2f(apply_cmp_daz(a.bits, tl_cfg)) >= u2f(apply_cmp_daz(b.bits, tl_cfg)); }
static inline bool operator==(FtzF32 a, FtzF32 b) { note_cmp(a.bits, b.bits); return u2f(apply_cmp_daz(a.bits, tl_cfg)) == u2f(apply_cmp_daz(b.bits, tl_cfg)); }
static inline bool operator!=(FtzF32 a, FtzF32 b) { note_cmp(a.bits, b.bits); return u2f(apply_cmp_daz(a.bits, tl_cfg)) != u2f(apply_cmp_daz(b.bits, tl_cfg)); }
static inline bool operator<(FtzF32 a, float b) { return a < FtzF32(b); }
static inline bool operator>(FtzF32 a, float b) { return a > FtzF32(b); }
static inline bool operator<=(FtzF32 a, float b) { return a <= FtzF32(b); }
static inline bool operator>=(FtzF32 a, float b) { return a >= FtzF32(b); }
static inline bool operator==(FtzF32 a, float b) { return a == FtzF32(b); }
static inline bool operator!=(FtzF32 a, float b) { return a != FtzF32(b); }

/* Threadgroup runtime propagating tl_cfg to every lane thread. */
struct TgState {
    std::mutex mu;
    std::condition_variable cv;
    uint32_t total = 0, arrived = 0, exited = 0, gen = 0;
    bool diverged = false;
    uint32_t simd_arr[8] = {}, simd_gen[8] = {}, simd_exited[8] = {};
    FtzF32 simd_vals[256];
    FtzF32 simd_res[8];
};

static thread_local TgState *tl_tg = nullptr;
static thread_local uint32_t tl_tid = 0;
static std::atomic<uint32_t> g_divergences{0};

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

static FtzF32 do_simd_sum(FtzF32 v) {
    TgState *st = tl_tg;
    uint32_t sg = tl_tid >> 5, lane = tl_tid & 31u;
    st->simd_vals[sg * 32u + lane] = v;
    simd_barrier_wait(st, sg);
    if (lane == 0u) {
        FtzF32 buf[32];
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
static void dispatch_1d(const FtzCfg &cfg, uint32_t gx, uint32_t tx, Fn fn) {
    for (uint32_t g = 0u; g < gx; g++) {
        TgState st;
        st.total = tx;
        std::vector<std::thread> ths;
        ths.reserve(tx);
        for (uint32_t t = 0u; t < tx; t++) {
            ths.emplace_back([&, g, t]() {
                tl_cfg = cfg; tl_subnormal_events = 0u; tl_tg = &st; tl_tid = t;
                fn(g, t, tx);
                if (tl_subnormal_events) g_subnormal_events.fetch_add(tl_subnormal_events);
                lane_exit(&st, t >> 5);
            });
        }
        for (auto &th : ths) th.join();
    }
}

template <typename Fn>
static void dispatch_2d(const FtzCfg &cfg, uint32_t gx, uint32_t gy, uint32_t tx, Fn fn) {
    for (uint32_t y = 0u; y < gy; y++) {
        for (uint32_t x = 0u; x < gx; x++) {
            TgState st;
            st.total = tx;
            std::vector<std::thread> ths;
            ths.reserve(tx);
            for (uint32_t t = 0u; t < tx; t++) {
                ths.emplace_back([&, x, y, t]() {
                    tl_cfg = cfg; tl_subnormal_events = 0u; tl_tg = &st; tl_tid = t;
                    fn(x, y, t, t >> 5, t & 31u, tx);
                    if (tl_subnormal_events) g_subnormal_events.fetch_add(tl_subnormal_events);
                    lane_exit(&st, t >> 5);
                });
            }
            for (auto &th : ths) th.join();
        }
    }
}

} /* namespace ftz_rt */

/* Instantiate verbatim MSL source with V = ftz_rt::FtzF32! */
namespace msl_ftz_ns {

using uchar = uint8_t;
using ushort = uint16_t;
using uint = uint32_t;
using ulong = uint64_t;
using atomic_uint = std::atomic<uint32_t>;
using FtzF32 = ftz_rt::FtzF32;
struct uint2 { uint x, y; };

template <typename To, typename From>
static inline To as_type(From v) {
    static_assert(sizeof(To) == sizeof(From), "as_type size mismatch");
    To out;
    std::memcpy(&out, &v, sizeof(To));
    return out;
}

static inline FtzF32 fma(FtzF32 a, FtzF32 b, FtzF32 c) {
    return FtzF32::from_bits(ftz_rt::fl_fma(a.bits, b.bits, c.bits));
}
static inline FtzF32 fma(FtzF32 a, FtzF32 b, float c) { return fma(a, b, FtzF32(c)); }

enum class mem_flags { mem_none = 0, mem_device = 1, mem_threadgroup = 2 };
constexpr std::memory_order memory_order_relaxed = std::memory_order_relaxed;
static inline uint atomic_load_explicit(const atomic_uint *p, std::memory_order mo) { return p->load(mo); }
static inline void atomic_store_explicit(atomic_uint *p, uint v, std::memory_order mo) { p->store(v, mo); }
static inline bool atomic_compare_exchange_weak_explicit(atomic_uint *p, uint *exp, uint des,
                                                         std::memory_order s, std::memory_order f) {
    return p->compare_exchange_weak(*exp, des, s, f);
}
static inline void threadgroup_barrier(mem_flags) { ftz_rt::barrier_wait(ftz_rt::tl_tg); }
static inline void simdgroup_barrier(mem_flags) { ftz_rt::simd_barrier_wait(ftz_rt::tl_tg, ftz_rt::tl_tid >> 5); }
static inline FtzF32 simd_sum(FtzF32 v) { return ftz_rt::do_simd_sum(v); }

struct simdgroup_float8x8 { FtzF32 v[64]; };
template <typename T, int R, int C>
static inline simdgroup_float8x8 make_filled_simdgroup_matrix(T val) {
    simdgroup_float8x8 m;
    for (int i = 0; i < R * C; i++) m.v[i] = val;
    return m;
}
static inline void simdgroup_load(simdgroup_float8x8 &m, const FtzF32 *src, ulong stride) {
    for (int r = 0; r < 8; r++) for (int c = 0; c < 8; c++) m.v[r * 8 + c] = src[(size_t)r * stride + (size_t)c];
}
static inline void simdgroup_multiply_accumulate(simdgroup_float8x8 &d, const simdgroup_float8x8 &a,
                                                 const simdgroup_float8x8 &b, const simdgroup_float8x8 &c) {
    simdgroup_float8x8 out = c;
    for (int r = 0; r < 8; r++) {
        for (int col = 0; col < 8; col++) {
            FtzF32 acc = out.v[r * 8 + col];
            for (int k = 0; k < 8; k++) acc = acc + (a.v[r * 8 + k] * b.v[k * 8 + col]);
            out.v[r * 8 + col] = acc;
        }
    }
    d = out;
}
static inline void simdgroup_store(const simdgroup_float8x8 &m, FtzF32 *dst, ulong stride) {
    if ((ftz_rt::tl_tid & 31u) == 0u) {
        for (int r = 0; r < 8; r++) for (int c = 0; c < 8; c++) dst[(size_t)r * stride + (size_t)c] = m.v[r * 8 + c];
    }
}

#define device
#define constant
#define thread
#define kernel
#define float FtzF32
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
#undef float
#undef device
#undef constant
#undef thread
#undef kernel

} /* namespace msl_ftz_ns */

static uint32_t g_rng = 0x51A2B3C4u;
static uint32_t next_u32() { uint32_t x = g_rng; x ^= x << 13; x ^= x >> 17; x ^= x << 5; g_rng = x; return x; }

static std::vector<ftz_rt::FtzCfg> all_36_ftz_configs() {
    std::vector<ftz_rt::FtzCfg> out;
    for (int idaz = 0; idaz <= 1; idaz++) {
        uint8_t ds_lo = idaz ? AMPK_FTZ_SIGN_SIGNED : AMPK_FTZ_SIGN_NA;
        uint8_t ds_hi = idaz ? AMPK_FTZ_SIGN_PLUS_ZERO : AMPK_FTZ_SIGN_NA;
        for (uint8_t ds = ds_lo; ds <= ds_hi; ds++) {
            for (uint8_t tr = 0u; tr <= 2u; tr++) {
                for (int cdaz = 0; cdaz <= 1; cdaz++) {
                    for (uint8_t fs = AMPK_FTZ_SIGN_SIGNED; fs <= AMPK_FTZ_SIGN_PLUS_ZERO; fs++) {
                        out.push_back({false, false, idaz != 0, tr, cdaz != 0, ds, fs});
                    }
                }
            }
        }
    }
    return out;
}

/* 1. Verify mode 6 (5-tuple pin) & mode 7 (pure float round-trip) across all 36 configs. */
static int test_probe_5tuple_all36(const std::vector<ftz_rt::FtzCfg> &cfgs) {
    static const uint32_t p5[24] = {
        0x20000000u, 0x20000000u, 0x00800000u, 0x00000000u, 0x01000000u, 0x00800000u,
        0xA0000000u, 0x1F800000u, 0x00800000u, 0x00800001u,
        0x3F7FFFFFu, 0x00800000u, 0x20000001u, 0x1FFFFFFEu,
        0x00400000u, 0x7F000000u, 0x00800000u, 0x00000001u,
        0x80000001u, 0x80000000u, 0x00000047u, 0x0000008Fu, 0x80000047u, 0x00000000u
    };
    static const uint32_t rt_bits[6] = {
        0x00000001u, 0x80000001u, 0x00400000u, 0x807FFFFFu, 0x80000000u, 0x00000000u
    };
    for (size_t ci = 0; ci < cfgs.size(); ci++) {
        const auto &c = cfgs[ci];
        uint8_t ctrl[64] = {};
        uint32_t ou[12] = {};
        ampk_mtl_probe_args pa = {AMPK_MTL_PROBE_FTZ_PARAMS, 24u, 0u, 0u, 0u, 0u, 0u, 0u};
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ftz_ns::ampk_k_probe_math(ctrl, p5, ou, pa, g, t, p);
        });
        uint32_t fz = (c.ftz_sign == AMPK_FTZ_SIGN_SIGNED) ? 0x80000000u : 0x00000000u;
        uint32_t w1 = (c.tininess_rule == AMPK_FTZ_TINY_AFTER_ROUNDING_IN_FORMAT) ? 0x00800000u : 0x00000000u;
        uint32_t w2 = (c.tininess_rule == AMPK_FTZ_TINY_BEFORE_ROUNDING) ? 0x00000000u : 0x00800000u;
        uint32_t cw = c.compare_daz ? 0u : 1u;
        bool ok = ou[0] == 0x00800000u && ou[1] == 0x00800000u && ou[2] == 0x00800000u &&
                  ou[3] == fz && ou[4] == fz && ou[5] == w1 && ou[6] == w2 &&
                  ou[10] == cw && ou[11] == cw;
        if (c.input_daz) {
            uint32_t dz = (c.daz_sign == AMPK_FTZ_SIGN_SIGNED) ? 0x80000000u : 0x00000000u;
            ok = ok && ou[7] == 0x00000000u && ou[8] == 0x00800000u && ou[9] == dz;
        } else {
            ok = ok && ou[7] == 0x3F800000u && ou[8] == 0x00800001u;
        }
        if (!ok) { std::fprintf(stderr, "[FAIL] ftz mode 6 cfg#%zu failed\n", ci); return 1; }
        ftz_rt::FtzF32 rti[32] = {}, rto[32] = {};
        for (int i = 0; i < 6; i++) rti[i] = ftz_rt::FtzF32::from_bits(rt_bits[i]);
        pa = {AMPK_MTL_PROBE_FLOAT_RT, 6u, 0u, 0u, 0u, 0u, 0u, 0u};
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ftz_ns::ampk_k_probe_math(ctrl, (const uint32_t *)(const void *)rti, (uint32_t *)(void *)rto, pa, g, t, p);
        });
        for (int i = 0; i < 6; i++) {
            if (rto[i].bits != rt_bits[i]) { std::fprintf(stderr, "[FAIL] ftz float_rt cfg#%zu[%d]\n", ci, i); return 1; }
        }
    }
    return 0;
}

/* 2. Class 1 universal 0-ULP bit-identity across all 36 configs (subnormals included). */
static int test_class1_div_sqrt_all36(const std::vector<ftz_rt::FtzCfg> &cfgs) {
    static const uint32_t ev[] = {
        0x00000000u, 0x80000000u, 0x00000001u, 0x00000002u, 0x007FFFFFu, 0x00800000u,
        0x00800001u, 0x3F2AAAABu, 0x3F7FFFFFu, 0x3F800000u, 0x3F800001u, 0x40400000u,
        0x7F7FFFFFu, 0x7F800000u, 0xFF800000u, 0x7FC00000u, 0x80000001u, 0x00400000u
    };
    const size_t ne = sizeof(ev) / sizeof(ev[0]);
    for (size_t ci = 0; ci < cfgs.size(); ci++) {
        ftz_rt::tl_cfg = cfgs[ci];
        for (size_t i = 0; i < ne; i++) {
            for (size_t j = 0; j < ne; j++) {
                volatile float va = ampk_bits_f32(ev[i]), vb = ampk_bits_f32(ev[j]);
                uint32_t rb = ampk_f32_bits(va / vb);
                uint32_t gb = msl_ftz_ns::ampk_f32_div(ftz_rt::FtzF32::from_bits(ev[i]),
                                                       ftz_rt::FtzF32::from_bits(ev[j])).bits;
                bool rn = (rb & 0x7FFFFFFFu) > 0x7F800000u, gn = (gb & 0x7FFFFFFFu) > 0x7F800000u;
                if (rn != gn || (!rn && rb != gb)) {
                    std::fprintf(stderr, "[FAIL] ftz div cfg#%zu %08x/%08x got %08x want %08x\n", ci, ev[i], ev[j], gb, rb);
                    return 1;
                }
            }
            uint32_t sb = ampk_f32_bits(ampk_sqrt_f32(ampk_bits_f32(ev[i])));
            uint32_t sg = msl_ftz_ns::ampk_f32_sqrt(ftz_rt::FtzF32::from_bits(ev[i])).bits;
            if (sg != sb) {
                std::fprintf(stderr, "[FAIL] ftz sqrt cfg#%zu %08x got %08x want %08x\n", ci, ev[i], sg, sb);
                return 1;
            }
        }
        /* Extra random + subnormal-boundary sweep per config. */
        for (uint32_t k = 0; k < 2000u; k++) {
            uint32_t ua = next_u32(), ub = next_u32();
            if ((k & 3u) == 0u) { ua &= 0x80FFFFFFu; ub = 0x3F000000u | (ub & 0x01FFFFFFu); }
            volatile float va = ampk_bits_f32(ua), vb = ampk_bits_f32(ub);
            uint32_t rb = ampk_f32_bits(va / vb);
            uint32_t gb = msl_ftz_ns::ampk_f32_div(ftz_rt::FtzF32::from_bits(ua), ftz_rt::FtzF32::from_bits(ub)).bits;
            bool rn = (rb & 0x7FFFFFFFu) > 0x7F800000u, gn = (gb & 0x7FFFFFFFu) > 0x7F800000u;
            if (rn != gn || (!rn && rb != gb)) {
                std::fprintf(stderr, "[FAIL] ftz div rand cfg#%zu %08x/%08x got %08x want %08x\n", ci, ua, ub, gb, rb);
                return 1;
            }
            uint32_t sb = ampk_f32_bits(ampk_sqrt_f32(ampk_bits_f32(ua)));
            uint32_t sg = msl_ftz_ns::ampk_f32_sqrt(ftz_rt::FtzF32::from_bits(ua)).bits;
            if (sg != sb) { std::fprintf(stderr, "[FAIL] ftz sqrt rand cfg#%zu %08x\n", ci, ua); return 1; }
        }
    }
    return 0;
}

static int test_class1_kernels_all36(const std::vector<ftz_rt::FtzCfg> &cfgs) {
    static const uint32_t subs[6] = {
        0x00000001u, 0x80000001u, 0x00400000u, 0x807FFFFFu, 0x80000000u, 0x00000000u
    };
    static const uint32_t am_cases[3][4] = {
        {0x00000047u, 0x0000008Fu, 1u, 0x0000008Fu},
        {0x80000047u, 0x00000000u, 1u, 0x00000000u},
        {0x80000000u, 0x00000000u, 0u, 0x80000000u}
    };
    for (size_t ci = 0; ci < cfgs.size(); ci++) {
        const auto &c = cfgs[ci];
        std::vector<uint8_t> slab(32768u, 0u), wb(4096u, 0u);
        /* 1. EMBED F32 subnormals. */
        for (uint32_t i = 0; i < 32u; i++) ampk_store_u32(wb.data() + 4u * i, subs[i % 6u]);
        ampk_store_u32(slab.data() + 128u, 0u);
        ampk_mtl_op_args a = {};
        a.in0_off = 128u; a.out_off = 4096u; a.in0_stride = 4u; a.out_stride = 128u;
        a.op = AMPK_OP_EMBED; a.n_rows = 1u; a.dim0 = 32u; a.dim1 = 1u; a.dt = AMPK_DT_F32;
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ftz_ns::ampk_k_embed(slab.data(), wb.data(), wb.data(), a, g, t, p);
        });
        for (uint32_t i = 0; i < 32u; i++) {
            if (ampk_le32(slab.data() + 4096u + 4u * i) != subs[i % 6u]) {
                std::fprintf(stderr, "[FAIL] ftz embed f32 cfg#%zu[%u]\n", ci, i); return 1;
            }
        }
        /* 2. QUANT_A8 all-subnormal block -> all zero (A8_32 and A8_256). */
        for (uint32_t i = 0; i < 256u; i++) ampk_store_u32(slab.data() + 256u + 4u * i, subs[i % 6u]);
        std::memset(slab.data() + 6144u, 0x55, 276u);
        a = {}; a.in0_off = 256u; a.out_off = 6144u; a.in0_stride = 1024u; a.out_stride = 36u;
        a.op = AMPK_OP_QUANT_A8; a.flags = AMPK_OPF_QUANT_A8_32; a.n_rows = 1u; a.dim0 = 32u;
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ftz_ns::ampk_k_quant_a8(slab.data(), wb.data(), wb.data(), a, g, t, p);
        });
        for (uint32_t i = 0; i < 36u; i++) if (slab[6144u + i] != 0u) { std::fprintf(stderr, "[FAIL] ftz q32 sub cfg#%zu\n", ci); return 1; }
        std::memset(slab.data() + 6144u, 0x55, 276u);
        a.out_stride = 276u; a.flags = AMPK_OPF_QUANT_A8_256; a.dim0 = 256u;
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ftz_ns::ampk_k_quant_a8(slab.data(), wb.data(), wb.data(), a, g, t, p);
        });
        for (uint32_t i = 0; i < 276u; i++) if (slab[6144u + i] != 0u) { std::fprintf(stderr, "[FAIL] ftz q256 sub cfg#%zu\n", ci); return 1; }

        /* 3. Unfused & fused-ROPE KV_WRITE F16 negative-subnormal V -> 0x8000. */
        float *ct = (float *)(void *)(wb.data() + 1536u), *st = (float *)(void *)(wb.data() + 1792u);
        for (uint32_t i = 0; i < 16u; i++) { ct[i] = 0.8f; st[i] = 0.6f; }
        for (int fused = 0; fused < 2; fused++) {
            for (uint32_t i = 0; i < 32u; i++) {
                uint32_t ku = fused ? ampk_f32_bits((i & 1u) ? -0.5f : 0.75f) : subs[i % 6u];
                uint32_t vu = (i == 0u) ? 0x80000001u : subs[i % 6u];
                ampk_store_u32(slab.data() + 8192u + 4u * i, ku);
                ampk_store_u32(slab.data() + 8448u + 4u * i, vu);
            }
            a = {}; a.in0_off = 8192u; a.in1_off = 8448u; a.in0_stride = 128u; a.in1_stride = 128u;
            a.wq_off = 1536u; a.aux_off = 1792u;
            a.kv_base_off = 16384u; a.kv_side_stride = 64u; a.kv_head_stride = 64u; a.kv_row_bytes = 64u;
            a.op = AMPK_OP_KV_WRITE; a.flags = fused ? AMPK_OPF_FUSED_ROPE : 0u; a.layout = AMPK_ROPE_NORMAL;
            a.n_rows = 1u; a.pos = 0u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u; a.dt = AMPK_DT_F16;
            ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
                msl_ftz_ns::ampk_k_kv_write(slab.data(), wb.data(), wb.data(), a, g, t, p);
            });
            if (ampk_load_u16(slab.data() + 16448u) != 0x8000u) {
                std::fprintf(stderr, "[FAIL] ftz kv_write f16 fused=%d cfg#%zu v0=%04x\n", fused, ci, ampk_load_u16(slab.data() + 16448u));
                return 1;
            }
            if (!fused) {
                for (uint32_t i = 0; i < 32u; i++) {
                    if (ampk_load_u16(slab.data() + 16384u + 2u * i) != ampk_f32_to_f16(ampk_bits_f32(subs[i % 6u]))) {
                        std::fprintf(stderr, "[FAIL] ftz kv_write unfused K cfg#%zu[%u]\n", ci, i); return 1;
                    }
                }
            }
        }
        /* 4. ARGMAX same-lane (tx=1) & cross-lane (tx=64) subnormal ordering. */
        for (uint32_t k = 0; k < 3u; k++) {
            for (uint32_t mode = 0; mode < 2u; mode++) {
                uint32_t tx = mode ? 64u : 1u, dim = mode ? 64u : 4u, i1 = mode ? 33u : 1u;
                for (uint32_t i = 0; i < dim; i++) ampk_store_u32(slab.data() + 4096u + 4u * i, 0xBF800000u);
                ampk_store_u32(slab.data() + 4096u, am_cases[k][0]);
                ampk_store_u32(slab.data() + 4096u + 4u * i1, am_cases[k][1]);
                std::memset(slab.data(), 0, 64u);
                a = {}; a.in0_off = 4096u; a.dim0 = dim;
                ftz_rt::dispatch_1d(c, 1u, tx, [&](uint32_t g, uint32_t t, uint32_t p) {
                    msl_ftz_ns::ampk_k_argmax(slab.data(), wb.data(), wb.data(), a, g, t, p);
                });
                uint32_t want_i = am_cases[k][2] ? i1 : 0u;
                uint32_t got_i = ampk_le32(slab.data() + 4u), got_u = ampk_le32(slab.data() + 8u);
                if (ampk_le32(slab.data()) != 0u || got_i != want_i || got_u != am_cases[k][3]) {
                    std::fprintf(stderr, "[FAIL] ftz argmax cfg#%zu case=%u mode=%u got=(%u,%08x) want=(%u,%08x)\n",
                                 ci, k, mode, got_i, got_u, want_i, am_cases[k][3]);
                    return 1;
                }
            }
        }
    }
    return 0;
}

/* Helper running every Class 2 kernel on the fixed trace-normal probe vectors from ampk_metal.m,
 * exporting raw uint32_t output bits for strict comparison. */
static void run_class2_trace_normal_bundle(const ftz_rt::FtzCfg &c, std::vector<uint32_t> &out_bits) {
    std::vector<uint8_t> sb(32768u, 0u), wb(2048u, 0u);
    float *x = (float *)(void *)(sb.data() + 256u);
    float *y = (float *)(void *)(sb.data() + 1536u);
    float *w = (float *)(void *)wb.data();
    float *b = (float *)(void *)(wb.data() + 512u);
    float *ct = (float *)(void *)(wb.data() + 1536u), *st = (float *)(void *)(wb.data() + 1792u);
    for (uint32_t i = 0; i < 256u; i++) x[i] = ((i & 1u) ? -1.0f : 1.0f) * (0.25f + (float)(i & 15u) * 0.0625f);
    for (uint32_t i = 0; i < 32u; i++) {
        y[i] = ((i & 2u) ? -1.0f : 1.0f) * (0.3125f + (float)((i + 3u) & 15u) * 0.0625f);
        w[i] = 1.0f + (float)i * 0.015625f;
        b[i] = -0.125f + (float)(i & 7u) * 0.03125f;
    }
    for (uint32_t i = 0; i < 16u; i++) { ct[i] = 0.8f; st[i] = 0.6f; }
    auto push_u32 = [&](uint64_t off, uint32_t n) {
        for (uint32_t i = 0; i < n; i++) out_bits.push_back(ampk_le32(sb.data() + off + 4u * i));
    };
    auto push_bytes = [&](uint64_t off, uint32_t n) {
        for (uint32_t i = 0; i < n; i++) out_bits.push_back((uint32_t)sb[off + i]);
    };

    /* RMSNORM, HEAD_RMSNORM, LAYERNORM+bias+A8_32. */
    ampk_mtl_op_args a = {};
    a.in0_off = 256u; a.out_off = 4096u; a.in0_stride = 128u; a.out_stride = 128u;
    a.op = AMPK_OP_RMSNORM; a.n_rows = 1u; a.dim0 = 32u; a.f0 = 1e-5f;
    ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_norm(sb.data(), wb.data(), wb.data(), a, g, t, p); });
    push_u32(4096u, 32u);
    a.op = AMPK_OP_HEAD_RMSNORM; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u;
    ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_head_rmsnorm(sb.data(), wb.data(), wb.data(), a, g, t, p); });
    push_u32(4096u, 32u);
    a = {}; a.in0_off = 256u; a.out_off = 6144u; a.aux_off = 512u; a.in0_stride = 128u; a.out_stride = 36u;
    a.op = AMPK_OP_LAYERNORM; a.flags = AMPK_OPF_BIAS | AMPK_OPF_QUANT_A8_32; a.n_rows = 1u; a.dim0 = 32u; a.f0 = 1e-5f;
    ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_norm(sb.data(), wb.data(), wb.data(), a, g, t, p); });
    push_bytes(6144u, 36u);

    /* ADD, MUL, SILU, GELU(0/1/2), POS_EMBED, SWIGLU (plain + fused A8_32). */
    const uint32_t ops[8] = {AMPK_OP_ADD, AMPK_OP_MUL, AMPK_OP_SILU, AMPK_OP_GELU, AMPK_OP_GELU, AMPK_OP_GELU, AMPK_OP_POS_EMBED, AMPK_OP_SWIGLU};
    const uint32_t vars[8] = {0, 0, 0, 0, 1, 2, 0, 0};
    for (int k = 0; k < 8; k++) {
        a = {}; a.in0_off = 256u; a.in1_off = 1536u; a.out_off = 4096u;
        a.in0_stride = 256u; a.in1_stride = 128u; a.out_stride = 128u;
        a.op = ops[k]; a.n_rows = 1u; a.dim0 = 32u; a.dim1 = vars[k];
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_elem(sb.data(), wb.data(), wb.data(), a, g, t, p); });
        push_u32(4096u, 32u);
    }
    a = {}; a.in0_off = 256u; a.out_off = 6144u; a.in0_stride = 256u; a.out_stride = 36u;
    a.op = AMPK_OP_SWIGLU; a.flags = AMPK_OPF_QUANT_A8_32; a.n_rows = 1u; a.dim0 = 32u;
    ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_elem(sb.data(), wb.data(), wb.data(), a, g, t, p); });
    push_bytes(6144u, 36u);

    /* ROPE (NORMAL + NEOX). */
    for (uint32_t mode = AMPK_ROPE_NORMAL; mode <= AMPK_ROPE_NEOX; mode++) {
        std::memcpy(sb.data() + 4096u, sb.data() + 256u, 128u);
        a = {}; a.in0_off = 4096u; a.out_off = 4096u; a.wq_off = 1536u; a.aux_off = 1792u;
        a.in0_stride = 128u; a.out_stride = 128u; a.op = AMPK_OP_ROPE;
        a.n_rows = 1u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u; a.layout = mode;
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_rope(sb.data(), wb.data(), wb.data(), a, g, t, p); });
        push_u32(4096u, 32u);
    }

    /* Multi-tile (vs=66) Fused ROPE + KV_WRITE + ATTN for F16 and Q8_0. */
    const uint32_t hd = 32u, vs = 66u;
    for (int q8 = 0; q8 < 2; q8++) {
        uint32_t kv_rb = q8 ? 34u : 64u;
        uint64_t kv_off = 16384u, side_str = (uint64_t)vs * kv_rb;
        for (uint32_t pos = 0; pos < vs; pos++) {
            float kv[32], vv[32];
            for (uint32_t j = 0; j < hd; j++) {
                uint32_t a0 = (pos * 7u + j * 3u + (uint32_t)q8) & 15u, b0 = (pos * 5u + j * 11u + 1u) & 15u;
                kv[j] = (((pos + j) & 1u) ? -1.0f : 1.0f) * (0.0625f + (float)a0 * 0.03125f);
                vv[j] = (((pos + j + 1u) & 1u) ? -1.0f : 1.0f) * (0.0625f + (float)b0 * 0.03125f);
            }
            if (pos == vs - 1u) {
                std::memcpy(sb.data() + 8192u, kv, 128u);
                std::memcpy(sb.data() + 8448u, vv, 128u);
                a = {}; a.in0_off = 8192u; a.in1_off = 8448u; a.in0_stride = 128u; a.in1_stride = 128u;
                a.wq_off = 1536u; a.aux_off = 1792u;
                a.kv_base_off = kv_off; a.kv_side_stride = side_str; a.kv_head_stride = side_str; a.kv_row_bytes = kv_rb;
                a.op = AMPK_OP_KV_WRITE; a.flags = AMPK_OPF_FUSED_ROPE; a.layout = AMPK_ROPE_NORMAL;
                a.n_rows = 1u; a.pos = 0u; /* pos=0 uses cos/sin row 0 */
                a.dim0 = 1u; a.dim1 = 1u; a.dim2 = hd; a.dt = q8 ? AMPK_DT_Q8_0 : AMPK_DT_F16;
                ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_kv_write(sb.data(), wb.data(), wb.data(), a, g, t, p); });
                push_bytes(kv_off, kv_rb);
            }
            uint8_t *kp = sb.data() + kv_off + pos * kv_rb, *vp = kp + side_str;
            if (!q8) {
                for (uint32_t j = 0; j < hd; j++) { ampk_store_u16(kp + 2u * j, ampk_f32_to_f16(kv[j])); ampk_store_u16(vp + 2u * j, ampk_f32_to_f16(vv[j])); }
            } else {
                uint8_t a8[36];
                ampk_quant_a8_32_scalar(kv, hd, a8); kp[0] = a8[0]; kp[1] = a8[1]; std::memcpy(kp + 2u, a8 + 4u, 32u);
                ampk_quant_a8_32_scalar(vv, hd, a8); vp[0] = a8[0]; vp[1] = a8[1]; std::memcpy(vp + 2u, a8 + 4u, 32u);
            }
        }
        a = {}; a.in0_off = 256u; a.out_off = 4096u; a.in0_stride = 128u; a.out_stride = 128u;
        a.kv_base_off = kv_off; a.kv_side_stride = side_str; a.kv_head_stride = side_str; a.kv_row_bytes = kv_rb;
        a.op = AMPK_OP_ATTN; a.n_rows = 1u; a.pos = vs - 1u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = hd;
        a.dt = q8 ? AMPK_DT_Q8_0 : AMPK_DT_F16; a.f0 = 0.17677669529663687f;
        ftz_rt::dispatch_1d(c, 1u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_attn(sb.data(), wb.data(), wb.data(), a, g, t, p); });
        push_u32(4096u, 32u);
    }
}

/* 3. Verify Class 2 exact pre-rounding trace-normal theorem across ALL 36 configs. */
static int test_class2_trace_normal_all36(const std::vector<ftz_rt::FtzCfg> &cfgs) {
    ftz_rt::FtzCfg strict_chk = {true, true, false, 0u, false, 0u, 1u};
    ftz_rt::g_subnormal_events.store(0u);
    std::vector<uint32_t> strict_ref;
    run_class2_trace_normal_bundle(strict_chk, strict_ref);
    if (ftz_rt::g_subnormal_events.load() != 0u) {
        std::fprintf(stderr, "[FAIL] trace-normal probe bundle had %llu subnormal events!\n",
                     (unsigned long long)ftz_rt::g_subnormal_events.load());
        return 1;
    }
    for (size_t ci = 0; ci < cfgs.size(); ci++) {
        std::vector<uint32_t> got;
        run_class2_trace_normal_bundle(cfgs[ci], got);
        if (got != strict_ref) {
            std::fprintf(stderr, "[FAIL] class2 trace-normal mismatch on cfg#%zu\n", ci);
            return 1;
        }
    }
    return 0;
}

/* 4. Verify Class 2 directional fl_ftz witnesses across ALL 36 configs (Section 6.1 & 6.2). */
static int test_class2_directional_witnesses_all36(const std::vector<ftz_rt::FtzCfg> &cfgs) {
    for (size_t ci = 0; ci < cfgs.size(); ci++) {
        const auto &c = cfgs[ci];
        std::vector<uint8_t> sb(16384u, 0u), wb(1024u, 0u);
        auto run_mul = [&](uint32_t ua, uint32_t ub) -> uint32_t {
            std::memset(sb.data(), 0, 64u);
            ampk_store_u32(sb.data() + 256u, ua); ampk_store_u32(sb.data() + 512u, ub);
            ampk_mtl_op_args a = {}; a.in0_off = 256u; a.in1_off = 512u; a.out_off = 1024u;
            a.in0_stride = 16u; a.in1_stride = 16u; a.out_stride = 16u;
            a.op = AMPK_OP_MUL; a.n_rows = 1u; a.dim0 = 1u;
            ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_elem(sb.data(), wb.data(), wb.data(), a, g, t, p); });
            return ampk_le32(sb.data() + 1024u);
        };
        uint32_t fz = (c.ftz_sign == AMPK_FTZ_SIGN_SIGNED) ? 0x80000000u : 0x00000000u;
        uint32_t w1 = (c.tininess_rule == AMPK_FTZ_TINY_AFTER_ROUNDING_IN_FORMAT) ? 0x00800000u : 0x00000000u;
        uint32_t w2 = (c.tininess_rule == AMPK_FTZ_TINY_BEFORE_ROUNDING) ? 0x00000000u : 0x00800000u;
        uint32_t want_neg_daz = c.input_daz ? ((c.daz_sign == AMPK_FTZ_SIGN_SIGNED) ? 0x80000000u : 0x00000000u) : 0xB4000000u;
        uint32_t want_pos_daz = c.input_daz ? 0x00000000u : 0x2B800000u; /* 2^-140 * 2^100 = 2^-40 */
        if (run_mul(0x80000001u, 0x7E800000u) != want_neg_daz ||
            run_mul(0x00000200u, 0x71800000u) != want_pos_daz ||
            run_mul(0x9C800000u, 0x12800000u) != fz || /* MUL(-2^-70, 2^-90) */
            run_mul(0x20000000u, 0x1F800000u) != 0x00000000u || /* MUL(2^-63, 2^-64) */
            run_mul(0x3F7FFFFFu, 0x00800000u) != w1 ||
            run_mul(0x20000001u, 0x1FFFFFFEu) != w2) {
            std::fprintf(stderr, "[FAIL] ftz elem witnesses cfg#%zu\n", ci); return 1;
        }
        /* Production HEAD_RMSNORM with subnormal x[0] = 2^-127, eps = 2^-40, w = 1 -> 0x0A000000. */
        std::memset(sb.data(), 0, 4096u);
        ampk_store_u32(sb.data() + 256u, 0x00400000u);
        for (uint32_t i = 0; i < 32u; i++) ampk_store_u32(wb.data() + 4u * i, 0x3F800000u);
        ampk_mtl_op_args a = {}; a.in0_off = 256u; a.out_off = 1024u; a.in0_stride = 128u; a.out_stride = 128u;
        a.op = AMPK_OP_HEAD_RMSNORM; a.n_rows = 1u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u;
        a.f0 = ampk_bits_f32(0x2B800000u);
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_head_rmsnorm(sb.data(), wb.data(), wb.data(), a, g, t, p); });
        if (ampk_le32(sb.data() + 1024u) != 0x0A000000u) {
            std::fprintf(stderr, "[FAIL] ftz head_rmsnorm 2^-127 cfg#%zu got %08x\n", ci, ampk_le32(sb.data() + 1024u));
            return 1;
        }
        /* SWIGLU(-90, 2^100) and GELU2(-52): subnormal exf flushes cleanly to +-0.0f without NaN. */
        std::memset(sb.data(), 0, 2048u);
        ampk_store_u32(sb.data() + 256u, ampk_f32_bits(-90.0f));
        ampk_store_u32(sb.data() + 256u + 4u, ampk_f32_bits(0x1p100f));
        a = {}; a.in0_off = 256u; a.out_off = 1024u; a.in0_stride = 8u; a.out_stride = 4u;
        a.op = AMPK_OP_SWIGLU; a.n_rows = 1u; a.dim0 = 1u;
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_elem(sb.data(), wb.data(), wb.data(), a, g, t, p); });
        if (ampk_le32(sb.data() + 1024u) != 0x80000000u) {
            std::fprintf(stderr, "[FAIL] ftz swiglu(-90,2^100) cfg#%zu got %08x\n", ci, ampk_le32(sb.data() + 1024u));
            return 1;
        }
        ampk_store_u32(sb.data() + 256u, ampk_f32_bits(-52.0f));
        a = {}; a.in0_off = 256u; a.out_off = 1024u; a.in0_stride = 4u; a.out_stride = 4u;
        a.op = AMPK_OP_GELU; a.dim1 = 2u; a.n_rows = 1u; a.dim0 = 1u;
        ftz_rt::dispatch_1d(c, 1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_elem(sb.data(), wb.data(), wb.data(), a, g, t, p); });
        if (ampk_le32(sb.data() + 1024u) != 0x80000000u) {
            std::fprintf(stderr, "[FAIL] ftz gelu2(-52) cfg#%zu got %08x\n", ci, ampk_le32(sb.data() + 1024u));
            return 1;
        }
        /* ATTN normal p * v underflow (two positions with score gap > 90 -> exf flushes cleanly, finite output). */
        std::memset(sb.data(), 0, 8192u);
        for (uint32_t j = 0; j < 32u; j++) {
            ampk_store_u32(sb.data() + 256u + 4u * j, ampk_f32_bits(10.0f));
            ampk_store_u16(sb.data() + 4096u + 2u * j, ampk_f32_to_f16(1.0f));          /* K[0] -> dot=320 */
            ampk_store_u16(sb.data() + 4096u + 64u + 2u * j, ampk_f32_to_f16(-1.0f));   /* K[1] -> dot=-320 */
            ampk_store_u16(sb.data() + 4096u + 128u + 2u * j, ampk_f32_to_f16(0.5f));   /* V[0] */
            ampk_store_u16(sb.data() + 4096u + 192u + 2u * j, ampk_f32_to_f16(-0.25f)); /* V[1] */
        }
        a = {}; a.in0_off = 256u; a.out_off = 1024u; a.in0_stride = 128u; a.out_stride = 128u;
        a.kv_base_off = 4096u; a.kv_side_stride = 128u; a.kv_head_stride = 128u; a.kv_row_bytes = 64u;
        a.op = AMPK_OP_ATTN; a.n_rows = 1u; a.pos = 1u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u;
        a.dt = AMPK_DT_F16; a.f0 = 0.25f; /* scores +80 vs -80, diff -160 */
        ftz_rt::dispatch_1d(c, 1u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ftz_ns::ampk_k_attn(sb.data(), wb.data(), wb.data(), a, g, t, p); });
        if (ampk_le32(sb.data()) != 0u || ampk_le32(sb.data() + 1024u) != ampk_f32_bits(0.5f)) {
            std::fprintf(stderr, "[FAIL] ftz attn underflow cfg#%zu got %08x\n", ci, ampk_le32(sb.data() + 1024u));
            return 1;
        }
    }
    return 0;
}

static double gamma_b(uint64_t n) { double u = 0x1p-24; return ((double)n * u) / (1.0 - (double)n * u); }

/* 5b. Class 3 adversarial cancellation [2^24, 1, -2^24, 1] + Q4_K scale-min subnormal diff under fl_ftz. */
static int test_class3_adversarial_ftz(const std::vector<ftz_rt::FtzCfg> &cfgs) {
    const size_t picks[] = {0u, 8u, 17u, 35u};
    const uint32_t nb = 4u, K = 128u, M = 4u;
    std::vector<uint8_t> w(nb * 34u, 0u), a8(M * nb * 36u, 0u);
    for (uint32_t b = 0; b < nb; b++) {
        uint8_t *wb = w.data() + b * 34u;
        ampk_store_u16(wb, ampk_f32_to_f16((b == 0u) ? 16384.0f : (b == 2u ? -16384.0f : 0.5f)));
        wb[2u] = (b & 1u) ? 2u : 1u; wb[3u] = (b & 1u) ? 0u : 1u;
    }
    for (uint32_t r = 0; r < M; r++) {
        for (uint32_t b = 0; b < nb; b++) {
            uint8_t *ab = a8.data() + r * nb * 36u + b * 36u;
            ampk_store_u16(ab, ampk_f32_to_f16((b & 1u) ? 1.0f : 512.0f));
            ab[4u] = 1u; ab[5u] = (b & 1u) ? 0u : 1u;
            ampk_store_u16(ab + 2u, (b & 1u) ? 1u : 2u);
        }
    }
    float yc = ampk_dot_q8_0_a8_32_scalar(w.data(), a8.data(), nb);
    double T = 2.0 * 16384.0 * 512.0 * 2.0 + 2.0 * 0.5 * 2.0;
    double lim = (gamma_b(K + 4u) + gamma_b(nb + 4u)) * T + 3.0 * (double)K * 0x1p-126;
    /* Q4_K subnormal scale-min difference case. */
    std::vector<uint8_t> wk(144u, 0u), ak(M * 276u, 0u);
    ampk_store_u16(wk.data(), 0x0003u); ampk_store_u16(wk.data() + 2u, 0x0005u);
    wk[4u] = 1u; wk[8u] = 1u; wk[16u] = 5u;
    for (uint32_t r = 0; r < M; r++) {
        uint8_t *ab = ak.data() + r * 276u;
        ampk_store_u32(ab, ampk_f32_bits(ldexpf(8454661.0f, -110)));
        ampk_store_u16(ab + 4u, 3u);
        ab[20u] = 1u; ab[21u] = 1u; ab[22u] = 1u;
    }
    float yk = ampk_dot_q4_k_a8_256_scalar(wk.data(), ak.data(), 1u);
    double d0 = (double)ampk_f16_to_f32(0x0003u), dm0 = (double)ampk_f16_to_f32(0x0005u);
    double da0 = (double)ldexpf(8454661.0f, -110);
    double Tk = (5.0 * d0 + 3.0 * dm0) * da0;
    double limk = (gamma_b(260u) + gamma_b(5u)) * Tk + 3.0 * 256.0 * 0x1p-126;

    for (size_t pi = 0; pi < sizeof(picks) / sizeof(picks[0]); pi++) {
        const auto &c = cfgs[picks[pi]];
        std::vector<uint8_t> slab(8192u, 0u);
        std::memcpy(slab.data() + 256u, a8.data(), a8.size());
        for (int pref = 0; pref < 2; pref++) {
            ampk_mtl_op_args a = {}; a.in0_off = 256u; a.out_off = 2048u; a.in0_stride = nb * 36u; a.out_stride = 4u;
            a.op = AMPK_OP_MATMUL; a.n_rows = pref ? M : 1u; a.dim0 = K; a.dim1 = 1u; a.dt = AMPK_DT_Q8_0;
            if (!pref) ftz_rt::dispatch_2d(c, 1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) { msl_ftz_ns::ampk_k_matmul_decode(slab.data(), w.data(), slab.data(), a, msl_ftz_ns::uint2{gx, gy}, t, s, l, msl_ftz_ns::uint2{p, 1u}); });
            else ftz_rt::dispatch_2d(c, 1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t) { msl_ftz_ns::ampk_k_matmul_prefill(slab.data(), w.data(), slab.data(), a, msl_ftz_ns::uint2{gx, gy}, t, s, l); });
            float yg = ampk_bits_f32(ampk_le32(slab.data() + 2048u));
            if (std::fabs((double)yg - (double)yc) > lim) { std::fprintf(stderr, "[FAIL] ftz cancel cfg#%zu pref=%d\n", picks[pi], pref); return 1; }
        }
        std::memset(slab.data(), 0, slab.size());
        std::memcpy(slab.data() + 256u, ak.data(), ak.size());
        for (int pref = 0; pref < 2; pref++) {
            ampk_mtl_op_args a = {}; a.in0_off = 256u; a.out_off = 2048u; a.in0_stride = 276u; a.out_stride = 4u;
            a.op = AMPK_OP_MATMUL; a.n_rows = pref ? M : 1u; a.dim0 = 256u; a.dim1 = 1u; a.dt = AMPK_DT_Q4_K;
            if (!pref) ftz_rt::dispatch_2d(c, 1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) { msl_ftz_ns::ampk_k_matmul_decode(slab.data(), wk.data(), slab.data(), a, msl_ftz_ns::uint2{gx, gy}, t, s, l, msl_ftz_ns::uint2{p, 1u}); });
            else ftz_rt::dispatch_2d(c, 1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t) { msl_ftz_ns::ampk_k_matmul_prefill(slab.data(), wk.data(), slab.data(), a, msl_ftz_ns::uint2{gx, gy}, t, s, l); });
            float yg = ampk_bits_f32(ampk_le32(slab.data() + 2048u));
            if (std::fabs((double)yg - (double)yk) > limk) { std::fprintf(stderr, "[FAIL] ftz q4k subdiff cfg#%zu pref=%d\n", picks[pi], pref); return 1; }
        }
    }
    return 0;
}

/* 5. Class 3 matrix bounds under fl_ftz: Section 5.3 (+3*K*eta pre-bias, +3*eta post-bias). */

static int test_class3_matmul_ftz(const std::vector<ftz_rt::FtzCfg> &cfgs) {
    /* Representative subset covering both input_daz, all 3 tininess rules, both ftz_signs. */
    const size_t picks[] = {0u, 3u, 8u, 11u, 12u, 17u, 24u, 35u};
    const uint32_t K = 128u, N = 9u, M = 5u, nb = 4u;
    std::vector<uint8_t> w(N * nb * 18u, 0u);
    std::vector<float> bias(N);
    for (uint32_t col = 0; col < N; col++) {
        for (uint32_t b = 0; b < nb; b++) {
            uint8_t *blk = w.data() + ((size_t)col * nb + b) * 18u;
            ampk_store_u16(blk, ampk_f32_to_f16(0.05f * (float)((col + b) % 5u + 1u)));
            for (uint32_t j = 0; j < 16u; j++) blk[2u + j] = (uint8_t)(next_u32() & 0xFFu);
        }
        bias[col] = (col == 0u) ? ampk_bits_f32(0x00000005u) : (0.1f * (float)col - 0.4f); /* incl. subnormal bias */
    }
    std::vector<uint8_t> a8_rows(M * nb * 36u, 0u);
    for (uint32_t r = 0; r < M; r++) {
        float xf[128];
        for (uint32_t j = 0; j < K; j++) xf[j] = ((j & 1u) ? -1.0f : 1.0f) * (0.1f + (float)((r + j) & 15u) * 0.05f);
        ampk_quant_a8_32_scalar(xf, K, a8_rows.data() + r * nb * 36u);
    }
    for (size_t pi = 0; pi < sizeof(picks) / sizeof(picks[0]); pi++) {
        const auto &c = cfgs[picks[pi]];
        std::vector<uint8_t> slab(16384u, 0u);
        std::memcpy(slab.data() + 256u, a8_rows.data(), a8_rows.size());
        for (int pref = 0; pref < 2; pref++) {
            std::memset(slab.data(), 0, 64u);
            ampk_mtl_op_args a = {};
            a.in0_off = 256u; a.out_off = 4096u; a.in0_stride = nb * 36u; a.out_stride = N * 4u;
            a.op = AMPK_OP_MATMUL; a.flags = AMPK_OPF_BIAS | AMPK_MTL_F_CHECK_FINITE;
            a.n_rows = pref ? M : 1u; a.dim0 = K; a.dim1 = N; a.dt = AMPK_DT_Q4_0; a.layout = AMPK_LAYOUT_GGUF;
            if (!pref) {
                ftz_rt::dispatch_2d(c, (N + 3u) / 4u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) {
                    msl_ftz_ns::ampk_k_matmul_decode(slab.data(), w.data(), (const uint8_t *)bias.data(), a, msl_ftz_ns::uint2{gx, gy}, t, s, l, msl_ftz_ns::uint2{p, 1u});
                });
            } else {
                ftz_rt::dispatch_2d(c, 1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t) {
                    msl_ftz_ns::ampk_k_matmul_prefill(slab.data(), w.data(), (const uint8_t *)bias.data(), a, msl_ftz_ns::uint2{gx, gy}, t, s, l);
                });
            }
            if (ampk_le32(slab.data()) != 0u) { std::fprintf(stderr, "[FAIL] ftz matmul status\n"); return 1; }
            for (uint32_t r = 0; r < a.n_rows; r++) {
                const uint8_t *ar = a8_rows.data() + r * nb * 36u;
                for (uint32_t col = 0; col < N; col++) {
                    const uint8_t *wr = w.data() + col * nb * 18u;
                    float yc = ampk_dot_q4_0_a8_32_scalar(wr, ar, nb) + bias[col];
                    float yg = ampk_bits_f32(ampk_le32(slab.data() + 4096u + (r * N + col) * 4u));
                    double T = 0.0;
                    for (uint32_t b = 0; b < nb; b++) {
                        const uint8_t *wb2 = wr + b * 18u, *ab2 = ar + b * 36u;
                        double dw = (double)ampk_f16_to_f32(ampk_load_u16(wb2));
                        double da = (double)ampk_f16_to_f32(ampk_load_u16(ab2));
                        for (uint32_t j = 0; j < 32u; j++) {
                            int qw = (int)(j < 16u ? (wb2[2u + j] & 15u) : (wb2[2u + j - 16u] >> 4)) - 8;
                            T += std::fabs(dw * (double)qw * da * (double)(int8_t)ab2[4u + j]);
                        }
                    }
                    double lim = (gamma_b(K + 4u) + gamma_b(nb + 4u)) * T + 3.0 * (double)K * 0x1p-126 +
                                 0x1p-24 * (std::fabs((double)yg) + std::fabs((double)yc)) + 3.0 * 0x1p-126;
                    if (std::fabs((double)yg - (double)yc) > lim) {
                        std::fprintf(stderr, "[FAIL] ftz matmul bound cfg#%zu pref=%d\n", picks[pi], pref);
                        return 1;
                    }
                }
            }
        }
    }
    return 0;
}

int main() {
    auto cfgs = all_36_ftz_configs();
    if (cfgs.size() != 36u) { std::fprintf(stderr, "[FAIL] expected 36 5-tuple configs, got %zu\n", cfgs.size()); return 1; }
    if (test_probe_5tuple_all36(cfgs) != 0) return 1;
    if (test_class1_div_sqrt_all36(cfgs) != 0) return 1;
    if (test_class1_kernels_all36(cfgs) != 0) return 1;
    if (test_class2_trace_normal_all36(cfgs) != 0) return 1;
    if (test_class2_directional_witnesses_all36(cfgs) != 0) return 1;
    if (test_class3_matmul_ftz(cfgs) != 0) return 1;
    if (test_class3_adversarial_ftz(cfgs) != 0) return 1;
    if (ftz_rt::g_divergences.load() != 0u) {
        std::fprintf(stderr, "[FAIL] ftz oracle barrier divergences=%u\n", ftz_rt::g_divergences.load());
        return 1;
    }
    std::printf("AMPK_MSL_FTZ_ORACLE_PASSED (36 5-tuple configs: probe+float_rt+class1(div/sqrt/embed/q8/kv/argmax)+class2_trace_normal_0ulp+directional_witnesses+class3_sec53_bounds)\n");
    return 0;
}
