/* Shared threadgroup/simdgroup runtime template & C-ABI scalar oracle wrappers for Pure-Alien
 * MSL emulator suites (rt_msl_cpu_emu.aln, rt_msl_ftz_emu.aln, rt_msl_mxcsr_smoke.aln). */
#ifndef AMPK_MSL_TG_RT_H
#define AMPK_MSL_TG_RT_H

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

extern "C" {
#include "ampk_math.h"
#include "ampk_metal.h"
#include "ampk_metal_abi.h"
#include "ampk_rt_internal.h"
}

static_assert(sizeof(ampk_mtl_op_args) == 144u && offsetof(ampk_mtl_op_args, status_off) == 0u &&
              offsetof(ampk_mtl_op_args, in0_off) == 8u && offsetof(ampk_mtl_op_args, in1_off) == 16u &&
              offsetof(ampk_mtl_op_args, out_off) == 24u && offsetof(ampk_mtl_op_args, wq_off) == 32u &&
              offsetof(ampk_mtl_op_args, ws_off) == 40u && offsetof(ampk_mtl_op_args, aux_off) == 48u &&
              offsetof(ampk_mtl_op_args, kv_base_off) == 56u && offsetof(ampk_mtl_op_args, kv_side_stride) == 64u &&
              offsetof(ampk_mtl_op_args, kv_head_stride) == 72u && offsetof(ampk_mtl_op_args, in0_stride) == 80u &&
              offsetof(ampk_mtl_op_args, in1_stride) == 84u && offsetof(ampk_mtl_op_args, out_stride) == 88u &&
              offsetof(ampk_mtl_op_args, op) == 92u && offsetof(ampk_mtl_op_args, flags) == 96u &&
              offsetof(ampk_mtl_op_args, n_rows) == 100u && offsetof(ampk_mtl_op_args, pos) == 104u &&
              offsetof(ampk_mtl_op_args, dim0) == 108u && offsetof(ampk_mtl_op_args, dim1) == 112u &&
              offsetof(ampk_mtl_op_args, dim2) == 116u && offsetof(ampk_mtl_op_args, dt) == 120u &&
              offsetof(ampk_mtl_op_args, layout) == 124u && offsetof(ampk_mtl_op_args, kv_row_bytes) == 128u &&
              offsetof(ampk_mtl_op_args, f0) == 132u,
              "ampk_mtl_op_args ABI pin");

template <typename F>
struct MslTgRt {
    struct TgState {
        std::mutex mu;
        std::condition_variable cv;
        uint32_t total = 0u, arrived = 0u, exited = 0u, gen = 0u;
        bool diverged = false;
        uint32_t simd_arr[8] = {}, simd_gen[8] = {}, simd_exited[8] = {};
        F simd_vals[256];
        F simd_res[8];
        int simd_ivals[256] = {};
    };
    inline static thread_local TgState *tl_tg = nullptr;
    inline static thread_local uint32_t tl_tid = 0u;
    inline static std::atomic<uint32_t> g_divergences{0u};

    static void barrier_wait(TgState *st) {
        std::unique_lock<std::mutex> lk(st->mu);
        if (st->diverged) return;
        if (st->exited > 0u) { st->diverged = true; g_divergences.fetch_add(1u); st->cv.notify_all(); return; }
        uint32_t my_gen = st->gen;
        if (++st->arrived == st->total) { st->arrived = 0u; st->gen++; st->cv.notify_all(); }
        else {
            st->cv.wait(lk, [&] { return st->gen != my_gen || st->diverged || st->exited > 0u; });
            if (st->exited > 0u && !st->diverged && st->gen == my_gen) {
                st->diverged = true; g_divergences.fetch_add(1u); st->cv.notify_all();
            }
        }
    }

    static void simd_barrier_wait(TgState *st, uint32_t sg) {
        if (sg >= 8u || (sg + 1u) * 32u > st->total) {
            std::fprintf(stderr, "[FAIL] simd_barrier_wait partial/bad sg=%u total=%u\n", sg, st->total);
            std::abort();
        }
        std::unique_lock<std::mutex> lk(st->mu);
        if (st->diverged) return;
        if (st->simd_exited[sg] > 0u) { st->diverged = true; g_divergences.fetch_add(1u); st->cv.notify_all(); return; }
        uint32_t my_gen = st->simd_gen[sg];
        if (++st->simd_arr[sg] == 32u) { st->simd_arr[sg] = 0u; st->simd_gen[sg]++; st->cv.notify_all(); }
        else {
            st->cv.wait(lk, [&] { return st->simd_gen[sg] != my_gen || st->diverged || st->simd_exited[sg] > 0u; });
            if (st->simd_exited[sg] > 0u && !st->diverged && st->simd_gen[sg] == my_gen) {
                st->diverged = true; g_divergences.fetch_add(1u); st->cv.notify_all();
            }
        }
    }

    static void lane_exit(TgState *st, uint32_t sg) {
        std::unique_lock<std::mutex> lk(st->mu);
        st->exited++; st->simd_exited[sg]++;
        if (st->arrived > 0u || st->simd_arr[sg] > 0u) { st->diverged = true; g_divergences.fetch_add(1u); }
        st->cv.notify_all();
    }

    static F do_simd_shuffle_xor(F v, uint16_t mask) {
        TgState *st = tl_tg;
        uint32_t sg = tl_tid >> 5, lane = tl_tid & 31u;
        st->simd_vals[sg * 32u + lane] = v;
        simd_barrier_wait(st, sg);
        F r = st->simd_vals[sg * 32u + (lane ^ (mask & 31u))];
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

    static F do_simd_sum(F v) {
        TgState *st = tl_tg;
        uint32_t sg = tl_tid >> 5, lane = tl_tid & 31u;
        st->simd_vals[sg * 32u + lane] = v;
        simd_barrier_wait(st, sg);
        if (lane == 0u) {
            F buf[32];
            for (int i = 0; i < 32; i++) buf[i] = st->simd_vals[sg * 32u + (uint32_t)i];
            for (int step = 16; step >= 1; step >>= 1)
                for (int i = 0; i < step; i++) buf[i] = buf[i] + buf[i + step];
            st->simd_res[sg] = buf[0];
        }
        simd_barrier_wait(st, sg);
        return st->simd_res[sg];
    }

    /* Launch tx lanes of one threadgroup. Every lane waits on a launch gate until all tx std::thread objects
     * exist, so a construction failure never strands started lanes inside a barrier waiting for missing lanes:
     * the gate flips to abort, already-started lanes return without touching st, all are joined, and the
     * suite fails closed. */
    template <typename Lane>
    static void run_group(uint32_t tx, Lane lane) {
        std::mutex gmu;
        std::condition_variable gcv;
        int gate = 0; /* 0 = wait, 1 = run, 2 = abort */
        std::vector<std::thread> ths;
        bool launched = true;
        try {
            ths.reserve(tx);
            for (uint32_t t = 0u; t < tx; t++) {
                ths.emplace_back([&, t]() {
                    {
                        std::unique_lock<std::mutex> lk(gmu);
                        gcv.wait(lk, [&] { return gate != 0; });
                        if (gate != 1) return;
                    }
                    lane(t);
                });
            }
        } catch (...) {
            launched = false;
        }
        {
            std::lock_guard<std::mutex> lk(gmu);
            gate = launched ? 1 : 2;
        }
        gcv.notify_all();
        for (auto &th : ths) th.join();
        if (!launched) {
            std::fprintf(stderr, "[FAIL] threadgroup launch failed after %zu of %u lanes\n", ths.size(), tx);
            std::abort();
        }
    }

    template <typename InitFn, typename Fn>
    __attribute__((noinline))
    static void dispatch_1d(uint32_t gx, uint32_t tx, InitFn init_fn, Fn fn) {
        if (tx == 0u || tx > 256u) { std::fprintf(stderr, "[FAIL] dispatch_1d tx=%u\n", tx); std::abort(); }
        for (uint32_t g = 0u; g < gx; g++) {
            TgState st; st.total = tx;
            run_group(tx, [&, g](uint32_t t) {
                tl_tg = &st; tl_tid = t;
                init_fn(0);
                fn(g, t, tx);
                init_fn(1);
                lane_exit(&st, t >> 5);
            });
        }
    }

    template <typename InitFn, typename Fn>
    __attribute__((noinline))
    static void dispatch_2d(uint32_t gx, uint32_t gy, uint32_t tx, InitFn init_fn, Fn fn) {
        if (tx == 0u || tx > 256u) { std::fprintf(stderr, "[FAIL] dispatch_2d tx=%u\n", tx); std::abort(); }
        for (uint32_t y = 0u; y < gy; y++) {
            for (uint32_t x = 0u; x < gx; x++) {
                TgState st; st.total = tx;
                run_group(tx, [&, x, y](uint32_t t) {
                    tl_tg = &st; tl_tid = t;
                    init_fn(0);
                    fn(x, y, t, t >> 5, t & 31u, tx);
                    init_fn(1);
                    lane_exit(&st, t >> 5);
                });
            }
        }
    }
};

#define MSL_DEFINE_COMMON_SHIM(RT, FT) \
    using uchar = uint8_t; using ushort = uint16_t; using uint = uint32_t; using ulong = uint64_t; \
    using atomic_uint = std::atomic<uint32_t>; struct uint2 { uint x, y; }; \
    enum class mem_flags { mem_none = 0, mem_device = 1, mem_threadgroup = 2 }; \
    constexpr std::memory_order memory_order_relaxed = std::memory_order_relaxed; \
    static inline uint atomic_load_explicit(const atomic_uint *p, std::memory_order mo) { return p->load(mo); } \
    static inline void atomic_store_explicit(atomic_uint *p, uint v, std::memory_order mo) { p->store(v, mo); } \
    static inline bool atomic_compare_exchange_weak_explicit(atomic_uint *p, uint *e, uint d, \
        std::memory_order s, std::memory_order f) { return p->compare_exchange_weak(*e, d, s, f); } \
    static inline void threadgroup_barrier(mem_flags) { RT::barrier_wait(RT::tl_tg); } \
    static inline void simdgroup_barrier(mem_flags) { RT::simd_barrier_wait(RT::tl_tg, RT::tl_tid >> 5); } \
    static inline FT simd_sum(FT v) { return RT::do_simd_sum(v); } \
    static inline FT simd_shuffle_xor(FT v, ushort m) { return RT::do_simd_shuffle_xor(v, m); } \
    static inline int simd_shuffle_xor(int v, ushort m) { return RT::do_simd_shuffle_xor_i(v, m); } \
    struct simdgroup_float8x8 { FT v[64]; }; \
    template <typename T, int R, int C> \
    static inline simdgroup_float8x8 make_filled_simdgroup_matrix(T val) { \
        simdgroup_float8x8 m; for (int i = 0; i < R * C; i++) m.v[i] = val; return m; \
    } \
    static inline void simdgroup_load(simdgroup_float8x8 &m, const FT *src, ulong st) { \
        for (int r = 0; r < 8; r++) for (int c = 0; c < 8; c++) m.v[r * 8 + c] = src[(size_t)r * st + (size_t)c]; \
    } \
    static inline void simdgroup_multiply_accumulate(simdgroup_float8x8 &d, const simdgroup_float8x8 &a, \
                                                     const simdgroup_float8x8 &b, const simdgroup_float8x8 &c) { \
        simdgroup_float8x8 o = c; \
        for (int r = 0; r < 8; r++) for (int col = 0; col < 8; col++) { \
            FT acc = o.v[r * 8 + col]; \
            for (int k = 0; k < 8; k++) acc = acc + (a.v[r * 8 + k] * b.v[k * 8 + col]); \
            o.v[r * 8 + col] = acc; \
        } \
        d = o; \
    } \
    static inline void simdgroup_store(const simdgroup_float8x8 &m, FT *dst, ulong st) { \
        if ((RT::tl_tid & 31u) == 0u) \
            for (int r = 0; r < 8; r++) for (int c = 0; c < 8; c++) dst[(size_t)r * st + (size_t)c] = m.v[r * 8 + c]; \
    }

#define MSL_DISPATCH_OP_BODY(RT, NS, INIT, kind, slab, wb, aux, a, gx, gy, tx) do { \
    ampk_mtl_op_args av = *(a); \
    auto d1 = [&](auto fn) { RT::dispatch_1d(gx, tx, INIT, fn); }; \
    auto d2 = [&](auto fn) { RT::dispatch_2d(gx, gy, tx, INIT, fn); }; \
    switch (kind) { \
    case 0: d1([&](uint32_t g, uint32_t t, uint32_t p) { NS::ampk_k_embed(slab, wb, aux, av, g, t, p); }); break; \
    case 1: d1([&](uint32_t g, uint32_t t, uint32_t p) { NS::ampk_k_quant_a8(slab, wb, aux, av, g, t, p); }); break; \
    case 2: d1([&](uint32_t g, uint32_t t, uint32_t p) { NS::ampk_k_norm(slab, wb, aux, av, g, t, p); }); break; \
    case 3: d1([&](uint32_t g, uint32_t t, uint32_t p) { NS::ampk_k_head_rmsnorm(slab, wb, aux, av, g, t, p); }); break; \
    case 4: d1([&](uint32_t g, uint32_t t, uint32_t p) { NS::ampk_k_elem(slab, wb, aux, av, g, t, p); }); break; \
    case 5: d1([&](uint32_t g, uint32_t t, uint32_t p) { NS::ampk_k_rope(slab, wb, aux, av, g, t, p); }); break; \
    case 6: d1([&](uint32_t g, uint32_t t, uint32_t p) { NS::ampk_k_kv_write(slab, wb, aux, av, g, t, p); }); break; \
    case 7: d1([&](uint32_t g, uint32_t t, uint32_t p) { NS::ampk_k_attn(slab, wb, aux, av, g, t, p, t >> 5, t & 31u); }); break; \
    case 8: d1([&](uint32_t g, uint32_t t, uint32_t p) { NS::ampk_k_argmax(slab, wb, aux, av, g, t, p); }); break; \
    case 9: d2([&](uint32_t x, uint32_t y, uint32_t t, uint32_t s, uint32_t l, uint32_t p) { \
        NS::ampk_k_matmul_decode(slab, wb, aux, av, NS::uint2{x, y}, t, s, l, NS::uint2{p, 1u}); }); break; \
    case 10: d2([&](uint32_t x, uint32_t y, uint32_t t, uint32_t s, uint32_t l, uint32_t) { \
        NS::ampk_k_matmul_prefill(slab, wb, aux, av, NS::uint2{x, y}, t, s, l); }); break; \
    default: break; \
    } \
} while (0)

#if defined(MSL_BRIDGE_COMMON_IMPL)
extern "C" {
void *msl_calloc(uint64_t n) { return std::calloc(1u, (size_t)n); }
void msl_free(void *p) { std::free(p); }
void msl_memset(void *p, int32_t v, uint64_t n) { std::memset(p, v, (size_t)n); }
void msl_memcpy(void *d, const void *s, uint64_t n) { std::memcpy(d, s, (size_t)n); }
int32_t msl_memcmp(const void *a, const void *b, uint64_t n) { return std::memcmp(a, b, (size_t)n); }
uint32_t msl_c_fmaf(uint32_t a, uint32_t b, uint32_t c) { return ampk_f32_bits(std::fmaf(ampk_bits_f32(a), ampk_bits_f32(b), ampk_bits_f32(c))); }
uint32_t msl_c_div_strict(uint32_t a, uint32_t b) { volatile float va = ampk_bits_f32(a), vb = ampk_bits_f32(b); return ampk_f32_bits(va / vb); }
uint32_t msl_c_sqrt_f32(uint32_t x) { return ampk_f32_bits(ampk_sqrt_f32(ampk_bits_f32(x))); }
uint32_t msl_c_f32_to_f16(uint32_t u) { return (uint32_t)ampk_f32_to_f16(ampk_bits_f32(u)); }
uint32_t msl_c_f16_to_f32(uint32_t h) { return ampk_f32_bits(ampk_f16_to_f32((uint16_t)h)); }
uint32_t msl_c_silu_f32(uint32_t u) { return ampk_f32_bits(ampk_silu_f32(ampk_bits_f32(u))); }
uint32_t msl_c_gelu_f32(uint32_t u, uint32_t v) { return ampk_f32_bits(ampk_gelu_f32(ampk_bits_f32(u), v)); }
uint32_t msl_c_expdiff_f32(uint32_t a, uint32_t b) { return ampk_f32_bits(ampk_expdiff_f32(ampk_bits_f32(a), ampk_bits_f32(b))); }
uint32_t msl_c_fmax(uint32_t a, uint32_t b) { return ampk_f32_bits(ampk_fmax(ampk_bits_f32(a), ampk_bits_f32(b))); }
uint32_t msl_c_sum_f32(const void *p, uint64_t n) { return ampk_f32_bits(ampk_sum_f32((const float *)p, (size_t)n)); }
uint32_t msl_c_sum_sq_f32(const void *p, uint64_t n) { return ampk_f32_bits(ampk_sum_sq_f32((const float *)p, (size_t)n)); }
uint32_t msl_c_dot_f16_f32(const void *k, const void *q, uint64_t n) { return ampk_f32_bits(ampk_dot_f16_f32((const uint8_t *)k, (const float *)q, (size_t)n)); }
void msl_c_q4k_sc_m(const void *p, uint32_t idx, void *out8) { int32_t *o = (int32_t *)out8; ampk_q4_k_decode_sc_m((const uint8_t *)p, idx, &o[0], &o[1]); }
void msl_c_probe_p5(void *out) { ampk_metal_probe_ftz_p5((uint32_t *)out); }
void msl_c_probe_vecs(void *x, void *y, void *w, void *b, void *wq, void *ct, void *st) {
    ampk_metal_probe_ftz_vectors((float *)x, (float *)y, (float *)w, (float *)b, (uint8_t *)wq, (float *)ct, (float *)st);
}
void msl_c_probe_kv_row(uint32_t pos, int32_t q8, void *kv, void *vv) { ampk_metal_probe_ftz_kv_row(pos, q8, (float *)kv, (float *)vv); }
int32_t msl_c_quant_a8_32(const void *x, uint64_t k, void *o) { return (int32_t)ampk_quant_a8_32_scalar((const float *)x, (size_t)k, (uint8_t *)o); }
int32_t msl_c_quant_a8_256(const void *x, uint64_t k, void *o) { return (int32_t)ampk_quant_a8_256_scalar((const float *)x, (size_t)k, (uint8_t *)o); }
uint32_t msl_c_dot_q4_0(const void *w, const void *a, uint64_t nb) { return ampk_f32_bits(ampk_dot_q4_0_a8_32_scalar((const uint8_t *)w, (const uint8_t *)a, (size_t)nb)); }
uint32_t msl_c_dot_q8_0(const void *w, const void *a, uint64_t nb) { return ampk_f32_bits(ampk_dot_q8_0_a8_32_scalar((const uint8_t *)w, (const uint8_t *)a, (size_t)nb)); }
uint32_t msl_c_dot_q4_k(const void *w, const void *a, uint64_t nb) { return ampk_f32_bits(ampk_dot_q4_k_a8_256_scalar((const uint8_t *)w, (const uint8_t *)a, (size_t)nb)); }
uint32_t msl_c_dot_q6_k(const void *w, const void *a, uint64_t nb) { return ampk_f32_bits(ampk_dot_q6_k_a8_256_scalar((const uint8_t *)w, (const uint8_t *)a, (size_t)nb)); }
uint32_t msl_c_cos_f32(uint32_t u) { return ampk_f32_bits(std::cos(ampk_bits_f32(u))); }
uint32_t msl_c_sin_f32(uint32_t u) { return ampk_f32_bits(std::sin(ampk_bits_f32(u))); }
}
#endif /* MSL_BRIDGE_COMMON_IMPL */

#endif /* AMPK_MSL_TG_RT_H */
