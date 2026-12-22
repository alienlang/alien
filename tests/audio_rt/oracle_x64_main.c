/* tests/audio_rt/oracle_x64_main.c -- Minimal C-ABI vtable table & hostile-MXCSR trampoline for
 * tests/audio_rt/oracle_x64_driver.aln (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.6, 5.7, 7.2). */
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
#include "ops_offsets.h"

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

static const uint64_t g_offs[29] = {
  GM_F_HASH, GM_F_SLAB_BYTES, GM_F_SLAB_ALIGN, GM_F_OFF_STATS, OPS_OFF_RING,
  OPS_OFF_ST_F32, OPS_OFF_ST_F64, OPS_OFF_ST_I32, OPS_OFF_ST_I64, OPS_OFF_ST_I16,
  OPS_OFF_DL, OPS_OFF_BLK_SUM, OPS_OFF_CTL_CNT, OPS_OFF_PR, OPS_OFF_PR64,
  OPS_OFF_TB, OPS_OFF_BA, OPS_OFF_BT, OPS_OFF_BP, OPS_OFF_BS, OPS_OFF_BLK0,
  OPS_OFF_STATS, OPS_OFF_SCHED, OPS_SCHED_CNT, W1_BQ_OFF_ST, W1_BQ_OFF_XF,
  W1_BQ_OFF_HIST, W1_BQ_OFF_ACT, W1_BQ_OFF_TGT
};
static const uint64_t g_offs2[6] = {
  W1_BQ_OFF_PND, W1_BQ_OFF_SCHED, W2_XFFB_OFF_DL, W2_XFFB_OFF_SCHED, W2_SVF_OFF_ST, 0ull
};

static int g_vg = 0;

#define H_WRAP(hostile, expr) do { \
  if (!(hostile) || g_vg) return (expr); \
  uint32_t _o = adsp_x64_get_mxcsr(), _h = 0xFFC0u | 0x0021u; \
  adsp_x64_set_mxcsr(_h); uint32_t _s = adsp_x64_fp_enter(); \
  int32_t _rc = (expr); adsp_x64_fp_leave(_s); \
  uint32_t _a = adsp_x64_get_mxcsr(); adsp_x64_set_mxcsr(_o); \
  if ((_a & ADSP_X64_MXCSR_CTRL_MASK) != (_h & ADSP_X64_MXCSR_CTRL_MASK) || \
      (_a & ADSP_X64_MXCSR_STICKY_MASK) != (_h & ADSP_X64_MXCSR_STICKY_MASK)) return -99; \
  return _rc; \
} while (0)

#define OF(f, v) (offsetof(struct ox_vt, f) == (v))
/* `struct ox_vt` slots read by oracle_x64_driver.aln (`call-c-fn` for meta getters and every non-hostile call). */
_Static_assert(sizeof(void *) == 8 && sizeof(struct ox_vt) == 144 && OF(abi_v, 0) && OF(hash, 8) && OF(s_bytes, 16) &&
                   OF(s_align, 24) && OF(max_f, 32) && OF(ch_in, 40) && OF(ch_out, 48) && OF(lat, 56) && OF(rcap, 64) &&
                   OF(init, 72) && OF(pset, 80) && OF(tset, 88) && OF(bset, 96) && OF(pf, 104) && OF(pos, 112) &&
                   OF(push, 120) && OF(proc, 128) && OF(proci, 136),
               "oracle_x64_driver.aln struct ox_vt layout mismatch");

void ox_set_vg(int32_t v) { g_vg = (v != 0); }
int32_t ox_has_fma(void) { return adsp_x64_has_usable_fma(); }
uint64_t ox_off(int32_t i) { return (i < 29) ? g_offs[i] : g_offs2[i - 29]; }
const void *ox_vt_ptr(int32_t k) { return &g_vt[k]; }
int32_t ox_init(int32_t k, void *s, uint32_t r, int32_t h) { H_WRAP(h, g_vt[k].init(s, r)); }
int32_t ox_pset(int32_t k, void *s, uint32_t i, double v, int32_t h) { H_WRAP(h, g_vt[k].pset(s, i, v)); }
int32_t ox_bset(int32_t k, void *s, uint32_t i, const double *c, uint32_t n, int32_t h) { H_WRAP(h, g_vt[k].bset(s, i, c, n)); }
int32_t ox_push(int32_t k, void *s, const struct adsp_event *e, uint32_t n, int32_t h) { H_WRAP(h, g_vt[k].push(s, e, n)); }
int32_t ox_proc(int32_t k, void *s, const float *const *i, float *const *o, uint32_t n, int32_t h) { H_WRAP(h, g_vt[k].proc(s, i, o, n)); }
