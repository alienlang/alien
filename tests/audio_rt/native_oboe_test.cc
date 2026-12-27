/* Oboe host parity: real signals through the Alien and C++ arms, plus teardown, GAP, counters, and zero-fill. */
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
static int32_t no_render(void *user, float *, uint32_t, uint32_t) { *static_cast<int *>(user) += 1; return ADSP_OK; }
static int32_t bad_render(void *, float *out, uint32_t chans, uint32_t frames) {
  for (uint32_t i = 0; i < chans * frames; i++) out[i] = 1.0f + static_cast<float>(i);
  return 1;
}
static void setup(struct adsp_gate *g, struct adsp_shim_stats *st, bool open) {
  adsp_gate_init(g); adsp_shim_stats_init(st); adsp_gate_publish_ready(g);
  if (open) adsp_gate_open(g);
}
/* Silence up to n, with the sentinel just past it intact. */
static bool zeroed(const float *buf, int n) {
  for (int i = 0; i < n; i++) if (buf[i] != 0.0f) return false;
  return buf[n] == 9.0f;
}

/* Closed and failing callbacks still fill with silence, and a held gate still records validation. */
static int check_fills() {
  float buf[64];
  struct adsp_gate g; struct adsp_shim_stats st; int renders = 0;
  for (float &x : buf) x = 9.0f;
  setup(&g, &st, false);
  Cb closed(no_render, &renders, &g, &st, 512u, 3u);
  BAD(13, closed.dispatch(buf, 16) != ADSP_AA_CONTINUE || renders || st.callbacks_rejected_closed != 1u ||
      st.callbacks_admitted || !zeroed(buf, 16 * 3));
  for (float &x : buf) x = 9.0f;
  setup(&g, &st, true);
  Cb err(bad_render, nullptr, &g, &st, 512u, 3u);
  BAD(14, err.dispatch(buf, 17) != ADSP_AA_CONTINUE || st.chunk_errors != 1u || st.frames_rendered ||
      st.max_callback_frames != 17u || !zeroed(buf, 17 * 3));
  setup(&g, &st, true);
  int gap = 0;
  BAD(15, adsp_gate_try_enter(&g, &gap) != ADSP_GATE_ADMITTED);
  Cb held(no_render, &renders, &g, &st, 512u, 2u);
  int32_t bad = held.dispatch(nullptr, 16), big = held.dispatch(buf, 600);
  adsp_gate_exit(&g);
  BAD(16, bad != ADSP_AA_STOP || big != ADSP_AA_STOP || held.teardown_requested() != 1 || renders ||
      st.callbacks_rejected_held != 2u || st.callbacks_bad_buffers != 1u || st.callbacks_oversized != 1u ||
      st.callbacks_admitted);
  return 0;
}

int main() {
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_gain_mix);
  int ml1 = 0, ml2 = 0;
  void *slab1 = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml1);
  void *slab2 = adsp_slab_alloc(vt.slab_bytes(), vt.slab_align(), &ml2);
  BAD(1, !slab1 || !slab2 || vt.init(slab1, 48000u) != ADSP_OK || vt.init(slab2, 48000u) != ADSP_OK);
  struct adsp_shim_stats sa, sc;
  struct adsp_gate gate;
  setup(&gate, &sc, true);
  adsp_shim_stats_init(&sa);
  struct adsp_aa_ctx *actx = adsp_aa_ctx_create(&vt, slab1, 48000u, 512u, 2u, 0u, &sa);
  if (!actx) return 2;
  adsp_gate_publish_ready(&actx->gate); adsp_gate_open(&actx->gate);
  float in[128 * 4], out_a[256] = {}, out_c[256] = {};
  for (int f = 0; f < 128; f++) {
    in[f * 4] = 0.25f + static_cast<float>(f % 13) * 0.03125f;
    in[f * 4 + 1] = -0.125f + static_cast<float>(f % 7) * 0.0625f;
    in[f * 4 + 2] = 0.5f; in[f * 4 + 3] = -0.25f;
  }
  Ref ref = { in, slab2 };
  Cb acb(actx), cb(ref_arm, &ref, &gate, &sc, 512u, 2u);
  /* L5: a zero-frame callback keeps the initial GAP for the first nonempty call. */
  BAD(3, cb.dispatch(out_c, 0) != ADSP_AA_CONTINUE || sc.gap_frames_marked);
  BAD(4, acb.dispatch_with_input(in, out_a, 128) != ADSP_AA_CONTINUE ||
      cb.dispatch(out_c, 128) != ADSP_AA_CONTINUE);
  BAD(5, sc.gap_frames_marked != 1u || sa.gap_frames_marked != 1u);
  BAD(6, out_a[0] == 0.0f && out_a[2] == 0.0f);
  BAD(7, std::memcmp(out_a, out_c, sizeof(out_a)) != 0);
  /* H2 + L5: a bad buffer is not an oversized one, and both request teardown. */
  BAD(8, cb.dispatch(nullptr, 16) != ADSP_AA_STOP || cb.teardown_requested() != 1 ||
      sc.callbacks_bad_buffers != 1u || sc.callbacks_oversized);
  BAD(9, acb.dispatch(out_a, 600) != ADSP_AA_STOP || acb.teardown_requested() != 1 ||
      cb.dispatch(out_c, 600) != ADSP_AA_STOP || sc.callbacks_oversized != 1u);
  /* F10: invalid channels and a positive render status fail closed. */
  Cb huge(ref_arm, &ref, &gate, &sc, 65536u, 65536u);
  Cb none(ref_arm, &ref, &gate, &sc, 512u, 0u);
  BAD(10, huge.dispatch(out_c, 64) != ADSP_AA_STOP || huge.teardown_requested() != 1);
  BAD(11, none.dispatch(out_c, 64) != ADSP_AA_STOP || none.teardown_requested() != 1);
  Cb pos(bad_render, nullptr, &gate, &sc, 512u, 2u);
  uint64_t ce0 = sc.chunk_errors;
  BAD(12, pos.dispatch(out_c, 16) != ADSP_AA_CONTINUE || out_c[0] != 0.0f || sc.chunk_errors != ce0 + 1u);
  if (int bad = check_fills()) return bad;
  adsp_aa_ctx_destroy(actx);
  adsp_slab_free(slab1, vt.slab_bytes(), ml1); adsp_slab_free(slab2, vt.slab_bytes(), ml2);
  std::printf("[OK] native_oboe_test: nonzero parity, teardown_req, GAP, zero-fill, and held checks passed\n");
  return 0;
}
