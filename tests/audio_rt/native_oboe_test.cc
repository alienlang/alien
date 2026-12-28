/* Oboe host parity: real signals through both arms, plus teardown, GAP, counters and zero-fill. */
#include <algorithm>
#include <cstdio>
#include <cstring>

#include "android/adsp_oboe_host.hpp"

extern "C" { ADSP_DECLARE_KERNEL(adsp_w1_gain_mix); }
using Cb = adsp::OboeComparatorCallback;
struct Ref { const float *in; void *ref_slab; };

static int fail(int c, const char *w) { std::fprintf(stderr, "[FAIL] oboe_test: %s\n", w); return c; }
#define BAD(c, x) if (x) return fail(c, #x)
static int32_t ref_arm(void *user, float *out, uint32_t, uint32_t frames) {
  auto *st = static_cast<Ref *>(user);
  return adsp_w1_gain_mix_process_interleaved(st->ref_slab, st->in, out, frames);
}
static int renders;
static int32_t count_render(void *, float *, uint32_t, uint32_t) { renders++; return ADSP_OK; }
static int32_t bad_render(void *, float *out, uint32_t chans, uint32_t frames) {
  std::fill_n(out, chans * frames, 1.0f);
  return 1;
}
/* A comparator with its own gate, stats and sentinel-filled buffer. */
struct Arm {
  adsp_gate g; adsp_shim_stats st; Cb cb; float buf[64];
  Arm(adsp::CppRenderFn fn, uint32_t chans, bool open, void *user = nullptr) : cb(fn, user, &g, &st, 512u, chans) {
    adsp_gate_init(&g); adsp_shim_stats_init(&st); adsp_gate_publish_ready(&g);
    if (open) adsp_gate_open(&g);
    std::fill_n(buf, 64, 9.0f);
  }
  /* Silence up to n, then the sentinel. */
  bool zeroed(int n) const {
    return buf[n] == 9.0f && std::all_of(buf, buf + n, [](float x) { return x == 0.0f; });
  }
};

/* Closed and failing callbacks fill with silence, a held gate records validation, an unready one only stops. */
static int check_fills() {
  Arm closed(count_render, 3u, false), err(bad_render, 3u, true);
  BAD(13, closed.cb.dispatch(closed.buf, 16) != ADSP_AA_CONTINUE || renders ||
      closed.st.callbacks_rejected_closed != 1u || closed.st.callbacks_admitted || !closed.zeroed(16 * 3));
  BAD(14, err.cb.dispatch(err.buf, 17) != ADSP_AA_CONTINUE || err.st.chunk_errors != 1u || err.st.frames_rendered ||
      err.st.max_callback_frames != 17u || !err.zeroed(17 * 3) || err.g.word != ADSP_GATE_GAP);
  Arm held(count_render, 2u, true), unready(count_render, 2u, true);
  int gap = 0;
  BAD(15, adsp_gate_try_enter(&held.g, &gap) != ADSP_GATE_ADMITTED);
  int32_t bad = held.cb.dispatch(nullptr, 16), big = held.cb.dispatch(held.buf, 600);
  BAD(16, bad != ADSP_AA_STOP || big != ADSP_AA_STOP || held.cb.teardown_requested() != 1 || renders ||
      held.st.callbacks_rejected_held != 2u || held.st.callbacks_bad_buffers != 1u ||
      held.st.callbacks_oversized != 1u || held.st.callbacks_admitted || !(held.g.word & ADSP_GATE_B));
  unready.g.ready = 0u;
  BAD(17, unready.cb.dispatch(unready.buf, 16) != ADSP_AA_STOP || unready.cb.teardown_requested() != 1 || renders ||
      unready.st.callbacks_rejected_unready != 1u || unready.g.word != ADSP_GATE_GAP || !unready.zeroed(0));
  return 0;
}

int main() {
  adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  int locked[2] = {};
  void *slab[2];
  for (int i = 0; i < 2; i++) {
    slab[i] = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &locked[i]);
    BAD(1, !slab[i] || vt.init(slab[i], 48000u) != ADSP_OK);
  }
  adsp_shim_stats sa;
  adsp_shim_stats_init(&sa);
  adsp_aa_ctx *actx = adsp_aa_ctx_create(&vt, slab[0], 48000u, 512u, 2u, 0u, &sa);
  if (!actx) return 2;
  adsp_gate_publish_ready(&actx->gate); adsp_gate_open(&actx->gate);
  float in[128 * 4], out_a[256] = {}, out_c[256] = {};
  for (int i = 0; i < 512; i++) in[i] = 0.25f + static_cast<float>(i % 13) * 0.03125f;
  Ref ref = { in, slab[1] };
  Cb acb(actx);
  Arm c(ref_arm, 2u, true, &ref);
  /* L5: a zero-frame callback keeps the initial GAP for the first nonempty call. */
  BAD(3, c.cb.dispatch(out_c, 0) != ADSP_AA_CONTINUE || c.st.gap_frames_marked);
  BAD(4, acb.dispatch_with_input(in, out_a, 128) != ADSP_AA_CONTINUE ||
      c.cb.dispatch(out_c, 128) != ADSP_AA_CONTINUE);
  BAD(5, c.st.gap_frames_marked != 1u || sa.gap_frames_marked != 1u || c.g.word);
  BAD(6, out_a[0] == 0.0f && out_a[2] == 0.0f);
  BAD(7, std::memcmp(out_a, out_c, sizeof(out_a)) != 0);
  /* H2 + L5: a bad buffer is not an oversized one, and both request teardown. */
  BAD(8, c.cb.dispatch(nullptr, 16) != ADSP_AA_STOP || c.cb.teardown_requested() != 1 ||
      c.st.callbacks_bad_buffers != 1u || c.st.callbacks_oversized);
  BAD(9, acb.dispatch(out_a, 600) != ADSP_AA_STOP || acb.teardown_requested() != 1 ||
      c.cb.dispatch(out_c, 600) != ADSP_AA_STOP || c.st.callbacks_oversized != 1u);
  /* F10: invalid channel counts fail closed. */
  for (uint32_t chans : {65536u, 0u}) {
    Cb invalid(ref_arm, &ref, &c.g, &c.st, chans ? 65536u : 512u, chans);
    BAD(chans ? 10 : 11, invalid.dispatch(out_c, 64) != ADSP_AA_STOP || invalid.teardown_requested() != 1);
  }
  if (int bad = check_fills()) return bad;
  adsp_aa_ctx_destroy(actx);
  for (int i = 0; i < 2; i++) adsp_slab_free(slab[i], vt.slab_bytes(), locked[i]);
  std::printf("[OK] native_oboe_test: nonzero parity, teardown_req, GAP, zero-fill, held and unready checks\n");
  return 0;
}
