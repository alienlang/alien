/* ext/touch/core/am_layout_v2.c -- C boundary of the variable-height LazyList for iOS, Android JNI and Wasm32 hosts.
 * It checks handles and ranges. The Fenwick tree, window and scroll-anchor kernels are hidden Typed Alien-S in
 * am_layout_leaf_s.aln. 0 malloc, 0 libc, 0 static mutable globals. */
#include "am_layout_v2.h"

/* am_layout_leaf_s.aln C ABI, per --emit-header. */
#pragma GCC visibility push(hidden)
int64_t am_layout_s_build(uint8_t *bit_base, int64_t bit_len);
int64_t am_layout_s_add(uint8_t *bit_base, int64_t bit_len, int64_t idx, int64_t d);
int64_t am_layout_s_seek(const uint8_t *bit_base, int64_t bit_len, int64_t y);
int64_t am_layout_s_anchor(int64_t scroll, int64_t shift, int64_t total, int64_t viewport);
int64_t am_layout_s_rows(const uint8_t *bit_base, int64_t bit_len, int64_t top, int64_t vh, int64_t over);
#pragma GCC visibility pop
#define VL(T, f, off, type) (offsetof(T, f) == (off) && _Generic(((T *)0)->f, type: 1, default: 0))
_Static_assert(sizeof(AmVarList) == 2U * sizeof(void *) + 8U && _Alignof(AmVarList) == _Alignof(void *) &&
               VL(AmVarList, heights, 0, int32_t *) && VL(AmVarList, bit, sizeof(void *), int64_t *) &&
               VL(AmVarList, cap, 2U * sizeof(void *), uint32_t) &&
               VL(AmVarList, count, 2U * sizeof(void *) + 4U, uint32_t), "AmVarList ABI");
_Static_assert(sizeof(AmVarListWindow) == 40 && _Alignof(AmVarListWindow) == _Alignof(int64_t) &&
               __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && VL(AmVarListWindow, first_idx, 0, uint32_t) &&
               VL(AmVarListWindow, end_idx, 4, uint32_t) && VL(AmVarListWindow, window_origin_y_q4, 8, int64_t) &&
               VL(AmVarListWindow, content_h_q4, 16, int64_t) && VL(AmVarListWindow, max_scroll_q4, 24, int64_t) &&
               VL(AmVarListWindow, clamped_scroll_q4, 32, int64_t), "AmVarListWindow ABI");
_Static_assert(AM_LAZY_ITEM_H_MIN == 16 && AM_LAZY_ITEM_H_MAX == 65536 && AM_LAZY_OVERSCAN_MAX == 64U &&
               AM_MAX_LAZY_ROWS == 256U && AM_MAX_LAZY_TOTAL == 16777216U && AM_OK == 0 && AM_ERR_INVALID == -1 &&
               AM_ERR_OOM == -7 && AM_ERR_VIEWPORT_ROWS == -11, "varlist leaf constants");

/* The Fenwick tree of vl as a leaf byte slice: words 0..count. */
#define VL_BIT(vl) (uint8_t *)(vl)->bit, 8 * (int64_t)(vl)->count + 8

int32_t am_varlist_clamp_height(int32_t h) { return am_clamp_i32(h, AM_LAZY_ITEM_H_MIN, AM_LAZY_ITEM_H_MAX); }

int am_varlist_init(AmVarList *vl, int32_t *heights, int64_t *bit, uint32_t cap, uint32_t count, const int32_t *init,
                    int32_t default_h_q4) {
    if (vl == NULL) return AM_ERR_INVALID;
    if (count > cap || cap > AM_MAX_LAZY_TOTAL) return AM_ERR_OOM;
    if (count != 0U && (heights == NULL || bit == NULL)) return AM_ERR_INVALID;
    *vl = (AmVarList){ heights, bit, cap, count };
    if (bit != NULL) bit[0] = 0;
    for (uint32_t i = 0; i < count; ++i)
        bit[i + 1U] = heights[i] = am_clamp_i32(init ? init[i] : default_h_q4, AM_LAZY_ITEM_H_MIN, AM_LAZY_ITEM_H_MAX);
    am_layout_s_build(VL_BIT(vl));
    return AM_OK;
}

#ifndef __wasm__ /* One out-of-line copy keeps native .text small; inlining is smaller on Wasm32. */
__attribute__((noinline))
#endif
int am_varlist_set_height(AmVarList *vl, uint32_t idx, int32_t new_h_q4, int64_t *out_delta) {
    if (vl == NULL) return AM_ERR_INVALID;
    if (idx >= vl->count) return AM_ERR_OOM;
    int32_t h = am_clamp_i32(new_h_q4, AM_LAZY_ITEM_H_MIN, AM_LAZY_ITEM_H_MAX);
    int64_t delta = (int64_t)h - vl->heights[idx];
    vl->heights[idx] = h;
    if (delta != 0) am_layout_s_add(VL_BIT(vl), idx, delta);
    if (out_delta != NULL) *out_delta = delta;
    return AM_OK;
}

int64_t am_varlist_prefix(const AmVarList *vl, uint32_t k) {
    return vl ? am_layout_s_seek((uint8_t *)vl->bit, 8 * (int64_t)(k < vl->count ? k : vl->count) + 8, -1) : 0;
}
int64_t am_varlist_total_height(const AmVarList *vl) { return am_varlist_prefix(vl, UINT32_MAX); }
uint32_t am_varlist_find_offset(const AmVarList *vl, int64_t y_q4) {
    return vl && y_q4 > 0 ? (uint32_t)am_layout_s_seek(VL_BIT(vl), y_q4) : 0U;
}

int64_t am_varlist_anchor_scroll(int64_t old_y, int64_t anchor_from, int64_t anchor_to, int64_t total, int64_t vh) {
    return am_layout_s_anchor(old_y, (int64_t)((uint64_t)anchor_to - (uint64_t)anchor_from), total, vh);
}

int am_varlist_window(const AmVarList *vl, int64_t y, int64_t vh, uint32_t overscan, AmVarListWindow *out) {
    if (vl == NULL || out == NULL) return AM_ERR_INVALID;
    int64_t total = am_varlist_prefix(vl, UINT32_MAX), top = am_layout_s_anchor(y, 0, total, vh);
    int64_t rows = vh > 0 ? am_layout_s_rows((uint8_t *)vl->bit, 8 * (int64_t)vl->count, top, vh, overscan) : 0;
    uint64_t kept = rows < 0 ? 0U : (uint64_t)rows;
    *out = (AmVarListWindow){ (uint32_t)kept, (uint32_t)(kept >> 32), am_varlist_prefix(vl, (uint32_t)kept), total,
                              am_layout_s_anchor(total, 0, total, vh), top };
    return rows < 0 ? (int)rows : AM_OK;
}

/* A live header, with the viewport and scroll distance in [0, AM_VARLIST_COORD_MAX]. */
static bool varlist_ok(const AmVarList *vl, int64_t vh, uint64_t dist) {
    return vl && vl->heights && vl->bit && vl->cap != 0U && vl->count <= vl->cap &&
           (uint64_t)vh <= (uint64_t)AM_VARLIST_COORD_MAX && dist <= (uint64_t)AM_VARLIST_COORD_MAX;
}

int am_varlist_set_height_anchored(AmVarList *vl, uint32_t idx, int32_t new_h_q4, uint32_t anchor, int64_t old_y,
                                   int64_t vh, int64_t *out_delta, int64_t *out_y) {
    int64_t delta;
    if (!varlist_ok(vl, vh, (uint64_t)old_y) || anchor > vl->count || (out_delta != NULL && out_delta == out_y) ||
        am_varlist_set_height(vl, idx, new_h_q4, &delta) != AM_OK) return AM_ERR_INVALID;
    /* The anchor's prefix sum moves by delta if it covers item idx. Outputs may alias the tree, so read first. */
    int64_t next = am_layout_s_anchor(old_y, idx < anchor ? delta : 0, am_varlist_prefix(vl, UINT32_MAX), vh);
    if (out_delta != NULL) *out_delta = delta;
    if (out_y != NULL) *out_y = next;
    return AM_OK;
}

int am_varlist_window_checked(const AmVarList *vl, int64_t y, int64_t vh, uint32_t overscan, AmVarListWindow *out) {
    if (out == NULL) return AM_ERR_INVALID;
    int rc = vh > 0 && varlist_ok(vl, vh, y < 0 ? 0U - (uint64_t)y : (uint64_t)y)
        ? am_varlist_window(vl, y, vh, overscan, out) : AM_ERR_INVALID;
    if (rc != AM_OK) *out = (AmVarListWindow){0};
    return rc;
}
