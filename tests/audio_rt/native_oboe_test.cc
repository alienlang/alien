/* C++17 ABI of the Oboe comparator. The Alien parity and lazy-binding drivers call it. */
#include <new>

#include "android/adsp_oboe_host.hpp"

struct Smoke final : adsp::OboeComparatorCallback {
  using OboeComparatorCallback::OboeComparatorCallback;
};
extern "C" {
ADSP_DECLARE_KERNEL(adsp_w1_gain_mix);
const adsp_kernel_vtable *oboe_kernel() {
  static constexpr adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  return &vt;
}
uint32_t oboe_size() { return sizeof(Smoke); }
void oboe_alien(void *self, adsp_aa_ctx *ctx) { new (self) Smoke(ctx); }
void oboe_cpp(void *self, adsp::CppRenderFn fn, void *user, adsp_gate *g, adsp_shim_stats *st, uint32_t h_max, uint32_t n) {
  new (self) Smoke(fn, user, g, st, h_max, n);
}
void oboe_destroy(Smoke *cb) { cb->~Smoke(); }
int32_t oboe_dispatch(Smoke *cb, const float *in, void *out, int32_t n) {
  return in ? cb->dispatch_with_input(in, out, n) : cb->dispatch(out, n);
}
int oboe_teardown(const Smoke *cb) { return cb->teardown_requested(); }
}
