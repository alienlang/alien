/* Private internal prototypes for freestanding Typed Alien-S audio_rt shim leaves
 * (`ext/audio_rt/native/adsp_shim_leaf_s.aln`, compiled via `--alien-s --hidden --allow-fp-simd -O2 --verify-ir`). */
#ifndef ALIEN_AUDIO_RT_ADSP_SHIM_LEAF_S_H
#define ALIEN_AUDIO_RT_ADSP_SHIM_LEAF_S_H
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_shim_leaf_s requires a little-endian target"
#endif
#ifdef __cplusplus
extern "C" {
#endif
#if defined(__GNUC__) || defined(__clang__)
#define ADSP_SH_HIDDEN __attribute__((visibility("hidden")))
#else
#define ADSP_SH_HIDDEN
#endif
ADSP_SH_HIDDEN int64_t adsp_s_sh_core_cfg_ok(int64_t ci, int64_t co, int64_t spk, int64_t has_val, int64_t sr);
ADSP_SH_HIDDEN int64_t adsp_s_sh_duplex_cfg_ok(int64_t dims, int64_t vt_io, int64_t h_max, int64_t sr, int64_t in_cap);
ADSP_SH_HIDDEN int64_t adsp_s_sh_fifo_ok(const uint8_t *f, int64_t flen, int64_t chans, int64_t wr_rd, int64_t lo, int64_t hi);
ADSP_SH_HIDDEN int64_t adsp_s_sh_slab_reusable(int64_t slab_addr, int64_t cur_b, int64_t cur_a, int64_t need_b, int64_t need_a);
ADSP_SH_HIDDEN int64_t adsp_s_sh_aa_validate_cb(int64_t num_frames, int64_t h_max, int64_t audio_addr);
ADSP_SH_HIDDEN int64_t adsp_s_sh_aa_stream_info_ok(const uint8_t *info, int64_t ilen, int64_t spk_chans, int64_t h_max);
ADSP_SH_HIDDEN int64_t adsp_s_sh_aa_stop_step(int64_t cur_st, int64_t stop_rc, int64_t phase);
ADSP_SH_HIDDEN int64_t adsp_s_sh_aa_wait_rem(int64_t t0, int64_t now, int64_t timeout_ns, int64_t iter);
ADSP_SH_HIDDEN int64_t adsp_s_sh_ca_bufs_check(const uint8_t *bufs, int64_t blen, int64_t num_bufs, int64_t want_chans, int64_t frames, int64_t mode);
ADSP_SH_HIDDEN int64_t adsp_s_sh_val_fill(uint32_t *val_buf, int64_t frames, int64_t mode);
ADSP_SH_HIDDEN int64_t adsp_s_sh_val_count(const uint32_t *val_buf, int64_t n);
ADSP_SH_HIDDEN int64_t adsp_s_sh_zero_u32(uint32_t *dst, int64_t start, int64_t count);
ADSP_SH_HIDDEN int64_t adsp_s_sh_copy_u32(uint32_t *dst, int64_t dst_off, const uint32_t *src, int64_t src_off, int64_t count);
ADSP_SH_HIDDEN int64_t adsp_s_sh_deinterleave(uint32_t *dst, const uint32_t *src, int64_t ch_stride, int64_t fr_off);
ADSP_SH_HIDDEN int64_t adsp_s_sh_interleave(uint32_t *dst, const uint32_t *src, int64_t ch_stride, int64_t fr_off);
ADSP_SH_HIDDEN int64_t adsp_s_sh_fill_ptrs(uint64_t *out_ptrs, int64_t base_addr, int64_t count, int64_t stride_bytes, int64_t start_idx);
ADSP_SH_HIDDEN int64_t adsp_s_sh_aa_dup_xrun_step(uint64_t *st, int64_t xc);
ADSP_SH_HIDDEN int64_t adsp_s_sh_aa_dup_plan(int64_t lo_hi, int64_t fill, int64_t frames, int64_t has_last);
ADSP_SH_HIDDEN int64_t adsp_s_sh_aa_dup_val_finish(uint32_t *val_buf, int64_t out_pos, int64_t got, int64_t frames, int64_t pend_gap);
ADSP_SH_HIDDEN int64_t adsp_s_sh_fnv1a_f32(int64_t seed, const uint32_t *buf, int64_t n, uint32_t *peak);
ADSP_SH_HIDDEN int64_t adsp_s_sh_period_off(int64_t sr, int64_t frames, int64_t p_ns_ov, int64_t idx, uint64_t *out_ns);
ADSP_SH_HIDDEN int64_t adsp_s_sh_periodic_base_ns(int64_t sr_fr, int64_t periods, int64_t p_ns_ov, int64_t now_ns, uint64_t *out_sched);
ADSP_SH_HIDDEN int64_t adsp_s_sh_periodic_step(uint64_t *sched);
ADSP_SH_HIDDEN int64_t adsp_s_sh_periodic_stats(const uint8_t *samples, int64_t slen, int64_t done, uint64_t *execs, uint64_t *out_sum, uint64_t *stk);
ADSP_SH_HIDDEN int64_t adsp_s_sh_swap_slot_reusable(int64_t slab_addr, int64_t cap_b, int64_t cur_a, int64_t need_b, int64_t need_a);
ADSP_SH_HIDDEN int64_t adsp_s_sh_swap_abort_finish(uint8_t *r_base, int64_t r_len);
ADSP_SH_HIDDEN int64_t adsp_s_sh_swap_push_fanout(const uint8_t *r_base, int64_t r_len, int64_t st, int64_t act);
ADSP_SH_HIDDEN int64_t adsp_s_sh_ca_ts_step(double *last_st, uint32_t *last_fr, uint32_t *base_ok, int64_t valid, double st, int64_t frames);
#if defined(ADSP_INTERPOSE_USE_S) && (ADSP_INTERPOSE_USE_S)
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
int64_t adsp_s_ip_boot_in_range(int64_t ptr_addr, int64_t lo, int64_t cap);
int64_t adsp_s_ip_boot_alloc(uint8_t *arena_base, int64_t arena_len, uint8_t *off_sl_base, int64_t off_sl_len, int64_t sz, int64_t zero);
int64_t adsp_s_ip_boot_size(const uint8_t *arena_base, int64_t arena_len, int64_t ptr_addr, int64_t lo);
int64_t adsp_s_ip_copy_u8(uint8_t *dst, const uint8_t *src, int64_t n);
int64_t adsp_s_ip_mul_ovf(int64_t a, int64_t b);
int64_t adsp_s_ip_chk_bounds(int64_t count, int64_t elem_sz, int64_t buf_len);
int64_t adsp_s_ip_init_try(uint8_t *st_base, int64_t st_len);
int64_t adsp_s_ip_init_finish(uint8_t *st_base, int64_t st_len);
int64_t adsp_s_ip_init_is_ready(const uint8_t *st_base, int64_t st_len);
int64_t adsp_s_ip_depth_step(int64_t depth, int64_t delta);
int64_t adsp_s_ip_should_trap(int64_t depth, int64_t resolving);
int64_t adsp_s_ip_open_needs_mode(int64_t flags, int64_t o_creat, int64_t o_tmpfile);
int64_t adsp_s_ip_fmt_violation(uint8_t *out_base, int64_t out_len, const uint8_t *fn_name);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif
#elif defined(ADSP_INTERPOSE_STANDALONE)
#include <string.h>
static inline int64_t adsp_s_ip_boot_in_range(int64_t p, int64_t lo, int64_t cap) { return (cap > 0 && (uint64_t)p >= (uint64_t)lo && (uint64_t)p - (uint64_t)lo < (uint64_t)cap) ? 1 : 0; }
static inline int64_t adsp_s_ip_boot_alloc(uint8_t *a, int64_t cap, uint8_t *os, int64_t ol, int64_t sz, int64_t z) {
  if (cap < 32 || ol < 8 || (uint64_t)sz > (uint64_t)(cap - 32)) return -1;
  uint64_t req = sz ? (uint64_t)sz : 16u, tot = 16u + ((req + 15u) & ~15ull), cur = __atomic_load_n((uint64_t *)os, __ATOMIC_ACQUIRE);
  while (tot <= (uint64_t)cap && cur <= (uint64_t)cap - tot) {
    if (__atomic_compare_exchange_n((uint64_t *)os, &cur, cur + tot, 1, __ATOMIC_SEQ_CST, __ATOMIC_ACQUIRE)) {
      memcpy(a + cur, &sz, 8); if (z) memset(a + cur + 16, 0, (size_t)req); return (int64_t)(cur + 16);
    }
  }
  return -1;
}
static inline int64_t adsp_s_ip_boot_size(const uint8_t *a, int64_t cap, int64_t p, int64_t lo) {
  if (cap < 16 || (uint64_t)p < (uint64_t)lo) return 0;
  uint64_t r = (uint64_t)p - (uint64_t)lo; int64_t sz = 0;
  if (r < 16 || r >= (uint64_t)cap) return 0;
  memcpy(&sz, a + r - 16, 8); return sz;
}
static inline int64_t adsp_s_ip_copy_u8(uint8_t *d, const uint8_t *s, int64_t n) { if (!d || !s || n <= 0) return 0; memcpy(d, s, (size_t)n); return n; }
static inline int64_t adsp_s_ip_mul_ovf(int64_t a, int64_t b) { return (a != 0 && (uint64_t)b > UINT64_MAX / (uint64_t)a) ? 1 : 0; }
static inline int64_t adsp_s_ip_chk_bounds(int64_t c, int64_t e, int64_t b) { return (!adsp_s_ip_mul_ovf(c, e) && (uint64_t)c * (uint64_t)e <= (uint64_t)b) ? 1 : 0; }
static inline int64_t adsp_s_ip_init_try(uint8_t *st, int64_t l) {
  if (l < 8) return 1;
  uint64_t cur = __atomic_load_n((uint64_t *)st, __ATOMIC_ACQUIRE), exp = 0;
  if (cur == 2) return 2;
  return (cur == 0 && __atomic_compare_exchange_n((uint64_t *)st, &exp, 1, 0, __ATOMIC_SEQ_CST, __ATOMIC_ACQUIRE)) ? 0 : 1;
}
static inline int64_t adsp_s_ip_init_finish(uint8_t *st, int64_t l) { if (l < 8) return -1; __atomic_store_n((uint64_t *)st, 2, __ATOMIC_RELEASE); return 0; }
static inline int64_t adsp_s_ip_init_is_ready(const uint8_t *st, int64_t l) { return (l >= 8 && __atomic_load_n((const uint64_t *)st, __ATOMIC_ACQUIRE) == 2) ? 1 : 0; }
static inline int64_t adsp_s_ip_depth_step(int64_t d, int64_t dl) { return dl > 0 ? (d < 2147483647 ? d + 1 : 2147483647) : (dl < 0 ? (d > 0 ? d - 1 : 0) : (d > 0 ? 1 : 0)); }
static inline int64_t adsp_s_ip_should_trap(int64_t d, int64_t r) { return (d > 0 && r == 0) ? 1 : 0; }
static inline int64_t adsp_s_ip_open_needs_mode(int64_t f, int64_t oc, int64_t ot) { return ((f & oc) != 0 || (ot != 0 && (f & ot) == ot)) ? 1 : 0; }
static inline int64_t adsp_s_ip_fmt_violation(uint8_t *o, int64_t cap, const uint8_t *fn) {
  if (cap < 64) return 0;
  static const char p[] = "[ADSP_RT_VIOLATION] ", s[] = " called inside audio callback\n";
  memcpy(o, p, 20); int64_t pos = 20, lim = cap - 30;
  if (fn) for (int64_t i = 0; pos < lim && fn[i]; i++) o[pos++] = fn[i];
  memcpy(o + pos, s, 30); return pos + 30;
}
#endif
#ifdef __cplusplus
}
#endif
#endif /* ALIEN_AUDIO_RT_ADSP_SHIM_LEAF_S_H */
