/* Minimal C++17 parameterized fl_ftz MSL shader bridge for Pure-Alien tests/ml_mobile/rt_msl_ftz_emu.aln.
 * Instantiates verbatim MSL_FILE with binary32 replaced by FtzF32 governed by the 5-tuple config. */
#define MSL_BRIDGE_COMMON_IMPL 1
#include "msl_tg_rt.h"
#include <type_traits>

namespace ftz_rt {
struct FtzCfg {
    bool strict_ieee, check_trace_normal, hostile_transport, input_daz;
    uint8_t tininess_rule;
    bool compare_daz;
    uint8_t daz_sign, ftz_sign;
};
static constexpr FtzCfg k_strict_cfg = {true, false, false, false, 0u, false, 0u, 1u};
static thread_local FtzCfg tl_cfg = k_strict_cfg;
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
    if (c.strict_ieee || exact == 0.0) return fu;
    double ae = std::fabs(exact);
    bool flush = (c.tininess_rule == AMPK_FTZ_TINY_BEFORE_ROUNDING) ? (ae < 0x1p-126)
               : (c.tininess_rule == AMPK_FTZ_TINY_AFTER_ROUNDING_IEEE) ? (ae < (0x1p-126 - 0x1p-151))
               : ((fu & 0x7FFFFFFFu) != 0u && (fu & 0x7FFFFFFFu) < 0x00800000u);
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
    double ex = (op == 0) ? ((double)fa + (double)fb) : (op == 1 ? ((double)fa - (double)fb) : ((double)fa * (double)fb));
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
    double p = (double)fa * (double)fb, cd = (double)fc;
    volatile double sv = p + cd;
    double s = sv, v = s - p, err = (p - (s - v)) + (cd - v);
    if (s == 0.0 && err == 0.0) return f2u(r);
    bool neg = (s != 0.0) ? (s < 0.0) : (err < 0.0);
    double as = std::fabs(s), serr = neg ? -err : err;
    const double eta = 0x1p-126, mid_ieee = 0x1p-126 - 0x1p-151;
    if (c.check_trace_normal && (as < eta || (as == eta && serr < 0.0))) tl_subnormal_events++;
    bool flush = (c.tininess_rule == AMPK_FTZ_TINY_BEFORE_ROUNDING) ? (as < eta || (as == eta && serr < 0.0))
               : (c.tininess_rule == AMPK_FTZ_TINY_AFTER_ROUNDING_IEEE) ? (as < mid_ieee || (as == mid_ieee && serr < 0.0))
               : ((f2u(r) & 0x7FFFFFFFu) != 0u && (f2u(r) & 0x7FFFFFFFu) < 0x00800000u);
    if (!flush) return f2u(r);
    return (c.ftz_sign == AMPK_FTZ_SIGN_SIGNED && neg) ? 0x80000000u : 0x00000000u;
}
struct FtzF32 {
    uint32_t bits;
    struct RawTag {};
    static inline uint32_t transport_bits(uint32_t u) { return (tl_cfg.hostile_transport && is_subnorm_u(u)) ? 0u : u; }
    FtzF32() = default;
    FtzF32(RawTag, uint32_t u) : bits(u) {}
    FtzF32(const FtzF32 &o) : bits(transport_bits(o.bits)) {}
    FtzF32(FtzF32 &&o) noexcept : bits(transport_bits(o.bits)) {}
    FtzF32 &operator=(const FtzF32 &o) { bits = transport_bits(o.bits); return *this; }
    FtzF32 &operator=(FtzF32 &&o) noexcept { bits = transport_bits(o.bits); return *this; }
    FtzF32(float f) : bits(f2u(f)) {}
    FtzF32(int i) : bits(f2u((float)i)) {}
    FtzF32(uint32_t u) : bits(f2u((float)u)) {}
    static FtzF32 from_bits(uint32_t u) { return FtzF32(RawTag{}, u); }
    explicit operator int() const { return (int)u2f(bits); }
    FtzF32 operator-() const { return from_bits(bits ^ 0x80000000u); }
};
static_assert(sizeof(FtzF32) == 4u && alignof(FtzF32) == 4u && std::is_standard_layout<FtzF32>::value, "FtzF32 ABI");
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
static FtzCfg decode_cfg(uint32_t packed) {
    return {(packed & 1u) != 0u, (packed & 2u) != 0u, (packed & 4u) != 0u, (packed & 8u) != 0u,
            (uint8_t)((packed >> 4) & 3u), (packed & 64u) != 0u, (uint8_t)((packed >> 7) & 3u), (uint8_t)((packed >> 9) & 3u)};
}
} /* namespace ftz_rt */

using FtzTg = MslTgRt<ftz_rt::FtzF32>;

namespace msl_ftz_ns {
using FtzF32 = ftz_rt::FtzF32;
template <typename To, typename From>
static inline To as_type(From v) {
    static_assert(sizeof(To) == sizeof(From), "as_type size mismatch");
    if constexpr (std::is_same_v<To, FtzF32> && std::is_same_v<From, uint32_t>) return FtzF32::from_bits(v);
    else if constexpr (std::is_same_v<To, uint32_t> && std::is_same_v<From, FtzF32>) return v.bits;
    else { To o; std::memcpy(&o, &v, sizeof(To)); return o; }
}
static inline FtzF32 fma(FtzF32 a, FtzF32 b, FtzF32 c) { return FtzF32::from_bits(ftz_rt::fl_fma(a.bits, b.bits, c.bits)); }
static inline FtzF32 fma(FtzF32 a, FtzF32 b, float c) { return fma(a, b, FtzF32(c)); }
MSL_DEFINE_COMMON_SHIM(FtzTg, FtzF32)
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

extern "C" {
void ftz_set_cfg(uint32_t packed) { ftz_rt::tl_cfg = ftz_rt::decode_cfg(packed); }
uint32_t ftz_f32_div(uint32_t ua, uint32_t ub) {
    return msl_ftz_ns::ampk_f32_div(ftz_rt::FtzF32::from_bits(ua), ftz_rt::FtzF32::from_bits(ub)).bits;
}
uint32_t ftz_f32_sqrt(uint32_t ux) { return msl_ftz_ns::ampk_f32_sqrt(ftz_rt::FtzF32::from_bits(ux)).bits; }
uint32_t ftz_fl_fma(uint32_t a, uint32_t b, uint32_t c) { return ftz_rt::fl_fma(a, b, c); }
uint32_t ftz_transport_canary(uint32_t packed, uint32_t u0, uint32_t u1, void *out8) {
    ftz_rt::tl_cfg = ftz_rt::decode_cfg(packed);
    ftz_rt::FtzF32 s0 = ftz_rt::FtzF32::from_bits(u0), s1(s0), s2;
    s2 = ftz_rt::FtzF32::from_bits(u1);
    ftz_rt::tl_cfg = ftz_rt::k_strict_cfg;
    uint32_t *o = (uint32_t *)out8; o[0] = s1.bits; o[1] = s2.bits;
    return (s1.bits == 0u && s2.bits == 0u) ? 0u : 1u;
}
void ftz_probe_math(uint32_t packed, void *ctrl, const void *in_u, void *out_u, const void *pa, uint32_t gx, uint32_t tx) {
    ftz_rt::FtzCfg cfg = ftz_rt::decode_cfg(packed);
    auto init = [&](int ph) {
        if (ph == 0) { ftz_rt::tl_cfg = cfg; ftz_rt::tl_subnormal_events = 0u; }
        else if (ftz_rt::tl_subnormal_events) ftz_rt::g_subnormal_events.fetch_add(ftz_rt::tl_subnormal_events);
    };
    ampk_mtl_probe_args pv = *(const ampk_mtl_probe_args *)pa;
    FtzTg::dispatch_1d(gx, tx, init, [&](uint32_t g, uint32_t t, uint32_t n) {
        msl_ftz_ns::ampk_k_probe_math((uint8_t *)ctrl, (const uint32_t *)in_u, (uint32_t *)out_u, pv, g, t, n);
    });
}
void ftz_dispatch_op(uint32_t packed, uint32_t kind, void *slab, const void *wb, const void *aux,
                     const void *a, uint32_t gx, uint32_t gy, uint32_t tx) {
    ftz_rt::FtzCfg cfg = ftz_rt::decode_cfg(packed);
    auto init = [&](int ph) {
        if (ph == 0) { ftz_rt::tl_cfg = cfg; ftz_rt::tl_subnormal_events = 0u; }
        else if (ftz_rt::tl_subnormal_events) ftz_rt::g_subnormal_events.fetch_add(ftz_rt::tl_subnormal_events);
    };
    MSL_DISPATCH_OP_BODY(FtzTg, msl_ftz_ns, init, kind, (uint8_t *)slab, (const uint8_t *)wb,
                         (const uint8_t *)aux, (const ampk_mtl_op_args *)a, gx, gy, tx);
}
uint64_t ftz_subnormal_events(void) { return ftz_rt::g_subnormal_events.load(); }
void ftz_reset_subnormal_events(void) { ftz_rt::g_subnormal_events.store(0u); }
uint32_t ftz_divergences(void) { return FtzTg::g_divergences.load(); }
}
