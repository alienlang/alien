/* tests/audio_rt/native_oboe_test.cc -- C++17 verification of ext/audio_rt/android/adsp_oboe_host.hpp
 * driving real nonzero signals through both an Alien adsp_aa_ctx arm and a matched C++ comparator arm,
 * plus teardown_req (H2), zero-frame GAP retention (L5), and bad-buffer vs oversized counter checks. */
#include <cmath>
#include <cstdio>
#include <cstring>

#include "android/adsp_oboe_host.hpp"

extern "C" {
ADSP_DECLARE_KERNEL(adsp_w1_gain_mix);
}

struct CppRefState {
  const float *in_inter;
  void *ref_slab;
};

static int32_t cpp_ref_arm(void *user, float *out, uint32_t chans, uint32_t frames) {
  (void)chans;
  auto *st = static_cast<CppRefState *>(user);
  return adsp_w1_gain_mix_process_interleaved(st->ref_slab, st->in_inter, out, frames);
}

int main() {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  int ml1 = 0, ml2 = 0;
  void *slab1 = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml1);
  void *slab2 = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml2);
  if (!slab1 || !slab2 || vt.init(slab1, 48000u) != ADSP_OK || vt.init(slab2, 48000u) != ADSP_OK) {
    std::fprintf(stderr, "[FAIL] oboe_test: slab/init failed\n");
    return 1;
  }

  struct adsp_shim_stats st_alien, st_cpp;
  adsp_shim_stats_init(&st_alien);
  adsp_shim_stats_init(&st_cpp);

  struct adsp_aa_ctx *actx = adsp_aa_ctx_create(&vt, slab1, 48000u, 512u, 2u, 0u, &st_alien);
  if (!actx) return 2;
  adsp_gate_publish_ready(&actx->gate);
  adsp_gate_open(&actx->gate);

  struct adsp_gate cpp_gate;
  adsp_gate_init(&cpp_gate);
  adsp_gate_publish_ready(&cpp_gate);
  adsp_gate_open(&cpp_gate);

  float in_inter[128 * 4];
  for (int f = 0; f < 128; f++) {
    in_inter[f * 4 + 0] = 0.25f + static_cast<float>(f % 13) * 0.03125f;
    in_inter[f * 4 + 1] = -0.125f + static_cast<float>(f % 7) * 0.0625f;
    in_inter[f * 4 + 2] = 0.5f;
    in_inter[f * 4 + 3] = -0.25f;
  }
  CppRefState ref_st = { in_inter, slab2 };

  adsp::OboeComparatorCallback alien_cb(actx);
  adsp::OboeComparatorCallback cpp_cb(cpp_ref_arm, &ref_st, &cpp_gate, &st_cpp, 512u, 2u);

  float out_a[256], out_c[256];
  std::memset(out_a, 0, sizeof(out_a));
  std::memset(out_c, 0, sizeof(out_c));

  /* L5: zero-frame callback must preserve initial GAP into the first nonempty call! */
  if (cpp_cb.dispatch(out_c, 0) != ADSP_AA_CONTINUE || st_cpp.gap_frames_marked != 0u) {
    std::fprintf(stderr, "[FAIL] oboe_test: 0-frame call did not preserve GAP\n");
    return 3;
  }

  int32_t ra = alien_cb.dispatch_with_input(in_inter, out_a, 128);
  int32_t rc = cpp_cb.dispatch(out_c, 128);
  if (ra != ADSP_AA_CONTINUE || rc != ADSP_AA_CONTINUE) {
    std::fprintf(stderr, "[FAIL] oboe_test: dispatch failed (%d, %d)\n", ra, rc);
    return 4;
  }
  if (st_cpp.gap_frames_marked != 1u || st_alien.gap_frames_marked != 1u) {
    std::fprintf(stderr, "[FAIL] oboe_test: GAP not observed on first nonempty call\n");
    return 5;
  }
  if (out_a[0] == 0.0f && out_a[2] == 0.0f) {
    std::fprintf(stderr, "[FAIL] oboe_test: expected nonzero rendered audio\n");
    return 6;
  }
  for (int i = 0; i < 256; i++) {
    if (std::memcmp(&out_a[i], &out_c[i], sizeof(float)) != 0) {
      std::fprintf(stderr, "[FAIL] oboe_test: nonzero bit mismatch at %d\n", i);
      return 7;
    }
  }

  /* H2 + L5: bad buffer sets teardown_req and increments callbacks_bad_buffers (not callbacks_oversized)! */
  if (cpp_cb.dispatch(nullptr, 16) != ADSP_AA_STOP || cpp_cb.teardown_requested() != 1 ||
      st_cpp.callbacks_bad_buffers != 1u || st_cpp.callbacks_oversized != 0u) {
    std::fprintf(stderr, "[FAIL] oboe_test: C++ arm bad-buffer teardown_req/counter check failed\n");
    return 8;
  }
  if (alien_cb.dispatch(out_a, 600) != ADSP_AA_STOP || alien_cb.teardown_requested() != 1 ||
      cpp_cb.dispatch(out_c, 600) != ADSP_AA_STOP || st_cpp.callbacks_oversized != 1u) {
    std::fprintf(stderr, "[FAIL] oboe_test: oversized teardown_req/counter check failed\n");
    return 9;
  }

  /* F10: invalid chans/h_max fail closed (no 32-bit wrap), and positive nonzero rc fails closed! */
  adsp::OboeComparatorCallback bad_ch_cb(cpp_ref_arm, &ref_st, &cpp_gate, &st_cpp, 65536u, 65536u);
  if (bad_ch_cb.dispatch(out_c, 64) != ADSP_AA_STOP || bad_ch_cb.teardown_requested() != 1) {
    std::fprintf(stderr, "[FAIL] oboe_test: huge chans did not fail closed\n");
    return 10;
  }
  adsp::OboeComparatorCallback zero_ch_cb(cpp_ref_arm, &ref_st, &cpp_gate, &st_cpp, 512u, 0u);
  if (zero_ch_cb.dispatch(out_c, 64) != ADSP_AA_STOP || zero_ch_cb.teardown_requested() != 1) {
    std::fprintf(stderr, "[FAIL] oboe_test: zero chans did not fail closed\n");
    return 11;
  }
  auto pos_err_fn = [](void *, float *, uint32_t, uint32_t) -> int32_t { return 1; };
  adsp::OboeComparatorCallback pos_cb(pos_err_fn, nullptr, &cpp_gate, &st_cpp, 512u, 2u);
  out_c[0] = 3.5f;
  uint64_t ce0 = st_cpp.chunk_errors;
  if (pos_cb.dispatch(out_c, 16) != ADSP_AA_CONTINUE || out_c[0] != 0.0f || st_cpp.chunk_errors != ce0 + 1u) {
    std::fprintf(stderr, "[FAIL] oboe_test: positive rc did not fail closed as chunk error\n");
    return 12;
  }

  adsp_aa_ctx_destroy(actx);
  adsp_slab_free(slab1, vt.slab_bytes(), ml1);
  adsp_slab_free(slab2, vt.slab_bytes(), ml2);
  std::printf("[OK] native_oboe_test: nonzero parity, teardown_req, and GAP checks passed\n");
  return 0;
}
