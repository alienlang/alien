/* ext/touch/core/am_layout_v2.h -- C11 host API of the O(log N) Fenwick variable-height LazyList with scroll-anchor
 * stability. Flex-wrap and RTL mirroring live in Pure Alien lib/touch/layout_v2.aln. Freestanding: 0 malloc, 0 libc,
 * 0 static mutable globals, 0 AM_SLAB_WIDGET bytes. Callers own the Fenwick buffers. Typed Alien-S in
 * am_layout_leaf_s.als defines every function, so link its object. */
#ifndef ALIEN_TOUCH_AM_LAYOUT_V2_H
#define ALIEN_TOUCH_AM_LAYOUT_V2_H

#include "am_runtime.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    int32_t *heights;   /* caller-owned array[cap], clamped q4 heights */
    int64_t *bit;       /* caller-owned 1-indexed Fenwick tree array[cap + 1] */
    uint32_t cap;       /* max item count */
    uint32_t count;     /* active item count <= cap */
} AmVarList;

typedef struct {
    uint32_t first_idx;
    uint32_t end_idx;
    int64_t  window_origin_y_q4;
    int64_t  content_h_q4;
    int64_t  max_scroll_q4;
    int64_t  clamped_scroll_q4;
} AmVarListWindow;

/* The leaf reads and writes these layouts and repeats these limits. */
#if defined(__STDC_VERSION__) && !defined(__cplusplus)
#define AM_VL_PIN(T, f, off, type) (offsetof(T, f) == (off) && _Generic(((T *)0)->f, type: 1, default: 0))
_Static_assert(sizeof(AmVarList) == 2U * sizeof(void *) + 8U && _Alignof(AmVarList) == _Alignof(void *) &&
               AM_VL_PIN(AmVarList, heights, 0, int32_t *) && AM_VL_PIN(AmVarList, bit, sizeof(void *), int64_t *) &&
               AM_VL_PIN(AmVarList, cap, 2U * sizeof(void *), uint32_t) &&
               AM_VL_PIN(AmVarList, count, 2U * sizeof(void *) + 4U, uint32_t), "AmVarList ABI");
_Static_assert(sizeof(AmVarListWindow) == 40 && _Alignof(AmVarListWindow) == _Alignof(int64_t) &&
               __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && AM_VL_PIN(AmVarListWindow, first_idx, 0, uint32_t) &&
               AM_VL_PIN(AmVarListWindow, end_idx, 4, uint32_t) &&
               AM_VL_PIN(AmVarListWindow, window_origin_y_q4, 8, int64_t) &&
               AM_VL_PIN(AmVarListWindow, content_h_q4, 16, int64_t) &&
               AM_VL_PIN(AmVarListWindow, max_scroll_q4, 24, int64_t) &&
               AM_VL_PIN(AmVarListWindow, clamped_scroll_q4, 32, int64_t), "AmVarListWindow ABI");
_Static_assert(AM_LAZY_ITEM_H_MIN == 16 && AM_LAZY_ITEM_H_MAX == 65536 && AM_LAZY_OVERSCAN_MAX == 64U &&
               AM_MAX_LAZY_ROWS == 256U && AM_MAX_LAZY_TOTAL == 16777216U && AM_OK == 0 && AM_ERR_INVALID == -1 &&
               AM_ERR_OOM == -7 && AM_ERR_VIEWPORT_ROWS == -11, "varlist leaf constants");
#undef AM_VL_PIN
#endif

#ifndef AM_LAYOUT_PINS /* The leaf's header has its own prototypes, with whole registers. */
/* Clamps a row height to [AM_LAZY_ITEM_H_MIN, AM_LAZY_ITEM_H_MAX]. */
int32_t am_varlist_clamp_height(int32_t h);

/* Initializes AmVarList in O(N) over caller-owned heights[cap] and bit[cap + 1]. Heights are clamped to
 * [AM_LAZY_ITEM_H_MIN, AM_LAZY_ITEM_H_MAX]. If init_heights is NULL, every item starts at default_h_q4. */
int am_varlist_init(AmVarList *vl, int32_t *heights_buf, int64_t *bit_buf, uint32_t cap, uint32_t count,
                    const int32_t *init_heights, int32_t default_h_q4);

/* Updates item idx height in O(log N). Returns AM_OK and writes signed delta to *out_delta if non-NULL. */
int am_varlist_set_height(AmVarList *vl, uint32_t idx, int32_t new_h_q4, int64_t *out_delta);

/* Prefix sum of heights[0..k) in O(log N). Clamps k to vl->count. */
int64_t am_varlist_prefix(const AmVarList *vl, uint32_t k);

/* Total content height in O(log N). */
int64_t am_varlist_total_height(const AmVarList *vl);

/* Fenwick binary-lifting lower bound in O(log N): largest idx in [0, count]
 * such that prefix(idx) <= y_q4 (returns 0 if y_q4 <= 0, count if y_q4 >= total). */
uint32_t am_varlist_find_offset(const AmVarList *vl, int64_t y_q4);

/* Computes the row window [first_idx, end_idx): every row intersecting the viewport is kept, and the
 * overscan spends only the row budget those rows leave under AM_MAX_LAZY_ROWS, top first (as
 * am_lazy_compute_window). Returns AM_ERR_VIEWPORT_ROWS, with an empty window, when the visible rows
 * alone exceed AM_MAX_LAZY_ROWS. */
int am_varlist_window(const AmVarList *vl, int64_t scroll_y_q4, int64_t viewport_h_q4,
                      uint32_t overscan, AmVarListWindow *out);

#define AM_VARLIST_MAX_ITEMS       65536U
#define AM_VARLIST_COORD_MAX       (INT64_C(1) << 46)
#define AM_PRIM_MAX_EXTENT_Q4      INT64_C(1000000000)

/* Scroll-anchor preservation: keeps anchor item at identical screen offset (anchor_new_y - new_scroll == anchor_old_y -
 * old_scroll) clamped to [0, max_scroll]. Exact for magnitudes <= 2^61; any int64 input lands in [0, max_scroll]. */
int64_t am_varlist_anchor_scroll(int64_t old_scroll_q4, int64_t anchor_old_y_q4, int64_t anchor_new_y_q4,
                                 int64_t total_h_q4, int64_t viewport_h_q4);

/* Validate-before-mutate anchored height update (docs/designs/touch/touch-varlist-prim-design.md section 2.1).
 * anchor_idx == vl->count is the bottom-of-list / append anchor. Either output may be NULL; two non-NULL outputs must
 * not alias each other. On error, neither vl nor any non-NULL output pointer is modified. */
int am_varlist_set_height_anchored(AmVarList *vl, uint32_t idx, int32_t new_h_q4, uint32_t anchor_idx,
                                   int64_t old_scroll_q4, int64_t viewport_h_q4, int64_t *out_delta,
                                   int64_t *out_new_scroll);

/* Envelope-checked window query: validates viewport_h_q4 in (0, AM_VARLIST_COORD_MAX] and
 * scroll_y_q4 in [-AM_VARLIST_COORD_MAX, AM_VARLIST_COORD_MAX]; zeroes *out on any error. */
int am_varlist_window_checked(const AmVarList *vl, int64_t scroll_y_q4, int64_t viewport_h_q4,
                              uint32_t overscan, AmVarListWindow *out);
#endif

#ifdef __cplusplus
}
#endif

/* Compares each struct of am_layout_leaf_s.als with its C original, field by field: size, offset and width, for the
 * target that both were compiled for. Compile this header alone, after the one that
 * `alien --alien-s --emit-header <path> --emit-struct-defs` writes for the leaf:
 *   clang -fsyntax-only -DAM_LAYOUT_PINS -include <path> -Iext/touch/core -x c ext/touch/core/am_layout_v2.h */
#ifdef AM_LAYOUT_PINS
/* With AM_LAYOUT_FIELDS, the number of offsets in the leaf's header, no field of the leaf may lack its pin. */
enum { FIRST_PIN = __COUNTER__ };
#define SIZE(T, G) _Static_assert(sizeof(T) == G##_SIZEOF && sizeof(T) == sizeof(G), #T);
#define PIN(T, f, G, g) \
    _Static_assert(offsetof(T, f) == G##_OFF_##g && sizeof(((T *)0)->f) == sizeof(((G *)0)->g) && \
                   __COUNTER__ > FIRST_PIN, #T "." #f);

SIZE(size_t, word) _Static_assert(word_OFF_bits == 0 && sizeof(void *) == word_SIZEOF, "word");

#define F(f) PIN(AmArena, f, amarena, f)
SIZE(AmArena, amarena) F(base) F(cap) F(used) F(arena_id)
#undef F

#define F(f) PIN(AmSlabConfig, f, amslabconfig, f)
SIZE(AmSlabConfig, amslabconfig) F(frame_arena_bytes) F(state_nursery_bytes) F(old_gen_bytes) F(layout_scratch_bytes)
F(patch_buf_bytes) F(effect_buf_bytes) F(tree_snapshot_bytes) F(mmq_buf_bytes) F(mcache_slots) F(mcache_max_entries)
F(mcache_pool_bytes) F(reload_amst_bytes) F(bc_max_bytes) F(bc_max_consts) F(bc_max_strs) F(code_str_arena_bytes)
F(bc_verify_scratch_bytes)
#undef F

#define F(f) PIN(AmVNodeObj, f, amvnodeobj, f)
SIZE(AmVNodeObj, amvnodeobj) F(hdr) F(kind) F(prop_count) F(bind_count) F(flags) F(child_count) F(key) F(field_id) F(list_id)
F(lazy_total_items) F(lazy_item_h_q4) F(lazy_base_overscan) F(lazy_max_overscan) F(scroll_target_y_q4) F(scroll_jump_seq)
PIN(AmVNodeObj, _pad1, amvnodeobj, pad1) F(style) F(props) F(binds) F(children)
#undef F

#define F(f) PIN(AmExecCtx, f, amexecctx, f)
SIZE(AmExecCtx, amexecctx) F(app) F(arena) F(spaces) F(nspaces) F(depth) F(fuel) F(work) F(cap_mask) F(trap) F(code_slot)
#undef F

#define F(f) PIN(AmTurn, f, amturn, f)
#define V(f) PIN(AmTurn, vp.f, amturn, f)
#define E(f) PIN(AmTurn, ef.f, amturn, ef_##f)
SIZE(AmTurn, amturn) F(kind) F(token) F(is_full_reset) F(want_full_reset) F(state_changed) F(compacted) F(tree_changed)
F(has_old_tree) F(staged_view_epoch) F(staged_frame_seq) F(staged_code_epoch) F(staged_code_slot) F(measure_env_gen) V(w) V(h)
V(safe_top) V(safe_bot) V(scale) V(safe_left) V(safe_right) V(keyboard_bot) F(staged_state) F(view_root) F(frame_mark)
F(fuel_mark) F(work_mark) F(old_watermark) F(staged_next_effect_id) F(pending_async_count) F(pending_async) F(consumed_count)
F(text_rev_count) F(scroll_ack_count) F(staged_scroll_count) F(staged_sv_count) F(staged_edit_count) F(effect_count)
F(measure_round) F(measure_misses) F(next_req_id) F(mismatch_epoch) F(mismatch_seq) F(record_mismatch) F(is_reload)
F(mcache_evicted) F(fast_scroll_state) E(buf) E(cap) E(len) E(count)
#undef E
#undef V
#undef F

#define F(f) PIN(AmCodeSlot, f, amcodeslot, f)
SIZE(AmCodeSlot, amcodeslot) F(loaded) F(is_aot) F(aot_has_render_row) F(aot) F(cap_mask) F(schema_hash) F(desc) F(desc_len)
F(bc) F(bc_len) F(hdr) F(fn_table) F(code) F(consts) F(strs) F(str_arena)
#undef F

#define F(f) PIN(AmApp, f, amapp, f)
SIZE(AmApp, amapp) F(magic) F(host_policy_mask) F(owner_tid) F(busy) F(owns_slab) F(slab) F(slab_free) F(gc_runs)
F(gc_compactions) F(cfg) F(mcache_mask) F(slab_bytes) F(frame) F(nursery) F(old_gen) F(scratch) F(patch_buf) F(effect_buf)
F(tree_buf) F(mmq_buf) F(fwd_frame) F(fwd_nursery) F(fwd_old) F(fwd_code) F(verify_scratch) F(reload_buf) F(mcache)
F(mcache_pool) F(mcache_pool_used) F(mcache_count) F(mcache_env_gen) F(mcache_seed) F(mreqs) F(mreq_count) F(mmq_len) F(vm_regs)
F(vm_state) F(ev_recs) F(consumed) F(text_revs) F(scroll_acks) F(staged_scroll) F(staged_sv) F(staged_edit) F(code) F(code_active)
F(state_active) F(old_active) F(tree_active) F(has_tree) F(force_full_reset) F(unacked_effects) F(profile)
F(committed_view_epoch) F(next_view_epoch) F(committed_code_epoch) F(committed_frame_seq) F(committed_measure_env_gen)
F(committed_vp) F(committed_state) F(next_effect_id) F(pending_async_count) F(pending_async) F(last_mismatch_epoch)
F(last_mismatch_seq) F(has_mismatch) F(effect_len) F(staged_effect_len) F(next_token) F(turn_state) F(turn) F(ctx) F(stats)
#undef F

#define F(f) PIN(AmVarList, f, amvarlist, f)
SIZE(AmVarList, amvarlist) F(heights) F(bit) F(cap) F(count)
#undef F

#define F(f) PIN(AmVarListWindow, f, amvarlistwindow, f)
SIZE(AmVarListWindow, amvarlistwindow) F(first_idx) F(end_idx) F(window_origin_y_q4) F(content_h_q4) F(max_scroll_q4)
F(clamped_scroll_q4)
#undef F
#undef PIN
#undef SIZE
#ifdef AM_LAYOUT_FIELDS
_Static_assert(__COUNTER__ - FIRST_PIN == AM_LAYOUT_FIELDS, "a field of the leaf has no pin");
#endif

/* The structs without pointers have one layout everywhere, and the leaf uses their offsets as numbers. */
#define AT(T, W, f, o) (offsetof(T, f) == (o) && _Generic(((T *)0)->f, W: 1, default: 0))
#define U(f, o) AT(AmTNode, uint32_t, f, o)
#define I(f, o) AT(AmTNode, int32_t, f, o)
#define L(f, o) AT(AmTNode, int64_t, f, o)
#define H(f, o) AT(AmTNode, uint16_t, f, o)
_Static_assert(sizeof(AmTNode) == 144 && L(key, 0) && U(parent, 12) && U(first_child, 16) && U(child_count, 20) &&
               U(extra_off, 24) && H(prop_count, 28) && H(bind_count, 30) && AT(AmTNode, uint8_t, kind, 32) &&
               AT(AmTNode, uint8_t, flags, 33) && H(depth, 34) && U(field_id, 36) && U(list_id, 40) && I(x, 44) && I(y, 48) &&
               I(w, 52) && I(h, 56) && U(total_items, 68) && I(item_h, 72) && H(base_ov, 76) && H(max_ov, 78) &&
               U(first_idx, 80) && U(end_idx, 84) && U(last_sample_seq, 92) && U(jump_seq, 96) && I(velocity, 100) &&
               L(eff_scroll, 104) && L(max_scroll, 112) && L(content_h, 120) && L(req_jump_target, 128) &&
               U(req_jump_seq, 136) && U(match, 140), "AmTNode");
#undef H
#undef L
#undef I
#undef U
#define I(f, o) AT(AmLayoutStyle, int32_t, f, o)
#define B(f, o) AT(AmLayoutStyle, uint8_t, f, o)
_Static_assert(sizeof(AmLayoutStyle) == 60 && I(w_q4, 0) && I(h_q4, 4) && I(min_w_q4, 8) && I(max_w_q4, 12) &&
               I(min_h_q4, 16) && I(max_h_q4, 20) && I(pad_top_q4, 24) && I(pad_right_q4, 28) && I(pad_bot_q4, 32) &&
               I(pad_left_q4, 36) && I(gap_q4, 40) && I(flex_grow, 44) && I(flex_shrink, 48) && I(flex_basis_q4, 52) &&
               B(align_items, 56) && B(justify, 57) && B(align_self, 58) && B(layout_flags, 59), "AmLayoutStyle");
#undef B
#undef I
#define U(T, f, o) AT(T, uint32_t, f, o)
#define H(T, f, o) AT(T, uint16_t, f, o)
#define I(T, f, o) AT(T, int32_t, f, o)
#define B(T, f, o) AT(T, uint8_t, f, o)
_Static_assert(sizeof(AmTreeHdr) == 64 && U(AmTreeHdr, magic, 0) && U(AmTreeHdr, node_count, 4) && U(AmTreeHdr, main_root, 12) &&
               U(AmTreeHdr, present_count, 16) && U(AmTreeHdr, present_off, 20) && U(AmTreeHdr, back_bytes, 24) &&
               U(AmTreeHdr, cap, 28) && U(AmTreeHdr, measure_env_gen, 32) && I(AmTreeHdr, vp_w, 36) && I(AmTreeHdr, vp_h, 40) &&
               I(AmTreeHdr, vp_safe_top, 44) && I(AmTreeHdr, vp_safe_bot, 48) && I(AmTreeHdr, display_scale, 52) &&
               U(AmTreeHdr, env_off, 56) && AM_TREE_MAGIC == 0x53544D41U, "AmTreeHdr");
_Static_assert(sizeof(AmTProp) == 16 && H(AmTProp, prop_id, 0) && B(AmTProp, is_str, 2) && I(AmTProp, i32, 4) &&
               U(AmTProp, str_off, 8) && U(AmTProp, str_len, 12) && sizeof(AmPropEntry) == 16 && H(AmPropEntry, prop_id, 0) &&
               B(AmPropEntry, is_str, 2) && I(AmPropEntry, i32_val, 4) && AT(AmPropEntry, AmVal, str_val, 8) &&
               sizeof(AmTBind) == 8 && sizeof(AmBindEntry) == 8 && B(AmTBind, ev_kind, 0) && B(AmBindEntry, ev_kind, 0) &&
               U(AmTBind, handler_id, 4) && U(AmBindEntry, handler_id, 4), "properties and bindings");
_Static_assert(sizeof(AmTPresent) == 16 && U(AmTPresent, screen_id, 0) && U(AmTPresent, root, 4) && B(AmTPresent, pres_kind, 8) &&
               H(AmTPresent, title_len, 10) && U(AmTPresent, title_off, 12) && sizeof(AmWave3EnvBlock) == 16 &&
               I(AmWave3EnvBlock, safe_left, 0) && I(AmWave3EnvBlock, safe_right, 4) && I(AmWave3EnvBlock, keyboard_bot, 8),
               "AmTPresent and AmWave3EnvBlock");
_Static_assert(sizeof(AmStagedScroll) == 32 && AT(AmStagedScroll, int64_t, scroll_y, 8) && I(AmStagedScroll, velocity, 16) &&
               U(AmStagedScroll, sample_seq, 20) && sizeof(AmMEntry) == 40 && sizeof(AmMReq) == 40 && U(AmMReq, req_id, 0) &&
               H(AmMReq, font_id, 4) && H(AmMReq, font_weight, 6) && I(AmMReq, font_size_q4, 8) && I(AmMReq, max_w_q4, 12) &&
               H(AmMReq, max_lines, 16) && H(AmMReq, text_len, 18) && U(AmMReq, text_off, 20) &&
               AT(AmMReq, uint64_t, hash, 24) && U(AmMReq, answered, 32), "AmStagedScroll, AmMEntry and AmMReq");
_Static_assert(sizeof(AmAppStats) == 32 && U(AmAppStats, tree_bytes_copied, 4) && U(AmAppStats, frame_arena_peak, 8) &&
               U(AmAppStats, measure_cache_hits, 24) && U(AmAppStats, measure_cache_misses, 28), "AmAppStats");
#undef B
#undef I
#undef H
#undef U
#undef AT

/* The limits, codes and property ids that the leaf repeats. */
_Static_assert(AM_ERR_INVALID == -1 && AM_ERR_OVERFLOW == -2 && AM_ERR_FUEL == -5 && AM_ERR_OOM == -7 && AM_ERR_FRAME_LIMIT == -8 &&
               AM_ERR_VIEWPORT_ROWS == -11 && AM_ERR_NO_ROW_RENDERER == -12 && AM_ERR_DUP_KEY == -13 &&
               AM_ERR_MEASURE_LIMIT == -14 && AM_OK == 0 && AM_STATUS_MEASURE_PENDING == 1 && AM_TURN_MEASURE == 1 &&
               AM_MAX_TREE_DEPTH == 256U && AM_MAX_MEASURE_BATCH == 512U && AM_MAX_MEASURE_FRAME == 4096U &&
               AM_MAX_PRESENT_DEPTH == 8U && AM_STR_MAX_BYTES == 65535U && AM_NATIVE_KIND_MAX_BYTES == 64U &&
               AM_NATIVE_CONFIG_AGG_WIDGET == 8192U && AM_NATIVE_CONFIG_AGG_LARGE == 65536U && AM_AMMQ_HDR_SIZE == 24U &&
               AM_ROLLOVER_LIMIT == 0xFFFFFF00U && AM_SHEET_TOP_MARGIN_Q4 == 864 && AM_TOGGLE_W_Q4 == 816 &&
               AM_TOGGLE_H_Q4 == 496 && AM_TN_GEN_BUMP == 2U && AM_TN_NEW_JUMP == 4U && AM_TN_ROW == 8U &&
               AM_TN_HAS_STAGED == 16U && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2 && AM_PRES_NAV == 1 &&
               AM_PRES_SHEET == 2 && AM_PRES_ALERT == 3, "limits and codes");
_Static_assert(AM_PROP_FG_RGBA == 2 && AM_PROP_FONT_SIZE_Q4 == 3 && AM_PROP_FONT_WEIGHT == 4 && AM_PROP_OPACITY_Q8 == 8 &&
               AM_PROP_ENABLED == 11 && AM_PROP_TEXT_REV == 13 && AM_PROP_MAX_LINES == 14 && AM_PROP_FIELD_ID == 16 &&
               AM_PROP_SCROLL_CONTENT_H == 17 && AM_PROP_NAV_TRANSITION == 21 && AM_PROP_SCALE_Q8 == 23 && AM_PROP_TEXT == 100 &&
               AM_PROP_PLACEHOLDER == 101 && AM_PROP_NATIVE_KIND == 108 && AM_PROP_NATIVE_CONFIG == 109 &&
               AM_TAG_STR == 2 && AM_TAG_VEC == 3 && AM_TAG_VNODE == 5 && AM_NIL == 1 && AM_VIEW_TEXT == 4 &&
               AM_VIEW_BUTTON == 5 && AM_VIEW_TEXT_FIELD == 6 && AM_VIEW_SCROLL_VIEW == 8 && AM_VIEW_LAZY_LIST == 9 &&
               AM_VIEW_TOGGLE == 10 && AM_VIEW_NATIVE == 12, "property ids, tags and view kinds");
#endif /* AM_LAYOUT_PINS */

#endif /* ALIEN_TOUCH_AM_LAYOUT_V2_H */
