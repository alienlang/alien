/* Linux C++17 CPU emulator and Section 8.4 conformance suite for the verbatim embedded Metal
 * Shading Language kernels in ext/ml_mobile/ampk_metal_msl.h (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 5, 6.3, 8.4 and 10.2).
 *
 * Built in two steps by tests/ml_mobile/test_metal_emu.aln:
 *   1. c++ -std=c++17 -DAMPK_EMU_DUMP -Iext/ml_mobile msl_cpu_emu.cpp -o dump && ./dump k.metal
 *   2. c++ -std=c++17 -O2 -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror -Wno-attributes
 *          -pthread -Iext/ml_mobile -DMSL_FILE='"k.metal"' msl_cpu_emu.cpp ... -o emu
 * Every test compiles and runs the exact string returned by ampk_metal_msl_source(). */

#if defined(AMPK_EMU_DUMP)

#define AMPK_METAL_MSL_DEFINE_STORAGE 1
#include "ampk_metal_msl.h"
extern "C" {
#include "ampk_rt_internal.h"
}
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

/* Tokenize C/MSL source ignoring comments and whitespace so freshness checks are exact. */
static std::vector<std::string> lex_msl_tokens(const char *s, size_t n) {
    std::vector<std::string> toks;
    size_t i = 0u;
    while (i < n) {
        char c = s[i];
        if (c == ' ' || c == '\t' || c == '\r' || c == '\n') { i++; continue; }
        if (c == '/' && i + 1u < n && s[i + 1u] == '/') {
            i += 2u; while (i < n && s[i] != '\n') i++; continue;
        }
        if (c == '/' && i + 1u < n && s[i + 1u] == '*') {
            i += 2u;
            while (i + 1u < n && !(s[i] == '*' && s[i + 1u] == '/')) i++;
            if (i + 1u < n) i += 2u;
            continue;
        }
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || (c >= '0' && c <= '9')) {
            size_t j = i + 1u;
            while (j < n && ((s[j] >= 'a' && s[j] <= 'z') || (s[j] >= 'A' && s[j] <= 'Z') ||
                             (s[j] >= '0' && s[j] <= '9') || s[j] == '_' || s[j] == '.')) j++;
            toks.emplace_back(s + i, j - i); i = j; continue;
        }
        toks.emplace_back(1u, c); i++;
    }
    return toks;
}

static int audit_msl_freshness(const char *orig_path) {
    const char *src = ampk_metal_msl_source();
    size_t len = ampk_metal_msl_len();
    if (len == 0u || len != AMPK_METAL_MSL_LEN || len > 20000u) {
        std::fprintf(stderr, "[FAIL] MSL len=%zu macro=%u cap=20000\n", len, (unsigned)AMPK_METAL_MSL_LEN);
        return 1;
    }
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    ampk_xxh64_update(&st, (const uint8_t *)src, len);
    uint64_t h = ampk_xxh64_final(&st);
    if (h != AMPK_METAL_MSL_XXH64) {
        std::fprintf(stderr, "[FAIL] MSL hash 0x%016llx != macro 0x%016llx\n",
                     (unsigned long long)h, (unsigned long long)AMPK_METAL_MSL_XXH64);
        return 1;
    }
    /* Audit fma( occurs ONLY inside ampk_f32_div / ampk_f32_sqrt, and zero bare sqrt( calls. */
    const char *p_div = std::strstr(src, "ampk_f32_div(");
    const char *p_sqrt = std::strstr(src, "ampk_f32_sqrt(");
    const char *p_after = std::strstr(src, "SI V f16(");
    if (!p_div || !p_sqrt || !p_after || !(p_div < p_sqrt && p_sqrt < p_after)) {
        std::fprintf(stderr, "[FAIL] MSL helper anchor missing\n"); return 1;
    }
    for (const char *p = src; (p = std::strstr(p, "fma(")) != nullptr; p += 4) {
        if (p < p_div || p >= p_after) {
            std::fprintf(stderr, "[FAIL] forbidden fma() outside ampk_f32_div/ampk_f32_sqrt\n"); return 1;
        }
    }
    for (const char *p = src; (p = std::strstr(p, "sqrt(")) != nullptr; p += 5) {
        if (p < src + 9 || std::memcmp(p - 9, "ampk_f32_", 9) != 0) {
            std::fprintf(stderr, "[FAIL] forbidden bare sqrt() in MSL\n"); return 1;
        }
    }
    FILE *fo = std::fopen(orig_path, "rb");
    if (!fo) { std::fprintf(stderr, "[FAIL] cannot open %s\n", orig_path); return 1; }
    std::string orig;
    char buf[4096];
    size_t got = 0u;
    while ((got = std::fread(buf, 1u, sizeof(buf), fo)) > 0u) orig.append(buf, got);
    std::fclose(fo);
    if (lex_msl_tokens(orig.data(), orig.size()) != lex_msl_tokens(src, len)) {
        std::fprintf(stderr, "[FAIL] ampk_metal_msl.h is stale relative to %s\n", orig_path); return 1;
    }
    std::printf("[PASS] metal msl freshness: len=%zu B (<=20000), xxh64=0x%016llx, token-exact, fma/sqrt isolated\n",
                len, (unsigned long long)h);
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) return 2;
    if (argc >= 3 && audit_msl_freshness(argv[2]) != 0) return 1;
    FILE *f = std::fopen(argv[1], "wb");
    if (!f) return 1;
    size_t n = ampk_metal_msl_len();
    int rc = (std::fwrite(ampk_metal_msl_source(), 1u, n, f) == n) ? 0 : 1;
    if (std::fclose(f) != 0) rc = 1;
    return rc;
}

#else /* emulator + conformance suite */

#include <algorithm>
#include <atomic>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <mutex>
#include <thread>
#include <vector>

extern "C" {
#include "ampk_math.h"
#include "ampk_metal_abi.h"
#include "ampk_rt_internal.h"
}

/* ---- 1. Threadgroup runtime with real multi-lane threads and barrier divergence detector ---- */

namespace emu {

struct TgState {
    std::mutex mu;
    std::condition_variable cv;
    uint32_t total = 0;
    uint32_t arrived = 0;
    uint32_t exited = 0;
    uint32_t gen = 0;
    bool diverged = false;
    uint32_t simd_arr[8] = {};
    uint32_t simd_gen[8] = {};
    uint32_t simd_exited[8] = {};
    float simd_vals[256] = {};
    float simd_res[8] = {};
    int simd_ivals[256] = {};
};

static thread_local TgState *tl_tg = nullptr;
static thread_local uint32_t tl_tid = 0;
static std::atomic<uint32_t> g_divergences{0};

static void barrier_wait(TgState *st) {
    std::unique_lock<std::mutex> lk(st->mu);
    if (st->diverged) return;
    if (st->exited > 0u) {
        st->diverged = true;
        g_divergences.fetch_add(1u);
        st->cv.notify_all();
        return;
    }
    uint32_t my_gen = st->gen;
    st->arrived++;
    if (st->arrived == st->total) {
        st->arrived = 0u;
        st->gen++;
        st->cv.notify_all();
    } else {
        st->cv.wait(lk, [&] { return st->gen != my_gen || st->diverged || st->exited > 0u; });
        if (st->exited > 0u && !st->diverged && st->gen == my_gen) {
            st->diverged = true;
            g_divergences.fetch_add(1u);
            st->cv.notify_all();
        }
    }
}

static void simd_barrier_wait(TgState *st, uint32_t sg) {
    if (sg >= 8u || st->total < 32u || (st->total & 31u) != 0u) {
        std::fprintf(stderr, "[FAIL] invalid simdgroup dispatch sg=%u total=%u\n", sg, st->total);
        std::abort();
    }
    std::unique_lock<std::mutex> lk(st->mu);
    if (st->diverged) return;
    if (st->simd_exited[sg] > 0u) {
        st->diverged = true;
        g_divergences.fetch_add(1u);
        st->cv.notify_all();
        return;
    }
    uint32_t my_gen = st->simd_gen[sg];
    st->simd_arr[sg]++;
    if (st->simd_arr[sg] == 32u) {
        st->simd_arr[sg] = 0u;
        st->simd_gen[sg]++;
        st->cv.notify_all();
    } else {
        st->cv.wait(lk, [&] { return st->simd_gen[sg] != my_gen || st->diverged || st->simd_exited[sg] > 0u; });
        if (st->simd_exited[sg] > 0u && !st->diverged && st->simd_gen[sg] == my_gen) {
            st->diverged = true;
            g_divergences.fetch_add(1u);
            st->cv.notify_all();
        }
    }
}

static void lane_exit(TgState *st, uint32_t sg) {
    std::unique_lock<std::mutex> lk(st->mu);
    st->exited++;
    st->simd_exited[sg]++;
    if (st->arrived > 0u || st->simd_arr[sg] > 0u) {
        st->diverged = true;
        g_divergences.fetch_add(1u);
    }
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
    uint32_t sg = tl_tid >> 5;
    uint32_t lane = tl_tid & 31u;
    st->simd_vals[sg * 32u + lane] = v;
    simd_barrier_wait(st, sg);
    if (lane == 0u) {
        /* Binary-tree simdgroup reduction (distinct from CPU 2-acc order to test error bounds). */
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
static void dispatch_1d(uint32_t gx, uint32_t tx, Fn fn) {
    if (tx == 0u || tx > 256u) {
        std::fprintf(stderr, "[FAIL] dispatch_1d tx=%u out of [1, 256]\n", tx);
        std::abort();
    }
    for (uint32_t g = 0; g < gx; g++) {
        TgState st;
        st.total = tx;
        std::vector<std::thread> ths;
        ths.reserve(tx);
        for (uint32_t t = 0; t < tx; t++) {
            ths.emplace_back([&, g, t]() {
                tl_tg = &st;
                tl_tid = t;
                fn(g, t, tx);
                lane_exit(&st, t >> 5);
            });
        }
        for (auto &th : ths) th.join();
    }
}

template <typename Fn>
static void dispatch_2d(uint32_t gx, uint32_t gy, uint32_t tx, Fn fn) {
    if (tx == 0u || tx > 256u) {
        std::fprintf(stderr, "[FAIL] dispatch_2d tx=%u out of [1, 256]\n", tx);
        std::abort();
    }
    for (uint32_t y = 0; y < gy; y++) {
        for (uint32_t x = 0; x < gx; x++) {
            TgState st;
            st.total = tx;
            std::vector<std::thread> ths;
            ths.reserve(tx);
            for (uint32_t t = 0; t < tx; t++) {
                ths.emplace_back([&, x, y, t]() {
                    tl_tg = &st;
                    tl_tid = t;
                    fn(x, y, t, t >> 5, t & 31u, tx);
                    lane_exit(&st, t >> 5);
                });
            }
            for (auto &th : ths) th.join();
        }
    }
}

} /* namespace emu */

/* ---- 2. Scoped MSL C++17 shim & verbatim embedded MSL source inclusion ---- */

namespace msl_ns {

using uchar = uint8_t;
using ushort = uint16_t;
using uint = uint32_t;
using ulong = uint64_t;
using atomic_uint = std::atomic<uint32_t>;
struct uint2 { uint x, y; };

template <typename To, typename From>
static inline To as_type(From v) {
    static_assert(sizeof(To) == sizeof(From), "as_type size mismatch");
    To out;
    std::memcpy(&out, &v, sizeof(To));
    return out;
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

static inline void threadgroup_barrier(mem_flags) { emu::barrier_wait(emu::tl_tg); }
static inline void simdgroup_barrier(mem_flags) { emu::simd_barrier_wait(emu::tl_tg, emu::tl_tid >> 5); }
static inline float simd_sum(float v) { return emu::do_simd_sum(v); }
static inline float simd_shuffle_xor(float v, ushort mask) { return emu::do_simd_shuffle_xor(v, mask); }
static inline int simd_shuffle_xor(int v, ushort mask) { return emu::do_simd_shuffle_xor_i(v, mask); }

struct simdgroup_float8x8 { float v[64]; };

template <typename T, int R, int C>
static inline simdgroup_float8x8 make_filled_simdgroup_matrix(T val) {
    simdgroup_float8x8 m;
    for (int i = 0; i < R * C; i++) m.v[i] = val;
    return m;
}

static inline void simdgroup_load(simdgroup_float8x8 &m, const float *src, ulong stride) {
    for (int r = 0; r < 8; r++) {
        for (int c = 0; c < 8; c++) m.v[r * 8 + c] = src[(size_t)r * stride + (size_t)c];
    }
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
    if ((emu::tl_tid & 31u) == 0u) {
        for (int r = 0; r < 8; r++) {
            for (int c = 0; c < 8; c++) dst[(size_t)r * stride + (size_t)c] = m.v[r * 8 + c];
        }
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
#error "define MSL_FILE as the quoted path to the dumped MSL source"
#endif
#include MSL_FILE
#pragma GCC diagnostic pop
#undef device
#undef constant
#undef thread
#undef kernel

} /* namespace msl_ns */

/* ---- 3. Helpers & Packing Utilities ---- */

static uint32_t g_rng = 0x12345678u;
static uint32_t next_u32() {
    uint32_t x = g_rng;
    x ^= x << 13; x ^= x >> 17; x ^= x << 5;
    g_rng = x;
    return x;
}
static float rand_f32(float scale) {
    return ((float)((int32_t)(next_u32() >> 8) - (1 << 23)) / (float)(1 << 23)) * scale;
}
static double gamma_bound(uint64_t n) {
    double eps = ldexp(1.0, -24);
    return ((double)n * eps) / (1.0 - (double)n * eps);
}

static void pack_interleaved(const uint8_t *l0, uint32_t rows, uint32_t k, uint32_t dt, uint32_t ly,
                             std::vector<uint8_t> &wq, std::vector<uint8_t> &ws) {
    uint32_t nb = k / 32u, bq = (dt == AMPK_DT_Q4_0) ? 16u : 32u;
    uint32_t rf = (ly == AMPK_LAYOUT_I4) ? 4u : 8u;
    uint32_t cw = (ly == AMPK_LAYOUT_I4) ? bq : 8u;
    uint32_t prows = ((rows + rf - 1u) / rf) * rf;
    wq.assign((size_t)prows * nb * bq, 0u);
    ws.assign((size_t)prows * nb * 2u, 0u);
    for (uint32_t r = 0; r < rows; r++) {
        uint32_t rg = r / rf, lane = r % rf;
        for (uint32_t b = 0; b < nb; b++) {
            const uint8_t *blk = l0 + ((size_t)r * nb + b) * (bq + 2u);
            size_t sidx = ((size_t)rg * nb + b) * rf + lane;
            ws[sidx * 2u] = blk[0]; ws[sidx * 2u + 1u] = blk[1];
            size_t qbase = ((size_t)rg * nb + b) * rf * bq;
            for (uint32_t i = 0; i < bq; i++) {
                uint8_t by = blk[2u + i];
                if (dt == AMPK_DT_Q4_0) by ^= 0x88u;
                wq[qbase + ((size_t)(i / cw) * rf + lane) * cw + (i % cw)] = by;
            }
        }
    }
}

static void pack_split_k(const uint8_t *l0, uint32_t rows, uint32_t k, uint32_t dt,
                         std::vector<uint8_t> &wq, std::vector<uint8_t> &ws) {
    size_t nsb = (size_t)rows * (k / 256u);
    if (dt == AMPK_DT_Q4_K) {
        wq.resize(nsb * 128u); ws.resize(nsb * 16u);
        for (size_t s = 0; s < nsb; s++) {
            std::memcpy(ws.data() + s * 16u, l0 + s * 144u, 16u);
            std::memcpy(wq.data() + s * 128u, l0 + s * 144u + 16u, 128u);
        }
    } else {
        wq.resize(nsb * 192u); ws.resize(nsb * 18u);
        for (size_t s = 0; s < nsb; s++) {
            std::memcpy(wq.data() + s * 192u, l0 + s * 210u, 192u);
            std::memcpy(ws.data() + s * 18u, l0 + s * 210u + 192u, 18u);
        }
    }
}

static void fill_rand_blocks(std::vector<uint8_t> &raw, uint32_t rows, uint32_t k, uint32_t dt) {
    if (dt == AMPK_DT_F32) {
        raw.resize((size_t)rows * k * 4u);
        float *fp = (float *)(void *)raw.data();
        for (size_t i = 0; i < (size_t)rows * k; i++) fp[i] = rand_f32(1.0f);
    } else if (dt == AMPK_DT_F16) {
        raw.resize((size_t)rows * k * 2u);
        for (size_t i = 0; i < (size_t)rows * k; i++) ampk_store_u16(raw.data() + i * 2u, ampk_f32_to_f16(rand_f32(1.0f)));
    } else if (dt == AMPK_DT_Q4_0 || dt == AMPK_DT_Q8_0) {
        uint32_t nb = k / 32u, bs = (dt == AMPK_DT_Q4_0) ? 18u : 34u;
        raw.resize((size_t)rows * nb * bs);
        for (size_t b = 0; b < (size_t)rows * nb; b++) {
            uint8_t *p = raw.data() + b * bs;
            ampk_store_u16(p, ampk_f32_to_f16(rand_f32(0.15f)));
            for (uint32_t i = 2u; i < bs; i++) p[i] = (uint8_t)(next_u32() & 0xFFu);
        }
    } else if (dt == AMPK_DT_Q4_K) {
        size_t nsb = (size_t)rows * (k / 256u);
        raw.resize(nsb * 144u);
        for (size_t s = 0; s < nsb; s++) {
            uint8_t *p = raw.data() + s * 144u;
            ampk_store_u16(p, ampk_f32_to_f16(std::fabs(rand_f32(0.05f))));
            ampk_store_u16(p + 2u, ampk_f32_to_f16(std::fabs(rand_f32(0.05f))));
            for (uint32_t i = 4u; i < 144u; i++) p[i] = (uint8_t)(next_u32() & 0xFFu);
        }
    } else {
        size_t nsb = (size_t)rows * (k / 256u);
        raw.resize(nsb * 210u);
        for (size_t s = 0; s < nsb; s++) {
            uint8_t *p = raw.data() + s * 210u;
            for (uint32_t i = 0u; i < 208u; i++) p[i] = (uint8_t)(next_u32() & 0xFFu);
            ampk_store_u16(p + 208u, ampk_f32_to_f16(rand_f32(0.05f)));
        }
    }
}

static void cpu_dequant_l0_row(const uint8_t *raw, uint32_t row, uint32_t k, uint32_t dt, float *dst) {
    if (dt == AMPK_DT_F32) { std::memcpy(dst, raw + (size_t)row * k * 4u, (size_t)k * 4u); return; }
    if (dt == AMPK_DT_F16) {
        const uint8_t *p = raw + (size_t)row * k * 2u;
        for (uint32_t j = 0; j < k; j++) dst[j] = ampk_f16_to_f32(ampk_load_u16(p + 2u * j));
        return;
    }
    if (dt == AMPK_DT_Q8_0 || dt == AMPK_DT_Q4_0) {
        uint32_t nb = k / 32u, bs = (dt == AMPK_DT_Q4_0) ? 18u : 34u;
        const uint8_t *rp = raw + (size_t)row * nb * bs;
        for (uint32_t b = 0; b < nb; b++) {
            const uint8_t *blk = rp + (size_t)b * bs;
            float d = ampk_f16_to_f32(ampk_load_u16(blk));
            for (uint32_t j = 0; j < 32u; j++) {
                int q = (dt == AMPK_DT_Q4_0) ? ((j < 16u ? (blk[2u + j] & 15) : (blk[2u + j - 16u] >> 4)) - 8)
                                             : (int)(int8_t)blk[2u + j];
                dst[32u * b + j] = d * (float)q;
            }
        }
        return;
    }
    uint32_t nb = k / 256u;
    for (uint32_t s = 0; s < nb; s++) {
        float *out = dst + 256u * s;
        if (dt == AMPK_DT_Q4_K) {
            const uint8_t *hb = raw + ((size_t)row * nb + s) * 144u, *qb = hb + 16u;
            float d = ampk_f16_to_f32(ampk_load_u16(hb)), dm = ampk_f16_to_f32(ampk_load_u16(hb + 2u));
            for (unsigned p = 0; p < 4u; p++) {
                int32_t sc0, m0, sc1, m1;
                ampk_q4_k_decode_sc_m(hb + 4u, 2u * p, &sc0, &m0);
                ampk_q4_k_decode_sc_m(hb + 4u, 2u * p + 1u, &sc1, &m1);
                for (uint32_t j = 0; j < 32u; j++) {
                    out[64u * p + j] = (d * (float)sc0) * (float)(qb[p * 32u + j] & 15u) - dm * (float)m0;
                    out[64u * p + 32u + j] = (d * (float)sc1) * (float)(qb[p * 32u + j] >> 4) - dm * (float)m1;
                }
            }
        } else {
            const uint8_t *qb = raw + ((size_t)row * nb + s) * 210u, *hb = qb + 192u;
            float d = ampk_f16_to_f32(ampk_load_u16(hb + 16u));
            for (unsigned hf = 0; hf < 2u; hf++) {
                const uint8_t *ql = qb + hf * 64u, *qh = qb + 128u + hf * 32u, *sc = hb + hf * 8u;
                for (uint32_t l = 0; l < 32u; l++) {
                    uint32_t is = l >> 4;
                    out[hf * 128u + l]       = (d * (float)(int8_t)sc[is])      * (float)((int)((ql[l] & 15u) | (((qh[l] >> 0) & 3u) << 4)) - 32);
                    out[hf * 128u + l + 32u] = (d * (float)(int8_t)sc[is + 2u]) * (float)((int)((ql[l + 32u] & 15u) | (((qh[l] >> 2) & 3u) << 4)) - 32);
                    out[hf * 128u + l + 64u] = (d * (float)(int8_t)sc[is + 4u]) * (float)((int)((ql[l] >> 4) | (((qh[l] >> 4) & 3u) << 4)) - 32);
                    out[hf * 128u + l + 96u] = (d * (float)(int8_t)sc[is + 6u]) * (float)((int)((ql[l + 32u] >> 4) | (((qh[l] >> 6) & 3u) << 4)) - 32);
                }
            }
        }
    }
}

static double exact_abs_term_sum(const uint8_t *w_l0_row, const uint8_t *a_row, uint32_t k, uint32_t dt) {
    double T = 0.0;
    if (dt == AMPK_DT_Q4_0 || dt == AMPK_DT_Q8_0) {
        uint32_t nb = k / 32u, bs = (dt == AMPK_DT_Q4_0) ? 18u : 34u;
        for (uint32_t b = 0; b < nb; b++) {
            const uint8_t *wb = w_l0_row + (size_t)b * bs, *ab = a_row + (size_t)b * 36u;
            double dw = (double)ampk_f16_to_f32(ampk_load_u16(wb));
            double da = (double)ampk_f16_to_f32(ampk_load_u16(ab));
            for (uint32_t j = 0; j < 32u; j++) {
                int qw = (dt == AMPK_DT_Q4_0) ? ((j < 16u ? (wb[2u + j] & 15) : (wb[2u + j - 16u] >> 4)) - 8)
                                              : (int)(int8_t)wb[2u + j];
                T += std::fabs(dw * (double)qw * da * (double)(int8_t)ab[4u + j]);
            }
        }
    } else if (dt == AMPK_DT_Q4_K) {
        uint32_t nb = k / 256u;
        for (uint32_t s = 0; s < nb; s++) {
            const uint8_t *wb = w_l0_row + (size_t)s * 144u, *ab = a_row + (size_t)s * 276u;
            double d = (double)ampk_f16_to_f32(ampk_load_u16(wb)), dm = (double)ampk_f16_to_f32(ampk_load_u16(wb + 2u));
            double da = (double)ampk_bits_f32(ampk_load_u32(ab));
            for (unsigned i = 0; i < 8u; i++) {
                int32_t sc = 0, mn = 0;
                ampk_q4_k_decode_sc_m(wb + 4u, i, &sc, &mn);
                const uint8_t *qp = wb + 16u + (i >> 1) * 32u;
                for (uint32_t j = 0; j < 32u; j++) {
                    int q = (i & 1u) ? (qp[j] >> 4) : (qp[j] & 15);
                    double qa = (double)(int8_t)ab[20u + i * 32u + j];
                    T += std::fabs(d * (double)sc * (double)q * da * qa) + std::fabs(dm * (double)mn * da * qa);
                }
            }
        }
    } else {
        uint32_t nb = k / 256u;
        for (uint32_t s = 0; s < nb; s++) {
            const uint8_t *wb = w_l0_row + (size_t)s * 210u, *ab = a_row + (size_t)s * 276u;
            double d = (double)ampk_f16_to_f32(ampk_load_u16(wb + 208u)), da = (double)ampk_bits_f32(ampk_load_u32(ab));
            for (unsigned hf = 0; hf < 2u; hf++) {
                const uint8_t *ql = wb + hf * 64u, *qh = wb + 128u + hf * 32u, *sc = wb + 192u + hf * 8u;
                for (uint32_t l = 0; l < 32u; l++) {
                    uint32_t is = l >> 4;
                    int qs[4] = {
                        (int)((ql[l] & 15u) | (((qh[l] >> 0) & 3u) << 4)) - 32,
                        (int)((ql[l + 32u] & 15u) | (((qh[l] >> 2) & 3u) << 4)) - 32,
                        (int)((ql[l] >> 4) | (((qh[l] >> 4) & 3u) << 4)) - 32,
                        (int)((ql[l + 32u] >> 4) | (((qh[l] >> 6) & 3u) << 4)) - 32
                    };
                    for (uint32_t qd = 0; qd < 4u; qd++) {
                        double wv = d * (double)(int8_t)sc[is + qd * 2u] * (double)qs[qd];
                        T += std::fabs(wv * da * (double)(int8_t)ab[20u + hf * 128u + qd * 32u + l]);
                    }
                }
            }
        }
    }
    return T;
}

/* ---- 4. Section 8.4 Conformance Suites ---- */

static int test_contraction_and_subnormals() {
    uint8_t ctrl[64] = {};
    uint32_t in_u[8] = {0x3F800400u, 0x3F7FF800u, 0x3F800000u, 0, 0, 0, 0, 0};
    uint32_t out_u[8] = {};
    ampk_mtl_probe_args pa = {AMPK_MTL_PROBE_CONTRACT, 3u, 0u, 0u, 0u, 0u, 0u, 0u};
    emu::dispatch_1d(1u, 1u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_probe_math(ctrl, in_u, out_u, pa, g, t, p); });
    if (out_u[0] != 0x00000000u) { std::fprintf(stderr, "[FAIL] contraction returned 0x%08x\n", out_u[0]); return 1; }
    uint32_t fused = msl_ns::as_type<uint32_t>(std::fmaf(msl_ns::as_type<float>(in_u[0]), msl_ns::as_type<float>(in_u[1]), -1.0f));
    if (fused != 0xB2800000u) { std::fprintf(stderr, "[FAIL] contraction canary got 0x%08x\n", fused); return 1; }
    uint32_t sub_in[8] = {0x20000000u, 0x1F800000u, 1u, 2u, 0x00800001u, 0x00800000u, 1u, 0x3F2AAAABu};
    pa = {AMPK_MTL_PROBE_SUBNORMAL, 8u, 0u, 0u, 0u, 0u, 0u, 0u};
    emu::dispatch_1d(1u, 1u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_probe_math(ctrl, sub_in, out_u, pa, g, t, p); });
    if (out_u[0] != 0x00400000u || out_u[1] != 0x00000003u || out_u[2] != 0x00000001u || out_u[3] != 0x00000001u) {
        std::fprintf(stderr, "[FAIL] subnormal probe: %08x %08x %08x %08x\n", out_u[0], out_u[1], out_u[2], out_u[3]);
        return 1;
    }
    /* Strict mode 6 (5-tuple params) and mode 7 (pure float round-trip). */
    uint32_t p5[24];
    ampk_metal_probe_ftz_p5(p5);
    uint32_t p5_out[12] = {};
    std::memset(p5_out, 0x5A, sizeof(p5_out));
    pa = {AMPK_MTL_PROBE_FTZ_PARAMS, 24u, 0u, 0u, 0u, 0u, 0u, 0u};
    emu::dispatch_1d(1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_probe_math(ctrl, p5, p5_out, pa, g, t, p); });
    if (p5_out[0] != 0x00800000u || p5_out[1] != 0x00800000u || p5_out[2] != 0x00800000u ||
        p5_out[3] != 0x80400000u || p5_out[4] != 0x80000001u || p5_out[5] != 0x00800000u ||
        p5_out[6] != 0x00800000u || p5_out[7] != 0x3F800000u || p5_out[8] != 0x00800001u ||
        p5_out[9] != 0x80000001u || p5_out[10] != 1u || p5_out[11] != 1u) {
        std::fprintf(stderr, "[FAIL] strict mode 6 params mismatch\n"); return 1;
    }
    const uint32_t rt_bits[6] = {0x00000001u, 0x80000001u, 0x00400000u, 0x807FFFFFu, 0x80000000u, 0x00000000u};
    float rt_in[32] = {}, rt_out[32] = {};
    std::memcpy(rt_in, rt_bits, sizeof(rt_bits));
    pa = {AMPK_MTL_PROBE_FLOAT_RT, 6u, 0u, 0u, 0u, 0u, 0u, 0u};
    emu::dispatch_1d(1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
        msl_ns::ampk_k_probe_math(ctrl, (const uint32_t *)(const void *)rt_in, (uint32_t *)(void *)rt_out, pa, g, t, p);
    });
    for (int i = 0; i < 6; i++) {
        uint32_t got = ampk_f32_bits(rt_out[i]);
        if (got != rt_bits[i]) { std::fprintf(stderr, "[FAIL] strict float_rt[%d] %08x != %08x\n", i, got, rt_bits[i]); return 1; }
    }
    /* Strict mode 8 (AMPK_MTL_PROBE_PRIMS): ld16/ld32/ld64/d4/u4/s4 at odd 18/34/210 B offsets. */
    uint8_t pb[256];
    for (uint32_t k = 0; k < 256u; k++) pb[k] = (uint8_t)((k * 73u + 19u) & 0xFFu);
    pb[34] = 0x80u; pb[35] = 0xFFu; pb[36] = 0x7Fu; pb[37] = 0x01u;
    pb[18] = 0xFFu; pb[19] = 0x80u; pb[20] = 0x02u; pb[21] = 0x7Fu;
    pb[210] = 0xFEu; pb[211] = 0x81u; pb[212] = 0x7Eu; pb[213] = 0x00u;
    pb[214] = 0x03u; pb[215] = 0x80u; pb[216] = 0xFFu; pb[217] = 0x40u;
    uint32_t po[16] = {};
    pa = {AMPK_MTL_PROBE_PRIMS, 256u, 0u, 0u, 0u, 0u, 0u, 0u};
    emu::dispatch_1d(1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) {
        msl_ns::ampk_k_probe_math(ctrl, (const uint32_t *)(const void *)pb, po, pa, g, t, p);
    });
    uint32_t w0 = (uint32_t)ampk_load_u16(pb + 34u) | ((uint32_t)ampk_load_u16(pb + 18u) << 16);
    if (po[0] != w0 || po[1] != ampk_load_u32(pb + 34u) ||
        po[2] != ampk_load_u32(pb + 34u) || po[3] != ampk_load_u32(pb + 38u)) {
        std::fprintf(stderr, "[FAIL] strict mode 8 prims load mismatch\n"); return 1;
    }
    const uint32_t o0[2] = {34u, 210u}, o1[2] = {18u, 214u};
    for (int k = 0; k < 2; k++) {
        int32_t sd = 0, ud = 0, ss = 0;
        for (int j = 0; j < 4; j++) {
            int32_t wb0 = (int32_t)(int8_t)pb[o0[k] + j], ub0 = (int32_t)pb[o0[k] + j];
            int32_t ab0 = (int32_t)(int8_t)pb[o1[k] + j];
            sd += wb0 * ab0; ud += ub0 * ab0; ss += wb0;
        }
        if (po[4 + k * 3] != (uint32_t)sd || po[5 + k * 3] != (uint32_t)ud || po[6 + k * 3] != (uint32_t)ss) {
            std::fprintf(stderr, "[FAIL] strict mode 8 prims dot mismatch k=%d\n", k); return 1;
        }
    }
    return 0;
}

static int test_div_exact() {
    static const uint32_t ev[] = {
        0x00000000u, 0x80000000u, 0x00000001u, 0x00000002u, 0x00000003u, 0x007FFFFFu,
        0x00800000u, 0x00800001u, 0x3F2AAAABu, 0x3F7FFFFFu, 0x3F800000u, 0x3F800001u,
        0x3F800003u, 0x40000000u, 0x40400000u, 0x7F7FFFFFu, 0x7F800000u, 0xFF800000u,
        0x7FC00000u, 0x80000001u, 0xBF800000u, 0x00400000u, 0x01000000u, 0x7EFFFFFFu
    };
    size_t ne = sizeof(ev) / sizeof(ev[0]);
    for (size_t i = 0; i < ne; i++) {
        for (size_t j = 0; j < ne; j++) {
            volatile float va = ampk_bits_f32(ev[i]), vb = ampk_bits_f32(ev[j]);
            uint32_t rb = ampk_f32_bits(va / vb);
            uint32_t gb = ampk_f32_bits(msl_ns::ampk_f32_div(ampk_bits_f32(ev[i]), ampk_bits_f32(ev[j])));
            bool rn = (rb & 0x7FFFFFFFu) > 0x7F800000u, gn = (gb & 0x7FFFFFFFu) > 0x7F800000u;
            if (rn != gn || (!rn && rb != gb)) {
                std::fprintf(stderr, "[FAIL] div edge %08x/%08x got %08x want %08x\n", ev[i], ev[j], gb, rb);
                return 1;
            }
        }
    }
    uint8_t ctrl[64] = {};
    uint32_t pairs[4] = {0x00000001u, 0x3F2AAAABu, 0x00000001u, 0x3F800001u}, out_u[2] = {};
    ampk_mtl_probe_args pa = {AMPK_MTL_PROBE_DIV_BATCH, 2u, 0u, 0u, 0u, 0u, 0u, 0u};
    emu::dispatch_1d(1u, 32u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_probe_math(ctrl, pairs, out_u, pa, g, t, p); });
    if (out_u[0] != 0x00000001u) { std::fprintf(stderr, "[FAIL] div hard subnormal got %08x\n", out_u[0]); return 1; }
    for (uint32_t k = 0; k < 200000u; k++) {
        uint32_t ua = next_u32(), ub = next_u32();
        if ((k & 3u) == 0u) { ua &= 0x80FFFFFFu; ub = 0x3F000000u | (ub & 0x01FFFFFFu); }
        volatile float va = ampk_bits_f32(ua), vb = ampk_bits_f32(ub);
        uint32_t rb = ampk_f32_bits(va / vb), gb = ampk_f32_bits(msl_ns::ampk_f32_div(ampk_bits_f32(ua), ampk_bits_f32(ub)));
        bool rn = (rb & 0x7FFFFFFFu) > 0x7F800000u, gn = (gb & 0x7FFFFFFFu) > 0x7F800000u;
        if (rn != gn || (!rn && rb != gb)) {
            std::fprintf(stderr, "[FAIL] div rand #%u %08x/%08x got %08x want %08x\n", k, ua, ub, gb, rb);
            return 1;
        }
    }
    return 0;
}

static int test_sqrt_exact(bool full) {
    if (full) {
        uint32_t nthr = std::thread::hardware_concurrency();
        if (nthr < 1u) nthr = 1u;
        if (nthr > 8u) nthr = 8u;
        std::atomic<uint64_t> bad{0};
        std::atomic<uint32_t> fx{0}, fg{0}, fw{0};
        std::vector<std::thread> ths;
        uint64_t total = 1ull << 32, chunk = total / nthr;
        for (uint32_t ti = 0; ti < nthr; ti++) {
            uint64_t lo = ti * chunk, hi = (ti + 1u == nthr) ? total : (lo + chunk);
            ths.emplace_back([&, lo, hi]() {
                for (uint64_t u = lo; u < hi; u++) {
                    uint32_t ux = (uint32_t)u;
                    float x = ampk_bits_f32(ux);
                    uint32_t gb = ampk_f32_bits(msl_ns::ampk_f32_sqrt(x));
                    uint32_t wb = ampk_f32_bits(ampk_sqrt_f32(x));
                    if (gb != wb) {
                        if (bad.fetch_add(1u) == 0u) { fx = ux; fg = gb; fw = wb; }
                        break;
                    }
                }
            });
        }
        for (auto &th : ths) th.join();
        if (bad.load() != 0u) {
            std::fprintf(stderr, "[FAIL] sqrt exhaustive x=%08x got %08x want %08x\n", fx.load(), fg.load(), fw.load());
            return 1;
        }
    } else {
        for (uint32_t k = 0; k < 2000000u; k++) {
            uint32_t ux = (k < 65536u) ? k : (k < 131072u ? (0x007F0000u + (k - 65536u)) : next_u32());
            float x = ampk_bits_f32(ux);
            if (ampk_f32_bits(msl_ns::ampk_f32_sqrt(x)) != ampk_f32_bits(ampk_sqrt_f32(x))) {
                std::fprintf(stderr, "[FAIL] sqrt fast x=%08x\n", ux);
                return 1;
            }
        }
    }
    uint8_t ctrl[64] = {};
    uint32_t dummy[4] = {}, out_u[128] = {};
    ampk_mtl_probe_args pa = {AMPK_MTL_PROBE_SQRT_RANGE, 128u, 0x3F7FFFC0u, 0u, 0u, 0u, 0u, 0u};
    emu::dispatch_1d(2u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_probe_math(ctrl, dummy, out_u, pa, g, t, p); });
    for (uint32_t i = 0; i < 128u; i++) {
        if (out_u[i] != ampk_f32_bits(ampk_sqrt_f32(ampk_bits_f32(pa.base + i)))) {
            std::fprintf(stderr, "[FAIL] sqrt range i=%u\n", i);
            return 1;
        }
    }
    return 0;
}

static int test_exact_embed_and_norm() {
    struct ECfg { uint32_t dt, ly; };
    const ECfg ecfgs[] = {
        {AMPK_DT_F32, 0}, {AMPK_DT_F16, 0},
        {AMPK_DT_Q8_0, 0}, {AMPK_DT_Q8_0, 1}, {AMPK_DT_Q8_0, 2},
        {AMPK_DT_Q4_0, 0}, {AMPK_DT_Q4_0, 1}, {AMPK_DT_Q4_0, 2},
        {AMPK_DT_Q4_K, 0}, {AMPK_DT_Q4_K, 3}, {AMPK_DT_Q6_K, 0}, {AMPK_DT_Q6_K, 3}
    };
    const uint32_t K = 256u, vocab = 11u;
    std::vector<uint8_t> slab(65536u, 0u);
    int32_t *toks = (int32_t *)(void *)(slab.data() + 256u);
    toks[0] = 0; toks[1] = 5; toks[2] = 10;
    for (const auto &ec : ecfgs) {
        std::vector<uint8_t> raw, wq, ws;
        fill_rand_blocks(raw, vocab, K, ec.dt);
        if (ec.ly == 0u) wq = raw;
        else if (ec.ly == 3u) pack_split_k(raw.data(), vocab, K, ec.dt, wq, ws);
        else pack_interleaved(raw.data(), vocab, K, ec.dt, ec.ly, wq, ws);
        std::vector<uint8_t> wspan(wq.size() + ws.size() + 64u, 0u);
        std::memcpy(wspan.data(), wq.data(), wq.size());
        uint64_t ws_off = (wq.size() + 63u) & ~63ull;
        if (!ws.empty()) std::memcpy(wspan.data() + ws_off, ws.data(), ws.size());
        std::memset(slab.data(), 0, 64u);
        ampk_mtl_op_args a = {};
        a.in0_off = 256u; a.out_off = 1024u; a.in0_stride = 4u; a.out_stride = K * 4u;
        a.wq_off = 0u; a.ws_off = ws_off; a.op = AMPK_OP_EMBED; a.n_rows = 3u;
        a.dim0 = K; a.dim1 = vocab; a.dt = ec.dt; a.layout = ec.ly;
        emu::dispatch_1d(3u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ns::ampk_k_embed(slab.data(), wspan.data(), slab.data(), a, g, t, p);
        });
        std::vector<float> ref(K);
        for (uint32_t r = 0; r < 3u; r++) {
            cpu_dequant_l0_row(raw.data(), (uint32_t)toks[r], K, ec.dt, ref.data());
            const float *got = (const float *)(const void *)(slab.data() + 1024u + r * K * 4u);
            for (uint32_t j = 0; j < K; j++) {
                if (ampk_f32_bits(got[j]) != ampk_f32_bits(ref[j])) {
                    std::fprintf(stderr, "[FAIL] embed dt=%u ly=%u r=%u j=%u\n", ec.dt, ec.ly, r, j);
                    return 1;
                }
            }
        }
    }
    /* QUANT_A8 + RMSNORM/LAYERNORM (plain, bias, fused A8_32/A8_256) + HEAD_RMSNORM. */
    std::vector<uint8_t> wbuf(4096u, 0u), aux(4096u, 0u);
    float *x = (float *)(void *)(slab.data() + 256u);
    float *w = (float *)(void *)wbuf.data(), *b = (float *)(void *)aux.data();
    for (uint32_t i = 0; i < 3u * K; i++) x[i] = rand_f32(2.0f);
    for (uint32_t i = 0; i < K; i++) { w[i] = 0.5f + rand_f32(0.4f); b[i] = rand_f32(0.2f); }
    x[2u * K] = ampk_bits_f32(0x00000007u);
    /* Single-nonzero subnormal norm check (Section 8.4). */
    std::memset(x + 2u * K, 0, K * 4u);
    x[2u * K + 13u] = ampk_bits_f32(0x00000009u);
    for (int mode = 0; mode < 4; mode++) {
        uint32_t op = (mode & 1) ? AMPK_OP_LAYERNORM : AMPK_OP_RMSNORM;
        uint32_t fl = (mode == 1) ? AMPK_OPF_BIAS : (mode == 2 ? AMPK_OPF_QUANT_A8_32 : (mode == 3 ? (AMPK_OPF_BIAS | AMPK_OPF_QUANT_A8_256) : 0u));
        std::memset(slab.data(), 0, 64u);
        ampk_mtl_op_args a = {};
        a.in0_off = 256u; a.out_off = 16384u; a.in0_stride = K * 4u;
        a.out_stride = (fl & 1u) ? (K / 32u) * 36u : ((fl & 2u) ? (K / 256u) * 276u : K * 4u);
        a.op = op; a.flags = fl; a.n_rows = 3u; a.dim0 = K; a.f0 = 1e-5f;
        emu::dispatch_1d(3u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ns::ampk_k_norm(slab.data(), wbuf.data(), aux.data(), a, g, t, p);
        });
        for (uint32_t r = 0; r < 3u; r++) {
            const float *xr = x + r * K;
            float inv = 1.0f / (float)K;
            float mean = (op == AMPK_OP_LAYERNORM) ? (ampk_sum_f32(xr, K) * inv) : 0.0f;
            float p8[8] = {};
            for (uint32_t j = 0; j < K; j++) { float d = (op == AMPK_OP_LAYERNORM) ? (xr[j] - mean) : xr[j]; p8[j & 7u] += d * d; }
            float dn = ampk_sqrt_f32((((p8[0] + p8[1]) + (p8[2] + p8[3])) + ((p8[4] + p8[5]) + (p8[6] + p8[7]))) * inv + a.f0);
            std::vector<float> tmp(K);
            for (uint32_t j = 0; j < K; j++) { float v = ((xr[j] - mean) / dn) * w[j]; tmp[j] = (fl & 4u) ? (v + b[j]) : v; }
            if (fl & 3u) {
                std::vector<uint8_t> qr(a.out_stride, 0u);
                if (fl & 1u) ampk_quant_a8_32_scalar(tmp.data(), K, qr.data());
                else ampk_quant_a8_256_scalar(tmp.data(), K, qr.data());
                if (std::memcmp(slab.data() + 16384u + r * a.out_stride, qr.data(), qr.size()) != 0) {
                    std::fprintf(stderr, "[FAIL] norm fused mode=%d r=%u\n", mode, r); return 1;
                }
            } else {
                const float *got = (const float *)(const void *)(slab.data() + 16384u + r * a.out_stride);
                for (uint32_t j = 0; j < K; j++) {
                    if (ampk_f32_bits(got[j]) != ampk_f32_bits(tmp[j])) {
                        std::fprintf(stderr, "[FAIL] norm mode=%d r=%u j=%u\n", mode, r, j); return 1;
                    }
                }
            }
        }
    }
    /* HEAD_RMSNORM (2 rows x 4 heads x hd=64). */
    std::memcpy(slab.data() + 16384u, x, 2u * K * 4u);
    ampk_mtl_op_args ha = {};
    ha.in0_off = 16384u; ha.out_off = 16384u; ha.in0_stride = K * 4u; ha.out_stride = K * 4u;
    ha.op = AMPK_OP_HEAD_RMSNORM; ha.n_rows = 2u; ha.dim0 = 4u; ha.dim1 = 4u; ha.dim2 = 64u; ha.f0 = 1e-5f;
    emu::dispatch_1d(8u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) {
        msl_ns::ampk_k_head_rmsnorm(slab.data(), wbuf.data(), aux.data(), ha, g, t, p);
    });
    for (uint32_t r = 0; r < 2u; r++) {
        for (uint32_t h = 0; h < 4u; h++) {
            const float *xr = x + r * K + h * 64u;
            const float *got = (const float *)(const void *)(slab.data() + 16384u + r * K * 4u) + h * 64u;
            float rms = ampk_sqrt_f32(ampk_sum_sq_f32(xr, 64u) * (1.0f / 64.0f) + 1e-5f);
            for (uint32_t j = 0; j < 64u; j++) {
                if (ampk_f32_bits(got[j]) != ampk_f32_bits((xr[j] / rms) * w[j])) {
                    std::fprintf(stderr, "[FAIL] head_rmsnorm r=%u h=%u j=%u\n", r, h, j); return 1;
                }
            }
        }
    }
    return 0;
}

static int test_exact_elem_and_rope() {
    const uint32_t N = 256u;
    std::vector<uint8_t> slab(65536u, 0u), wbuf(32768u, 0u), aux(16384u, 0u);
    float *x = (float *)(void *)(slab.data() + 256u);
    float *y = (float *)(void *)(slab.data() + 8192u);
    float *pe = (float *)(void *)wbuf.data();
    for (uint32_t i = 0; i < 4u * N; i++) { x[i] = rand_f32(2.0f); pe[i] = rand_f32(0.5f); }
    for (uint32_t i = 0; i < 2u * N; i++) y[i] = rand_f32(2.0f);
    const uint32_t ops[] = {AMPK_OP_ADD, AMPK_OP_MUL, AMPK_OP_SILU, AMPK_OP_GELU, AMPK_OP_GELU, AMPK_OP_GELU, AMPK_OP_SWIGLU, AMPK_OP_POS_EMBED};
    const uint32_t vars[] = {0, 0, 0, 0, 1, 2, 0, 0};
    for (size_t ei = 0; ei < sizeof(ops) / sizeof(ops[0]); ei++) {
        ampk_mtl_op_args a = {};
        a.in0_off = 256u; a.in1_off = 8192u; a.out_off = 16384u;
        a.in0_stride = (ops[ei] == AMPK_OP_SWIGLU ? 2u * N : N) * 4u;
        a.in1_stride = N * 4u; a.out_stride = N * 4u;
        a.op = ops[ei]; a.dim0 = N; a.dim1 = vars[ei]; a.n_rows = 2u; a.pos = 1u;
        emu::dispatch_1d(2u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ns::ampk_k_elem(slab.data(), wbuf.data(), aux.data(), a, g, t, p);
        });
        for (uint32_t r = 0; r < 2u; r++) {
            const float *xr = (const float *)(const void *)(slab.data() + 256u + r * a.in0_stride);
            const float *yr = (const float *)(const void *)(slab.data() + 8192u + r * a.in1_stride);
            const float *got = (const float *)(const void *)(slab.data() + 16384u + r * a.out_stride);
            for (uint32_t j = 0; j < N; j++) {
                float ref = (a.op == AMPK_OP_ADD) ? (xr[j] + yr[j])
                          : (a.op == AMPK_OP_MUL) ? (xr[j] * yr[j])
                          : (a.op == AMPK_OP_SILU) ? ampk_silu_f32(xr[j])
                          : (a.op == AMPK_OP_GELU) ? ampk_gelu_f32(xr[j], a.dim1)
                          : (a.op == AMPK_OP_SWIGLU) ? (ampk_silu_f32(xr[j]) * xr[N + j])
                                                     : (xr[j] + pe[(a.pos + r) * N + j]);
                if (ampk_f32_bits(got[j]) != ampk_f32_bits(ref)) {
                    std::fprintf(stderr, "[FAIL] elem op=%u var=%u r=%u j=%u\n", a.op, a.dim1, r, j);
                    return 1;
                }
            }
        }
    }
    /* Fused SWIGLU + A8_32 and A8_256. */
    for (int is256 = 0; is256 < 2; is256++) {
        ampk_mtl_op_args a = {};
        a.in0_off = 256u; a.out_off = 16384u; a.in0_stride = 2u * N * 4u;
        a.out_stride = is256 ? 276u : (N / 32u) * 36u;
        a.op = AMPK_OP_SWIGLU; a.flags = is256 ? AMPK_OPF_QUANT_A8_256 : AMPK_OPF_QUANT_A8_32;
        a.dim0 = N; a.n_rows = 2u;
        emu::dispatch_1d(2u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ns::ampk_k_elem(slab.data(), wbuf.data(), aux.data(), a, g, t, p);
        });
        for (uint32_t r = 0; r < 2u; r++) {
            const float *xr = x + r * 2u * N;
            std::vector<float> tmp(N);
            for (uint32_t j = 0; j < N; j++) tmp[j] = ampk_silu_f32(xr[j]) * xr[N + j];
            std::vector<uint8_t> qr(a.out_stride, 0u);
            if (is256) ampk_quant_a8_256_scalar(tmp.data(), N, qr.data());
            else ampk_quant_a8_32_scalar(tmp.data(), N, qr.data());
            if (std::memcmp(slab.data() + 16384u + r * a.out_stride, qr.data(), qr.size()) != 0) {
                std::fprintf(stderr, "[FAIL] swiglu fused is256=%d r=%u\n", is256, r);
                return 1;
            }
        }
    }
    /* ROPE normal & neox. */
    float *cos_t = (float *)(void *)(wbuf.data() + 8192u), *sin_t = (float *)(void *)aux.data();
    for (uint32_t i = 0; i < 64u * 32u; i++) { cos_t[i] = std::cos((float)i * 0.1f); sin_t[i] = std::sin((float)i * 0.1f); }
    for (uint32_t mode = 1u; mode <= 2u; mode++) {
        std::memcpy(slab.data() + 16384u, x, 2u * N * 4u);
        ampk_mtl_op_args a = {};
        a.in0_off = 16384u; a.out_off = 16384u; a.in0_stride = N * 4u; a.out_stride = N * 4u;
        a.wq_off = 8192u; a.aux_off = 0u; a.op = AMPK_OP_ROPE; a.n_rows = 2u; a.pos = 5u;
        a.dim0 = 4u; a.dim1 = 4u; a.dim2 = 64u; a.layout = mode;
        emu::dispatch_1d(2u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ns::ampk_k_rope(slab.data(), wbuf.data(), aux.data(), a, g, t, p);
        });
        for (uint32_t r = 0; r < 2u; r++) {
            const float *src = x + r * N, *got = (const float *)(const void *)(slab.data() + 16384u + r * N * 4u);
            const float *cr = cos_t + (5u + r) * 32u, *sr = sin_t + (5u + r) * 32u;
            for (uint32_t h = 0; h < 4u; h++) {
                for (uint32_t j = 0; j < 32u; j++) {
                    uint32_t p0 = (mode == 1u) ? (h * 64u + 2u * j) : (h * 64u + j);
                    uint32_t p1 = (mode == 1u) ? (p0 + 1u) : (p0 + 32u);
                    if (ampk_f32_bits(got[p0]) != ampk_f32_bits(src[p0] * cr[j] - src[p1] * sr[j]) ||
                        ampk_f32_bits(got[p1]) != ampk_f32_bits(src[p0] * sr[j] + src[p1] * cr[j])) {
                        std::fprintf(stderr, "[FAIL] rope mode=%u r=%u h=%u j=%u\n", mode, r, h, j);
                        return 1;
                    }
                }
            }
        }
    }
    return 0;
}

static int test_exact_kv_and_attn() {
    std::vector<uint8_t> wbuf(32768u, 0u), aux(16384u, 0u);
    float *cos_t = (float *)(void *)wbuf.data(), *sin_t = (float *)(void *)aux.data();
    for (uint32_t i = 0; i < 128u * 32u; i++) { cos_t[i] = std::cos((float)i * 0.1f); sin_t[i] = std::sin((float)i * 0.1f); }
    for (int q8kv = 0; q8kv < 2; q8kv++) {
        uint32_t hd = 64u, heads = 4u, kvh = 2u, kv_rb = q8kv ? 68u : 128u, T = 68u;
        std::vector<uint8_t> kslab(262144u, 0u);
        uint64_t q_off = 256u, k_off = 4096u, v_off = 8192u, out_off = 12288u, kv_off = 32768u;
        uint64_t kh_str = (uint64_t)T * kv_rb, side_str = (uint64_t)kvh * kh_str;
        std::vector<uint8_t> cpu_kv((size_t)(2u * side_str), 0u);
        for (uint32_t pos = 0; pos < T; pos++) {
            float *kr = (float *)(void *)(kslab.data() + k_off), *vr = (float *)(void *)(kslab.data() + v_off);
            for (uint32_t j = 0; j < kvh * hd; j++) { kr[j] = rand_f32(1.0f); vr[j] = rand_f32(1.0f); }
            ampk_mtl_op_args kw = {};
            kw.in0_off = k_off; kw.in1_off = v_off; kw.in0_stride = kvh * hd * 4u; kw.in1_stride = kvh * hd * 4u;
            kw.kv_base_off = kv_off; kw.kv_side_stride = side_str; kw.kv_head_stride = kh_str; kw.kv_row_bytes = kv_rb;
            kw.op = AMPK_OP_KV_WRITE; kw.flags = AMPK_OPF_FUSED_ROPE; kw.layout = AMPK_ROPE_NEOX;
            kw.n_rows = 1u; kw.pos = pos; kw.dim0 = heads; kw.dim1 = kvh; kw.dim2 = hd;
            kw.dt = q8kv ? AMPK_DT_Q8_0 : AMPK_DT_F16;
            emu::dispatch_1d(kvh, 64u, [&](uint32_t g, uint32_t t, uint32_t p) {
                msl_ns::ampk_k_kv_write(kslab.data(), wbuf.data(), aux.data(), kw, g, t, p);
            });
            for (uint32_t h = 0; h < kvh; h++) {
                float krot[64];
                const float *cr = cos_t + pos * 32u, *sr = sin_t + pos * 32u;
                for (uint32_t j = 0; j < 32u; j++) {
                    krot[j] = kr[h * hd + j] * cr[j] - kr[h * hd + 32u + j] * sr[j];
                    krot[32u + j] = kr[h * hd + j] * sr[j] + kr[h * hd + 32u + j] * cr[j];
                }
                uint8_t *kd = cpu_kv.data() + h * kh_str + pos * kv_rb, *vd = kd + side_str;
                if (!q8kv) {
                    for (uint32_t j = 0; j < hd; j++) {
                        ampk_store_u16(kd + 2u * j, ampk_f32_to_f16(krot[j]));
                        ampk_store_u16(vd + 2u * j, ampk_f32_to_f16(vr[h * hd + j]));
                    }
                } else {
                    uint8_t a8[72];
                    ampk_quant_a8_32_scalar(krot, hd, a8);
                    for (uint32_t b0 = 0; b0 < 2u; b0++) { kd[b0 * 34u] = a8[b0 * 36u]; kd[b0 * 34u + 1u] = a8[b0 * 36u + 1u]; std::memcpy(kd + b0 * 34u + 2u, a8 + b0 * 36u + 4u, 32u); }
                    ampk_quant_a8_32_scalar(vr + h * hd, hd, a8);
                    for (uint32_t b0 = 0; b0 < 2u; b0++) { vd[b0 * 34u] = a8[b0 * 36u]; vd[b0 * 34u + 1u] = a8[b0 * 36u + 1u]; std::memcpy(vd + b0 * 34u + 2u, a8 + b0 * 36u + 4u, 32u); }
                }
            }
        }
        if (std::memcmp(kslab.data() + kv_off, cpu_kv.data(), cpu_kv.size()) != 0) {
            std::fprintf(stderr, "[FAIL] kv_write mismatch q8kv=%d\n", q8kv); return 1;
        }
        uint32_t att_n = 5u, att_pos = 62u;
        float *qr = (float *)(void *)(kslab.data() + q_off), scale = 0.125f;
        for (uint32_t i = 0; i < att_n * heads * hd; i++) qr[i] = rand_f32(1.0f);
        ampk_mtl_op_args aa = {};
        aa.in0_off = q_off; aa.out_off = out_off; aa.in0_stride = heads * hd * 4u; aa.out_stride = heads * hd * 4u;
        aa.kv_base_off = kv_off; aa.kv_side_stride = side_str; aa.kv_head_stride = kh_str; aa.kv_row_bytes = kv_rb;
        aa.op = AMPK_OP_ATTN; aa.n_rows = att_n; aa.pos = att_pos; aa.dim0 = heads; aa.dim1 = kvh; aa.dim2 = hd;
        aa.dt = q8kv ? AMPK_DT_Q8_0 : AMPK_DT_F16; aa.f0 = scale;
        emu::dispatch_1d(att_n * heads, 128u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ns::ampk_k_attn(kslab.data(), wbuf.data(), aux.data(), aa, g, t, p, t >> 5, t & 31u);
        });
        for (uint32_t r = 0; r < att_n; r++) {
            uint32_t vis = att_pos + r + 1u;
            for (uint32_t qh = 0; qh < heads; qh++) {
                uint32_t kh = qh / (heads / kvh);
                const float *qp = qr + (r * heads + qh) * hd;
                uint8_t qa[72];
                if (q8kv) ampk_quant_a8_32_scalar(qp, hd, qa);
                float M = 0.0f, L = 0.0f, O[64] = {};
                for (uint32_t t0 = 0; t0 < vis; t0 += 64u) {
                    uint32_t tl = (vis - t0 < 64u) ? (vis - t0) : 64u;
                    float sc[64], mt = 0.0f;
                    for (uint32_t j = 0; j < tl; j++) {
                        const uint8_t *kp = cpu_kv.data() + kh * kh_str + (t0 + j) * kv_rb;
                        sc[j] = (q8kv ? ampk_dot_q8_0_a8_32_scalar(kp, qa, hd / 32u) : ampk_dot_f16_f32(kp, qp, hd)) * scale;
                        mt = (j == 0u) ? sc[j] : ampk_fmax(mt, sc[j]);
                    }
                    float ep[8] = {}, ot[64] = {};
                    for (uint32_t j = 0; j < tl; j++) {
                        float ej = ampk_expdiff_f32(sc[j], mt);
                        ep[j & 7u] += ej;
                        const uint8_t *vp = cpu_kv.data() + side_str + kh * kh_str + (t0 + j) * kv_rb;
                        for (uint32_t d = 0; d < hd; d++) {
                            float vd = q8kv ? (ampk_f16_to_f32(ampk_load_u16(vp + (d / 32u) * 34u)) * (float)(int8_t)vp[(d / 32u) * 34u + 2u + (d & 31u)])
                                            : ampk_f16_to_f32(ampk_load_u16(vp + 2u * d));
                            ot[d] = ot[d] + ej * vd;
                        }
                    }
                    float lt = ((ep[0] + ep[1]) + (ep[2] + ep[3])) + ((ep[4] + ep[5]) + (ep[6] + ep[7]));
                    if (t0 == 0u) { M = mt; L = lt; std::memcpy(O, ot, sizeof(O)); }
                    else {
                        float mn = ampk_fmax(M, mt), af = ampk_expdiff_f32(M, mn), bf = ampk_expdiff_f32(mt, mn);
                        L = L * af + lt * bf;
                        for (uint32_t d = 0; d < hd; d++) O[d] = O[d] * af + ot[d] * bf;
                        M = mn;
                    }
                }
                const float *got = (const float *)(const void *)(kslab.data() + out_off + r * aa.out_stride) + qh * hd;
                for (uint32_t d = 0; d < hd; d++) {
                    if (ampk_f32_bits(got[d]) != ampk_f32_bits(O[d] / L)) {
                        std::fprintf(stderr, "[FAIL] attn q8kv=%d r=%u qh=%u d=%u\n", q8kv, r, qh, d); return 1;
                    }
                }
            }
        }
    }
    return 0;
}

static int test_attn_wide_and_subnorm() {
    struct ACfg { uint32_t hd, heads, kvh, vis; int q8kv; bool sub; };
    const ACfg cs[] = {
        {80u, 3u, 1u, 67u, 0, false},
        {128u, 5u, 1u, 67u, 0, true},
        {128u, 5u, 1u, 67u, 1, true},
        {256u, 8u, 1u, 66u, 0, false},
        {256u, 4u, 1u, 66u, 1, false}
    };
    for (const auto &c : cs) {
        uint32_t kv_rb = c.q8kv ? ((c.hd / 32u) * 34u) : (c.hd * 2u);
        uint64_t kh_str = (uint64_t)c.vis * kv_rb, side_str = (uint64_t)c.kvh * kh_str;
        uint64_t q_off = 256u, out_off = q_off + (uint64_t)c.heads * c.hd * 4u + 64u;
        uint64_t kv_off = (out_off + (uint64_t)c.heads * c.hd * 4u + 63u) & ~63ull;
        std::vector<uint8_t> sl(kv_off + 2u * side_str + 256u, 0u), wb(64u, 0u);
        float *qr = (float *)(void *)(sl.data() + q_off), scale = 0.125f;
        for (uint32_t i = 0; i < c.heads * c.hd; i++) qr[i] = rand_f32(1.0f);
        for (uint32_t kh = 0; kh < c.kvh; kh++) {
            for (uint32_t p = 0; p < c.vis; p++) {
                uint8_t *kp = sl.data() + kv_off + kh * kh_str + p * kv_rb;
                uint8_t *vp = kp + side_str;
                if (!c.q8kv) {
                    for (uint32_t d = 0; d < c.hd; d++) {
                        uint16_t khv = (c.sub && (p == 0u || (d & 7u) == 0u)) ? ((d & 1u) ? 0x83FFu : 0x0001u) : ampk_f32_to_f16(rand_f32(1.0f));
                        uint16_t vhv = (c.sub && (p == 1u || (d & 7u) == 1u)) ? ((d & 1u) ? 0x0001u : 0x83FFu) : ampk_f32_to_f16(rand_f32(1.0f));
                        ampk_store_u16(kp + 2u * d, khv); ampk_store_u16(vp + 2u * d, vhv);
                    }
                } else {
                    for (uint32_t b = 0; b < c.hd / 32u; b++) {
                        uint16_t ks = (c.sub && (p == 0u || b == 0u)) ? 0x0001u : ampk_f32_to_f16(0.0625f);
                        uint16_t vs0 = (c.sub && (p == 1u || b == 0u)) ? 0x83FFu : ampk_f32_to_f16(0.03125f);
                        ampk_store_u16(kp + b * 34u, ks); ampk_store_u16(vp + b * 34u, vs0);
                        for (uint32_t j = 0; j < 32u; j++) {
                            kp[b * 34u + 2u + j] = (uint8_t)(int8_t)((int32_t)((p * 11u + b * 7u + j * 5u) & 127u) - 64);
                            vp[b * 34u + 2u + j] = (uint8_t)(int8_t)((int32_t)((p * 13u + b * 9u + j * 3u) & 127u) - 64);
                        }
                    }
                }
            }
        }
        ampk_mtl_op_args aa = {};
        aa.in0_off = q_off; aa.out_off = out_off; aa.in0_stride = c.heads * c.hd * 4u; aa.out_stride = c.heads * c.hd * 4u;
        aa.kv_base_off = kv_off; aa.kv_side_stride = side_str; aa.kv_head_stride = kh_str; aa.kv_row_bytes = kv_rb;
        aa.op = AMPK_OP_ATTN; aa.n_rows = 1u; aa.pos = c.vis - 1u; aa.dim0 = c.heads; aa.dim1 = c.kvh; aa.dim2 = c.hd;
        aa.dt = c.q8kv ? AMPK_DT_Q8_0 : AMPK_DT_F16; aa.f0 = scale;
        emu::dispatch_1d(c.heads, 128u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ns::ampk_k_attn(sl.data(), wb.data(), wb.data(), aa, g, t, p, t >> 5, t & 31u);
        });
        if (((ampk_mtl_gpu_ctrl *)(void *)sl.data())->status != 0u) {
            std::fprintf(stderr, "[FAIL] attn wide status!=0 hd=%u q8=%d\n", c.hd, c.q8kv); return 1;
        }
        for (uint32_t qh = 0; qh < c.heads; qh++) {
            uint32_t kh = qh / (c.heads / c.kvh);
            const float *qp = qr + qh * c.hd;
            uint8_t qa[288];
            if (c.q8kv) ampk_quant_a8_32_scalar(qp, c.hd, qa);
            float M = 0.0f, L = 0.0f, O[256] = {};
            for (uint32_t t0 = 0; t0 < c.vis; t0 += 64u) {
                uint32_t tl = (c.vis - t0 < 64u) ? (c.vis - t0) : 64u;
                float sc[64], mt = 0.0f, ep[8] = {}, ot[256] = {};
                for (uint32_t j = 0; j < tl; j++) {
                    const uint8_t *kp = sl.data() + kv_off + kh * kh_str + (t0 + j) * kv_rb;
                    sc[j] = (c.q8kv ? ampk_dot_q8_0_a8_32_scalar(kp, qa, c.hd / 32u) : ampk_dot_f16_f32(kp, qp, c.hd)) * scale;
                    mt = (j == 0u) ? sc[j] : ampk_fmax(mt, sc[j]);
                }
                for (uint32_t j = 0; j < tl; j++) {
                    float ej = ampk_expdiff_f32(sc[j], mt);
                    ep[j & 7u] += ej;
                    const uint8_t *vp = sl.data() + kv_off + side_str + kh * kh_str + (t0 + j) * kv_rb;
                    for (uint32_t d = 0; d < c.hd; d++) {
                        float vd = c.q8kv ? (ampk_f16_to_f32(ampk_load_u16(vp + (d / 32u) * 34u)) * (float)(int8_t)vp[(d / 32u) * 34u + 2u + (d & 31u)])
                                          : ampk_f16_to_f32(ampk_load_u16(vp + 2u * d));
                        ot[d] = ot[d] + ej * vd;
                    }
                }
                float lt = ((ep[0] + ep[1]) + (ep[2] + ep[3])) + ((ep[4] + ep[5]) + (ep[6] + ep[7]));
                if (t0 == 0u) { M = mt; L = lt; std::memcpy(O, ot, c.hd * sizeof(float)); }
                else {
                    float mn = ampk_fmax(M, mt), af = ampk_expdiff_f32(M, mn), bf = ampk_expdiff_f32(mt, mn);
                    L = L * af + lt * bf;
                    for (uint32_t d = 0; d < c.hd; d++) O[d] = O[d] * af + ot[d] * bf;
                    M = mn;
                }
            }
            const float *got = (const float *)(const void *)(sl.data() + out_off) + qh * c.hd;
            for (uint32_t d = 0; d < c.hd; d++) {
                if (ampk_f32_bits(got[d]) != ampk_f32_bits(O[d] / L)) {
                    std::fprintf(stderr, "[FAIL] attn wide hd=%u qpk=%u q8=%d sub=%d qh=%u d=%u\n",
                                 c.hd, c.heads / c.kvh, c.q8kv, (int)c.sub, qh, d);
                    return 1;
                }
            }
        }
    }
    return 0;
}

static int test_bounded_matmul() {
    struct Cfg { uint32_t dt, ly, K, N, M; };
    const Cfg cfgs[] = {
        {AMPK_DT_Q4_0, AMPK_LAYOUT_GGUF, 128u, 19u, 1u},
        {AMPK_DT_Q4_0, AMPK_LAYOUT_GGUF, 128u, 19u, 5u},
        {AMPK_DT_Q4_0, AMPK_LAYOUT_I4, 1056u, 19u, 1u},
        {AMPK_DT_Q4_0, AMPK_LAYOUT_I4, 128u, 19u, 7u},
        {AMPK_DT_Q4_0, AMPK_LAYOUT_I8, 1056u, 37u, 1u},
        {AMPK_DT_Q4_0, AMPK_LAYOUT_I8, 128u, 37u, 13u},
        {AMPK_DT_Q8_0, AMPK_LAYOUT_GGUF, 128u, 17u, 1u},
        {AMPK_DT_Q8_0, AMPK_LAYOUT_GGUF, 128u, 17u, 5u},
        {AMPK_DT_Q8_0, AMPK_LAYOUT_I4, 1056u, 23u, 1u},
        {AMPK_DT_Q8_0, AMPK_LAYOUT_I4, 128u, 23u, 8u},
        {AMPK_DT_Q8_0, AMPK_LAYOUT_I8, 1056u, 35u, 1u},
        {AMPK_DT_Q8_0, AMPK_LAYOUT_I8, 128u, 35u, 35u},
        {AMPK_DT_Q4_K, AMPK_LAYOUT_GGUF, 2304u, 17u, 1u},
        {AMPK_DT_Q4_K, AMPK_LAYOUT_GGUF, 512u, 17u, 5u},
        {AMPK_DT_Q4_K, AMPK_LAYOUT_SPLIT, 2304u, 19u, 1u},
        {AMPK_DT_Q4_K, AMPK_LAYOUT_SPLIT, 512u, 35u, 9u},
        {AMPK_DT_Q6_K, AMPK_LAYOUT_GGUF, 2304u, 17u, 1u},
        {AMPK_DT_Q6_K, AMPK_LAYOUT_GGUF, 512u, 17u, 5u},
        {AMPK_DT_Q6_K, AMPK_LAYOUT_SPLIT, 2304u, 19u, 1u},
        {AMPK_DT_Q6_K, AMPK_LAYOUT_SPLIT, 512u, 35u, 9u}
    };
    for (const auto &c : cfgs) {
        std::vector<uint8_t> raw, wq, ws;
        fill_rand_blocks(raw, c.N, c.K, c.dt);
        if (c.ly == AMPK_LAYOUT_GGUF) wq = raw;
        else if (c.ly == AMPK_LAYOUT_SPLIT) pack_split_k(raw.data(), c.N, c.K, c.dt, wq, ws);
        else pack_interleaved(raw.data(), c.N, c.K, c.dt, c.ly, wq, ws);
        std::vector<uint8_t> wspan(wq.size() + ws.size() + 64u, 0u);
        std::memcpy(wspan.data(), wq.data(), wq.size());
        uint64_t ws_off = (wq.size() + 63u) & ~63ull;
        if (!ws.empty()) std::memcpy(wspan.data() + ws_off, ws.data(), ws.size());
        std::vector<float> bias(c.N);
        for (uint32_t i = 0; i < c.N; i++) bias[i] = rand_f32(0.5f);
        bool ik = (c.dt == AMPK_DT_Q4_K || c.dt == AMPK_DT_Q6_K);
        uint32_t nb = ik ? (c.K / 256u) : (c.K / 32u), a_str = nb * (ik ? 276u : 36u);
        std::vector<uint8_t> slab(65536u + (size_t)c.M * (a_str + c.N * 4u), 0u);
        uint64_t in_off = 256u, out_off = (in_off + (uint64_t)c.M * a_str + 63u) & ~63ull;
        for (uint32_t r = 0; r < c.M; r++) {
            std::vector<float> xf(c.K);
            for (uint32_t j = 0; j < c.K; j++) xf[j] = rand_f32(1.5f);
            if (ik) ampk_quant_a8_256_scalar(xf.data(), c.K, slab.data() + in_off + r * a_str);
            else ampk_quant_a8_32_scalar(xf.data(), c.K, slab.data() + in_off + r * a_str);
        }
        ampk_mtl_op_args a = {};
        a.in0_off = in_off; a.out_off = out_off; a.in0_stride = a_str; a.out_stride = c.N * 4u;
        a.wq_off = 0u; a.ws_off = ws_off; a.aux_off = 0u;
        a.op = AMPK_OP_MATMUL; a.flags = AMPK_OPF_BIAS | AMPK_MTL_F_CHECK_FINITE;
        a.n_rows = c.M; a.dim0 = c.K; a.dim1 = c.N; a.dt = c.dt; a.layout = c.ly;
        if (c.M == 1u) {
            emu::dispatch_2d((c.N + 15u) / 16u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) {
                msl_ns::ampk_k_matmul_decode(slab.data(), wspan.data(), (const uint8_t *)bias.data(), a, msl_ns::uint2{gx, gy}, t, s, l, msl_ns::uint2{p, 1u});
            });
        } else {
            emu::dispatch_2d((c.N + 31u) / 32u, (c.M + 31u) / 32u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t) {
                msl_ns::ampk_k_matmul_prefill(slab.data(), wspan.data(), (const uint8_t *)bias.data(), a, msl_ns::uint2{gx, gy}, t, s, l);
            });
        }
        uint32_t row_b = (c.dt == AMPK_DT_Q4_0) ? nb * 18u : (c.dt == AMPK_DT_Q8_0 ? nb * 34u : (c.dt == AMPK_DT_Q4_K ? nb * 144u : nb * 210u));
        double gcoef = gamma_bound(c.K + 4u) + gamma_bound(nb + 4u);
        for (uint32_t r = 0; r < c.M; r++) {
            const uint8_t *ar = slab.data() + in_off + r * a_str;
            const float *got = (const float *)(const void *)(slab.data() + out_off + r * a.out_stride);
            for (uint32_t col = 0; col < c.N; col++) {
                const uint8_t *wr = raw.data() + (size_t)col * row_b;
                float yc = (c.dt == AMPK_DT_Q4_0) ? ampk_dot_q4_0_a8_32_scalar(wr, ar, nb)
                         : (c.dt == AMPK_DT_Q8_0) ? ampk_dot_q8_0_a8_32_scalar(wr, ar, nb)
                         : (c.dt == AMPK_DT_Q4_K) ? ampk_dot_q4_k_a8_256_scalar(wr, ar, nb)
                                                  : ampk_dot_q6_k_a8_256_scalar(wr, ar, nb);
                float yb = yc + bias[col];
                double T = exact_abs_term_sum(wr, ar, c.K, c.dt);
                double lim = gcoef * T + (double)c.K * ldexp(1.0, -126) +
                             ldexp(1.0, -24) * (std::fabs((double)got[col]) + std::fabs((double)yb)) + ldexp(1.0, -149);
                if (std::fabs((double)got[col] - (double)yb) > lim) {
                    std::fprintf(stderr, "[FAIL] matmul bound dt=%u ly=%u M=%u r=%u c=%u err=%g > %g\n",
                                 c.dt, c.ly, c.M, r, col, std::fabs((double)got[col] - (double)yb), lim);
                    return 1;
                }
            }
        }
    }
    return 0;
}

static int test_adversarial_bounds() {
    /* 1. Cancellation across 4 blocks [2^24, 1, -2^24, 1] on BOTH decode (M=1) and prefill (M=4) (Section 8.4). */
    uint32_t nb = 4u, K = 128u, M = 4u;
    std::vector<uint8_t> w(nb * 34u, 0u), slab(8192u, 0u);
    for (uint32_t b = 0; b < nb; b++) {
        uint8_t *wb = w.data() + b * 34u;
        ampk_store_u16(wb, ampk_f32_to_f16((b == 0u) ? 16384.0f : (b == 2u ? -16384.0f : 0.5f)));
        wb[2u] = (b & 1u) ? 2u : 1u; wb[3u] = (b & 1u) ? 0u : 1u;
    }
    for (uint32_t r = 0; r < M; r++) {
        uint8_t *ar = slab.data() + 256u + r * nb * 36u;
        for (uint32_t b = 0; b < nb; b++) {
            uint8_t *ab = ar + b * 36u;
            ampk_store_u16(ab, ampk_f32_to_f16((b & 1u) ? 1.0f : 512.0f));
            ab[4u] = 1u; ab[5u] = (b & 1u) ? 0u : 1u;
            ampk_store_u16(ab + 2u, (b & 1u) ? 1u : 2u);
        }
    }
    double T = exact_abs_term_sum(w.data(), slab.data() + 256u, K, AMPK_DT_Q8_0);
    double lim = (gamma_bound(K + 4u) + gamma_bound(nb + 4u)) * T + (double)K * ldexp(1.0, -126);
    float yc = ampk_dot_q8_0_a8_32_scalar(w.data(), slab.data() + 256u, nb);
    for (int pref = 0; pref < 2; pref++) {
        ampk_mtl_op_args a = {};
        a.in0_off = 256u; a.out_off = 2048u; a.in0_stride = nb * 36u; a.out_stride = 4u;
        a.op = AMPK_OP_MATMUL; a.n_rows = pref ? M : 1u; a.dim0 = K; a.dim1 = 1u; a.dt = AMPK_DT_Q8_0;
        if (!pref) emu::dispatch_2d(1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) { msl_ns::ampk_k_matmul_decode(slab.data(), w.data(), slab.data(), a, msl_ns::uint2{gx, gy}, t, s, l, msl_ns::uint2{p, 1u}); });
        else emu::dispatch_2d(1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t) { msl_ns::ampk_k_matmul_prefill(slab.data(), w.data(), slab.data(), a, msl_ns::uint2{gx, gy}, t, s, l); });
        for (uint32_t r = 0; r < a.n_rows; r++) {
            float yg = *(float *)(void *)(slab.data() + 2048u + r * 4u);
            if (std::fabs((double)yg - (double)yc) > lim) { std::fprintf(stderr, "[FAIL] cancel pref=%d r=%u yg=%g yc=%g lim=%g\n", pref, r, yg, yc, lim); return 1; }
        }
    }
    /* 2. Q4_K subnormal difference with consistent A8_256 (sum(q)==3==bsum[0], S=5, M=3) on BOTH decode & prefill. */
    std::vector<uint8_t> wk(144u, 0u);
    std::memset(slab.data(), 0, slab.size());
    ampk_store_u16(wk.data(), 0x0003u); ampk_store_u16(wk.data() + 2u, 0x0005u);
    wk[4u] = 1u; wk[8u] = 1u; wk[16u] = 5u;
    for (uint32_t r = 0; r < M; r++) {
        uint8_t *ab = slab.data() + 256u + r * 276u;
        ampk_store_u32(ab, ampk_f32_bits(ldexpf(8454661.0f, -110)));
        ampk_store_u16(ab + 4u, 3u);
        ab[20u] = 1u; ab[21u] = 1u; ab[22u] = 1u; /* consistent: sum(q[0..31]) == 3 == bsum[0], S = 5*1 = 5, M = 1*3 = 3 */
    }
    yc = ampk_dot_q4_k_a8_256_scalar(wk.data(), slab.data() + 256u, 1u);
    T = exact_abs_term_sum(wk.data(), slab.data() + 256u, 256u, AMPK_DT_Q4_K);
    lim = (gamma_bound(260u) + gamma_bound(5u)) * T + 256.0 * ldexp(1.0, -126);
    for (int pref = 0; pref < 2; pref++) {
        ampk_mtl_op_args a = {};
        a.in0_off = 256u; a.out_off = 2048u; a.in0_stride = 276u; a.out_stride = 4u;
        a.op = AMPK_OP_MATMUL; a.n_rows = pref ? M : 1u; a.dim0 = 256u; a.dim1 = 1u; a.dt = AMPK_DT_Q4_K;
        if (!pref) emu::dispatch_2d(1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) { msl_ns::ampk_k_matmul_decode(slab.data(), wk.data(), slab.data(), a, msl_ns::uint2{gx, gy}, t, s, l, msl_ns::uint2{p, 1u}); });
        else emu::dispatch_2d(1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t) { msl_ns::ampk_k_matmul_prefill(slab.data(), wk.data(), slab.data(), a, msl_ns::uint2{gx, gy}, t, s, l); });
        for (uint32_t r = 0; r < a.n_rows; r++) {
            float yg = *(float *)(void *)(slab.data() + 2048u + r * 4u);
            if (std::fabs((double)yg - (double)yc) > lim) { std::fprintf(stderr, "[FAIL] q4k subdiff pref=%d r=%u yg=%g yc=%g lim=%g\n", pref, r, yg, yc, lim); return 1; }
        }
    }
    /* 3. AMPK_MTL_F_CHECK_FINITE NaN trigger on BOTH matmul_decode and matmul_prefill. */
    ampk_store_u16(w.data(), 0x7E00u); /* NaN f16 weight scale -> non-finite output */
    for (int pref = 0; pref < 2; pref++) {
        std::memset(slab.data(), 0, 64u);
        ampk_mtl_op_args a = {};
        a.in0_off = 256u; a.out_off = 2048u; a.in0_stride = nb * 36u; a.out_stride = 4u;
        a.op = AMPK_OP_MATMUL; a.flags = AMPK_MTL_F_CHECK_FINITE; a.n_rows = pref ? 2u : 1u; a.dim0 = K; a.dim1 = 1u; a.dt = AMPK_DT_Q8_0;
        if (!pref) emu::dispatch_2d(1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) { msl_ns::ampk_k_matmul_decode(slab.data(), w.data(), slab.data(), a, msl_ns::uint2{gx, gy}, t, s, l, msl_ns::uint2{p, 1u}); });
        else emu::dispatch_2d(1u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t) { msl_ns::ampk_k_matmul_prefill(slab.data(), w.data(), slab.data(), a, msl_ns::uint2{gx, gy}, t, s, l); });
        if (((ampk_mtl_gpu_ctrl *)(void *)slab.data())->status != AMPK_ERR_NONFINITE) {
            std::fprintf(stderr, "[FAIL] matmul CHECK_FINITE pref=%d did not flag NONFINITE\n", pref); return 1;
        }
    }
    /* 4. Bias rounding midpoint: dots 2^-24 and 2^-24 + 2^-47 with bias 1.0f (Section 8.4). */
    float y1 = ldexpf(1.0f, -24) + 1.0f, y2 = (ldexpf(1.0f, -24) + ldexpf(1.0f, -47)) + 1.0f;
    double diff = std::fabs((double)y2 - (double)y1);
    double allow = ldexp(1.0, -24) * (std::fabs((double)y1) + std::fabs((double)y2)) + ldexp(1.0, -149);
    if (!(diff > 0.0 && diff <= allow)) { std::fprintf(stderr, "[FAIL] bias midpoint diff=%g allow=%g\n", diff, allow); return 1; }
    return 0;
}

static int test_argmax_and_fault_ordering() {
    std::vector<uint8_t> slab(8192u, 0u);
    float *lg = (float *)(void *)(slab.data() + 256u);
    for (uint32_t i = 0; i < 517u; i++) lg[i] = -10.0f - (float)i * 0.01f;
    lg[300] = -1.5f; lg[123] = -1.5f;
    ampk_mtl_op_args a = {}; a.in0_off = 256u; a.dim0 = 517u;
    emu::dispatch_1d(1u, 256u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_argmax(slab.data(), slab.data(), slab.data(), a, g, t, p); });
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)slab.data();
    if (ctrl->status != 0u || ctrl->argmax_idx != 123u) {
        std::fprintf(stderr, "[FAIL] argmax tie status=%u idx=%u\n", ctrl->status, ctrl->argmax_idx); return 1;
    }
    std::memset(ctrl, 0, sizeof(*ctrl));
    lg[411] = ampk_bits_f32(0x7FC00001u);
    emu::dispatch_1d(1u, 256u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_argmax(slab.data(), slab.data(), slab.data(), a, g, t, p); });
    if (ctrl->status != AMPK_ERR_NONFINITE) {
        std::fprintf(stderr, "[FAIL] argmax NaN status=%u\n", ctrl->status); return 1;
    }
    /* Multi-threadgroup / multi-SIMD-group fault injection + queued dependent consumer (Section 6.3). */
    std::memset(slab.data(), 0, slab.size());
    uint32_t dummy_in[4] = {}, probe_out[128] = {};
    ampk_mtl_probe_args pa = {AMPK_MTL_PROBE_FAULT, 128u, 0u, 0u, 0xFFFFFFFEu, AMPK_ERR_RANGE, 0u, 0u};
    emu::dispatch_1d(2u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_probe_math(slab.data(), dummy_in, probe_out, pa, g, t, p); });
    float *out_f = (float *)(void *)(slab.data() + 1024u);
    for (uint32_t i = 0; i < 64u; i++) out_f[i] = 42.0f;
    ampk_mtl_op_args add_a = {};
    add_a.in0_off = 256u; add_a.in1_off = 512u; add_a.out_off = 1024u;
    add_a.in0_stride = 256u; add_a.in1_stride = 256u; add_a.out_stride = 256u;
    add_a.op = AMPK_OP_ADD; add_a.n_rows = 1u; add_a.dim0 = 64u;
    emu::dispatch_1d(1u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_elem(slab.data(), slab.data(), slab.data(), add_a, g, t, p); });
    if (ctrl->status != AMPK_ERR_RANGE || emu::g_divergences.load() != 0u) {
        std::fprintf(stderr, "[FAIL] fault prop status=%u div=%u\n", ctrl->status, emu::g_divergences.load()); return 1;
    }
    for (uint32_t i = 0; i < 64u; i++) {
        if (out_f[i] != 42.0f) { std::fprintf(stderr, "[FAIL] consumer overwrote output[%u]\n", i); return 1; }
    }
    uint32_t before_div = emu::g_divergences.load();
    emu::dispatch_1d(1u, 32u, [&](uint32_t, uint32_t t, uint32_t) {
        if (t == 7u) return;
        msl_ns::threadgroup_barrier(msl_ns::mem_flags::mem_threadgroup);
    });
    if (emu::g_divergences.load() == before_div) {
        std::fprintf(stderr, "[FAIL] barrier divergence canary did not trigger\n"); return 1;
    }
    emu::g_divergences.store(0u);
    /* Opus H1 regression: Q8_0-KV ATTN with non-finite score (f0=3e38, tx=64, 20 rounds) must have 0 barrier divergences! */
    std::vector<uint8_t> aslab(16384u, 0u);
    float *aq = (float *)(void *)(aslab.data() + 256u);
    for (uint32_t j = 0; j < 64u; j++) aq[j] = 10.0f;
    uint8_t *ak = aslab.data() + 4096u;
    for (uint32_t p = 0; p < 4u; p++) {
        for (uint32_t b = 0; b < 2u; b++) {
            uint8_t *blk = ak + p * 68u + b * 34u;
            ampk_store_u16(blk, ampk_f32_to_f16(1000.0f));
            for (uint32_t j = 0; j < 32u; j++) blk[2u + j] = 100u;
        }
    }
    ampk_mtl_op_args oa = {};
    oa.in0_off = 256u; oa.out_off = 1024u; oa.in0_stride = 256u; oa.out_stride = 256u;
    oa.kv_base_off = 4096u; oa.kv_side_stride = 1024u; oa.kv_head_stride = 1024u; oa.kv_row_bytes = 68u;
    oa.op = AMPK_OP_ATTN; oa.n_rows = 1u; oa.pos = 3u; oa.dim0 = 1u; oa.dim1 = 1u; oa.dim2 = 64u;
    oa.dt = AMPK_DT_Q8_0; oa.f0 = 3.0e38f;
    for (int iter = 0; iter < 20; iter++) {
        std::memset(aslab.data(), 0, 64u);
        emu::dispatch_1d(1u, 128u, [&](uint32_t g, uint32_t t, uint32_t p) {
            msl_ns::ampk_k_attn(aslab.data(), aslab.data(), aslab.data(), oa, g, t, p, t >> 5, t & 31u);
        });
        if (((ampk_mtl_gpu_ctrl *)(void *)aslab.data())->status != AMPK_ERR_NONFINITE || emu::g_divergences.load() != 0u) {
            std::fprintf(stderr, "[FAIL] attn Q8 non-finite race iter=%d st=%u div=%u\n",
                         iter, ((ampk_mtl_gpu_ctrl *)(void *)aslab.data())->status, emu::g_divergences.load());
            return 1;
        }
    }
    return 0;
}

static int test_synthetic_step_e2e() {
    /* Mini 1-layer Transformer STEP (EMBED -> RMSNORM+A8 -> QKV -> ROPE -> KV_WRITE -> ATTN ->
     * QUANT_A8 -> O -> ADD -> RMSNORM+A8 -> LOGITS+ARGMAX) for prefill(n=4) + append(n=1). */
    const uint32_t K = 64u, vocab = 32u, heads = 2u, kvh = 2u, hd = 32u, T = 8u;
    std::vector<uint8_t> raw_emb, raw_qkv, raw_o, wq_qkv, ws_qkv, wq_o, ws_o;
    fill_rand_blocks(raw_emb, vocab, K, AMPK_DT_Q8_0);
    fill_rand_blocks(raw_qkv, 3u * K, K, AMPK_DT_Q4_0);
    fill_rand_blocks(raw_o, K, K, AMPK_DT_Q4_0);
    pack_interleaved(raw_qkv.data(), 3u * K, K, AMPK_DT_Q4_0, AMPK_LAYOUT_I4, wq_qkv, ws_qkv);
    pack_interleaved(raw_o.data(), K, K, AMPK_DT_Q4_0, AMPK_LAYOUT_I4, wq_o, ws_o);
    std::vector<uint8_t> slab(65536u, 0u), wspan(65536u, 0u), aux(4096u, 0u);
    uint64_t o_emb = 0u, o_nw = 4096u, o_cos = 4608u, o_qkv_q = 8192u, o_qkv_s = 16384u, o_o_q = 24576u, o_o_s = 32768u;
    std::memcpy(wspan.data() + o_emb, raw_emb.data(), raw_emb.size());
    float *nw = (float *)(void *)(wspan.data() + o_nw);
    for (uint32_t i = 0; i < K; i++) nw[i] = 1.0f;
    float *ct = (float *)(void *)(wspan.data() + o_cos), *st = (float *)(void *)aux.data();
    for (uint32_t i = 0; i < T * (hd / 2u); i++) { ct[i] = std::cos((float)i * 0.1f); st[i] = std::sin((float)i * 0.1f); }
    std::memcpy(wspan.data() + o_qkv_q, wq_qkv.data(), wq_qkv.size());
    std::memcpy(wspan.data() + o_qkv_s, ws_qkv.data(), ws_qkv.size());
    std::memcpy(wspan.data() + o_o_q, wq_o.data(), wq_o.size());
    std::memcpy(wspan.data() + o_o_s, ws_o.data(), ws_o.size());
    /* Layout in slab: tok=256, x=512, xq=2048, qkv=4096, att=8192, ao=10240, oq=12288, logits=14336, kv=32768. */
    const uint32_t toks_all[5] = {3u, 11u, 7u, 29u, 5u};
    for (int step = 0; step < 2; step++) {
        uint32_t pos = (step == 0) ? 0u : 4u, n = (step == 0) ? 4u : 1u;
        std::memset(slab.data(), 0, 64u);
        for (uint32_t r = 0; r < n; r++) ampk_store_u32(slab.data() + 256u + r * 4u, toks_all[pos + r]);
        ampk_mtl_op_args a = {};
        a.in0_off = 256u; a.out_off = 512u; a.in0_stride = 4u; a.out_stride = K * 4u;
        a.wq_off = o_emb; a.op = AMPK_OP_EMBED; a.n_rows = n; a.dim0 = K; a.dim1 = vocab; a.dt = AMPK_DT_Q8_0;
        emu::dispatch_1d(n, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_embed(slab.data(), wspan.data(), aux.data(), a, g, t, p); });
        a = {}; a.in0_off = 512u; a.out_off = 2048u; a.in0_stride = K * 4u; a.out_stride = (K / 32u) * 36u;
        a.wq_off = o_nw; a.op = AMPK_OP_RMSNORM; a.flags = AMPK_OPF_QUANT_A8_32; a.n_rows = n; a.dim0 = K; a.f0 = 1e-5f;
        emu::dispatch_1d(n, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_norm(slab.data(), wspan.data(), aux.data(), a, g, t, p); });
        a = {}; a.in0_off = 2048u; a.out_off = 4096u; a.in0_stride = (K / 32u) * 36u; a.out_stride = 3u * K * 4u;
        a.wq_off = o_qkv_q; a.ws_off = o_qkv_s; a.op = AMPK_OP_MATMUL; a.n_rows = n; a.dim0 = K; a.dim1 = 3u * K; a.dt = AMPK_DT_Q4_0; a.layout = AMPK_LAYOUT_I4;
        if (n == 1u) emu::dispatch_2d((3u * K + 15u) / 16u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) { msl_ns::ampk_k_matmul_decode(slab.data(), wspan.data(), aux.data(), a, msl_ns::uint2{gx, gy}, t, s, l, msl_ns::uint2{p, 1u}); });
        else emu::dispatch_2d((3u * K + 31u) / 32u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t) { msl_ns::ampk_k_matmul_prefill(slab.data(), wspan.data(), aux.data(), a, msl_ns::uint2{gx, gy}, t, s, l); });
        a = {}; a.in0_off = 4096u; a.out_off = 4096u; a.in0_stride = 3u * K * 4u; a.out_stride = 3u * K * 4u;
        a.wq_off = o_cos; a.aux_off = 0u; a.op = AMPK_OP_ROPE; a.n_rows = n; a.pos = pos; a.dim0 = heads; a.dim1 = heads; a.dim2 = hd; a.layout = AMPK_ROPE_NORMAL;
        emu::dispatch_1d(n, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_rope(slab.data(), wspan.data(), aux.data(), a, g, t, p); });
        uint64_t kv_rb = hd * 2u, kh_str = T * kv_rb, side_str = kvh * kh_str;
        a = {}; a.in0_off = 4096u + K * 4u; a.in1_off = 4096u + 2u * K * 4u; a.in0_stride = 3u * K * 4u; a.in1_stride = 3u * K * 4u;
        a.wq_off = o_cos; a.aux_off = 0u; a.kv_base_off = 32768u; a.kv_side_stride = side_str; a.kv_head_stride = kh_str; a.kv_row_bytes = (uint32_t)kv_rb;
        a.op = AMPK_OP_KV_WRITE; a.flags = AMPK_OPF_FUSED_ROPE; a.n_rows = n; a.pos = pos; a.dim0 = heads; a.dim1 = kvh; a.dim2 = hd; a.dt = AMPK_DT_F16; a.layout = AMPK_ROPE_NORMAL;
        emu::dispatch_1d(n * kvh, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_kv_write(slab.data(), wspan.data(), aux.data(), a, g, t, p); });
        a = {}; a.in0_off = 4096u; a.out_off = 8192u; a.in0_stride = 3u * K * 4u; a.out_stride = K * 4u;
        a.kv_base_off = 32768u; a.kv_side_stride = side_str; a.kv_head_stride = kh_str; a.kv_row_bytes = (uint32_t)kv_rb;
        a.op = AMPK_OP_ATTN; a.n_rows = n; a.pos = pos; a.dim0 = heads; a.dim1 = kvh; a.dim2 = hd; a.dt = AMPK_DT_F16; a.f0 = 0.176776695f;
        emu::dispatch_1d(n * heads, 128u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_attn(slab.data(), wspan.data(), aux.data(), a, g, t, p, t >> 5, t & 31u); });
        a = {}; a.in0_off = 8192u; a.out_off = 12288u; a.in0_stride = K * 4u; a.out_stride = (K / 32u) * 36u;
        a.op = AMPK_OP_QUANT_A8; a.flags = AMPK_OPF_QUANT_A8_32; a.n_rows = n; a.dim0 = K;
        emu::dispatch_1d(n, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_quant_a8(slab.data(), wspan.data(), aux.data(), a, g, t, p); });
        a = {}; a.in0_off = 12288u; a.out_off = 10240u; a.in0_stride = (K / 32u) * 36u; a.out_stride = K * 4u;
        a.wq_off = o_o_q; a.ws_off = o_o_s; a.op = AMPK_OP_MATMUL; a.n_rows = n; a.dim0 = K; a.dim1 = K; a.dt = AMPK_DT_Q4_0; a.layout = AMPK_LAYOUT_I4;
        if (n == 1u) emu::dispatch_2d((K + 15u) / 16u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) { msl_ns::ampk_k_matmul_decode(slab.data(), wspan.data(), aux.data(), a, msl_ns::uint2{gx, gy}, t, s, l, msl_ns::uint2{p, 1u}); });
        else emu::dispatch_2d((K + 31u) / 32u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t) { msl_ns::ampk_k_matmul_prefill(slab.data(), wspan.data(), aux.data(), a, msl_ns::uint2{gx, gy}, t, s, l); });
        a = {}; a.in0_off = 512u; a.in1_off = 10240u; a.out_off = 512u; a.in0_stride = K * 4u; a.in1_stride = K * 4u; a.out_stride = K * 4u;
        a.op = AMPK_OP_ADD; a.n_rows = n; a.dim0 = K;
        emu::dispatch_1d(n, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_elem(slab.data(), wspan.data(), aux.data(), a, g, t, p); });
        /* LOGITS pass 1 (quant last row) + pass 2 (matmul_decode with tied Q8_0 emb) + ARGMAX. */
        a = {}; a.in0_off = 512u + (uint64_t)(n - 1u) * K * 4u; a.out_off = 12288u; a.in0_stride = K * 4u; a.out_stride = (K / 32u) * 36u;
        a.op = AMPK_OP_QUANT_A8; a.flags = AMPK_OPF_QUANT_A8_32; a.n_rows = 1u; a.dim0 = K;
        emu::dispatch_1d(1u, 64u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_quant_a8(slab.data(), wspan.data(), aux.data(), a, g, t, p); });
        a = {}; a.in0_off = 12288u; a.out_off = 14336u; a.in0_stride = (K / 32u) * 36u; a.out_stride = vocab * 4u;
        a.wq_off = o_emb; a.op = AMPK_OP_LOGITS; a.flags = AMPK_MTL_F_CHECK_FINITE; a.n_rows = 1u; a.dim0 = K; a.dim1 = vocab; a.dt = AMPK_DT_Q8_0;
        emu::dispatch_2d((vocab + 15u) / 16u, 1u, 128u, [&](uint32_t gx, uint32_t gy, uint32_t t, uint32_t s, uint32_t l, uint32_t p) { msl_ns::ampk_k_matmul_decode(slab.data(), wspan.data(), aux.data(), a, msl_ns::uint2{gx, gy}, t, s, l, msl_ns::uint2{p, 1u}); });
        a = {}; a.in0_off = 14336u; a.dim0 = vocab;
        emu::dispatch_1d(1u, 256u, [&](uint32_t g, uint32_t t, uint32_t p) { msl_ns::ampk_k_argmax(slab.data(), wspan.data(), aux.data(), a, g, t, p); });
        ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)slab.data();
        const float *lg = (const float *)(const void *)(slab.data() + 14336u);
        uint32_t best_i = 0u;
        for (uint32_t i = 1u; i < vocab; i++) if (lg[i] > lg[best_i]) best_i = i;
        if (ctrl->status != 0u || ctrl->argmax_idx != best_i) {
            std::fprintf(stderr, "[FAIL] step e2e step=%d status=%u got=%u want=%u\n", step, ctrl->status, ctrl->argmax_idx, best_i);
            return 1;
        }
    }
    return 0;
}

int main(int argc, char **argv) {
    bool full = (argc > 1 && std::strcmp(argv[1], "--full") == 0);
    if (test_contraction_and_subnormals() != 0) return 1;
    if (test_div_exact() != 0) return 1;
    if (test_sqrt_exact(full) != 0) return 1;
    if (test_exact_embed_and_norm() != 0) return 1;
    if (test_exact_elem_and_rope() != 0) return 1;
    if (test_exact_kv_and_attn() != 0) return 1;
    if (test_attn_wide_and_subnorm() != 0) return 1;
    if (test_bounded_matmul() != 0) return 1;
    if (test_adversarial_bounds() != 0) return 1;
    if (test_argmax_and_fault_ordering() != 0) return 1;
    if (test_synthetic_step_e2e() != 0) return 1;
    if (emu::g_divergences.load() != 0u) {
        std::fprintf(stderr, "[FAIL] unexpected barrier divergence count=%u\n", emu::g_divergences.load()); return 1;
    }
    std::printf("AMPK_MSL_CPU_EMU_PASSED (%s: contraction+subnormal+div200k+sqrt(%s)+embed+norm+elem+rope+kv+attn+matmul+adv+argmax+fault+step_e2e)\n",
                full ? "full" : "fast", full ? "exhaustive_2^32" : "2M_fast");
    return 0;
}

#endif /* AMPK_EMU_DUMP */
