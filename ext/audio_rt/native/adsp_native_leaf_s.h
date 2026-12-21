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
#else
/* Ticketed temporary _WIN32 fallback until --alien-s adds x86-64-pc-windows-msvc COFF emission
 * (tracked in docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 4.4). */
#include <string.h>
static inline uint32_t adsp_s_w32_ru32(const uint8_t *p, size_t o) { uint32_t v; memcpy(&v, p + o, 4); return v; }
static inline uint64_t adsp_s_w32_ru64(const uint8_t *p, size_t o) { uint64_t v; memcpy(&v, p + o, 8); return v; }
static inline void adsp_s_w32_wu32(uint8_t *p, size_t o, uint32_t v) { memcpy(p + o, &v, 4); }
static inline void adsp_s_w32_wu64(uint8_t *p, size_t o, uint64_t v) { memcpy(p + o, &v, 8); }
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
    adsp_s_w32_wu32(r, 432, a); adsp_s_w32_wu32(r, 436, 1u); st = 0;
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
#endif
#ifdef __cplusplus
}
#endif
#endif /* ALIEN_AUDIO_RT_ADSP_NATIVE_LEAF_S_H */
