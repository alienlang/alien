/* Private internal prototypes for freestanding Typed Alien-S audio_rt shim leaves
 * (`ext/audio_rt/native/adsp_shim_leaf_s.aln`, compiled via `--alien-s --hidden -O2 --verify-ir`). */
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
#ifdef __cplusplus
}
#endif
#endif /* ALIEN_AUDIO_RT_ADSP_SHIM_LEAF_S_H */
