/* Minimal C++17 strict MSL shader bridge for Pure-Alien tests/ml_mobile/rt_msl_cpu_emu.aln.
 * AMPK_EMU_DUMP mode dumps verbatim ampk_metal_msl_source() and macro pins; default mode compiles
 * MSL_FILE with strict IEEE binary32 and exports C-ABI kernel dispatchers. */
#if defined(AMPK_EMU_DUMP)
#define AMPK_METAL_MSL_DEFINE_STORAGE 1
#include "ampk_metal_msl.h"
#include <cstdio>

int main(int argc, char **argv) {
    if (argc < 2) return 2;
    FILE *f = std::fopen(argv[1], "wb");
    if (!f) return 1;
    size_t n = ampk_metal_msl_len();
    int rc = (std::fwrite(ampk_metal_msl_source(), 1u, n, f) == n) ? 0 : 1;
    if (std::fclose(f) != 0) rc = 1;
    std::printf("%zu %u %016llx\n", n, (unsigned)AMPK_METAL_MSL_LEN, (unsigned long long)AMPK_METAL_MSL_XXH64);
    return rc;
}
#else
#define MSL_BRIDGE_COMMON_IMPL 1
#include "msl_tg_rt.h"

using EmuRt = MslTgRt<float>;

namespace msl_ns {
template <typename To, typename From>
static inline To as_type(From v) {
    static_assert(sizeof(To) == sizeof(From), "as_type size mismatch");
    To out; std::memcpy(&out, &v, sizeof(To)); return out;
}
static inline float fma(float a, float b, float c) { return std::fmaf(a, b, c); }
MSL_DEFINE_COMMON_SHIM(EmuRt, float)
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
} /* namespace msl_ns */

static auto k_noop_init = [](int) {};

extern "C" {
void emu_probe_math(void *ctrl, const void *in_u, void *out_u, const void *pa, uint32_t gx, uint32_t tx) {
    ampk_mtl_probe_args pv = *(const ampk_mtl_probe_args *)pa;
    EmuRt::dispatch_1d(gx, tx, k_noop_init, [&](uint32_t g, uint32_t t, uint32_t n) {
        msl_ns::ampk_k_probe_math((uint8_t *)ctrl, (const uint32_t *)in_u, (uint32_t *)out_u, pv, g, t, n);
    });
}
uint32_t emu_f32_div(uint32_t ua, uint32_t ub) {
    return ampk_f32_bits(msl_ns::ampk_f32_div(ampk_bits_f32(ua), ampk_bits_f32(ub)));
}
uint32_t emu_f32_sqrt(uint32_t ux) {
    return ampk_f32_bits(msl_ns::ampk_f32_sqrt(ampk_bits_f32(ux)));
}
uint32_t emu_sqrt_exhaustive(void *fail_out12) {
    uint32_t nthr = std::thread::hardware_concurrency();
    nthr = (nthr < 1u) ? 1u : ((nthr > 8u) ? 8u : nthr);
    std::atomic<uint64_t> bad{0u};
    std::atomic<uint32_t> fx{0u}, fg{0u}, fw{0u};
    std::vector<std::thread> ths;
    uint64_t total = 1ull << 32, chunk = total / nthr;
    bool launched = true;
    /* Launch gate (as MslTgRt::run_group): workers wait until every std::thread exists, so a later
     * construction failure aborts started workers at once instead of joining full 2^32 scans. */
    std::mutex gmu; std::condition_variable gcv; int gate = 0; /* 0 = wait, 1 = run, 2 = abort */
    try {
        ths.reserve(nthr);
        for (uint32_t ti = 0u; ti < nthr; ti++) {
            uint64_t lo = ti * chunk, hi = (ti + 1u == nthr) ? total : (lo + chunk);
            ths.emplace_back([&, lo, hi]() {
                { std::unique_lock<std::mutex> lk(gmu); gcv.wait(lk, [&] { return gate != 0; }); if (gate != 1) return; }
                for (uint64_t u = lo; u < hi; u++) {
                    uint32_t ux = (uint32_t)u; float x = ampk_bits_f32(ux);
                    uint32_t gb = ampk_f32_bits(msl_ns::ampk_f32_sqrt(x)), wb = ampk_f32_bits(ampk_sqrt_f32(x));
                    if (gb != wb) { if (bad.fetch_add(1u) == 0u) { fx = ux; fg = gb; fw = wb; } break; }
                }
            });
        }
    } catch (...) { launched = false; }
    { std::lock_guard<std::mutex> lk(gmu); gate = launched ? 1 : 2; } gcv.notify_all();
    for (auto &th : ths) th.join();
    uint32_t *o = (uint32_t *)fail_out12;
    o[0] = fx.load(); o[1] = fg.load(); o[2] = fw.load();
    if (!launched) std::fprintf(stderr, "[FAIL] sqrt sweep thread launch failed after %zu of %u workers\n", ths.size(), nthr);
    return (!launched || bad.load() != 0u) ? 1u : 0u;
}
void emu_dispatch_op(uint32_t kind, void *slab, const void *wb, const void *aux, const void *a,
                     uint32_t gx, uint32_t gy, uint32_t tx) {
    if (kind == 11u) {
        EmuRt::dispatch_1d(1u, 32u, k_noop_init, [](uint32_t, uint32_t t, uint32_t) {
            if (t == 7u) return;
            msl_ns::threadgroup_barrier(msl_ns::mem_flags::mem_threadgroup);
        });
        return;
    }
    MSL_DISPATCH_OP_BODY(EmuRt, msl_ns, k_noop_init, kind, (uint8_t *)slab, (const uint8_t *)wb,
                         (const uint8_t *)aux, (const ampk_mtl_op_args *)a, gx, gy, tx);
}
uint32_t emu_divergences(void) { return EmuRt::g_divergences.load(); }
void emu_reset_divergences(void) { EmuRt::g_divergences.store(0u); }
}
#endif
