/* Native C++17 ABI for the Metal emulation drivers. */
#include "msl/msl_tg_rt.h"

namespace msl_ns {
using namespace msl_host;
#include "msl/msl_kernels.h"
} /* namespace msl_ns */

extern "C" {
void emu_probe_math(void *ctrl, const void *in_u, void *out_u, const void *pa, uint32_t gx, uint32_t tx) {
    ampk_mtl_probe_args pv = *(const ampk_mtl_probe_args *)pa;
    MslTgRt::dispatch(gx, 1, tx, [&](uint32_t g, uint32_t, uint32_t t) {
        msl_ns::ampk_k_probe_math((uint8_t *)ctrl, (const uint32_t *)in_u, (uint32_t *)out_u, pv, g, t, tx);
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
        MslTgRt::dispatch(1u, 1u, 32u, [](uint32_t, uint32_t, uint32_t t) {
            if (t != 7u) msl_ns::threadgroup_barrier(msl_ns::mem_flags::mem_threadgroup);
        });
        return;
    }
    MSL_DISPATCH_OP_BODY(msl_ns, kind, static_cast<uint8_t *>(slab), static_cast<const uint8_t *>(wb),
                         static_cast<const uint8_t *>(aux), static_cast<const ampk_mtl_op_args *>(a), gx, gy, tx);
}
uint32_t emu_divergences(void) { return MslTgRt::divergences.load(); }
void emu_reset_divergences(void) { MslTgRt::divergences.store(0u); }

#ifdef MSL_SOFTWARE_FTZ
void *emu_software_policy(void) { return &msl_policy; }
#endif
}
