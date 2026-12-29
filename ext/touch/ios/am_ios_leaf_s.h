/* Hidden prototypes: `lib/touch/am_ios_leaf_s.aln` (am_ios_s_*, for am_ios_host.als) and
 * `ext/touch/ios/am_uikit_leaf_s.aln` (am_uikit_s_*, --allow-fp-simd, for AMUIKitHost.m). */
#ifndef AM_IOS_LEAF_S_H
#define AM_IOS_LEAF_S_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_ios_leaf_s requires a little-endian target"
#endif
/* am_ios_s_index_* open-addressed entry: key 0 is empty, value 0 is missing. */
typedef struct {
  uint32_t key, value;
} AmIosIndexEntry;
#ifdef __cplusplus
extern "C" {
#endif
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
int64_t am_ios_s_index_get(const uint32_t *entries, int64_t cap, int64_t key);
int64_t am_ios_s_index_op(uint32_t *entries, int64_t cap_op, int64_t key, int64_t val);
int64_t am_ios_s_index_rehash(uint32_t *dst, int64_t dst_cap, const uint32_t *src, int64_t src_cap);
int64_t am_ios_s_grow_cap(int64_t cur, int64_t need, int64_t init, int64_t max_cap, int64_t elem_sz);
int64_t am_ios_s_pending_rm(uint32_t *scrolls, uint32_t *idx, int64_t icap, int64_t cnt, int64_t slot);
int64_t am_ios_s_pending_op(uint32_t *scrolls, uint32_t *idx, const uint32_t *extra, int64_t *meta, int64_t mode);
int64_t am_ios_s_node_find(const uint32_t *tr, int64_t id);
/* Mode 0 empties the stage, mode 1 publishes it and parks retired child arrays there for the engine to free. */
int64_t am_ios_s_tree_publish(uint32_t *live, uint32_t *stage, int64_t mode);
int64_t am_ios_s_pass2_op(uint32_t *cand, const uint32_t *op, int64_t *meta);
int64_t am_ios_s_reserve_plan(int64_t cap, int64_t need, int64_t mode);
/* One allocation-free tree step (tr.step, tr.arg): 2^62 + kind asks for room in one array and another call. */
int64_t am_ios_s_tree_walk(uint32_t *tr, uint32_t *op);
int64_t am_ios_s_node_life(uint32_t *nodes, uint32_t *ids, const uint32_t *src, int64_t a, int64_t b, int64_t mode);
int64_t am_ios_s_children_op(uint32_t *ch, int64_t cnt, int64_t cid, int64_t pos_mode);
int64_t am_ios_s_node_op(uint32_t *node, const uint32_t *other, int64_t a, int64_t mode);
int64_t am_ios_s_sat_add(int64_t a, int64_t b);
int64_t am_ios_s_validate_lazy(uint32_t *node, const uint32_t *old_node, int64_t scale_q4, int64_t s_phys);
int64_t am_ios_s_pass1_prop(uint32_t *node, const uint8_t *sbuf, int64_t slen, int64_t op_prop,
                            int64_t i32_val);
int64_t am_ios_s_pass1_scroll(uint32_t *node, const uint32_t *op_w, int64_t *nb, int64_t flags);
int64_t am_ios_s_check_present(const uint32_t *pres, int64_t cnt, int64_t arg, int64_t mode);
/* Disjoint roots[8] and AmIosPresentation entries[8]; title spans borrow buf through the presentation callback. */
int64_t am_ios_s_present(const uint8_t *buf, int64_t n, uint32_t *roots, uint32_t *entries);
/* Top modal tag (screen id << 4 | count) for 1..8 entries, else 0. */
int64_t am_ios_s_modal_tag(const uint32_t *ids, int64_t count);
int64_t am_ios_s_validate_misc(const uint8_t *buf, int64_t n, int64_t a, int64_t b, int64_t c, int64_t mode);
int64_t am_ios_s_ammq_op(uint8_t *r, int64_t rl, const uint8_t *q, int64_t ql, int64_t qp, int64_t *meta);
int64_t am_ios_s_utf8_ok(const uint8_t *s, int64_t n, int64_t no_nul);
int64_t am_ios_s_valid_uri(const uint8_t *buf, int64_t n, int64_t mode);
int64_t am_ios_s_dl_op(uint8_t *fifo, int64_t fifo_len, const uint8_t *route, int64_t rl, int64_t *meta, int64_t mode);
int64_t am_ios_s_amev_write(uint8_t *dst, int64_t dst_len, const uint8_t *str_b, int64_t str_len,
                            const int64_t *hdr, const int64_t *rec);
int64_t am_ios_s_event_op(const uint32_t *nodes, const uint32_t *ids, uint32_t *aux, const uint8_t *str_b,
                          int64_t str_len, int64_t *meta);
/* Continue one patch, turn or event of the host words `w` in frame `f` until it needs C:
 * a request for host_call, or 32 when done. */
int64_t am_ios_s_run(uint32_t *w, int64_t *f);
int64_t am_ios_s_scroll_state(const uint32_t *w, int64_t id, int64_t *out);
/* Native-service leaf: independent byte spans and scalar result slots. */
int64_t am_https_url_valid(const uint8_t *s_base, int64_t s_len);
int64_t am_nsv_ws(const uint8_t *s_base, int64_t s_len, int64_t i);
int64_t am_nsv_string(const uint8_t *s_base, int64_t s_len, uint8_t *out_base, int64_t out_len, int64_t *io);
int64_t am_nsv_parse(const uint8_t *id_base, int64_t id_len, const uint8_t *s_base, int64_t s_len,
                     uint8_t *title_base, int64_t title_len, uint8_t *text_base, int64_t text_len,
                     uint8_t *url_base, int64_t url_len, uint8_t *scratch_base, int64_t scratch_len, int64_t *result);
int64_t am_uikit_s_q4(double x);
int64_t am_uikit_s_weight_idx(int64_t w);
int64_t am_uikit_s_rgba_dark(int64_t rgba);
int64_t am_uikit_s_img_magic_ok(const uint8_t *d_base, int64_t d_len);
int64_t am_uikit_s_utf8_clamp(const uint8_t *s_base, int64_t s_len, int64_t max_bytes);
int64_t am_uikit_s_anim_dt_us(double ts, double *last);
int64_t am_uikit_s_anim_plan(int64_t dur_ms, int64_t curve, int64_t flags, double *out);
double am_uikit_s_kb_inset(double view_w, double view_h, double kb_y, double kb_w, double kb_h);
double am_uikit_s_scroll_offset(int64_t y, int64_t base, int64_t parked, double content_h, double bounds_h);
int64_t am_uikit_s_nav_plan(const uint32_t *es, int64_t depth, const uint32_t *old_ids,
                            int64_t old_n, int64_t id_n, int64_t sheets);
/* am_uikit_s_pres_plan: route needs depth (<= 8) writable bytes (only route[keep..depth) is written) and must not
 * overlap es; old_ids holds min(old_n, 8) readable words. */
int64_t am_uikit_s_pres_plan(const uint32_t *es, int64_t depth, const uint32_t *old_ids,
                             int64_t old_n, int64_t flags, uint8_t *route);
int64_t am_uikit_s_dismiss(const uint32_t *ids, int64_t count, int64_t tag);
int64_t am_uikit_s_chrome_bits(const uint8_t *r_base, int64_t r_len);
/* am_uikit_s_amef_next: cur must point to 7 writable int64_t words, zeroed before the first call. */
int64_t am_uikit_s_amef_next(const uint8_t *b_base, int64_t b_len, int64_t *cur);
int64_t am_uikit_s_measure_pack(double w, double h, double line_h, int64_t max_lines, int64_t max_w);
int64_t am_uikit_s_photo_key(const uint8_t *k_base, int64_t k_len);
int64_t am_uikit_s_ui_enum(int64_t sel, int64_t x);
int64_t am_uikit_s_text_rev(int64_t text_rev, int64_t local_rev, int64_t len);
int64_t am_uikit_s_a11y_role(const uint8_t *s_base, int64_t s_len);
int64_t am_uikit_s_element(int64_t kind, int64_t mask, int64_t children, int64_t nested,
                           int64_t semantic, int64_t bindings);
int64_t am_uikit_s_host_label(int64_t hosted, int64_t labelled, int64_t renamed);
int64_t am_uikit_s_a11y_traits(int64_t cur, int64_t mask, int64_t hdr, int64_t sel, int64_t mode);
int64_t am_uikit_s_a11y_project(int64_t base, int64_t role_row, int64_t bindings, int64_t mask, const int64_t *ui,
                            int64_t disabled);
int64_t am_uikit_s_a11y_caption(int64_t children, int64_t nested, int64_t bindings);
int64_t am_uikit_s_deep_link(const uint8_t *r_base, int64_t r_len);
int64_t am_uikit_s_deep_route(const uint8_t *r_base, int64_t r_len, const uint8_t *h_base, int64_t h_len);
int64_t am_uikit_s_pres_layout(int64_t kind, double *io);
int64_t am_uikit_s_chrome_frame_v2(int64_t id, double *io);
int64_t am_uikit_s_hero_geom(const float *hr, double *out);
int64_t am_uikit_s_frame_geom(double *io);
int64_t am_uikit_s_xform(int64_t tx, int64_t ty, int64_t rot, int64_t sc, double *out);
int64_t am_uikit_s_img_cost(double w, double h, double scale);
int64_t am_uikit_s_q4_vec(const double *in, uint32_t *out, int64_t n);
int64_t am_uikit_s_scroll_sample(int64_t *st, int64_t ep, int64_t y, int64_t ch, int64_t vh);
int64_t am_uikit_s_rgba_unit(int64_t rgba, double *out);
int64_t am_uikit_s_chrome_style(int64_t id, int64_t dark, double *out);
int64_t am_uikit_s_anim_out(const uint32_t *rec, uint16_t *hs, int64_t *st, uint32_t *xf, double *dv);
int64_t am_uikit_s_kind_bits_v2(int64_t k);
int64_t am_uikit_s_view_slot(int64_t k, int64_t icon, int64_t mode);
int64_t am_uikit_s_img_gate(const uint8_t *d_base, int64_t d_len, int64_t mode, int64_t a, int64_t b);
int64_t am_uikit_s_prop_state(uint32_t *st, int64_t op, int64_t p, int64_t x);
int64_t am_uikit_s_anim_slot(uint16_t *hs, int64_t *st, const uint16_t *h, int64_t op);
int64_t am_uikit_s_press_plan(int64_t phase, int64_t flags, double *out);
int64_t am_uikit_s_feedback(int64_t phase, uint32_t *ps, int64_t k, int64_t cb, int64_t f, double *out);
int64_t am_uikit_s_gesture_bind(int64_t ev, int64_t kind, double *out);
int64_t am_uikit_s_bind(int64_t ev, int64_t k, int64_t hd, const uint32_t *ps, int64_t has, double *out);
int64_t am_uikit_s_gesture_fire_v2(int64_t slot, int64_t state, double *gv, uint32_t *q);
int64_t am_uikit_s_bound_fire(int64_t slot, int64_t state, double *gv, uint32_t *q, const uint32_t *handlers);
int64_t am_uikit_s_list_state(int64_t *st, int64_t op, const int64_t *w, int64_t a, int64_t b, int64_t c);
int64_t am_uikit_s_list_window(int64_t *st, const int64_t *w, int64_t scale_q4, double *io);
int64_t am_uikit_s_z_place(int64_t *zp, int64_t at, int64_t i, int64_t z, int64_t cnt);
int64_t am_uikit_s_text_state(uint32_t *ts, int64_t op, int64_t a);
int64_t am_uikit_s_photo_next(int64_t pk, int64_t off, uint8_t *out_base, int64_t out_len);
int64_t am_uikit_s_sf_symbol(const uint8_t *name_base, int64_t name_len, int64_t burst,
                             uint8_t *out_base, int64_t out_len);
int64_t am_uikit_s_nav_anim(int64_t flags, int64_t tx, double width, double *o);
/* am_uikit_s_img_src: s_base holds s_len (0..65535) readable bytes (NULL only when s_len == 0). */
int64_t am_uikit_s_img_src(const uint8_t *s_base, int64_t s_len, int64_t flags, int64_t fit);
int64_t am_uikit_s_prop_route(int64_t p, int64_t x, int64_t kind, int64_t cb, int64_t fl);
int64_t am_uikit_s_prop_write(int64_t p, int64_t x, int64_t kind, int64_t cb, int64_t fl);
int64_t am_uikit_s_focus(int64_t desired, int64_t direct, int64_t window, int64_t first);
int64_t am_uikit_s_node_index(uint8_t *e_base, int64_t e_len, int64_t cap, int64_t stride, int64_t a, int64_t op);
int64_t am_uikit_s_map_cap(int64_t count, int64_t cap);
int64_t am_uikit_s_tint_step(int64_t cls, int64_t nf, int64_t restore);
int64_t am_uikit_s_delta_cap(int64_t base, int64_t delta, int64_t mx);
int64_t am_uikit_s_sort_samples(double *a, int64_t n);
int64_t am_uikit_s_visible_step(double *st, const double *anc, double alpha, int64_t flags);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif
#ifdef __cplusplus
}
#endif
/* Host-owned storage; its layout is not part of the leaf ABI. */
typedef struct {
  bool has_title, has_text, has_url;
  uint8_t title[124]; size_t title_len;
  uint8_t text[7808]; size_t text_len;
  uint8_t url[2056]; size_t url_len;
} AmNativeServiceArgs;
/* Keep the fallback local so this header can precede the protocol enum. */
#pragma push_macro("AM_ERR_DISPATCH_FAILED")
#ifndef AM_ERR_DISPATCH_FAILED
#define AM_ERR_DISPATCH_FAILED (-26)
#endif
static inline int am_validate_native_service_json(const char *id, const uint8_t *s, size_t n, AmNativeServiceArgs *out) {
  if (!id || !s || !out) return AM_ERR_DISPATCH_FAILED;
  int64_t r[4]; uint8_t key[32];
  __builtin_memset(out, 0, sizeof(*out));
  int64_t rc = am_nsv_parse((const uint8_t *)id, __builtin_strlen(id), s, n, out->title, sizeof(out->title),
                            out->text, sizeof(out->text), out->url, sizeof(out->url), key, sizeof(key), r);
  out->title_len = r[0]; out->text_len = r[1]; out->url_len = r[2];
  out->has_title = r[3] & 1; out->has_text = r[3] & 2; out->has_url = r[3] & 4;
  return (int)rc;
}
#pragma pop_macro("AM_ERR_DISPATCH_FAILED")

/* Opt-in ABI checks for the C test bridge, which provides the S, M and C macros. */
#ifdef AM_IOS_ABI_ASSERTS
S(AmIosIndexEntry, 8) M(AmIosIndexEntry, key, 0, u32) M(AmIosIndexEntry, value, 4, u32)
S(AmScrollAckReceipt, 12) M(AmScrollAckReceipt, list_id, 0, u32)
M(AmScrollAckReceipt, origin_scroll_gen, 4, u32) M(AmScrollAckReceipt, sample_seq, 8, u32)
M(AmPrimSection, top, 8, i64) M(AmPrimSection, height, 16, i64)
M(AmBpOp, op, 0, u8) M(AmBpOp, node_id, 4, u32) M(AmBpOp, c, 16, u32) M(AmBpOp, i32, 24, i32)
M(AmBpOp, x, 28, i32) M(AmBpOp, y, 32, i32) M(AmBpOp, w, 36, i32) M(AmBpOp, h, 40, i32)
M(AmBpOp, a, 8, u32) M(AmBpOp, b, 12, u32) M(AmBpOp, list_id, 60, u32) M(AmBpOp, total, 64, u32)
M(AmBpOp, first, 68, u32) M(AmBpOp, end, 72, u32) M(AmBpOp, scroll_gen, 76, u32) M(AmBpOp, jump_seq, 80, u32)
M(AmBpOp, item_h, 84, i32) M(AmBpOp, content_h, 88, i64) M(AmBpOp, origin, 96, i64) M(AmBpOp, restore, 104, i64)
M(AmBpOp, target, 112, i64) M(AmBpOp, payload_len, 128, u32)
M(AmPatchEnvelope, consumed_count, 28, u32) M(AmPatchEnvelope, committed_scroll_ack_count, 56, u32)
M(AmPatchEnvelope, committed_scroll_acks, 64, const AmScrollAckReceipt *)
M(AmAmbsHostGate, reader.dst, 0, u8 *) M(AmAmbsHostGate, reader.dst_cap, 8, u32)
M(AmAmbsHostGate, dst, 40, u8 *) M(AmAmbsHostGate, dst_cap, 48, u32)
C(AM_ERR_DUP_KEY, -13) C(AM_ERR_MEASURE_LIMIT, -14) C(AM_ERR_MEASURE_ENV, -15)
C(AM_IOS_ERR_UNSUPPORTED, -100) C(AM_IOS_ERR_HOST_APPLY, -101) C(AM_IOS_ERR_STALE_EVENT, -102)
C(AM_ABORT_VALIDATION, 1) C(AM_ABORT_HOST_RESET, 2) C(AM_LIFECYCLE_THEME_DARK, 4) C(AM_EV_VIEWPORT, 1)
C(AM_EV_NAV_POP, 7) C(AM_EV_EFFECT_RESULT, 9) C(AM_EV_INSETS, 13) C(AM_EV_DEEP_LINK, 14)
C(AM_EV_TAP, 2) C(AM_EV_TEXT_CHANGE, 4) C(AM_EV_TOGGLE, 5) C(AM_EV_SCROLL, 6) C(AM_EV_REFRESH, 12)
C(AM_EV_FLAG_REQUEST_RESET, 1) C(AM_GEST_PHASE_BEGIN, 0) C(AM_GEST_PHASE_CANCEL, 3) C(AM_NATIVE_EVENT_STR_MAX, 4096)
C(AMBP_FLAG_FULL_RESET, 1) C(AM_SCALE_Q4_MIN, 16) C(AM_SCALE_Q4_MAX, 128) C(AM_VIEW_TEXT_FIELD, 6) C(AM_VIEW_TOGGLE, 10)
C(AM_BP_CREATE, 1) C(AM_BP_SET_ROOT, 2) C(AM_BP_PRESENT_STACK, 3) C(AM_BP_REMOVE_CHILD, 4) C(AM_BP_DESTROY, 5)
C(AM_BP_MOVE_CHILD, 6) C(AM_BP_INSERT_CHILD, 7) C(AM_BP_SET_FRAME, 12) C(AM_BP_SET_PROP_I32, 8) C(AM_BP_SET_PROP_STR, 9)
C(AM_BP_UNSET_PROP, 10) C(AM_BP_BIND_EVENT, 11) C(AM_BP_LIST_WINDOW, 13) C(AM_BP_SCROLL_TO, 14)
C(AM_PROP_TEXT_REV, 13) C(AM_PROP_FIELD_ID, 16) C(AM_PROP_TEXT, 100) C(AM_NATIVE_CONFIG_MAX_BYTES, 8192)
C(AM_NATIVE_KIND_MAX_BYTES, 64) C(AM_EVENT_BUF_MAX_BYTES, 1048576) C(AM_MAX_TREE_DEPTH, 256) C(AM_MAX_CHILDREN, 65536)
C(AM_MAX_LAZY_TOTAL, 16777216) C(AM_LAZY_ITEM_H_MIN, 16) C(AM_LAZY_ITEM_H_MAX, 65536) C(AM_MAX_LAZY_ROWS, 256)
C(AM_WINDOW_SPAN_MAX_PX * INT64_C(256), 536870912) C(AM_PHYS_SCROLL_MAX_PX * INT64_C(256), 1073741824)
C(AM_Q4_COORD_MIN, -536870912) C(AM_Q4_COORD_MAX, 536870911) C(AM_AMEV_HDR_SIZE, 20) C(AM_AMMR_HDR_SIZE, 24)
C(AM_PROTO_VERSION, 1) C(AM_MAX_MEASURE_BATCH, 512) C(AM_VARLIST_COORD_MAX, 70368744177664) C(AM_PRIM_MAX_EXTENT_Q4, 1000000000)
#endif
#endif /* AM_IOS_LEAF_S_H */
