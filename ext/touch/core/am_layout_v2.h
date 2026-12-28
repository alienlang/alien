/* ext/touch/core/am_layout_v2.h -- C11 host API of the O(log N) Fenwick variable-height LazyList with scroll-anchor
 * stability. Flex-wrap and RTL mirroring live in Pure Alien lib/touch/layout_v2.aln. Freestanding: 0 malloc, 0 libc,
 * 0 static mutable globals, 0 AM_SLAB_WIDGET bytes. Callers own the Fenwick buffers. Typed Alien-S in
 * am_layout_leaf_s.aln defines every function, so link its object. */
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

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_AM_LAYOUT_V2_H */
