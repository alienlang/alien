/* Narrow C ABI for the native and Wasm hosts. Link am_layout_leaf_s.als; it documents the contracts. The assertions
 * keep the varlist records and constants honest for every native caller, while check_layout_pins.aln compares everything else shared. */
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

#if defined(__STDC_VERSION__) && !defined(__cplusplus)
#define AM_VL_PIN(T, f, off, type) (offsetof(T, f) == (off) && _Generic(((T *)0)->f, type: 1, default: 0))
_Static_assert(sizeof(AmVarList) == 2U * sizeof(void *) + 8U && _Alignof(AmVarList) == _Alignof(void *) &&
               AM_VL_PIN(AmVarList, heights, 0, int32_t *) && AM_VL_PIN(AmVarList, bit, sizeof(void *), int64_t *) &&
               AM_VL_PIN(AmVarList, cap, 2U * sizeof(void *), uint32_t) &&
               AM_VL_PIN(AmVarList, count, 2U * sizeof(void *) + 4U, uint32_t), "AmVarList ABI");
_Static_assert(sizeof(AmVarListWindow) == 40 && _Alignof(AmVarListWindow) == _Alignof(int64_t) &&
               __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && AM_VL_PIN(AmVarListWindow, first_idx, 0, uint32_t) &&
               AM_VL_PIN(AmVarListWindow, end_idx, 4, uint32_t) && AM_VL_PIN(AmVarListWindow, window_origin_y_q4, 8, int64_t) &&
               AM_VL_PIN(AmVarListWindow, content_h_q4, 16, int64_t) && AM_VL_PIN(AmVarListWindow, max_scroll_q4, 24, int64_t) &&
               AM_VL_PIN(AmVarListWindow, clamped_scroll_q4, 32, int64_t), "AmVarListWindow ABI");
_Static_assert(AM_OK == 0 && AM_ERR_INVALID == -1 && AM_ERR_OOM == -7, "varlist leaf constants");
#undef AM_VL_PIN
#endif
#define AM_VARLIST_MAX_ITEMS       65536U
#define AM_VARLIST_COORD_MAX       (INT64_C(1) << 46)
#define AM_PRIM_MAX_EXTENT_Q4      INT64_C(1000000000)

#ifndef AM_LAYOUT_V2_RECORDS_ONLY
int am_varlist_init(AmVarList *vl, int32_t *heights_buf, int64_t *bit_buf, uint32_t cap, uint32_t count,
                    const int32_t *init_heights, int32_t default_h_q4);
int am_varlist_set_height_anchored(AmVarList *vl, uint32_t idx, int32_t new_h_q4, uint32_t anchor_idx,
                                   int64_t old_scroll_q4, int64_t viewport_h_q4, int64_t *out_delta,
                                   int64_t *out_new_scroll);
int am_varlist_window_checked(const AmVarList *vl, int64_t scroll_y_q4, int64_t viewport_h_q4,
                              uint32_t overscan, AmVarListWindow *out);
#endif

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_AM_LAYOUT_V2_H */
