/* Private internal prototypes for Typed Alien-S zero-GC native leaves
 * (`lib/audio_rt/adsp_native_leaf_s.aln`, compiled via `--alien-s -O2 --out-obj`). */
#ifndef ALIEN_AUDIO_RT_ADSP_NATIVE_LEAF_S_H
#define ALIEN_AUDIO_RT_ADSP_NATIVE_LEAF_S_H
#include <stddef.h>
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_native_leaf_s requires a little-endian target"
#endif
#ifdef __cplusplus
extern "C" {
#endif
#ifndef _WIN32
#if defined(__GNUC__) || defined(__clang__)
#define ADSP_LEAF_HIDDEN __attribute__((visibility("hidden")))
#else
#define ADSP_LEAF_HIDDEN
#endif
ADSP_LEAF_HIDDEN int64_t adsp_s_fifo_init(uint8_t *f_base, int64_t f_len, int64_t backing_addr, int64_t cap_frames, int64_t chans);
ADSP_LEAF_HIDDEN int64_t adsp_s_fifo_plan(const uint8_t *f_base, int64_t f_len, int64_t wr, int64_t rd, int64_t nf_pop, int64_t *out);
ADSP_LEAF_HIDDEN int64_t adsp_s_shim_stats_init(uint8_t *st_base, int64_t st_len);
ADSP_LEAF_HIDDEN int64_t adsp_s_wait_backoff_ns(int64_t start_ns, int64_t now_ns, int64_t timeout_ns, int64_t iter);
ADSP_LEAF_HIDDEN int64_t adsp_s_vtable_ptrs_ok(const uint8_t *vt_base, int64_t vt_len, int64_t h_max);
ADSP_LEAF_HIDDEN int64_t adsp_s_slab_metrics_ok(int64_t mf, int64_t sb, int64_t sa);
ADSP_LEAF_HIDDEN int64_t adsp_s_prefault(uint8_t *buf_base, int64_t buf_len, int64_t zero_all);
ADSP_LEAF_HIDDEN int64_t adsp_s_swap_init_check(int64_t sr, int64_t mf, int64_t vt_mf, int64_t ci, int64_t co);
ADSP_LEAF_HIDDEN int64_t adsp_s_swap_finish_init(uint8_t *r_base, int64_t r_len, uint64_t *xptrs, int64_t dims, int64_t xb, int64_t xp);
ADSP_LEAF_HIDDEN int64_t adsp_s_swap_reclaim_apply(uint8_t *r_base, int64_t r_len, int64_t act);
ADSP_LEAF_HIDDEN int64_t adsp_s_swap_commit_prep(uint8_t *r_base, int64_t r_len, int64_t xfade_frames, int64_t warm, int64_t st0, int64_t act0);
ADSP_LEAF_HIDDEN int64_t adsp_s_swap_ctrl_standby(const uint8_t *r_base, int64_t r_len, int64_t flags, int64_t sr, int64_t new_mf);
ADSP_LEAF_HIDDEN int64_t adsp_s_swap_proc_validate(uint8_t *r_base, int64_t r_len, const uint64_t *ins, const uint64_t *outs, int64_t frames);
ADSP_LEAF_HIDDEN int64_t adsp_s_swap_proc_xfade_step(uint8_t *r_base, int64_t r_len, int64_t rc_old, int64_t rc_new, int64_t frames);
ADSP_LEAF_HIDDEN int64_t adsp_s_swap_proc_xfade_done(uint8_t *r_base, int64_t r_len, int64_t fade_n);
ADSP_LEAF_HIDDEN int64_t adsp_s_swap_telemetry_inc(uint8_t *r_base, int64_t r_len, int64_t off);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_ctz64(int64_t x);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_clamp_bits(int64_t v, int64_t lo, int64_t hi, int64_t df);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_midi_hz_bits(int64_t key);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_param_lut_build(const uint8_t *params_base, int64_t params_len, uint8_t *pt_base, int64_t pt_len);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_find_param_slot(const uint8_t *pt_base, int64_t pt_len, int64_t param_id);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_param_store_slot(const uint8_t *params_base, int64_t params_len, uint8_t *pt_base, int64_t pt_len, int64_t slot, int64_t val_bits);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_fill_param_ev(uint8_t *evs_base, int64_t evs_len, int64_t idx, int64_t target, int64_t when, int64_t val_bits);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_voices_reset(uint8_t *vs_base, int64_t vs_len);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_alloc_voice(const uint8_t *vs_base, int64_t vs_len, int64_t vc);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_voice_commit_on(uint8_t *vs_base, int64_t vs_len, int64_t v, int64_t key_ch, int64_t note_id);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_match_note(const uint8_t *vs_base, int64_t vs_len, int64_t vc, int64_t key_ch, int64_t note_id);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_suffix_note_off(uint8_t *vs_base, int64_t vs_len, int64_t vc, int64_t key_ch, int64_t note_id);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_note_on_evs(const uint8_t *nm_base, int64_t nm_len, uint8_t *evs_base, int64_t evs_len, const uint64_t *vals, int64_t v_when);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_note_mask_evs(const uint8_t *nm_base, int64_t nm_len, uint8_t *evs_base, int64_t evs_len, uint64_t *meta, int64_t when);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_validate_create(int64_t abi_ver, int64_t p_cnt, int64_t has_params, int64_t has_nm, int64_t nm_vc);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_validate_io_buf(const uint64_t *ptrs, int64_t avail_ch, int64_t need_ch);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_init_scratch(uint64_t *ptrs, int64_t mem_addr, int64_t ch, int64_t mf);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_state_hdr_ok(int64_t magic, int64_t ver, int64_t cnt, int64_t want_ver);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_state_pack(uint8_t *buf_base, int64_t buf_len, const uint8_t *params_base, int64_t params_len, const uint8_t *bits_base, int64_t bits_len);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_state_apply(const uint8_t *buf_base, int64_t buf_len, const uint8_t *params_base, int64_t params_len, uint8_t *pt_base, int64_t pt_len);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_pack_audio_port(uint8_t *info_base, int64_t info_len, int64_t ch_in, int64_t ch_out, int64_t is_in, int64_t ptype_ptr);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_pack_note_port(uint8_t *info_base, int64_t info_len);
ADSP_LEAF_HIDDEN int64_t adsp_s_clap_pack_param_info(uint8_t *info_base, int64_t info_len, const uint8_t *pd_base, int64_t pd_len, const uint8_t *name_src, int64_t idx);
#else
/* Ticketed temporary _WIN32 fallback until --alien-s adds x86-64-pc-windows-msvc COFF emission
 * (tracked in docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 4.4). */
#include <string.h>
static inline uint16_t adsp_s_w32_ru16(const uint8_t *p, size_t o) { uint16_t v; memcpy(&v, p + o, 2); return v; }
static inline uint32_t adsp_s_w32_ru32(const uint8_t *p, size_t o) { uint32_t v; memcpy(&v, p + o, 4); return v; }
static inline uint64_t adsp_s_w32_ru64(const uint8_t *p, size_t o) { uint64_t v; memcpy(&v, p + o, 8); return v; }
static inline void adsp_s_w32_wu16(uint8_t *p, size_t o, uint16_t v) { memcpy(p + o, &v, 2); }
static inline void adsp_s_w32_wu32(uint8_t *p, size_t o, uint32_t v) { memcpy(p + o, &v, 4); }
static inline void adsp_s_w32_wu64(uint8_t *p, size_t o, uint64_t v) { memcpy(p + o, &v, 8); }
static inline uint64_t adsp_s_w32_al64(const uint8_t *p, size_t o) { return __atomic_load_n((const uint64_t *)(p + o), __ATOMIC_ACQUIRE); }
static inline void adsp_s_w32_as64(uint8_t *p, size_t o, uint64_t v) { __atomic_store_n((uint64_t *)(p + o), v, __ATOMIC_RELEASE); }
static inline void adsp_s_w32_xadd(uint8_t *p, size_t o, uint64_t d) { (void)__atomic_fetch_add((uint64_t *)(p + o), d, __ATOMIC_RELAXED); }
static inline int64_t adsp_s_fifo_init(uint8_t *f, int64_t fl, int64_t ba, int64_t cap, int64_t ch) {
  if (fl < 384 || ba == 0 || cap < 2 || cap > 2147483648ll || (cap & (cap - 1)) != 0 || ch < 1 || ch > 32) return -1;
  adsp_s_w32_wu64(f, 0, (uint64_t)ba); adsp_s_w32_wu32(f, 8, (uint32_t)cap);
  adsp_s_w32_wu32(f, 12, (uint32_t)ch); adsp_s_w32_wu32(f, 16, (uint32_t)(cap - 1));
  return 0;
}
static inline int64_t adsp_s_fifo_plan(const uint8_t *f, int64_t fl, int64_t wr, int64_t rd, int64_t nf_pop, int64_t *out) {
  int64_t nf = nf_pop & 0xFFFFFFFFll, is_pop = nf_pop >> 32;
  if (fl < 384 || nf <= 0 || !out) return 0;
  uint32_t cap = adsp_s_w32_ru32(f, 8), ch = adsp_s_w32_ru32(f, 12), mask = adsp_s_w32_ru32(f, 16);
  uint32_t used = (uint32_t)((uint32_t)wr - (uint32_t)rd);
  uint32_t avail = is_pop ? used : (used >= cap ? 0u : cap - used);
  uint32_t take = (uint32_t)nf < avail ? (uint32_t)nf : avail;
  uint32_t idx = is_pop ? (uint32_t)rd : (uint32_t)wr, start = idx & mask;
  if (cap < 2u || ch < 1u || ch > 32u || used > cap || take == 0u || start >= cap) return 0;
  uint32_t first = (cap - start) < take ? (cap - start) : take;
  out[0] = (int64_t)((uint64_t)take | ((uint64_t)(uint32_t)(idx + take) << 32));
  out[1] = (int64_t)start * (int64_t)ch; out[2] = (int64_t)first * (int64_t)ch; out[3] = (int64_t)(take - first) * (int64_t)ch;
  return 1;
}
static inline int64_t adsp_s_shim_stats_init(uint8_t *st, int64_t sl) {
  if (sl < 96) return -1;
  memset(st, 0, 96); adsp_s_w32_wu32(st, 88, 0xFFFFFFFFu); return 0;
}
static inline int64_t adsp_s_wait_backoff_ns(int64_t s, int64_t n, int64_t to, int64_t it) {
  uint64_t us = (uint64_t)s, un = (uint64_t)n, ut = (uint64_t)to, ui = (uint64_t)it;
  if (ut == 0u || (us > 0u && un >= us && (un - us) >= ut) || ((us == 0u || un < us) && ui >= 2048u)) return 0;
  return (ui < 64u) ? 1 : (ui < 512u ? 50000 : 500000);
}
static inline int64_t adsp_s_vtable_ptrs_ok(const uint8_t *vt, int64_t vl, int64_t hm) {
  if (vl < 144 || hm <= 0 || hm > 65536) return 0;
  for (size_t o = 0; o < 144; o += 8) if (adsp_s_w32_ru64(vt, o) == 0u) return 0;
  return 1;
}
static inline int64_t adsp_s_slab_metrics_ok(int64_t mf, int64_t sb, int64_t sa) {
  if (mf >= 0 && (mf < 1 || mf > 4096)) return 0;
  return (sb >= 1 && sb <= 67108864 && sa >= 128 && sa <= 67108864 && (sa & (sa - 1)) == 0) ? 1 : 0;
}
static inline int64_t adsp_s_prefault(uint8_t *b, int64_t n, int64_t za) {
  if (n <= 0) return 0;
  if (za) memset(b, 0, (size_t)n);
  volatile uint8_t *vb = (volatile uint8_t *)b;
  for (int64_t o = 0; o < n; o += 4096) vb[o] = 0u;
  vb[n - 1] = 0u; return 0;
}
static inline int64_t adsp_s_swap_init_check(int64_t sr, int64_t mf, int64_t vmf, int64_t ci, int64_t co) {
  return (sr > 0 && mf > 0 && mf <= 4096 && vmf >= mf && co > 0 && co <= 256 && ci >= 0 && ci <= 256) ? 1 : 0;
}
static inline int64_t adsp_s_swap_finish_init(uint8_t *r, int64_t rl, uint64_t *xp, int64_t d, int64_t xb, int64_t xpa) {
  if (rl < 496 || !xp) return -1;
  uint32_t mf = (uint32_t)(d & 65535), ci = (uint32_t)((d >> 16) & 65535), co = (uint32_t)((d >> 32) & 65535);
  for (uint32_t c = 0; c < co; c++) {
    uint64_t pv = (uint64_t)xb + (uint64_t)c * (uint64_t)mf * 4u;
    memcpy((uint8_t *)xp + (size_t)c * 8u, &pv, 8u);
  }
  adsp_s_w32_wu32(r, 384, mf); adsp_s_w32_wu32(r, 388, ci); adsp_s_w32_wu32(r, 392, co);
  adsp_s_w32_wu64(r, 400, (uint64_t)xb); adsp_s_w32_wu64(r, 408, (uint64_t)xpa); return 0;
}
static inline int64_t adsp_s_swap_reclaim_apply(uint8_t *r, int64_t rl, int64_t act) {
  if (rl < 496 || adsp_s_w32_ru32(r, 384) == 0u || adsp_s_w32_ru32(r, 440) != 0u) return 0;
  uint32_t a = (uint32_t)(act & 1);
  adsp_s_w32_wu32(r, 432, a); adsp_s_w32_wu32(r, 436, adsp_s_w32_ru32(r, (1u - a) * 192u + 184u) ? 1u : 0u); return 1;
}
static inline int64_t adsp_s_swap_commit_prep(uint8_t *r, int64_t rl, int64_t xf, int64_t warm, int64_t st, int64_t act0) {
  if (rl < 496 || xf < 0 || adsp_s_w32_ru32(r, 384) == 0u) return -2;
  if (adsp_s_w32_ru32(r, 440) != 0u) return -7;
  uint64_t max_xf = (uint64_t)adsp_s_w32_ru32(r, (adsp_s_w32_ru32(r, 432) & 1u) * 192u + 168u) * 10u;
  if (max_xf > 16777216u) max_xf = 16777216u;
  if ((uint64_t)xf > max_xf) return -2;
  if (warm && st == 3) {
    uint32_t a = (uint32_t)(act0 & 1);
    if (adsp_s_w32_ru32(r, (1u - a) * 192u + 184u) == 0u) return -2;
    adsp_s_w32_wu32(r, 432, a); st = 0;
  }
  if (st != 0) return -3;
  uint32_t cact = adsp_s_w32_ru32(r, 432) & 1u;
  if ((!warm && adsp_s_w32_ru32(r, 436) == 0u) || adsp_s_w32_ru32(r, (1u - cact) * 192u + 184u) == 0u) return -2;
  adsp_s_w32_wu32(r, 428, (uint32_t)xf); adsp_s_w32_wu32(r, 436, 0u); return 0;
}
static inline int64_t adsp_s_swap_ctrl_standby(const uint8_t *r, int64_t rl, int64_t fl, int64_t sr, int64_t nmf) {
  if (rl < 496) return -2;
  if (adsp_s_w32_ru32(r, 440) != 0u) return -7;
  uint32_t mf = adsp_s_w32_ru32(r, 384), mode = (uint32_t)(fl & 255), st = (uint32_t)((fl >> 8) & 255);
  uint32_t nci = (uint32_t)((fl >> 16) & 65535), nco = (uint32_t)((fl >> 32) & 65535);
  if (mf == 0u) return -2;
  if (mode == 2u && (sr <= 0 || nci != adsp_s_w32_ru32(r, 388) || nco != adsp_s_w32_ru32(r, 392) || nmf < (int64_t)mf)) return -2;
  if (mode == 2u && st == 3u) return 2;
  if (st != 0u) return -3;
  uint32_t cact = adsp_s_w32_ru32(r, 432) & 1u, sb = 1u - cact;
  if (mode == 2u && sr != (int64_t)adsp_s_w32_ru32(r, cact * 192u + 168u)) return -6;
  if (mode == 0u && (adsp_s_w32_ru32(r, 436) == 0u || adsp_s_w32_ru32(r, sb * 192u + 184u) == 0u)) return -2;
  return (int64_t)sb;
}
static inline int64_t adsp_s_swap_proc_validate(uint8_t *r, int64_t rl, const uint64_t *ins, const uint64_t *outs, int64_t fr) {
  if (rl < 496) return -3;
  uint32_t mf = adsp_s_w32_ru32(r, 384), ci = adsp_s_w32_ru32(r, 388), co = adsp_s_w32_ru32(r, 392);
  if (mf == 0u) return -3;
  if (fr == 0) return -2;
  if (fr < 0 || fr > (int64_t)mf || !outs) { adsp_s_w32_xadd(r, 488, 1); return -3; }
  for (uint32_t c = 0; c < co; c++) {
    uint64_t pv; memcpy(&pv, (const uint8_t *)outs + (size_t)c * 8u, 8u);
    if (pv == 0u) { adsp_s_w32_xadd(r, 488, 1); return -1; }
  }
  if (ci > 0u) {
    if (!ins) { adsp_s_w32_xadd(r, 488, 1); return -1; }
    for (uint32_t c = 0; c < ci; c++) {
      uint64_t pv; memcpy(&pv, (const uint8_t *)ins + (size_t)c * 8u, 8u);
      if (pv == 0u) { adsp_s_w32_xadd(r, 488, 1); return -1; }
    }
  }
  adsp_s_w32_xadd(r, 480, 1); return 0;
}
static inline int64_t adsp_s_swap_proc_xfade_step(uint8_t *r, int64_t rl, int64_t ro, int64_t rn, int64_t fr) {
  if (rl < 496) return 3;
  if (rn != 0 && ro == 0) { adsp_s_w32_xadd(r, 464, 1); return 1; }
  if (ro != 0 && rn == 0) { adsp_s_w32_xadd(r, 456, 1); adsp_s_w32_xadd(r, 464, 1); return 2; }
  if (ro != 0 && rn != 0) { adsp_s_w32_xadd(r, 488, 1); adsp_s_w32_xadd(r, 464, 1); return 3; }
  uint32_t xt = adsp_s_w32_ru32(r, 444), xp = adsp_s_w32_ru32(r, 448);
  uint32_t rem = xt > xp ? xt - xp : 0u;
  uint32_t fn = (fr <= 0) ? 0u : ((uint64_t)fr < rem ? (uint32_t)fr : rem);
  if (fn == 0u && xp > 0xFFFFFFF0u)
    { adsp_s_w32_xadd(r, 488, 1); adsp_s_w32_xadd(r, 464, 1); return 3; }
  return (int64_t)(((uint64_t)fn << 32) | (uint64_t)(uint32_t)(xp + 16u));
}
static inline int64_t adsp_s_swap_proc_xfade_done(uint8_t *r, int64_t rl, int64_t fn) {
  if (rl < 496 || fn < 0) return 0;
  uint64_t np = (uint64_t)adsp_s_w32_ru32(r, 448) + (uint64_t)fn;
  if (np > 0xFFFFFFFFull) return 0;
  uint32_t xt = adsp_s_w32_ru32(r, 444);
  adsp_s_w32_xadd(r, 472, (uint64_t)fn); adsp_s_w32_wu32(r, 448, (uint32_t)np);
  if (np >= xt) { adsp_s_w32_xadd(r, 456, 1); return 1; }
  return 0;
}
static inline int64_t adsp_s_swap_telemetry_inc(uint8_t *r, int64_t rl, int64_t off) {
  if (rl < 496 || off < 456 || off > 488 || (off & 7) != 0) return -1;
  adsp_s_w32_xadd(r, (size_t)off, 1); return 0;
}
static inline int64_t adsp_s_clap_ctz64(int64_t x) {
#if defined(__GNUC__) || defined(__clang__)
  return x ? (int64_t)__builtin_ctzll((uint64_t)x) : 64;
#else
  uint64_t u = (uint64_t)x; if (!u) return 64;
  int64_t n = 0; while ((u & 1u) == 0u) { u >>= 1; n++; } return n;
#endif
}
static inline int64_t adsp_s_clap_clamp_bits(int64_t v, int64_t lo, int64_t hi, int64_t df) {
  uint64_t m = 0x7FFFFFFFFFFFFFFFull, lim = 0x7FF0000000000000ull;
  if (((uint64_t)v & m) > lim) return df;
  int64_t kv = (v < 0) ? -(int64_t)((uint64_t)v & m) : v;
  if (((uint64_t)lo & m) <= lim && kv < ((lo < 0) ? -(int64_t)((uint64_t)lo & m) : lo)) return lo;
  if (((uint64_t)hi & m) <= lim && kv > ((hi < 0) ? -(int64_t)((uint64_t)hi & m) : hi)) return hi;
  return v;
}
static inline int64_t adsp_s_clap_midi_hz_bits(int64_t key) {
  static const uint64_t b[12] = {
    0x40205a0250c2b956ull, 0x402152ec0e758e6full, 0x40225aa2e3af0b21ull, 0x4023720820155764ull,
    0x40249a0a791e127bull, 0x4025d3a6d600cabcull, 0x40271fe927ca0de9ull, 0x40287fed4e47adffull,
    0x4029f4e00a91d08eull, 0x402b800000000000ull, 0x402d229ec465c8a2ull, 0x402ede22007f791aull};
  int64_t k = key < 0 ? 0 : (key > 127 ? 127 : key), oct = (k * 683) >> 13;
  return (int64_t)(b[k - oct * 12] + ((uint64_t)oct << 52));
}
static inline int64_t adsp_s_clap_param_lut_build(const uint8_t *p, int64_t pl, uint8_t *pt, int64_t ptl) {
  if (ptl < 1536) return -1;
  for (size_t o = 0; o < 512; o += 8) adsp_s_w32_as64(pt, o, 0u);
  memset(pt + 512, 0, 1024);
  for (int64_t i = 0, po = 0; i < 64 && po + 40 <= pl; i++, po += 40) {
    uint32_t pid = adsp_s_w32_ru32(p, (size_t)po);
    adsp_s_w32_as64(pt, (size_t)i * 8u, adsp_s_w32_ru64(p, (size_t)po + 32u));
    uint32_t idx = (uint32_t)((((uint64_t)pid * 2654435761ull) >> 25) & 127u);
    for (int step = 0; step < 128; step++, idx = (idx + 1u) & 127u) {
      size_t lo = 512u + (size_t)idx * 8u; uint64_t e = adsp_s_w32_ru64(pt, lo);
      if (e == 0u) { adsp_s_w32_wu64(pt, lo, (uint64_t)pid | ((uint64_t)(i + 1) << 32)); break; }
      if ((uint32_t)e == pid) break;
    }
  }
  return 0;
}
static inline int64_t adsp_s_clap_find_param_slot(const uint8_t *pt, int64_t ptl, int64_t pid) {
  if (ptl < 1536) return 64;
  uint32_t want = (uint32_t)pid, idx = (uint32_t)((((uint64_t)want * 2654435761ull) >> 25) & 127u);
  for (int step = 0; step < 128; step++, idx = (idx + 1u) & 127u) {
    uint64_t e = adsp_s_w32_ru64(pt, 512u + (size_t)idx * 8u);
    if (e == 0u) return 64;
    if ((uint32_t)e == want) return (int64_t)(e >> 32) - 1;
  }
  return 64;
}
static inline int64_t adsp_s_clap_param_store_slot(const uint8_t *p, int64_t pl, uint8_t *pt, int64_t ptl, int64_t s, int64_t vb) {
  if (ptl < 512 || s < 0 || s >= 64 || s * 40 + 40 > pl) return vb;
  size_t o = (size_t)s * 40u;
  int64_t cl = adsp_s_clap_clamp_bits(vb, (int64_t)adsp_s_w32_ru64(p, o + 16), (int64_t)adsp_s_w32_ru64(p, o + 24), (int64_t)adsp_s_w32_ru64(p, o + 32));
  adsp_s_w32_as64(pt, (size_t)s * 8u, (uint64_t)cl); return cl;
}
static inline int64_t adsp_s_clap_fill_param_ev(uint8_t *e, int64_t el, int64_t idx, int64_t tgt, int64_t wh, int64_t vb) {
  if (idx < 0 || idx > 63 || idx * 24 + 24 > el) return -1;
  size_t o = (size_t)idx * 24u;
  adsp_s_w32_wu16(e, o, 1u); adsp_s_w32_wu16(e, o + 2, 0u); adsp_s_w32_wu32(e, o + 4, (uint32_t)tgt);
  adsp_s_w32_wu32(e, o + 8, (uint32_t)wh); adsp_s_w32_wu32(e, o + 12, 0u); adsp_s_w32_wu64(e, o + 16, (uint64_t)vb);
  return idx + 1;
}
static inline int64_t adsp_s_clap_voices_reset(uint8_t *vs, int64_t vl) {
  if (vl < 1048) return -1;
  adsp_s_w32_as64(vs, 0, 0u); adsp_s_w32_as64(vs, 8, 0u); memset(vs + 16, 0, 520); return 0;
}
static inline int64_t adsp_s_clap_alloc_voice(const uint8_t *vs, int64_t vl, int64_t vc) {
  if (vl < 1048 || vc <= 0) return 0;
  int64_t lim = vc > 64 ? 64 : vc, fv = adsp_s_clap_ctz64((int64_t)~adsp_s_w32_al64(vs, 0));
  if (fv < lim) return fv;
  int64_t best = 0; uint64_t ba = adsp_s_w32_ru64(vs, 24);
  for (int64_t v = 1; v < lim; v++) { uint64_t a = adsp_s_w32_ru64(vs, 24u + (size_t)v * 8u); if (a < ba) { ba = a; best = v; } }
  return best;
}
static inline int64_t adsp_s_clap_voice_commit_on(uint8_t *vs, int64_t vl, int64_t v, int64_t kch, int64_t nid) {
  if (vl < 1048 || v < 0 || v >= 64) return -1;
  uint64_t age = adsp_s_w32_ru64(vs, 16) + 1u, bit = 1ull << (unsigned)v;
  adsp_s_w32_wu64(vs, 16, age); adsp_s_w32_wu64(vs, 24u + (size_t)v * 8u, age);
  adsp_s_w32_wu32(vs, 536u + (size_t)v * 4u, (uint32_t)nid);
  adsp_s_w32_wu16(vs, 792u + (size_t)v * 2u, (uint16_t)kch);
  adsp_s_w32_wu16(vs, 920u + (size_t)v * 2u, (uint16_t)((uint64_t)kch >> 16));
  adsp_s_w32_as64(vs, 0, adsp_s_w32_al64(vs, 0) | bit); adsp_s_w32_as64(vs, 8, adsp_s_w32_al64(vs, 8) & ~bit);
  return 0;
}
static inline int64_t adsp_s_clap_match_note(const uint8_t *vs, int64_t vl, int64_t vc, int64_t kch, int64_t nid) {
  if (vl < 1048 || vc <= 0) return 0;
  int64_t lim = vc > 64 ? 64 : vc;
  int16_t key = (int16_t)(uint16_t)kch, ch = (int16_t)(uint16_t)((uint64_t)kch >> 16);
  int32_t n32 = (int32_t)(uint32_t)nid;
  uint64_t rem = adsp_s_w32_al64(vs, 0), mask = 0u;
  while (rem) {
    int64_t v = adsp_s_clap_ctz64((int64_t)rem); rem &= rem - 1u;
    if (v >= lim) continue;
    int m = (n32 >= 0) ? ((int32_t)adsp_s_w32_ru32(vs, 536u + (size_t)v * 4u) == n32)
                       : ((ch < 0 || (int16_t)adsp_s_w32_ru16(vs, 920u + (size_t)v * 2u) == ch) &&
                          (key < 0 || (int16_t)adsp_s_w32_ru16(vs, 792u + (size_t)v * 2u) == key));
    if (m) mask |= 1ull << (unsigned)v;
  }
  return (int64_t)mask;
}
static inline int64_t adsp_s_clap_suffix_note_off(uint8_t *vs, int64_t vl, int64_t vc, int64_t kch, int64_t nid) {
  if (vl < 1048) return -1;
  uint64_t m = (uint64_t)adsp_s_clap_match_note(vs, vl, vc, kch, nid), a = adsp_s_w32_al64(vs, 0), p = adsp_s_w32_al64(vs, 8);
  adsp_s_w32_as64(vs, 8, p | (m ? m : a)); return 0;
}
static inline int64_t adsp_s_clap_note_on_evs(const uint8_t *nm, int64_t nl, uint8_t *ev, int64_t el, const uint64_t *vals, int64_t vw) {
  if (nl < 28 || el < 96 || !vals) return 0;
  uint32_t v = (uint32_t)(vw & 63), wh = (uint32_t)((uint64_t)vw >> 32);
  uint32_t vb = adsp_s_w32_ru32(nm, 4) + v * adsp_s_w32_ru32(nm, 8), vo = adsp_s_w32_ru32(nm, 20);
  uint64_t p0, v0; memcpy(&p0, vals, 8); memcpy(&v0, (const uint8_t *)vals + 8, 8);
  int64_t c = adsp_s_clap_fill_param_ev(ev, el, 0, (int64_t)(uint32_t)(vb + adsp_s_w32_ru32(nm, 16)), wh, (int64_t)p0);
  if (c < 0) return 0;
  if (vo != 0xFFFFFFFFu) c = adsp_s_clap_fill_param_ev(ev, el, c, (int64_t)(uint32_t)(vb + vo), wh, adsp_s_clap_clamp_bits((int64_t)v0, 0, 0x3FF0000000000000ll, 0));
  c = adsp_s_clap_fill_param_ev(ev, el, c, (int64_t)(uint32_t)(vb + adsp_s_w32_ru32(nm, 12)), wh, 0x3FF0000000000000ll);
  return c < 0 ? 0 : c;
}
static inline int64_t adsp_s_clap_note_mask_evs(const uint8_t *nm, int64_t nl, uint8_t *ev, int64_t el, uint64_t *meta, int64_t wh) {
  if (!meta) return 0;
  if (nl < 28 || el < 96) { uint64_t z = 0u; memcpy(meta, &z, 8); memcpy((uint8_t *)meta + 8, &z, 8); memcpy((uint8_t *)meta + 16, &z, 8); return 0; }
  uint64_t rem, mode, m2; memcpy(&rem, meta, 8); memcpy(&mode, (const uint8_t *)meta + 8, 8); memcpy(&m2, (const uint8_t *)meta + 16, 8);
  uint32_t base = adsp_s_w32_ru32(nm, 4), st = adsp_s_w32_ru32(nm, 8), po = adsp_s_w32_ru32(nm, mode ? 20u : 12u);
  int64_t val = mode ? adsp_s_clap_clamp_bits((int64_t)m2, 0, 0x3FF0000000000000ll, 0) : 0, c = 0;
  uint64_t bm = 0u, pvs = 0u;
  while (rem && c < 4) {
    int64_t v = adsp_s_clap_ctz64((int64_t)rem);
    int64_t nxt = adsp_s_clap_fill_param_ev(ev, el, c, (int64_t)(uint32_t)(base + (uint32_t)v * st + po), (uint32_t)wh, val);
    if (nxt < 0) break;
    rem &= rem - 1u; bm |= 1ull << (unsigned)v; pvs |= (uint64_t)v << (unsigned)(c * 8); c = nxt;
  }
  memcpy(meta, &rem, 8); memcpy((uint8_t *)meta + 8, &bm, 8); memcpy((uint8_t *)meta + 16, &pvs, 8); return c;
}
static inline int64_t adsp_s_clap_validate_create(int64_t av, int64_t pc, int64_t hp, int64_t hnm, int64_t vc) {
  return (av == 1 && pc >= 0 && pc <= 64 && (pc == 0 || hp) && (!hnm || (vc >= 0 && vc <= 64))) ? 1 : 0;
}
static inline int64_t adsp_s_clap_validate_io_buf(const uint64_t *ptrs, int64_t av, int64_t nd) {
  if (nd <= 0) return 1;
  if (!ptrs || av < nd || nd > 32) return 0;
  for (int64_t c = 0; c < nd; c++) { uint64_t p; memcpy(&p, (const uint8_t *)ptrs + (size_t)c * 8u, 8); if (!p) return 0; }
  return 1;
}
static inline int64_t adsp_s_clap_init_scratch(uint64_t *ptrs, int64_t ma, int64_t ch, int64_t mf) {
  if (ch < 0 || ch > 32 || mf <= 0) return 0;
  if (ch == 0) return 1;
  if (!ptrs || !ma) return 0;
  for (int64_t c = 0; c < ch; c++) { uint64_t p = (uint64_t)ma + (uint64_t)c * (uint64_t)mf * 4u; memcpy((uint8_t *)ptrs + (size_t)c * 8u, &p, 8); }
  return 1;
}
static inline int64_t adsp_s_clap_state_hdr_ok(int64_t mg, int64_t vr, int64_t cn, int64_t wv) {
  return (mg == 0x50534441ll && vr == wv && cn >= 0 && cn <= 64) ? 1 : 0;
}
static inline int64_t adsp_s_clap_state_pack(uint8_t *buf, int64_t bl, const uint8_t *p, int64_t pl, const uint8_t *b, int64_t btl) {
  if (bl < 12 || btl < 512) return 0;
  uint32_t cnt = adsp_s_w32_ru32(buf, 8); int64_t tot = 12 + (int64_t)cnt * 12;
  if (cnt > 64u || bl < tot || pl < (int64_t)cnt * 40) return 0;
  adsp_s_w32_wu32(buf, 0, 0x50534441u);
  for (uint32_t s = 0; s < cnt; s++) {
    adsp_s_w32_wu32(buf, 12u + (size_t)s * 12u, adsp_s_w32_ru32(p, (size_t)s * 40u));
    adsp_s_w32_wu64(buf, 16u + (size_t)s * 12u, adsp_s_w32_al64(b, (size_t)s * 8u));
  }
  return tot;
}
static inline int64_t adsp_s_clap_state_apply(const uint8_t *buf, int64_t bl, const uint8_t *p, int64_t pl, uint8_t *pt, int64_t ptl) {
  if (ptl < 1536) return 0;
  uint64_t dirty = 0u;
  for (int64_t i = 0, o = 0; i < 64 && o + 12 <= bl; i++, o += 12) {
    int64_t s = adsp_s_clap_find_param_slot(pt, ptl, (int64_t)adsp_s_w32_ru32(buf, (size_t)o));
    if (s < 64) { (void)adsp_s_clap_param_store_slot(p, pl, pt, ptl, s, (int64_t)adsp_s_w32_ru64(buf, (size_t)o + 4u)); dirty |= 1ull << (unsigned)s; }
  }
  return (int64_t)dirty;
}
static inline int64_t adsp_s_clap_pack_audio_port(uint8_t *info, int64_t il, int64_t ci, int64_t co, int64_t is_in, int64_t pt) {
  int64_t ch = is_in ? ci : co; if (il < 288 || ch <= 0) return 0;
  memset(info, 0, 288); adsp_s_w32_wu32(info, 0, is_in ? 0u : 1u);
  memcpy(info + 4, is_in ? "Main Input" : "Main Output", is_in ? 10u : 11u);
  adsp_s_w32_wu32(info, 260, 1u); adsp_s_w32_wu32(info, 264, (uint32_t)ch); adsp_s_w32_wu64(info, 272, (uint64_t)pt);
  adsp_s_w32_wu32(info, 280, (ci == co) ? (is_in ? 1u : 0u) : 0xFFFFFFFFu); return 1;
}
static inline int64_t adsp_s_clap_pack_note_port(uint8_t *info, int64_t il) {
  if (il < 268) return 0;
  memset(info, 0, 268); adsp_s_w32_wu32(info, 4, 1u); adsp_s_w32_wu32(info, 8, 1u); memcpy(info + 12, "Notes", 5u); return 1;
}
static inline int64_t adsp_s_clap_pack_param_info(uint8_t *info, int64_t il, const uint8_t *pd, int64_t pl, const uint8_t *ns, int64_t idx) {
  if (il < 1320 || pl < 40) return 0;
  memset(info, 0, 1320); adsp_s_w32_wu32(info, 0, adsp_s_w32_ru32(pd, 0)); adsp_s_w32_wu32(info, 4, 32u); adsp_s_w32_wu64(info, 8, (uint64_t)idx);
  if (ns) for (size_t k = 0; k < 255u && ns[k]; k++) info[16u + k] = ns[k];
  adsp_s_w32_wu64(info, 1296, adsp_s_w32_ru64(pd, 16)); adsp_s_w32_wu64(info, 1304, adsp_s_w32_ru64(pd, 24));
  adsp_s_w32_wu64(info, 1312, adsp_s_w32_ru64(pd, 32)); return 1;
}
#endif
#ifdef __cplusplus
}
#endif
#endif /* ALIEN_AUDIO_RT_ADSP_NATIVE_LEAF_S_H */
