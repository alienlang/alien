/* Minimal C++17 strict MSL shader bridge for Pure-Alien rt_msl_cpu_emu.aln.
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
#include "msl/msl_tg_rt.h"

using EmuRt = MslTgRt<float>;

namespace msl_ns {
#define MSL_RT EmuRt
#include "msl/msl_kernels.h"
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
/* pthread start routine: compare the MSL square root with ampk_sqrt_f32 for each input in [scan[0], scan[1]). At the first
 * mismatch store 1, the input, and both results from scan[2] on, and stop. */
static void *sqrt_scan(void *arg) {
    uint64_t *scan = (uint64_t *)arg;
    for (uint64_t u = scan[0]; u < scan[1]; u++) {
        float x = ampk_bits_f32((uint32_t)u);
        uint32_t got = ampk_f32_bits(msl_ns::ampk_f32_sqrt(x)), want = ampk_f32_bits(ampk_sqrt_f32(x));
        if (got != want) { scan[2] = 1u; scan[3] = u; scan[4] = got; scan[5] = want; break; }
    }
    return nullptr;
}
void *(*emu_sqrt_scan_entry(void))(void *) { return sqrt_scan; }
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
