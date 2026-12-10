/*
 * ext/touch/core/am_layout_v2.c -- Freestanding C11 Production Layout Engine v2
 *
 * Implements:
 *   1. O(log N) Fenwick Variable-Height LazyList + Scroll-Anchor Preservation
 *   2. Multi-Line Flexbox Wrapping (NOWRAP / WRAP / WRAP_REVERSE + align-content + justify-content)
 *   3. RTL / Bidi Logical Insets & Horizontal Mirroring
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

/* ========================================================================= */
/* 2. Multi-Line Flexbox Wrapping                                            */
/* ========================================================================= */

/* TOUCH 4.1 envelope: flex lengths, gaps and container sizes are q4 lengths in
 * [0, AM_Q4_COORD_MAX] and weights lie in [0, AM_FLEX_WEIGHT_MAX], exactly what
 * the validated view props of am_layout.c guarantee. Host values outside it are
 * clamped rather than trusted, so am_flex_resolve never sees a negative base or a
 * wrapped int32 weight, every sum below stays under 2^39 (no signed overflow),
 * and lib/touch/layout_v2.aln clamps identically (R15 H-2). */
static int64_t lv2_len(int64_t v) {
    return am_clamp_i64(v, 0, AM_Q4_COORD_MAX);
}

static int32_t lv2_weight(uint32_t w) {
    return w > (uint32_t)AM_FLEX_WEIGHT_MAX ? (int32_t)AM_FLEX_WEIGHT_MAX : (int32_t)w;
}

/* The one-test envelope checks below rely on AM_Q4_COORD_MAX being a low-bit mask: a length lies in
 * [0, AM_Q4_COORD_MAX] exactly when it has no bit at or above 29, and a weight shifted up 17 bits
 * reaches bit 29 exactly when it is AM_FLEX_WEIGHT_MAX or more. */
_Static_assert(AM_Q4_COORD_MAX == (1 << 29) - 1, "lv2 envelope test needs AM_Q4_COORD_MAX == 2^29 - 1");
_Static_assert(AM_FLEX_WEIGHT_MAX == 1 << (29 - 17), "lv2 envelope test needs AM_FLEX_WEIGHT_MAX == 2^12");

#if defined(__GNUC__)
#define LV2_COLD __attribute__((noinline, cold))
#else
#define LV2_COLD
#endif

/* Cold path of lv2_item: copies *it into *fx with every field clamped to the envelope and returns the
 * clamped cross size. Kept out of line so the per-item loops stay small. */
static LV2_COLD int64_t lv2_item_clamp(const AmFlexWrapItem *it, AmFlexItem *fx) {
    fx->base = lv2_len(it->main_base);
    fx->min = lv2_len(it->main_min);
    fx->max = lv2_len(it->main_max);
    fx->grow = lv2_weight(it->grow);
    fx->shrink = lv2_weight(it->shrink);
    return lv2_len(it->cross_size);
}

/* Copies *it into the am_flex_resolve item *fx clamped to the envelope, stores its hypothetical main
 * size in *hyp and returns its clamped cross size. A single test admits the common item (lengths below
 * 2^29, weights below 4096) straight from registers; any other item, an exact 4096 weight included,
 * takes lv2_item_clamp, whose clamps are idempotent in the envelope. */
static inline int64_t lv2_item(const AmFlexWrapItem *it, AmFlexItem *fx, int64_t *hyp) {
    int64_t b = it->main_base, mn = it->main_min, mx = it->main_max, cs = it->cross_size;
    uint32_t g = it->grow, sh = it->shrink;
    if (((uint64_t)b | (uint64_t)mn | (uint64_t)mx | (uint64_t)cs | ((uint64_t)(g | sh) << 17)) >
        (uint64_t)AM_Q4_COORD_MAX) {
        cs = lv2_item_clamp(it, fx);
        b = fx->base;
        mn = fx->min;
        mx = fx->max;
    } else {
        fx->base = b;
        fx->min = mn;
        fx->max = mx;
        fx->grow = (int32_t)g;
        fx->shrink = (int32_t)sh;
    }
    *hyp = am_clamp_i64(b, mn, mx < mn ? mn : mx);
    return cs;
}

/* Closed form of am_flex_positions (TOUCH 4.1 justify-content) for a line of n items and leftover
 * left: item k starts at lead plus the earlier sizes, gaps and slot + (k' < thr) shares, which hands
 * the integer remainder of space-between/around/evenly out one unit per gap, so a space-between line
 * ends flush. Space-around folds its two half slots into thr (Lean flex_justify_closed_form); the C11
 * test checks every mode against am_flex_positions itself. */
static void lv2_justify(uint8_t mode, int64_t left, uint32_t n,
                        int64_t *lead, int64_t *slot, int64_t *thr) {
    *lead = 0;
    *slot = 0;
    *thr = 0;
    if (left < 0) left = 0;
    switch (mode) {
        case AM_JUSTIFY_CENTER:
            *lead = left / 2;
            break;
        case AM_JUSTIFY_END:
            *lead = left;
            break;
        case AM_JUSTIFY_BETWEEN:
            if (n >= 2U && left > 0) {
                *slot = left / (int64_t)(n - 1U);
                *thr = left % (int64_t)(n - 1U);
            }
            break;
        case AM_JUSTIFY_AROUND:
            if (left > 0) {
                int64_t s = left / (int64_t)n, r = left % (int64_t)n;
                *slot = s;
                *lead = (s + (r > 0 ? 1 : 0)) / 2;
                *thr = (s % 2 == 0) ? r : r - 1;
            }
            break;
        case AM_JUSTIFY_EVENLY:
            if (left > 0) {
                int64_t s = left / (int64_t)(n + 1U), r = left % (int64_t)(n + 1U);
                *slot = s;
                *lead = s + (r > 0 ? 1 : 0);
                *thr = r - 1;
            }
            break;
        default:
            break;
    }
}

int am_flex_wrap_layout(const AmFlexWrapCfg *cfg,
                        const AmFlexWrapItem *items, uint32_t n,
                        AmFlexWrapRect *out_rects,
                        AmFlexWrapResult *out_res,
                        int64_t *work) {
    if (cfg == NULL || out_res == NULL) return AM_ERR_INVALID;
    if (n > AM_FLEX_WRAP_MAX_ITEMS) return AM_ERR_OOM;
    if (n > 0U && (items == NULL || out_rects == NULL)) return AM_ERR_INVALID;

    out_res->content_w = 0;
    out_res->content_h = 0;
    out_res->line_count = 0U;
    if (n == 0U) return AM_OK;

    int64_t main_gap = cfg->main_gap;
    int64_t cross_gap = cfg->cross_gap;
    int64_t c_main = cfg->is_column ? cfg->container_h : cfg->container_w;
    int64_t c_cross = cfg->is_column ? cfg->container_w : cfg->container_h;
    if ((((uint64_t)main_gap | (uint64_t)cross_gap | (uint64_t)c_main | (uint64_t)c_cross) >> 29) != 0U) {
        main_gap = lv2_len(main_gap);
        cross_gap = lv2_len(cross_gap);
        c_main = lv2_len(c_main);
        c_cross = lv2_len(c_cross);
    }

    /* Clamped items (lv2_item); each line hands its contiguous slice straight to am_flex_resolve. */
    AmFlexItem fx[AM_FLEX_WRAP_MAX_ITEMS];
    int64_t    fx_cross[AM_FLEX_WRAP_MAX_ITEMS];
    uint32_t line_start[AM_FLEX_WRAP_MAX_ITEMS];
    uint32_t line_len[AM_FLEX_WRAP_MAX_ITEMS];
    int64_t  line_cross[AM_FLEX_WRAP_MAX_ITEMS];
    uint32_t n_lines = 0U;

    /* Step 1: Partition items into flex lines */
    if (cfg->wrap_mode == AM_WRAP_NOWRAP) {
        line_start[0] = 0U;
        line_len[0] = n;
        int64_t mx_c = 0;
        for (uint32_t i = 0; i < n; ++i) {
            int64_t hyp;
            int64_t cs = lv2_item(&items[i], &fx[i], &hyp);
            fx_cross[i] = cs;
            if (cs > mx_c) mx_c = cs;
        }
        line_cross[0] = mx_c;
        n_lines = 1U;
    } else {
        uint32_t cur_start = 0U;
        int64_t  cur_main = 0;
        int64_t  cur_cross = 0;
        for (uint32_t i = 0; i < n; ++i) {
            int64_t hyp;
            int64_t cs = lv2_item(&items[i], &fx[i], &hyp);
            fx_cross[i] = cs;
            if (i > cur_start && cur_main + main_gap + hyp > c_main) {
                line_start[n_lines] = cur_start;
                line_len[n_lines] = i - cur_start;
                line_cross[n_lines] = cur_cross;
                n_lines += 1U;
                cur_start = i;
                cur_main = hyp;
                cur_cross = cs;
            } else {
                cur_main += (i > cur_start) ? main_gap + hyp : hyp;
                if (cs > cur_cross) cur_cross = cs;
            }
        }
        line_start[n_lines] = cur_start;
        line_len[n_lines] = n - cur_start;
        line_cross[n_lines] = cur_cross;
        n_lines += 1U;
    }

    /* Step 2: Cross-axis line positioning & align-content */
    int64_t total_cross_gaps = (n_lines > 1U) ? (int64_t)(n_lines - 1U) * cross_gap : 0;
    int64_t sum_line_cross = 0;
    for (uint32_t l = 0; l < n_lines; ++l) sum_line_cross += line_cross[l];
    int64_t cross_free = c_cross - sum_line_cross - total_cross_gaps;

    int64_t cross_lead = 0;
    int64_t eff_cross_gap = cross_gap;
    if (cross_free > 0 && n_lines > 0U) {
        switch (cfg->align_content) {
            case AM_ALIGN_CONTENT_END:
                cross_lead = cross_free;
                break;
            case AM_ALIGN_CONTENT_CENTER:
                cross_lead = cross_free / 2;
                break;
            case AM_ALIGN_CONTENT_STRETCH: {
                int64_t extra = cross_free / (int64_t)n_lines;
                int64_t rem = cross_free % (int64_t)n_lines;
                for (uint32_t l = 0; l < n_lines; ++l) {
                    line_cross[l] += extra + ((int64_t)l < rem ? 1 : 0);
                }
                sum_line_cross += cross_free;
                break;
            }
            case AM_ALIGN_CONTENT_SPACE_BETWEEN:
                if (n_lines > 1U) {
                    eff_cross_gap = cross_gap + (cross_free / (int64_t)(n_lines - 1U));
                }
                break;
            case AM_ALIGN_CONTENT_SPACE_AROUND: {
                int64_t slot = cross_free / (int64_t)n_lines;
                cross_lead = slot / 2;
                eff_cross_gap = cross_gap + slot;
                break;
            }
            case AM_ALIGN_CONTENT_START:
            default:
                break;
        }
    }

    int64_t line_cross_pos[AM_FLEX_WRAP_MAX_ITEMS];
    int64_t cursor_cross = cross_lead;
    for (uint32_t ord = 0; ord < n_lines; ++ord) {
        uint32_t l = (cfg->wrap_mode == AM_WRAP_WRAP_REVERSE) ? (n_lines - 1U - ord) : ord;
        line_cross_pos[l] = cursor_cross;
        cursor_cross += line_cross[l] + ((ord + 1U < n_lines) ? eff_cross_gap : 0);
    }

    /* Step 3: Per-line am_flex_resolve + exact justify-content */
    int64_t    fx_sizes[AM_FLEX_WRAP_MAX_ITEMS];
    uint8_t    fx_flags[AM_FLEX_WRAP_MAX_ITEMS];
    uint32_t   fx_unfrozen[AM_FLEX_WRAP_MAX_ITEMS];
    int64_t    max_used_main = 0;

    for (uint32_t l = 0; l < n_lines; ++l) {
        uint32_t st = line_start[l];
        uint32_t ln = line_len[l];
        int64_t line_gaps = (ln > 1U) ? (int64_t)(ln - 1U) * main_gap : 0;
        int rc = am_flex_resolve(&fx[st], ln, c_main, line_gaps, fx_sizes, fx_flags, fx_unfrozen, work);
        if (rc != AM_OK) return rc;

        int64_t sum_main = 0;
        for (uint32_t k = 0; k < ln; ++k) sum_main += fx_sizes[k];
        int64_t used_main = sum_main + line_gaps;
        if (used_main > max_used_main) max_used_main = used_main;

        int64_t m_pos = 0, slot = 0, thr = 0;
        lv2_justify(cfg->justify_content, c_main - used_main, ln, &m_pos, &slot, &thr);
        /* Item k advances by its size plus step_lo, plus 1 while k < thr (a branch-free compare). */
        int64_t step_lo = main_gap + slot;

        int64_t c_pos = line_cross_pos[l];
        int64_t c_sz = line_cross[l];
        AmFlexWrapRect *r = &out_rects[st];
        const int64_t *cr = &fx_cross[st];
        /* Separate column and row loops keep the orientation test out of the item loop. Items with
         * no cross size of their own take the line's cross size. */
        if (cfg->is_column) {
            for (uint32_t k = 0; k < ln; ++k) {
                r[k].x = c_pos;
                r[k].y = m_pos;
                r[k].w = cr[k] > 0 ? cr[k] : c_sz;
                r[k].h = fx_sizes[k];
                r[k].line_idx = l;
                m_pos += fx_sizes[k] + step_lo + ((int64_t)k < thr);
            }
        } else {
            for (uint32_t k = 0; k < ln; ++k) {
                r[k].x = m_pos;
                r[k].y = c_pos;
                r[k].w = fx_sizes[k];
                r[k].h = cr[k] > 0 ? cr[k] : c_sz;
                r[k].line_idx = l;
                m_pos += fx_sizes[k] + step_lo + ((int64_t)k < thr);
            }
        }
    }

    int64_t total_cross = sum_line_cross + total_cross_gaps;
    out_res->content_w = cfg->is_column ? total_cross : max_used_main;
    out_res->content_h = cfg->is_column ? max_used_main : total_cross;
    out_res->line_count = n_lines;
    return AM_OK;
}

/* ========================================================================= */
/* 3. RTL / Bidi Logical Insets & Horizontal Layout Mirroring                */
/* ========================================================================= */

void am_insets_logical_to_physical(uint8_t dir,
                                   int64_t start_q4, int64_t end_q4,
                                   int64_t top_q4, int64_t bottom_q4,
                                   AmPhysicalInsets *out) {
    if (out == NULL) return;
    if (dir == AM_DIR_RTL) {
        out->left = end_q4;
        out->right = start_q4;
    } else {
        out->left = start_q4;
        out->right = end_q4;
    }
    out->top = top_q4;
    out->bottom = bottom_q4;
}

int64_t am_layout_mirror_rtl_x(int64_t container_w, int64_t x, int64_t w) {
    /* Two's-complement wrapping in uint64_t: exact whenever container_w - x - w is representable
     * (every Alien i64 input), and free of signed-overflow UB otherwise at no cost on the per-rect path. */
    return (int64_t)((uint64_t)container_w - (uint64_t)x - (uint64_t)w);
}

void am_layout_mirror_rtl(int64_t container_w, AmLayoutRect *rects, uint32_t n) {
    if (rects == NULL) return;
    for (uint32_t i = 0; i < n; ++i) {
        rects[i].x = am_layout_mirror_rtl_x(container_w, rects[i].x, rects[i].w);
    }
}
