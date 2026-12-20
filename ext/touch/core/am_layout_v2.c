/*
 * ext/touch/core/am_layout_v2.c -- Freestanding C11 Production Layout Engine v2
 *
 * Implements O(log N) Fenwick Variable-Height LazyList + Scroll-Anchor Preservation
 * for C host bridges (iOS, Android JNI, Wasm32). Multi-line flex-wrap and RTL/Bidi
 * mirroring live in Pure Alien lib/touch/layout_v2.aln.
 *
 * 0 malloc, 0 libc, 0 static mutable globals.
 */
#include "am_layout_v2.h"

/* ========================================================================= */
/* 1. Fenwick Variable-Height LazyList + Scroll-Anchor                       */
/* ========================================================================= */

int32_t am_varlist_clamp_height(int32_t h_q4) {
    if (h_q4 < AM_LAZY_ITEM_H_MIN) return AM_LAZY_ITEM_H_MIN;
    if (h_q4 > AM_LAZY_ITEM_H_MAX) return AM_LAZY_ITEM_H_MAX;
    return h_q4;
}

int am_varlist_init(AmVarList *vl, int32_t *heights_buf, int64_t *bit_buf,
                    uint32_t cap, uint32_t count,
                    const int32_t *init_heights, int32_t default_h_q4) {
    if (vl == NULL) return AM_ERR_INVALID;
    if (count > cap || cap > AM_MAX_LAZY_TOTAL) return AM_ERR_OOM;
    if (count > 0U && (heights_buf == NULL || bit_buf == NULL)) return AM_ERR_INVALID;
    vl->heights = heights_buf;
    vl->bit = bit_buf;
    vl->cap = cap;
    vl->count = count;
    if (bit_buf != NULL) bit_buf[0] = 0;
    int32_t def_h = am_varlist_clamp_height(default_h_q4);
    for (uint32_t i = 0; i < count; ++i) {
        int32_t h = (init_heights != NULL) ? am_varlist_clamp_height(init_heights[i]) : def_h;
        heights_buf[i] = h;
        bit_buf[i + 1U] = (int64_t)h;
    }
    /* O(N) Fenwick tree construction */
    for (uint32_t i = 1U; i <= count; ++i) {
        uint32_t parent = i + (i & (0U - i));
        if (parent <= count) {
            bit_buf[parent] += bit_buf[i];
        }
    }
    return AM_OK;
}

int am_varlist_set_height(AmVarList *vl, uint32_t idx, int32_t new_h_q4, int64_t *out_delta) {
    if (vl == NULL) return AM_ERR_INVALID;
    if (idx >= vl->count) return AM_ERR_OOM;
    int32_t clamped = am_varlist_clamp_height(new_h_q4);
    int64_t delta = (int64_t)clamped - (int64_t)vl->heights[idx];
    vl->heights[idx] = clamped;
    if (delta != 0) {
        for (uint32_t i = idx + 1U; i <= vl->count; i += (i & (0U - i))) {
            vl->bit[i] += delta;
        }
    }
    if (out_delta != NULL) *out_delta = delta;
    return AM_OK;
}

int64_t am_varlist_prefix(const AmVarList *vl, uint32_t k) {
    if (vl == NULL || vl->count == 0U || k == 0U) return 0;
    uint32_t i = (k > vl->count) ? vl->count : k;
    int64_t sum = 0;
    while (i > 0U) {
        sum += vl->bit[i];
        i -= (i & (0U - i));
    }
    return sum;
}

int64_t am_varlist_total_height(const AmVarList *vl) {
    if (vl == NULL) return 0;
    return am_varlist_prefix(vl, vl->count);
}

uint32_t am_varlist_find_offset(const AmVarList *vl, int64_t y_q4) {
    if (vl == NULL || vl->count == 0U || y_q4 <= 0) return 0U;
    uint32_t n = vl->count;
    /* Highest power of two <= n */
    uint32_t step = 1U;
    while ((step << 1U) <= n && (step << 1U) != 0U) {
        step <<= 1U;
    }
    uint32_t pos = 0U;
    int64_t acc = 0;
    while (step > 0U) {
        uint32_t next = pos + step;
        if (next <= n && acc + vl->bit[next] <= y_q4) {
            acc += vl->bit[next];
            pos = next;
        }
        step >>= 1U;
    }
    return pos;
}

int am_varlist_window(const AmVarList *vl, int64_t scroll_y_q4, int64_t viewport_h_q4,
                      uint32_t overscan, AmVarListWindow *out) {
    if (vl == NULL || out == NULL) return AM_ERR_INVALID;
    uint32_t ov = overscan > AM_LAZY_OVERSCAN_MAX ? AM_LAZY_OVERSCAN_MAX : overscan;
    int64_t vp = viewport_h_q4 < 0 ? 0 : viewport_h_q4;
    int64_t total = am_varlist_total_height(vl);
    int64_t max_scroll = total > vp ? (total - vp) : 0;
    int64_t clamped_scroll = am_clamp_i64(scroll_y_q4, 0, max_scroll);

    out->content_h_q4 = total;
    out->max_scroll_q4 = max_scroll;
    out->clamped_scroll_q4 = clamped_scroll;
    if (vl->count == 0U || vp == 0) {
        out->first_idx = 0U;
        out->end_idx = 0U;
        out->window_origin_y_q4 = 0;
        return AM_OK;
    }

    uint32_t vis_first = am_varlist_find_offset(vl, clamped_scroll);
    if (vis_first >= vl->count) vis_first = vl->count - 1U;
    int64_t bottom_y = clamped_scroll + vp;
    uint32_t vis_last = am_varlist_find_offset(vl, bottom_y);
    uint32_t vis_end = (vis_last < vl->count && am_varlist_prefix(vl, vis_last) < bottom_y)
                           ? (vis_last + 1U)
                           : vis_last;
    if (vis_end <= vis_first) vis_end = vis_first + 1U;
    if (vis_end > vl->count) vis_end = vl->count;

    /* Visible rows always come first: like am_lazy_compute_window (TOUCH 4.2) the
     * overscan only spends the row budget the visible rows leave, split top
     * first, so a clamp can never drop a visible row. A viewport whose visible
     * rows alone exceed AM_MAX_LAZY_ROWS fails closed. */
    uint32_t vis_count = vis_end - vis_first;
    if (vis_count > AM_MAX_LAZY_ROWS) {
        out->first_idx = 0U;
        out->end_idx = 0U;
        out->window_origin_y_q4 = 0;
        return AM_ERR_VIEWPORT_ROWS;
    }
    uint32_t rem = AM_MAX_LAZY_ROWS - vis_count;
    /* The top overscan rarely needs the budget (only past 2 * (128 - ov) visible rows): the common
     * origin depends on vis_first alone, so its prefix walk can overlap the bottom-edge search. */
    uint32_t ov_top = vis_first < ov ? vis_first : ov;
    int64_t origin = am_varlist_prefix(vl, vis_first - ov_top);
    if (rem / 2U < ov_top) {
        ov_top = rem / 2U;
        origin = am_varlist_prefix(vl, vis_first - ov_top);
    }
    uint32_t ov_bot = ov;
    if (vl->count - vis_end < ov_bot) ov_bot = vl->count - vis_end;
    if (rem - ov_top < ov_bot) ov_bot = rem - ov_top;
    out->first_idx = vis_first - ov_top;
    out->end_idx = vis_end + ov_bot;
    out->window_origin_y_q4 = origin;
    return AM_OK;
}

int64_t am_varlist_anchor_scroll(int64_t old_scroll_q4, int64_t anchor_old_y_q4,
                                 int64_t anchor_new_y_q4, int64_t total_h_q4,
                                 int64_t viewport_h_q4) {
    int64_t vp = viewport_h_q4 < 0 ? 0 : viewport_h_q4;
    int64_t max_scroll = total_h_q4 > vp ? (total_h_q4 - vp) : 0;
    /* Two's-complement wrapping in uint64_t: exact (and equal to the Alien mirror) on every input
     * of magnitude <= 2^61, which covers every Alien i64 and every legal lazy coordinate (<= 2^40),
     * and free of signed-overflow UB otherwise; the clamp keeps any result in [0, max_scroll]. */
    int64_t shifted = (int64_t)((uint64_t)old_scroll_q4 +
                                ((uint64_t)anchor_new_y_q4 - (uint64_t)anchor_old_y_q4));
    return am_clamp_i64(shifted, 0, max_scroll);
}

int am_varlist_set_height_anchored(AmVarList *vl, uint32_t idx, int32_t new_h_q4,
                                   uint32_t anchor_idx, int64_t old_scroll_q4,
                                   int64_t viewport_h_q4,
                                   int64_t *out_delta, int64_t *out_new_scroll) {
    if (vl == NULL || vl->heights == NULL || vl->bit == NULL ||
        vl->cap == 0U || vl->count == 0U || vl->count > vl->cap) {
        return AM_ERR_INVALID;
    }
    if (idx >= vl->count || anchor_idx > vl->count) {
        return AM_ERR_INVALID;
    }
    if (viewport_h_q4 < 0 || viewport_h_q4 > AM_VARLIST_COORD_MAX ||
        old_scroll_q4 < 0 || old_scroll_q4 > AM_VARLIST_COORD_MAX) {
        return AM_ERR_INVALID;
    }
    if (out_delta != NULL && out_new_scroll != NULL && out_delta == out_new_scroll) {
        return AM_ERR_INVALID;
    }
    int64_t anchor_old_y = am_varlist_prefix(vl, anchor_idx);
    int64_t delta = 0;
    int rc = am_varlist_set_height(vl, idx, new_h_q4, &delta);
    if (rc != AM_OK) return rc;
    int64_t anchor_new_y = am_varlist_prefix(vl, anchor_idx);
    int64_t total_h = am_varlist_total_height(vl);
    int64_t new_scroll = am_varlist_anchor_scroll(old_scroll_q4, anchor_old_y, anchor_new_y,
                                                  total_h, viewport_h_q4);
    if (out_delta != NULL) *out_delta = delta;
    if (out_new_scroll != NULL) *out_new_scroll = new_scroll;
    return AM_OK;
}

int am_varlist_window_checked(const AmVarList *vl, int64_t scroll_y_q4, int64_t viewport_h_q4,
                              uint32_t overscan, AmVarListWindow *out) {
    if (out == NULL) return AM_ERR_INVALID;
    *out = (AmVarListWindow){0};
    if (vl == NULL || vl->heights == NULL || vl->bit == NULL ||
        vl->cap == 0U || vl->count > vl->cap ||
        viewport_h_q4 <= 0 || viewport_h_q4 > AM_VARLIST_COORD_MAX ||
        scroll_y_q4 < -AM_VARLIST_COORD_MAX || scroll_y_q4 > AM_VARLIST_COORD_MAX) {
        return AM_ERR_INVALID;
    }
    int rc = am_varlist_window(vl, scroll_y_q4, viewport_h_q4, overscan, out);
    if (rc != AM_OK) {
        *out = (AmVarListWindow){0};
    }
    return rc;
}
