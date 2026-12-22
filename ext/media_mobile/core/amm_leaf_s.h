/* Private internal prototypes for Typed Alien-S leaves (`lib/media_core_leaf_s.aln`).
 * Never include from public `amm_core.h` or expose in framework module headers. */
#ifndef AMM_LEAF_S_H
#define AMM_LEAF_S_H
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "amm_leaf_s requires a little-endian target"
#endif
#ifdef __cplusplus
extern "C" {
#endif
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
int64_t amm_s_spans_overlap(int64_t a0, int64_t alen, int64_t b0, int64_t blen);
int64_t amm_s_zero_struct(uint8_t *dst_base, int64_t dst_len);
int64_t amm_s_copy_cstr(uint8_t *dst_base, int64_t dst_len, const uint8_t *src);
int64_t amm_s_lim_span(const uint32_t *lim);
int64_t amm_s_limits_default(uint8_t *out_base, int64_t out_len);
int64_t amm_s_load_pack_limits(const uint8_t *lim_base, int64_t lim_len, uint8_t *wire_base, int64_t wire_len);
int64_t amm_s_check_in_span(int64_t in_addr, int64_t in_len, int64_t eff_cap);
int64_t amm_s_image_out_valid(const uint8_t *out_base, int64_t out_len);
int64_t amm_s_probe_out_valid(const uint8_t *out_base, int64_t out_len);
int64_t amm_s_meta_out_valid(const uint8_t *out_base, int64_t out_len);
int64_t amm_s_check_thumb_dims(int64_t max_w, int64_t max_h);
int64_t amm_s_host_alloc_ok(const uint8_t *ctx_base, int64_t ctx_len, int64_t nbytes);
int64_t amm_s_host_alloc_meta_ok(const uint8_t *ctx_base, int64_t ctx_len, int64_t slot, int64_t nbytes);
int64_t amm_s_out_contract_ok(const uint8_t *ctx_base, int64_t ctx_len, const uint8_t *meta_wire_base, int64_t meta_wire_len);
int64_t amm_s_check_meta_contract(const uint8_t *mctx_base, int64_t mctx_len, const uint8_t *lens_wire_base, int64_t lens_wire_len);
int64_t amm_s_unpack_image_meta(const uint8_t *meta_wire_base, int64_t meta_wire_len, uint8_t *out_base, int64_t out_len, int64_t has_orient);
int64_t amm_s_unpack_probe(const uint8_t *probe_wire_base, int64_t probe_wire_len, uint8_t *out_base, int64_t out_len);
int64_t amm_s_unpack_meta(const uint8_t *mctx_base, int64_t mctx_len, const uint8_t *lens_wire_base, int64_t lens_wire_len, uint8_t *out_base, int64_t out_len);
int64_t amm_s_validate_image_op(const int64_t *args, const uint8_t *lim_base, int64_t lim_len, uint8_t *wire_base, int64_t wire_len);
int64_t amm_s_validate_encode_args(const int64_t *args, const uint8_t *lim_base, int64_t lim_len, uint8_t *wire_base, int64_t wire_len);
int64_t amm_s_validate_camera_nv21(const int64_t *args);
int64_t amm_s_classify_raw_rc(int64_t raw_rc, int64_t ok);
int64_t amm_s_submit_action(int64_t lc, int64_t trapped, int64_t slot_busy);
int64_t amm_s_shutdown_action(int64_t lc);
int64_t amm_s_validate_simple_op(int64_t in_addr, int64_t in_len, int64_t out_addr, int64_t out_sz, int64_t eff_cap);
int64_t amm_s_format_teardown_err(uint8_t *dst_base, int64_t dst_len, int64_t detach_rc, int64_t shut_rc);
int64_t amm_s_tiff_exif_orient(const uint8_t *tiff_base, int64_t tiff_len);
int64_t amm_s_jni_format_error(uint8_t *dst_base, int64_t dst_len, int64_t code, const uint8_t *msg);
int64_t amm_s_jni_check_in_len(int64_t n);
int64_t amm_s_jni_check_out_span(int64_t src_addr, int64_t n);
int64_t amm_s_jni_pack_image_meta(const uint8_t *img_base, int64_t img_len, uint8_t *out_meta_base, int64_t out_meta_len);
int64_t amm_s_jni_pack_probe(const uint8_t *pr_base, int64_t pr_len, uint8_t *out_probe_base, int64_t out_probe_len);
int64_t amm_s_jni_validate_image_args(int64_t kind, int64_t a, int64_t b, int64_t c, int64_t d);
int64_t amm_s_jni_validate_encode_args(int64_t w, int64_t h, int64_t pix_fmt, int64_t dst_fmt, int64_t quality);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif
#ifdef __cplusplus
}
#endif
#endif /* AMM_LEAF_S_H */
