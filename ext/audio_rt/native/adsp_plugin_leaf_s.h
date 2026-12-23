/* Private hidden prototypes for Typed Alien-S zero-GC WASAPI, CLAP and AUv3 plugin leaves
 * (`ext/audio_rt/native/adsp_plugin_leaf_s.aln`, compiled via `--alien-s --hidden --allow-fp-simd -O2 --verify-ir`). */
#ifndef ALIEN_AUDIO_RT_ADSP_PLUGIN_LEAF_S_H
#define ALIEN_AUDIO_RT_ADSP_PLUGIN_LEAF_S_H
#include <stddef.h>
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_plugin_leaf_s requires a little-endian target"
#endif
#ifdef __cplusplus
extern "C" {
#endif
#ifndef _WIN32
#if defined(__GNUC__) || defined(__clang__)
#define ADSP_PLG_HIDDEN __attribute__((visibility("hidden")))
#else
#define ADSP_PLG_HIDDEN
#endif
ADSP_PLG_HIDDEN int64_t adsp_s_plg_ctz64(int64_t x);
ADSP_PLG_HIDDEN double adsp_s_plg_clamp_f64(double v, double lo, double hi, double df);
ADSP_PLG_HIDDEN double adsp_s_plg_midi_pitch(double hz, int64_t sample_rate, int64_t dt_norm);
ADSP_PLG_HIDDEN double adsp_s_plg_midi_vel(int64_t vel);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_clap_sr(double sr);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_fill_param_ev(uint8_t *ev_base, int64_t ev_len, int64_t target, int64_t when, double val);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_wasapi_init_ok(int64_t share_mode, int64_t has_val, int64_t ci, int64_t co, int64_t ptr_flags);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_wasapi_fifo_cap(int64_t buf_frames);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_wasapi_avail(int64_t share_mode, int64_t buf_frames, int64_t pad);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_wasapi_pack_cap(uint8_t *dst_base, int64_t dst_len, const uint8_t *raw_base, int64_t raw_len, int64_t meta, int64_t off_chunk);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_wasapi_chunk_fixup(uint8_t *in_base, int64_t in_len, int64_t ci_flags, int64_t popped, int64_t chunk);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_au_clamp_time(int64_t base_ts, int64_t off, int64_t chunk, int64_t ev_t);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_au_chunk_end(int64_t base_ts, int64_t off, int64_t chunk);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_au_find_slot(const uint8_t *params_base, int64_t params_len, int64_t n_params, int64_t param_id);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_au_check_in(const uint8_t *in_base, int64_t in_len, int64_t ch_in, int64_t need_bytes);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_au_prep_out(uint8_t *out_base, int64_t out_len, const uint8_t *out_ptrs_base, int64_t out_ptrs_len, int64_t ch_out, int64_t need_bytes);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_au_alloc_voice(const uint8_t *vs_base, int64_t vs_len, int64_t vc);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_au_commit_on(uint8_t *vs_base, int64_t vs_len, int64_t v, int64_t ch_key);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_au_match_midi(const uint8_t *vs_base, int64_t vs_len, int64_t vc, int64_t ch_key);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_au_suffix_arm(uint8_t *vs_base, int64_t vs_len, int64_t vc, int64_t ch_key, int64_t arm_all);
ADSP_PLG_HIDDEN int64_t adsp_s_plg_clap_ev_decode(const uint8_t *ev_base, int64_t ev_len, uint8_t *out_base, int64_t out_len);
#else
/* Ticketed temporary _WIN32 fallback for the 5 WASAPI + 2 CLAP leaves until --alien-s adds x86-64-pc-windows-msvc
 * COFF emission (matching ext/audio_rt/native/adsp_native_leaf_s.h; Phase 3 Design section 4.4). */
#include <string.h>
static inline int64_t adsp_s_plg_clap_sr(double s) { return s >= 1.0 && s <= 384000.0 ? (int64_t)(s + 0.5) : 0; }
static inline uint32_t adsp_plg_w32_ru32(const uint8_t *p, size_t o) { uint32_t v; memcpy(&v, p + o, 4); return v; }
static inline void adsp_plg_w32_wu32(uint8_t *p, size_t o, uint32_t v) { memcpy(p + o, &v, 4); }
static inline int64_t adsp_s_plg_wasapi_init_ok(int64_t sm, int64_t hv, int64_t ci, int64_t co, int64_t pf) {
  if ((pf & 1) == 0 || (sm != 0 && sm != 1) || (sm == 0 && (pf & 2) == 0) || (pf & 4) == 0) return 0;
  if (((pf & 8) != 0 && (pf & 16) == 0) || ci < 0 || ci > 32 || co <= 0 || co > 32 || (hv != 0 && ci == 0)) return 0;
  return 1;
}
static inline int64_t adsp_s_plg_wasapi_fifo_cap(int64_t bf) {
  if (bf <= 0 || bf > 16384) return 0;
  uint64_t v = ((uint64_t)bf << 2) - 1ull;
  v |= v >> 1; v |= v >> 2; v |= v >> 4; v |= v >> 8; v |= v >> 16;
  uint64_t p = v + 1ull;
  return (int64_t)(p < 256ull ? 256ull : p);
}
static inline int64_t adsp_s_plg_wasapi_avail(int64_t sm, int64_t bf, int64_t pad) {
  if (sm == 0) return ((uint64_t)pad < (uint64_t)bf) ? (bf - pad) : 0;
  return bf;
}
static inline int64_t adsp_s_plg_wasapi_pack_cap(uint8_t *dst, int64_t dl, const uint8_t *raw, int64_t rl, int64_t meta, int64_t oc) {
  int64_t flags = meta & 255, ci = (meta >> 8) & 255, hv = (meta >> 16) & 1, rnull = (meta >> 17) & 1;
  int64_t off = (int64_t)((uint64_t)oc & 0xFFFFFFFFull), chunk = (int64_t)(((uint64_t)oc >> 32) & 0xFFFFFFFFull);
  int64_t aci = hv ? (ci - 1) : ci;
  if (ci <= 0 || ci > 32 || aci < 0 || chunk <= 0 || chunk > 16384 || off > 1073741823 || !dst || dl < ((chunk * ci) << 2))
    return -1;
  int64_t need_raw = ((off + chunk) * aci) << 2;
  int64_t raw_short = (aci > 0 && (rnull != 0 || !raw || rl < need_raw)) ? 1 : 0;
  int64_t is_sil = ((flags & 2) != 0 || rnull != 0 || raw_short != 0) ? 1 : 0;
  int64_t is_disc = (is_sil != 0 || (flags & 5) != 0) ? 1 : 0;
  uint32_t vmark = is_disc ? 0u : 0x3F800000u;
  for (int64_t f = 0; f < chunk; ++f) {
    size_t doff = (size_t)((f * ci) << 2), soff = (size_t)(((off + f) * aci) << 2);
    for (int64_t c = 0; c < aci; ++c) {
      size_t co = (size_t)(c << 2);
      uint32_t sv = (!is_sil) ? adsp_plg_w32_ru32(raw, soff + co) : 0u;
      adsp_plg_w32_wu32(dst, doff + co, sv);
    }
    if (hv) adsp_plg_w32_wu32(dst, doff + (size_t)((ci - 1) << 2), vmark);
  }
  return is_disc;
}
static inline int64_t adsp_s_plg_wasapi_chunk_fixup(uint8_t *in_b, int64_t il, int64_t cf, int64_t popped, int64_t chunk) {
  int64_t ci = cf & 255, hv = (cf >> 8) & 1, g0 = (cf >> 9) & 1, mk = 0;
  if (ci <= 0 || ci > 32 || popped < 0 || chunk < popped || chunk > 16384 || il < ((chunk * ci) << 2)) return 0;
  if (popped < chunk) {
    memset(in_b + (size_t)((popped * ci) << 2), 0, (size_t)(((chunk - popped) * ci) << 2));
    if (hv) mk += (chunk - popped);
  }
  if (g0 && hv && popped > 0) { adsp_plg_w32_wu32(in_b, (size_t)((ci - 1) << 2), 0u); mk += 1; }
  return mk;
}
static inline int64_t adsp_s_plg_clap_ev_decode(const uint8_t *ev, int64_t n, uint8_t *out, int64_t ol) {
  uint16_t sp, ty, ch, key; uint32_t nid, xid; int64_t o[4] = {0, 0, 0, 0}, ex;
  if (!ev || !out || n < 16 || ol < 32) return 0;
  memcpy(&sp, ev + 8, 2); memcpy(&ty, ev + 10, 2);
  if (sp != 0u || (ty == 5u ? n < 56 : (n < 40 || ty == 3u || ty > 4u))) return 0;
  if (ty == 5u) { o[0] = (int64_t)adsp_plg_w32_ru32(ev, 16); memcpy(&o[2], ev + 48, 8); memcpy(out, o, 32); return 1; }
  ex = ty == 4u ? 4 : 0; memcpy(&xid, ev + 16, 4); memcpy(&nid, ev + 16 + ex, 4);
  memcpy(&ch, ev + 22 + ex, 2); memcpy(&key, ev + 24 + ex, 2);
  if (ty == 4u && xid != 0u) return 0;
  o[0] = (int64_t)((uint32_t)key | ((uint32_t)ch << 16)); o[1] = (int64_t)(int32_t)nid;
  memcpy(&o[2], ev + 32, 8); o[3] = (int64_t)(int16_t)key; memcpy(out, o, 32);
  return ty == 0u ? 2 : (ty == 4u ? 4 : 3);
}
#endif /* _WIN32 */
#ifdef __cplusplus
}
#endif
#endif /* ALIEN_AUDIO_RT_ADSP_PLUGIN_LEAF_S_H */
