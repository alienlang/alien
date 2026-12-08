/*
 * ext/touch/core/am_layout_v2.h -- Production Layout Engine v2:
 *   1. O(log N) Fenwick Variable-Height LazyList + Scroll-Anchor Stability
 *   2. Multi-Line Flexbox Wrapping (NOWRAP / WRAP / WRAP_REVERSE + align-content + justify-content)
 *   3. RTL / Bidi Logical Insets & Horizontal Layout Mirroring
 *
 * Strictly freestanding C11: 0 malloc, 0 libc, 0 static mutable globals, 0 AM_SLAB_WIDGET bytes.
 * Callers own the Fenwick buffers; am_flex_wrap_layout keeps its AM_FLEX_WRAP_MAX_ITEMS-item
 * scratch (about 20 KiB) on the C stack.
 */
#ifndef ALIEN_TOUCH_AM_LAYOUT_V2_H
#define ALIEN_TOUCH_AM_LAYOUT_V2_H

#include "am_runtime.h"

#ifdef __cplusplus
extern "C" {
#endif

/* ========================================================================= */
/* 1. O(log N) Fenwick Variable-Height LazyList + Scroll-Anchor              */
/* ========================================================================= */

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

int32_t am_varlist_clamp_height(int32_t h_q4);

/* Initializes AmVarList in O(N) over caller-owned heights[cap] and bit[cap + 1].
 * If init_heights is NULL, every item starts at default_h_q4 (clamped). */
int am_varlist_init(AmVarList *vl, int32_t *heights_buf, int64_t *bit_buf,
                    uint32_t cap, uint32_t count,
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

/* Scroll-anchor preservation: keeps anchor item at identical screen offset
 * (anchor_new_y - new_scroll == anchor_old_y - old_scroll) clamped to [0, max_scroll]. Exact for
 * inputs of magnitude <= 2^61; any int64 input is well defined and lands in [0, max_scroll]. */
int64_t am_varlist_anchor_scroll(int64_t old_scroll_q4, int64_t anchor_old_y_q4,
                                 int64_t anchor_new_y_q4, int64_t total_h_q4,
                                 int64_t viewport_h_q4);

/* Validate-before-mutate anchored height update (docs/TOUCH-VARLIST-PRIM-DESIGN.md §2.1).
 * anchor_idx == vl->count is explicitly permitted as the bottom-of-list / append anchor.
 * Either out_delta or out_new_scroll may be NULL; if both are non-NULL they must not alias.
 * On error, neither vl nor any non-NULL output pointer is modified. */
int am_varlist_set_height_anchored(AmVarList *vl, uint32_t idx, int32_t new_h_q4,
                                   uint32_t anchor_idx, int64_t old_scroll_q4,
                                   int64_t viewport_h_q4,
                                   int64_t *out_delta, int64_t *out_new_scroll);

/* Envelope-checked window query: validates viewport_h_q4 in (0, AM_VARLIST_COORD_MAX] and
 * scroll_y_q4 in [-AM_VARLIST_COORD_MAX, AM_VARLIST_COORD_MAX]; zeroes *out on any error. */
int am_varlist_window_checked(const AmVarList *vl, int64_t scroll_y_q4, int64_t viewport_h_q4,
                              uint32_t overscan, AmVarListWindow *out);

/* ========================================================================= */
/* 2. Multi-Line Flexbox Wrapping                                            */
/* ========================================================================= */

typedef enum {
    AM_WRAP_NOWRAP       = 0,
    AM_WRAP_WRAP         = 1,
    AM_WRAP_WRAP_REVERSE = 2
} AmFlexWrapMode;

typedef enum {
    AM_ALIGN_CONTENT_START         = 0,
    AM_ALIGN_CONTENT_CENTER        = 1,
    AM_ALIGN_CONTENT_END           = 2,
    AM_ALIGN_CONTENT_STRETCH       = 3,
    AM_ALIGN_CONTENT_SPACE_BETWEEN = 4,
    AM_ALIGN_CONTENT_SPACE_AROUND  = 5
} AmAlignContent;

#define AM_FLEX_WRAP_MAX_ITEMS 256U

typedef struct {
    int64_t  main_base;
    int64_t  main_min;
    int64_t  main_max;
    int64_t  cross_size;
    uint32_t grow;
    uint32_t shrink;
} AmFlexWrapItem;

typedef struct {
    int64_t  x;
    int64_t  y;
    int64_t  w;
    int64_t  h;
    uint32_t line_idx;
} AmFlexWrapRect;

typedef struct {
    int64_t  container_w;
    int64_t  container_h;
    int64_t  main_gap;
    int64_t  cross_gap;
    uint8_t  is_column;       /* 0 = row, 1 = column */
    uint8_t  wrap_mode;       /* AmFlexWrapMode */
    uint8_t  justify_content; /* AmJustify from am_protocol.h */
    uint8_t  align_content;   /* AmAlignContent */
} AmFlexWrapCfg;

typedef struct {
    int64_t  content_w;
    int64_t  content_h;
    uint32_t line_count;
} AmFlexWrapResult;

/* Lays out n <= AM_FLEX_WRAP_MAX_ITEMS items (else AM_ERR_OOM) in flex lines. Lengths, gaps and container
 * sizes are clamped to the TOUCH 4.1 envelope [0, AM_Q4_COORD_MAX] and grow/shrink to
 * [0, AM_FLEX_WEIGHT_MAX]; lines break on the hypothetical main size, then each line is sized by
 * am_flex_resolve and its items placed exactly where am_flex_positions puts them (the integer
 * remainder of space-between/around/evenly goes one unit per gap). */
int am_flex_wrap_layout(const AmFlexWrapCfg *cfg,
                        const AmFlexWrapItem *items, uint32_t n,
                        AmFlexWrapRect *out_rects,
                        AmFlexWrapResult *out_res,
                        int64_t *work);

/* ========================================================================= */
/* 3. RTL / Bidi Logical Insets & Horizontal Layout Mirroring                */
/* ========================================================================= */

typedef enum {
    AM_DIR_LTR = 0,
    AM_DIR_RTL = 1
} AmLayoutDir;

typedef struct {
    int64_t left;
    int64_t right;
    int64_t top;
    int64_t bottom;
} AmPhysicalInsets;

typedef struct {
    int64_t x;
    int64_t y;
    int64_t w;
    int64_t h;
} AmLayoutRect;

void am_insets_logical_to_physical(uint8_t dir,
                                   int64_t start_q4, int64_t end_q4,
                                   int64_t top_q4, int64_t bottom_q4,
                                   AmPhysicalInsets *out);

/* container_w - x - w: exact whenever representable, two's-complement wrapping (never UB) otherwise. */
int64_t am_layout_mirror_rtl_x(int64_t container_w, int64_t x, int64_t w);

void am_layout_mirror_rtl(int64_t container_w, AmLayoutRect *rects, uint32_t n);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_AM_LAYOUT_V2_H */
