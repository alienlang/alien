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

    uint32_t first = (vis_first > ov) ? (vis_first - ov) : 0U;
    uint32_t end = (vl->count - vis_end > ov) ? (vis_end + ov) : vl->count;
    if (end - first > AM_MAX_LAZY_ROWS) {
        end = first + AM_MAX_LAZY_ROWS;
    }
    out->first_idx = first;
    out->end_idx = end;
    out->window_origin_y_q4 = am_varlist_prefix(vl, first);
    return AM_OK;
}

int64_t am_varlist_anchor_scroll(int64_t old_scroll_q4, int64_t anchor_old_y_q4,
                                 int64_t anchor_new_y_q4, int64_t total_h_q4,
                                 int64_t viewport_h_q4) {
    int64_t vp = viewport_h_q4 < 0 ? 0 : viewport_h_q4;
    int64_t max_scroll = total_h_q4 > vp ? (total_h_q4 - vp) : 0;
    int64_t shifted = old_scroll_q4 + (anchor_new_y_q4 - anchor_old_y_q4);
    return am_clamp_i64(shifted, 0, max_scroll);
}

/* ========================================================================= */
/* 2. Multi-Line Flexbox Wrapping                                            */
/* ========================================================================= */

static void compute_justify(uint8_t mode, int64_t free_space, uint32_t count,
                            int64_t base_gap, int64_t *out_lead, int64_t *out_step_gap) {
    int64_t lead = 0;
    int64_t gap = base_gap;
    if (free_space > 0 && count > 0U) {
        switch (mode) {
            case AM_JUSTIFY_CENTER:
                lead = free_space / 2;
                break;
            case AM_JUSTIFY_END:
                lead = free_space;
                break;
            case AM_JUSTIFY_BETWEEN:
                if (count > 1U) {
                    gap = base_gap + (free_space / (int64_t)(count - 1U));
                }
                break;
            case AM_JUSTIFY_AROUND: {
                int64_t slot = free_space / (int64_t)count;
                lead = slot / 2;
                gap = base_gap + slot;
                break;
            }
            case AM_JUSTIFY_EVENLY: {
                int64_t slot = free_space / (int64_t)(count + 1U);
                lead = slot;
                gap = base_gap + slot;
                break;
            }
            case AM_JUSTIFY_START:
            default:
                break;
        }
    }
    *out_lead = lead;
    *out_step_gap = gap;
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

    int64_t main_gap = cfg->main_gap < 0 ? 0 : cfg->main_gap;
    int64_t cross_gap = cfg->cross_gap < 0 ? 0 : cfg->cross_gap;
    int64_t c_main = cfg->is_column ? cfg->container_h : cfg->container_w;
    int64_t c_cross = cfg->is_column ? cfg->container_w : cfg->container_h;
    if (c_main < 0) c_main = 0;
    if (c_cross < 0) c_cross = 0;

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
            int64_t cs = items[i].cross_size < 0 ? 0 : items[i].cross_size;
            if (cs > mx_c) mx_c = cs;
        }
        line_cross[0] = mx_c;
        n_lines = 1U;
    } else {
        uint32_t cur_start = 0U;
        uint32_t cur_len = 0U;
        int64_t  cur_main = 0;
        int64_t  cur_cross = 0;
        for (uint32_t i = 0; i < n; ++i) {
            int64_t mx = items[i].main_max < items[i].main_min ? items[i].main_min : items[i].main_max;
            int64_t hyp = am_clamp_i64(items[i].main_base, items[i].main_min, mx);
            if (hyp < 0) hyp = 0;
            int64_t cs = items[i].cross_size < 0 ? 0 : items[i].cross_size;
            int64_t add = (cur_len > 0U) ? (main_gap + hyp) : hyp;
            if (cur_len > 0U && cur_main + add > c_main) {
                line_start[n_lines] = cur_start;
                line_len[n_lines] = cur_len;
                line_cross[n_lines] = cur_cross;
                n_lines += 1U;
                cur_start = i;
                cur_len = 1U;
                cur_main = hyp;
                cur_cross = cs;
            } else {
                cur_len += 1U;
                cur_main += add;
                if (cs > cur_cross) cur_cross = cs;
            }
        }
        if (cur_len > 0U) {
            line_start[n_lines] = cur_start;
            line_len[n_lines] = cur_len;
            line_cross[n_lines] = cur_cross;
            n_lines += 1U;
        }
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

    /* Step 3: Per-line am_flex_resolve + justify-content */
    AmFlexItem fx_items[AM_FLEX_WRAP_MAX_ITEMS];
    int64_t    fx_sizes[AM_FLEX_WRAP_MAX_ITEMS];
    uint8_t    fx_flags[AM_FLEX_WRAP_MAX_ITEMS];
    uint32_t   fx_unfrozen[AM_FLEX_WRAP_MAX_ITEMS];
    int64_t    max_used_main = 0;

    for (uint32_t l = 0; l < n_lines; ++l) {
        uint32_t st = line_start[l];
        uint32_t ln = line_len[l];
        for (uint32_t k = 0; k < ln; ++k) {
            fx_items[k].base = items[st + k].main_base;
            fx_items[k].min = items[st + k].main_min;
            fx_items[k].max = items[st + k].main_max;
            fx_items[k].grow = items[st + k].grow;
            fx_items[k].shrink = items[st + k].shrink;
        }
        int64_t line_gaps = (ln > 1U) ? (int64_t)(ln - 1U) * main_gap : 0;
        int rc = am_flex_resolve(fx_items, ln, c_main, line_gaps, fx_sizes, fx_flags, fx_unfrozen, work);
        if (rc != AM_OK) return rc;

        int64_t sum_main = 0;
        for (uint32_t k = 0; k < ln; ++k) sum_main += fx_sizes[k];
        int64_t used_main = sum_main + line_gaps;
        if (used_main > max_used_main) max_used_main = used_main;

        int64_t lead = 0, step_gap = main_gap;
        compute_justify(cfg->justify_content, c_main - used_main, ln, main_gap, &lead, &step_gap);

        int64_t m_pos = lead;
        int64_t c_pos = line_cross_pos[l];
        int64_t c_sz = line_cross[l];
        for (uint32_t k = 0; k < ln; ++k) {
            uint32_t idx = st + k;
            int64_t item_c = items[idx].cross_size > 0 ? items[idx].cross_size : c_sz;
            if (cfg->align_content == AM_ALIGN_CONTENT_STRETCH && items[idx].cross_size <= 0) {
                item_c = c_sz;
            }
            if (cfg->is_column) {
                out_rects[idx].x = c_pos;
                out_rects[idx].y = m_pos;
                out_rects[idx].w = item_c;
                out_rects[idx].h = fx_sizes[k];
            } else {
                out_rects[idx].x = m_pos;
                out_rects[idx].y = c_pos;
                out_rects[idx].w = fx_sizes[k];
                out_rects[idx].h = item_c;
            }
            out_rects[idx].line_idx = l;
            m_pos += fx_sizes[k] + ((k + 1U < ln) ? step_gap : 0);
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
    return container_w - x - w;
}

void am_layout_mirror_rtl(int64_t container_w, AmLayoutRect *rects, uint32_t n) {
    if (rects == NULL) return;
    for (uint32_t i = 0; i < n; ++i) {
        rects[i].x = am_layout_mirror_rtl_x(container_w, rects[i].x, rects[i].w);
    }
}
