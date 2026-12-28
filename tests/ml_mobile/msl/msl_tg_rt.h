/* Native lane synchronization and Metal SIMD intrinsics for the test harness. */
#ifndef AMPK_MSL_TG_RT_H
#define AMPK_MSL_TG_RT_H

#include "msl_barrier_native.h"
#include "msl_ftz_native.h"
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
#include "ampk_metal_abi.h"
}

// cfg bit 0 enables strict arithmetic; bit 9 selects signed zero.
struct MslSoftwarePolicy { uint64_t events; uint32_t cfg; };
static_assert(offsetof(MslSoftwarePolicy, cfg) == 8, "software policy ABI");
static thread_local MslSoftwarePolicy msl_policy{0, 513u};
static thread_local uint64_t msl_events = 0;
#ifdef MSL_SOFTWARE_FTZ
static constexpr bool msl_software_ftz = true;
static float msl_transport(float x) { return ampk_bits_f32(msl_ftz_transport(msl_policy.cfg, ampk_f32_bits(x))); }
static float msl_binary(float x, float y, int op) {
    return ampk_bits_f32(msl_ftz_binop(msl_policy.cfg, ampk_f32_bits(x), ampk_f32_bits(y), op, &msl_events));
}
static inline bool msl_compare(float x, float y, int op) {
    return msl_ftz_compare(msl_policy.cfg, ampk_f32_bits(x), ampk_f32_bits(y), op, &msl_events);
}
#else
static inline float msl_transport(float x) { return x; }
static constexpr bool msl_software_ftz = false;
#endif

struct MslTgRt {
    std::mutex mu;
    std::condition_variable cv;
    uint32_t total, barriers[9 * 3] = {};
    uint64_t group_events = 0;
    int launch = 0;
    bool diverged = false;
    float vals[256], sums[8];
    int ivals[256];
    explicit MslTgRt(uint32_t tx) : total(tx) {}

    inline static thread_local MslTgRt *lane_group;
    inline static thread_local uint32_t lane_id;
    inline static std::atomic<uint32_t> divergences{0};

    void mark_diverged() { diverged = true; ++divergences; }

    void wait(uint32_t scope, uint32_t count) {
        std::unique_lock<std::mutex> lock(mu);
        if (diverged) return;
        const auto gen = barriers[scope * 3u + 1u];
        const auto action = msl_barrier_arrive(barriers, scope, count);
        if (action < 0) mark_diverged();
        if (action) { cv.notify_all(); return; }
        auto status = [&] { return msl_barrier_status(barriers, scope, gen); };
        cv.wait(lock, [&] { return diverged || status() != gen; });
        if (!diverged && status() < 0) { mark_diverged(); cv.notify_all(); }
    }

    void exit_lane() {
        std::lock_guard<std::mutex> lock(mu);
        if constexpr (msl_software_ftz) group_events += msl_events;
        if (msl_barrier_exit(barriers, (lane_id >> 5) + 1u)) mark_diverged();
        cv.notify_all();
    }

    template <typename Fn>
    static void dispatch(uint32_t gx, uint32_t gy, uint32_t tx, Fn fn) {
        if (!tx || tx > 256u) { std::fprintf(stderr, "[FAIL] invalid threadgroup width %u\n", tx); std::abort(); }
        const auto cfg = msl_policy.cfg;
        for (uint32_t y = 0; y < gy; ++y) for (uint32_t x = 0; x < gx; ++x) {
            MslTgRt group(tx);
            std::vector<std::thread> lanes;
            // Release lanes only once the launch succeeds, or join them all before failing.
            int launch = 1;
            try {
                lanes.reserve(tx);
                for (uint32_t t = 0; t < tx; ++t) lanes.emplace_back([&, t] {
                    {
                        std::unique_lock<std::mutex> lock(group.mu);
                        group.cv.wait(lock, [&] { return group.launch != 0; });
                        if (group.launch < 0) return;
                    }
                    lane_group = &group;
                    lane_id = t;
                    if constexpr (msl_software_ftz) msl_policy.cfg = cfg;
                    fn(x, y, t);
                    group.exit_lane();
                });
            } catch (...) { launch = -1; }
            {
                std::lock_guard<std::mutex> lock(group.mu);
                group.launch = launch;
            }
            group.cv.notify_all();
            for (auto &lane : lanes) lane.join();
            if constexpr (msl_software_ftz) msl_policy.events += group.group_events;
            if (launch < 0) {
                std::fprintf(stderr, "[FAIL] threadgroup launch failed after %zu of %u lanes\n", lanes.size(), tx);
                std::abort();
            }
        }
    }
};

namespace msl_host {
using uchar = uint8_t;
using ushort = uint16_t;
using uint = uint32_t;
using ulong = uint64_t;
using atomic_uint = std::atomic<uint32_t>;
struct uint2 { uint x, y; };
enum class mem_flags { mem_none, mem_device, mem_threadgroup };
using std::atomic_load_explicit;
using std::atomic_store_explicit;
using std::atomic_compare_exchange_weak_explicit;
using std::memory_order_relaxed;

static inline void threadgroup_barrier(mem_flags) {
    auto &group = *MslTgRt::lane_group;
    group.wait(0, group.total);
}
static inline void simdgroup_barrier(mem_flags = mem_flags::mem_none) {
    auto &group = *MslTgRt::lane_group;
    const auto scope = (MslTgRt::lane_id >> 5) + 1u;
    if (scope * 32u > group.total) {
        std::fprintf(stderr, "[FAIL] incomplete SIMD group %u in %u lanes\n", scope, group.total);
        std::abort();
    }
    group.wait(scope, 32u);
}

template <typename T>
static inline T simd_shuffle_xor(T v, ushort mask) {
    auto &group = *MslTgRt::lane_group;
    auto &values = [&]() -> auto & {
        if constexpr (std::is_same_v<T, float>) return group.vals;
        else return group.ivals;
    }();
    const auto lane = MslTgRt::lane_id;
    if constexpr (std::is_same_v<T, float>) values[lane] = msl_transport(v);
    else values[lane] = v;
    simdgroup_barrier();
    T out = values[lane ^ (mask & 31u)];
    simdgroup_barrier();
    if constexpr (std::is_same_v<T, float>) return msl_transport(out);
    else return out;
}

static inline float simd_sum(float v) {
    auto &group = *MslTgRt::lane_group;
    const auto lane = MslTgRt::lane_id, sg = lane >> 5;
    group.vals[lane] = msl_transport(v);
    simdgroup_barrier();
    if ((lane & 31u) == 0) {
        float scratch[32];
        group.sums[sg] = msl_tg_sum(group.vals + lane, scratch, msl_policy.cfg, &msl_events);
    }
    simdgroup_barrier();
    return msl_transport(group.sums[sg]);
}

struct simdgroup_float8x8 { float v[64]; };
template <typename T, int R, int C>
static inline simdgroup_float8x8 make_filled_simdgroup_matrix(T val) {
    static_assert(R == 8 && C == 8);
    simdgroup_float8x8 out;
    msl_tg_fill(out.v, val, msl_policy.cfg);
    return out;
}
static inline void simdgroup_load(simdgroup_float8x8 &out, const float *src, ulong stride) {
    msl_tg_copy(out.v, 8, src, stride, msl_policy.cfg);
}
static inline void simdgroup_store(const simdgroup_float8x8 &src, float *out, ulong stride) {
    if ((MslTgRt::lane_id & 31u) == 0) msl_tg_copy(out, stride, src.v, 8, msl_policy.cfg);
}
static inline void simdgroup_multiply_accumulate(simdgroup_float8x8 &out, const simdgroup_float8x8 &a,
                                                 const simdgroup_float8x8 &b, const simdgroup_float8x8 &c) {
    float scratch[64];
    msl_tg_mma(out.v, a.v, b.v, c.v, scratch, msl_policy.cfg, &msl_events);
}

} /* namespace msl_host */

#define MSL_DISPATCH_OP_BODY(NS, kind, slab, wb, aux, a, gx, gy, tx) do { \
    if ((kind) > 10u) break; \
    ampk_mtl_op_args av = *(a); \
    MslTgRt::dispatch(gx, (kind) < 9u ? 1u : (gy), tx, [&](uint32_t g, uint32_t y, uint32_t t) { \
        const uint32_t s = t >> 5, l = t & 31u; \
        switch (kind) { \
        case 0: NS::ampk_k_embed(slab, wb, aux, av, g, t, tx); break; \
        case 1: NS::ampk_k_quant_a8(slab, wb, aux, av, g, t, tx); break; \
        case 2: NS::ampk_k_norm(slab, wb, aux, av, g, t, tx); break; \
        case 3: NS::ampk_k_head_rmsnorm(slab, wb, aux, av, g, t, tx); break; \
        case 4: NS::ampk_k_elem(slab, wb, aux, av, g, t, tx); break; \
        case 5: NS::ampk_k_rope(slab, wb, aux, av, g, t, tx); break; \
        case 6: NS::ampk_k_kv_write(slab, wb, aux, av, g, t, tx); break; \
        case 7: NS::ampk_k_attn(slab, wb, aux, av, g, t, tx, s, l); break; \
        case 8: NS::ampk_k_argmax(slab, wb, aux, av, g, t, tx); break; \
        case 9: NS::ampk_k_matmul_decode(slab, wb, aux, av, NS::uint2{g, y}, t, s, l, NS::uint2{tx, 1u}); break; \
        case 10: NS::ampk_k_matmul_prefill(slab, wb, aux, av, NS::uint2{g, y}, t, s, l); break; \
        default: break; \
        } \
    }); \
} while (0)

extern "C" {
uint32_t msl_c_div_strict(uint32_t a, uint32_t b) { volatile float va = ampk_bits_f32(a), vb = ampk_bits_f32(b); return ampk_f32_bits(va / vb); }
uint32_t msl_c_f32_to_f16(uint32_t u) { return (uint32_t)ampk_f32_to_f16(ampk_bits_f32(u)); }
uint32_t msl_c_f16_to_f32(uint32_t h) { return ampk_f32_bits(ampk_f16_to_f32((uint16_t)h)); }
uint32_t msl_c_silu_f32(uint32_t u) { return ampk_f32_bits(ampk_silu_f32(ampk_bits_f32(u))); }
uint32_t msl_c_fmax(uint32_t a, uint32_t b) { return ampk_f32_bits(ampk_fmax(ampk_bits_f32(a), ampk_bits_f32(b))); }
uint32_t msl_c_sum_f32(const void *p, uint64_t n) { return ampk_f32_bits(ampk_sum_f32((const float *)p, (size_t)n)); }
uint32_t msl_c_sum_sq_f32(const void *p, uint64_t n) { return ampk_f32_bits(ampk_sum_sq_f32((const float *)p, (size_t)n)); }
uint32_t msl_c_dot_f16_f32(const void *k, const void *q, uint64_t n) { return ampk_f32_bits(ampk_dot_f16_f32((const uint8_t *)k, (const float *)q, (size_t)n)); }
void msl_c_q4k_sc_m(const void *p, uint32_t idx, void *out8) { int32_t *o = (int32_t *)out8; ampk_q4_k_decode_sc_m((const uint8_t *)p, idx, &o[0], &o[1]); }
}

#endif /* AMPK_MSL_TG_RT_H */
