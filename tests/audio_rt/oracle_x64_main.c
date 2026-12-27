/* tests/audio_rt/oracle_x64_main.c -- C-ABI vtable and MXCSR primitives for
 * tests/audio_rt/oracle_x64_driver.aln (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.6, 5.7, 7.2).
 * The typed vtable stays in C on purpose: the compiler checks every generated kernel header
 * against these signatures, which a table of void pointers wouldn't do. The MXCSR wrapper in
 * adsp_oracle_x64.h is also part of what's under test, so C runs it and the Alien driver chooses
 * the hostile state and decides whether the restoration kept its control and sticky bits. */
#include <stddef.h>
#include <stdint.h>
#include "adsp_abi.h"
#include "adsp_oracle_x64.h"
#include "adsp_gm_f.h"
#include "adsp_gm_u.h"
#include "adsp_ops.h"
#include "adsp_w1_gain_mix.h"
#include "adsp_w1_biquad8.h"
#include "adsp_w2_svf16.h"
#include "adsp_w1_delay.h"
#include "adsp_core_chain.h"
#include "adsp_xf_fb.h"

struct ox_vt {
  uint32_t (*abi_v)(void); uint64_t (*hash)(void);
  uint32_t (*s_bytes)(void); uint32_t (*s_align)(void);
  uint32_t (*max_f)(void); uint32_t (*ch_in)(void); uint32_t (*ch_out)(void);
  uint32_t (*lat)(void); uint32_t (*rcap)(void);
  int32_t (*init)(void *, uint32_t);
  int32_t (*pset)(void *, uint32_t, double);
  int32_t (*tset)(void *, uint32_t, const float *, uint32_t);
  int32_t (*bset)(void *, uint32_t, const double *, uint32_t);
  int32_t (*pf)(const void *);
  int32_t (*pos)(const void *, uint32_t *);
  int32_t (*push)(void *, const struct adsp_event *, uint32_t);
  int32_t (*proc)(void *, const float *const *, float *const *, uint32_t);
  int32_t (*proci)(void *, const float *, float *, uint32_t);
};

#define OX_VT(p) { \
  p##_abi_version, p##_layout_hash, p##_slab_bytes, p##_slab_align, p##_max_frames, \
  p##_channels_in, p##_channels_out, p##_latency_frames, p##_ring_capacity, \
  p##_init, p##_param_set, p##_table_set, p##_bank_set, p##_prefault, p##_position, \
  p##_ring_push_n, p##_process, p##_process_interleaved }

static const struct ox_vt g_vt[9] = {
  OX_VT(adsp_gm_f), OX_VT(adsp_gm_u), OX_VT(adsp_ops), OX_VT(adsp_w1_gain_mix),
  OX_VT(adsp_w1_biquad8), OX_VT(adsp_w2_svf16), OX_VT(adsp_w1_delay),
  OX_VT(adsp_core_chain), OX_VT(adsp_xf_fb)
};

#define OF(f, v) (offsetof(struct ox_vt, f) == (v))
/* `struct ox_vt` slots read by oracle_x64_driver.aln (`call-c-fn` for every call). */
_Static_assert(sizeof(void *) == 8 && sizeof(struct ox_vt) == 144 && OF(abi_v, 0) && OF(hash, 8) && OF(s_bytes, 16) &&
                   OF(s_align, 24) && OF(max_f, 32) && OF(ch_in, 40) && OF(ch_out, 48) && OF(lat, 56) && OF(rcap, 64) &&
                   OF(init, 72) && OF(pset, 80) && OF(tset, 88) && OF(bset, 96) && OF(pf, 104) && OF(pos, 112) &&
                   OF(push, 120) && OF(proc, 128) && OF(proci, 136),
               "oracle_x64_driver.aln struct ox_vt layout mismatch");

int32_t ox_has_fma(void) { return adsp_x64_has_usable_fma(); }
const void *ox_vt_ptr(int32_t k) { return &g_vt[k]; }
/* Install hostile MXCSR `h`, enter the wrapper under test, and pack what leave needs. */
uint64_t ox_hostile_enter(uint32_t h) {
  uint32_t o = adsp_x64_get_mxcsr();
  adsp_x64_set_mxcsr(h);
  return (uint64_t)o | ((uint64_t)adsp_x64_fp_enter() << 32);
}
/* Leave the wrapper, report the MXCSR it restored, then put the caller's back. */
uint32_t ox_hostile_leave(uint64_t st) {
  adsp_x64_fp_leave((uint32_t)(st >> 32));
  uint32_t a = adsp_x64_get_mxcsr();
  adsp_x64_set_mxcsr((uint32_t)st);
  return a;
}
