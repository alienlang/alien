/* Private internal prototypes for Typed Alien-S leaves (`lib/media_core_leaf_s.aln`).
 * Never include from public `amm_core.h` or expose in framework module headers. */
#ifndef AMM_LEAF_S_H
#define AMM_LEAF_S_H
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "amm_leaf_s requires a little-endian target"
#endif
#if defined(__GNUC__) || defined(__clang__)
#define AMM_LEAF_HIDDEN __attribute__((visibility("hidden")))
#else
#define AMM_LEAF_HIDDEN
#endif
#ifdef __cplusplus
extern "C" {
#endif
AMM_LEAF_HIDDEN int64_t amm_s_spans_overlap(int64_t a0, int64_t alen, int64_t b0, int64_t blen);
AMM_LEAF_HIDDEN int64_t amm_s_zero_struct(uint8_t *dst_base, int64_t dst_len);
AMM_LEAF_HIDDEN int64_t amm_s_copy_cstr(uint8_t *dst_base, int64_t dst_len, const uint8_t *src);
AMM_LEAF_HIDDEN int64_t amm_s_lim_span(const uint32_t *lim);
AMM_LEAF_HIDDEN int64_t amm_s_limits_default(uint8_t *out_base, int64_t out_len);
AMM_LEAF_HIDDEN int64_t amm_s_load_pack_limits(const uint8_t *lim_base, int64_t lim_len, uint8_t *wire_base, int64_t wire_len);
AMM_LEAF_HIDDEN int64_t amm_s_check_in_span(int64_t in_addr, int64_t in_len, int64_t eff_cap);
AMM_LEAF_HIDDEN int64_t amm_s_image_out_valid(const uint8_t *out_base, int64_t out_len);
AMM_LEAF_HIDDEN int64_t amm_s_probe_out_valid(const uint8_t *out_base, int64_t out_len);
AMM_LEAF_HIDDEN int64_t amm_s_meta_out_valid(const uint8_t *out_base, int64_t out_len);
AMM_LEAF_HIDDEN int64_t amm_s_check_thumb_dims(int64_t max_w, int64_t max_h);
AMM_LEAF_HIDDEN int64_t amm_s_host_alloc_ok(const uint8_t *ctx_base, int64_t ctx_len, int64_t nbytes);
AMM_LEAF_HIDDEN int64_t amm_s_host_alloc_meta_ok(const uint8_t *ctx_base, int64_t ctx_len, int64_t slot, int64_t nbytes);
AMM_LEAF_HIDDEN int64_t amm_s_out_contract_ok(const uint8_t *ctx_base, int64_t ctx_len, const uint8_t *meta_wire_base, int64_t meta_wire_len);
AMM_LEAF_HIDDEN int64_t amm_s_check_meta_contract(const uint8_t *mctx_base, int64_t mctx_len, const uint8_t *lens_wire_base, int64_t lens_wire_len);
AMM_LEAF_HIDDEN int64_t amm_s_unpack_image_meta(const uint8_t *meta_wire_base, int64_t meta_wire_len, uint8_t *out_base, int64_t out_len, int64_t has_orient);
AMM_LEAF_HIDDEN int64_t amm_s_unpack_probe(const uint8_t *probe_wire_base, int64_t probe_wire_len, uint8_t *out_base, int64_t out_len);
AMM_LEAF_HIDDEN int64_t amm_s_unpack_meta(const uint8_t *mctx_base, int64_t mctx_len, const uint8_t *lens_wire_base, int64_t lens_wire_len, uint8_t *out_base, int64_t out_len);
AMM_LEAF_HIDDEN int64_t amm_s_validate_image_op(const int64_t *args, const uint8_t *lim_base, int64_t lim_len, uint8_t *wire_base, int64_t wire_len);
AMM_LEAF_HIDDEN int64_t amm_s_validate_encode_args(const int64_t *args, const uint8_t *lim_base, int64_t lim_len, uint8_t *wire_base, int64_t wire_len);
AMM_LEAF_HIDDEN int64_t amm_s_validate_camera_nv21(const int64_t *args);
AMM_LEAF_HIDDEN int64_t amm_s_classify_raw_rc(int64_t raw_rc, int64_t ok);
AMM_LEAF_HIDDEN int64_t amm_s_submit_action(int64_t lc, int64_t trapped, int64_t slot_busy);
#ifdef __cplusplus
}
#endif
#endif /* AMM_LEAF_S_H */
