/* Minimal C++17 hardware-MXCSR MSL shader bridge for Pure-Alien rt_msl_mxcsr_smoke.aln.
 * Dedicated -frounding-math -fno-lto (+ -mfma when supported) TU pinning worker threads to hardware MXCSR. x86-64 only. */
#define MSL_BRIDGE_COMMON_IMPL 1
#include "msl/msl_tg_rt.h"

#include <immintrin.h>

using MxRt = MslTgRt<float>;

static inline void set_hw_mxcsr(uint32_t val) {
    _mm_setcsr(val);
    asm volatile("" ::: "memory");
}

namespace msl_hw_ns {
#define MSL_RT MxRt
#include "msl/msl_kernels.h"
} /* namespace msl_hw_ns */

extern "C" {
void mx_set_csr(uint32_t v) { set_hw_mxcsr(v); }
uint32_t mx_get_csr(void) { return (uint32_t)_mm_getcsr(); }
void mx_probe_math(uint32_t mxcsr, void *ctrl, const void *in_u, void *out_u, const void *pa, uint32_t gx, uint32_t tx) {
    auto init = [&](int ph) { if (ph == 0) set_hw_mxcsr(mxcsr); };
    ampk_mtl_probe_args pv = *(const ampk_mtl_probe_args *)pa;
    MxRt::dispatch_1d(gx, tx, init, [&](uint32_t g, uint32_t t, uint32_t n) {
        msl_hw_ns::ampk_k_probe_math((uint8_t *)ctrl, (const uint32_t *)in_u, (uint32_t *)out_u, pv, g, t, n);
    });
}
void mx_dispatch_op(uint32_t mxcsr, uint32_t kind, void *slab, const void *wb, const void *aux,
                    const void *a, uint32_t gx, uint32_t gy, uint32_t tx) {
    auto init = [&](int ph) { if (ph == 0) set_hw_mxcsr(mxcsr); };
    MSL_DISPATCH_OP_BODY(MxRt, msl_hw_ns, init, kind, (uint8_t *)slab, (const uint8_t *)wb,
                         (const uint8_t *)aux, (const ampk_mtl_op_args *)a, gx, gy, tx);
}
void mx_div_sqrt_worker(uint32_t mxcsr, const void *div_in, void *div_out, uint32_t ndiv,
                        const void *sq_in, void *sq_out, uint32_t nsqrt) {
    const uint32_t *di = (const uint32_t *)div_in, *si = (const uint32_t *)sq_in;
    uint32_t *do_ = (uint32_t *)div_out, *so = (uint32_t *)sq_out;
    std::thread worker([&]() {
        set_hw_mxcsr(mxcsr);
        for (uint32_t i = 0u; i < ndiv; i++)
            do_[i] = ampk_f32_bits(msl_hw_ns::ampk_f32_div(ampk_bits_f32(di[2u * i]), ampk_bits_f32(di[2u * i + 1u])));
        for (uint32_t i = 0u; i < nsqrt; i++)
            so[i] = ampk_f32_bits(msl_hw_ns::ampk_f32_sqrt(ampk_bits_f32(si[i])));
    });
    worker.join();
}
uint32_t mx_divergences(void) { return MxRt::g_divergences.load(); }
}
