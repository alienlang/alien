#include "am_primitives.h"

#define ITEM_LIMIT INT64_C(16777216)
#define SCROLL_LIMIT INT64_C(72057594037927936)
#define TEXT_LIMIT INT64_C(67108864)

static int64_t min2(int64_t a, int64_t b) { return a < b ? a : b; }
static int64_t max2(int64_t a, int64_t b) { return a > b ? a : b; }
static int64_t clamp(int64_t x, int64_t lo, int64_t hi) { return min2(hi, max2(lo, x)); }
static int64_t extent(int64_t x) { return clamp(x, 0, INT32_MAX); }

/* Both bounds describe the same overscanned content-space viewport. */
static AmPrimRange viewport(int64_t y, int64_t h, int64_t pad) {
    y = clamp(y, -SCROLL_LIMIT, SCROLL_LIMIT);
    pad = extent(pad);
    return (AmPrimRange){y - pad, y + extent(h) + pad};
}

AmPrimGrid am_prim_grid(int64_t count, int64_t columns, int64_t w, int64_t h,
                        int64_t x_gap, int64_t y_gap) {
    return (AmPrimGrid){clamp(count, 0, ITEM_LIMIT), clamp(columns, 1, ITEM_LIMIT),
                        max2(1, extent(w)), max2(1, extent(h)), extent(x_gap), extent(y_gap)};
}

int64_t am_prim_grid_height(AmPrimGrid g) {
    if (g.count <= 0 || g.columns <= 0 || g.h <= 0 || g.y_gap < 0 ||
        g.count > ITEM_LIMIT || g.columns > ITEM_LIMIT ||
        g.h > INT32_MAX || g.y_gap > INT32_MAX) {
        return 0;
    }
    return g.h + (g.count - 1) / g.columns * (g.h + g.y_gap);
}

bool am_prim_grid_item(AmPrimGrid g, int64_t i, AmPrimRect *out) {
    if (out == NULL || i < 0 || i >= g.count || g.columns <= 0 ||
        g.w <= 0 || g.h <= 0 || g.x_gap < 0 || g.y_gap < 0 ||
        g.count > ITEM_LIMIT || g.columns > ITEM_LIMIT ||
        g.w > INT32_MAX || g.h > INT32_MAX ||
        g.x_gap > INT32_MAX || g.y_gap > INT32_MAX) {
        return false;
    }
    int64_t row = i / g.columns, col = i % g.columns;
    *out = (AmPrimRect){row, col, col * (g.w + g.x_gap), row * (g.h + g.y_gap), g.w, g.h};
    return true;
}

AmPrimRange am_prim_grid_window(AmPrimGrid g, int64_t y, int64_t h, int64_t pad) {
    if (h <= 0 || g.count <= 0 || g.columns <= 0 || g.h <= 0 || g.y_gap < 0 ||
        g.count > ITEM_LIMIT || g.columns > ITEM_LIMIT ||
        g.h > INT32_MAX || g.y_gap > INT32_MAX) {
        return (AmPrimRange){0, 0};
    }
    AmPrimRange b = viewport(y, h, pad);
    int64_t step = g.h + g.y_gap;
    int64_t first = b.first < 0 ? 0 : (b.first + g.y_gap) / step;
    int64_t end = b.end <= 0 ? 0 : 1 + (b.end - 1) / step;
    int64_t rows = 1 + max2(0, g.count - 1) / g.columns;
    return (AmPrimRange){min2(g.count, g.columns * min2(rows, first)),
                         min2(g.count, g.columns * min2(rows, end))};
}

static bool column_before(AmPrimColumn a, AmPrimColumn b) {
    return a.top < b.top || (a.top == b.top && a.column < b.column);
}

/* A placement only increases the minimum key, so restoring the heap needs one sift. */
static void move_column(AmPrimColumn *heap, int64_t n, AmPrimColumn next) {
    int64_t i = 0;
    for (int64_t child = 1; child < n; child = i * 2 + 1) {
        if (child + 1 < n && column_before(heap[child + 1], heap[child])) ++child;
        if (!column_before(heap[child], next)) break;
        heap[i] = heap[child];
        i = child;
    }
    heap[i] = next;
}

void am_prim_masonry(AmPrimMasonry *out, const int64_t *heights, int64_t count,
                     int64_t columns, int64_t w, int64_t x_gap, int64_t y_gap,
                     AmPrimTile *tiles, int64_t *starts, int64_t *indices, AmPrimColumn *heap) {
    if (!out) return;
    count = clamp(count, 0, ITEM_LIMIT);
    columns = clamp(columns, 1, max2(1, count));
    if (!starts || !heap || (count > 0 && (!heights || !tiles || !indices))) {
        *out = (AmPrimMasonry){0, 0, 1, 0, 0, NULL, NULL, NULL};
        return;
    }
    const int64_t gap = extent(y_gap);
    int64_t peak = 0;
    starts[0] = 0;
    for (int64_t c = 0; c < columns; ++c) {
        heap[c] = (AmPrimColumn){0, c, 0};
        starts[c + 1] = 0;
    }
    for (int64_t i = 0; i < count; ++i) {
        AmPrimColumn col = heap[0];
        int64_t bottom = col.top + max2(1, extent(heights[i]));
        peak = max2(peak, bottom);
        tiles[i] = (AmPrimTile){col.column, col.row, col.top, bottom, peak};
        ++starts[col.column + 1];
        move_column(heap, columns, (AmPrimColumn){bottom + gap, col.column, col.row + 1});
    }
    for (int64_t c = 0; c < columns; ++c) starts[c + 1] += starts[c];
    for (int64_t i = 0; i < count; ++i) indices[starts[tiles[i].column] + tiles[i].row] = i;
    *out = (AmPrimMasonry){count, columns, max2(1, extent(w)), extent(x_gap), peak, tiles, starts, indices};
}

bool am_prim_masonry_item(const AmPrimMasonry *m, int64_t i, AmPrimRect *out) {
    if (!m || !out || i < 0 || i >= m->count || !m->tiles) return false;
    AmPrimTile t = m->tiles[i];
    *out = (AmPrimRect){t.row, t.column, t.column * (m->w + m->x_gap), t.top, m->w, t.bottom - t.top};
    return true;
}

typedef enum { TOP, BOTTOM, PEAK } TileField;

static int64_t masonry_bound(const AmPrimMasonry *m, int64_t lo, int64_t hi,
                             TileField field, int64_t key, bool column) {
    while (lo < hi) {
        int64_t mid = lo + (hi - lo) / 2;
        AmPrimTile tile = m->tiles[column ? m->indices[mid] : mid];
        int64_t v = field == TOP ? tile.top : (field == BOTTOM ? tile.bottom : tile.peak);
        if (v <= key) lo = mid + 1;
        else hi = mid;
    }
    return lo;
}

AmPrimRange am_prim_masonry_window(const AmPrimMasonry *m, int64_t y, int64_t h, int64_t pad) {
    if (!m || h <= 0 || m->count <= 0 || !m->tiles) return (AmPrimRange){0, 0};
    AmPrimRange b = viewport(y, h, pad);
    int64_t end = masonry_bound(m, 0, m->count, TOP, b.end - 1, false);
    return (AmPrimRange){masonry_bound(m, 0, end, PEAK, b.first, false), end};
}

AmPrimRange am_prim_masonry_column_window(const AmPrimMasonry *m, int64_t col,
                                           int64_t y, int64_t h, int64_t pad) {
    if (!m || h <= 0 || col < 0 || col >= m->columns || !m->starts) return (AmPrimRange){0, 0};
    int64_t base = m->starts[col], limit = m->starts[col + 1];
    if (limit <= base || !m->tiles || !m->indices) return (AmPrimRange){0, 0};
    AmPrimRange b = viewport(y, h, pad);
    int64_t end = masonry_bound(m, base, limit, TOP, b.end - 1, true);
    return (AmPrimRange){masonry_bound(m, base, end, BOTTOM, b.first, true) - base, end - base};
}

int64_t am_prim_masonry_column_index(const AmPrimMasonry *m, int64_t col, int64_t row) {
    if (!m || col < 0 || col >= m->columns || row < 0 || !m->starts) return -1;
    int64_t base = m->starts[col];
    if (row >= m->starts[col + 1] - base || !m->indices) return -1;
    return m->indices[base + row];
}

bool am_prim_sticky_header(const AmPrimSection *xs, size_t n, int64_t y, AmPrimPinned *out) {
    if (!out || (n > 0 && !xs)) return false;
    size_t lo = 0, hi = n;
    while (lo < hi) {
        size_t mid = lo + (hi - lo) / 2;
        if (xs[mid].top <= y) lo = mid + 1;
        else hi = mid;
    }
    if (lo == 0) return false;
    int64_t push = 0;
    if (lo < n) {
        /* The signed endpoints are ordered, so their nonnegative difference fits uint64_t. */
        uint64_t gap = (uint64_t)xs[lo].top - (uint64_t)y;
        int64_t h = extent(xs[lo - 1].height);
        if (gap < (uint64_t)h) push = (int64_t)gap - h;
    }
    *out = (AmPrimPinned){xs[lo - 1].id, push};
    return true;
}

int64_t am_prim_state_kind(AmPrimGesture s) { return s & 7; }
int64_t am_prim_state_offset(AmPrimGesture s) { return s / 8; }
static AmPrimGesture gesture(int64_t kind, int64_t off) { return off * 8 + kind; }

AmPrimGesture am_prim_pull_step(AmPrimGesture s, AmPrimEvent e, int64_t drag) {
    int64_t phase = am_prim_state_kind(s);
    if (e == AM_PRIM_DRAG && phase < 3) {
        int64_t d = extent(drag), p = (2048 * d) / (2048 + d);
        return gesture(p == 0 ? 0 : (p >= 1024 || (phase == 2 && p >= 896) ? 2 : 1), p);
    }
    if (e == AM_PRIM_RELEASE && phase == 2) return gesture(3, 1024);
    if (((e == AM_PRIM_RELEASE || e == AM_PRIM_CANCEL) && (phase == 1 || phase == 2)) ||
        (e == AM_PRIM_FINISH && phase == 3)) return gesture(4, 0);
    return e == AM_PRIM_SETTLED && phase == 4 ? 0 : s;
}

int64_t am_prim_sheet_anchor(int64_t detent, int64_t viewport_h, int64_t kb, int64_t peek, int64_t top) {
    int64_t h = extent(viewport_h), usable = h - min2(h, extent(kb));
    int64_t expanded = min2(usable, extent(top)), collapsed = max2(expanded, usable - extent(peek));
    switch (detent) {
    case 0: return collapsed;
    case 1: return clamp(usable / 2, expanded, collapsed);
    case 2: return expanded;
    default: return h;
    }
}

static int64_t distance(int64_t a, int64_t b) { return max2(a, b) - min2(a, b); }

AmPrimGesture am_prim_sheet_step(AmPrimGesture s, AmPrimEvent e, int64_t y,
                                int64_t velocity, int64_t viewport_h, int64_t keyboard,
                                int64_t peek, int64_t top, bool dismiss) {
    int64_t kind = am_prim_state_kind(s), h = extent(viewport_h), kb = min2(h, extent(keyboard));
    if (e == AM_PRIM_OPEN) return gesture(0, am_prim_sheet_anchor(0, h, kb, peek, top));
    if (kind >= 3) return gesture(3, h);
    int64_t anchor = am_prim_sheet_anchor(kind, h, kb, peek, top);
    int64_t low = am_prim_sheet_anchor(2, h, kb, peek, top), high = h - kb;
    if (e == AM_PRIM_DRAG) return gesture(kind, clamp(y, low, high));
    if (e == AM_PRIM_CANCEL || e == AM_PRIM_INSETS) return gesture(kind, anchor);
    if (e != AM_PRIM_RELEASE) return s;
    int64_t v = clamp(velocity, -INT32_MAX, INT32_MAX);
    int64_t projected = clamp(clamp(y, low, high) + v * 180 / 1000, low, high);
    int64_t best = kind, dist = distance(projected, anchor);
    for (int64_t i = 0; i < (dismiss && kb == 0 ? 4 : 3); ++i) {
        int64_t d = distance(projected, am_prim_sheet_anchor(i, h, kb, peek, top));
        if (d < dist) { best = i; dist = d; }
    }
    return gesture(best, am_prim_sheet_anchor(best, h, kb, peek, top));
}

AmPrimGesture am_prim_swipe_step(AmPrimGesture s, AmPrimEvent e, int64_t travel,
                                int64_t row_width, int64_t action_width) {
    int64_t phase = am_prim_state_kind(s), w = max2(1, extent(row_width));
    int64_t a = clamp(action_width, 1, w), d = clamp(travel, 0, w);
    if (e == AM_PRIM_RESET) return 0;
    if (phase == 3) return s;
    if (e == AM_PRIM_DRAG) return gesture(1, d);
    if (e == AM_PRIM_RELEASE && phase == 1) {
        if (d >= max2(a, (w + 1) / 2)) return gesture(3, w);
        return d >= (a + 1) / 2 ? gesture(2, a) : gesture(4, 0);
    }
    if (e == AM_PRIM_CANCEL && (phase == 1 || phase == 2)) return gesture(4, 0);
    return e == AM_PRIM_SETTLED && phase == 4 ? 0 : s;
}

/* SIZE_MAX denotes an absent hard break. All other fields are byte positions or bounded metrics. */
typedef struct { int64_t end, width, height; size_t next, hard; } Fit;

static size_t skip_spaces(const AmPrimCluster *cs, size_t i, size_t n) {
    while (i < n && cs[i].kind == AM_PRIM_SPACE) ++i;
    return i;
}

static Fit fit_line(const AmPrimCluster *cs, size_t i, size_t n, int64_t limit, Fit fit) {
    int64_t raw = 0, height = 0;
    bool seen = false, has_checkpoint = false;
    Fit checkpoint = fit;
    for (; i < n; ++i) {
        AmPrimCluster c = cs[i];
        int64_t w = raw + c.width;
        height = max2(height, c.height);
        if (seen && c.break_before) {
            checkpoint = fit;
            checkpoint.next = i;
            has_checkpoint = true;
        }
        if (c.kind == AM_PRIM_BREAK) {
            if (!seen) fit.height = height;
            fit.next = i + 1;
            fit.hard = i;
            return fit;
        }
        if (seen && w > limit) {
            if (c.kind == AM_PRIM_SPACE) {
                fit.next = skip_spaces(cs, i, n);
                if (fit.next < n && cs[fit.next].kind == AM_PRIM_BREAK) fit.hard = fit.next++;
                return fit;
            }
            if (has_checkpoint) return checkpoint;
            fit.next = i;
            return fit;
        }
        raw = min2(w, limit);
        if (c.kind != AM_PRIM_SPACE) fit = (Fit){c.end, raw, height, i + 1, SIZE_MAX};
        seen = true;
    }
    fit.next = n;
    return fit;
}

static Fit ellipsis_fit(const AmPrimCluster *cs, size_t i, size_t n, int64_t end, int64_t limit, Fit fit) {
    int64_t w = 0, h = 0;
    for (; i < n && cs[i].end <= end && cs[i].kind != AM_PRIM_BREAK; ++i) {
        w += cs[i].width;
        if (w > limit) break;
        h = max2(h, cs[i].height);
        if (cs[i].kind == AM_PRIM_CONTENT) fit = (Fit){cs[i].end, w, h, 0, SIZE_MAX};
    }
    return fit;
}

static bool append_line(AmPrimLine *lines, size_t cap, AmPrimMeasure *m, AmPrimLine line) {
    if (m->line_count == cap) return false;
    lines[m->line_count++] = line;
    m->width = max2(m->width, line.width);
    m->height += line.height;
    return true;
}

static bool valid_clusters(const AmPrimCluster *cs, size_t n) {
    int64_t pos = 0;
    if (n > TEXT_LIMIT || (n > 0 && !cs)) return false;
    for (size_t i = 0; i < n; ++i) {
        AmPrimCluster c = cs[i];
        if (c.start != pos || c.end <= pos || c.end > TEXT_LIMIT || c.width < 0 || c.width > INT32_MAX ||
            c.height < 0 || c.height > INT32_MAX || c.ellipsis_width < 0 || c.ellipsis_width > INT32_MAX ||
            (c.kind != AM_PRIM_CONTENT && c.kind != AM_PRIM_SPACE && c.kind != AM_PRIM_BREAK)) return false;
        pos = c.end;
    }
    return true;
}

bool am_prim_measure_clusters(const AmPrimCluster *cs, size_t n, int64_t width,
                              int64_t max_lines, AmPrimLine *lines, size_t cap, AmPrimMeasure *out) {
    if (!out || (cap > 0 && !lines) || !valid_clusters(cs, n)) return false;
    int64_t limit = extent(width);
    AmPrimMeasure m = {0, 0, 0, false};
    for (size_t i = 0; i < n;) {
        size_t head = skip_spaces(cs, i, n);
        AmPrimCluster c = cs[head == n ? i : head];
        Fit fit = fit_line(cs, head, n, limit, (Fit){c.start, 0, c.height, n, SIZE_MAX});
        bool cut = (int64_t)m.line_count + 1 == max_lines && (fit.next < n || fit.hard != SIZE_MAX);
        bool ellipsis = cut && c.ellipsis_width <= limit;
        Fit part = ellipsis ? ellipsis_fit(cs, head, n, fit.end, limit - c.ellipsis_width,
                                          (Fit){c.start, 0, 0, n, SIZE_MAX}) : fit;
        AmPrimLine line = {c.start, part.end, part.width, part.height, ellipsis};
        if (ellipsis) { line.width += c.ellipsis_width; line.height = max2(c.height, line.height); }
        if (!append_line(lines, cap, &m, line)) return false;
        if (cut) { m.truncated = true; break; }
        if (fit.next == n && fit.hard != SIZE_MAX) {
            AmPrimCluster tail = cs[fit.hard];
            if (!append_line(lines, cap, &m, (AmPrimLine){tail.end, tail.end, 0, tail.height, false})) return false;
        }
        i = fit.next;
    }
    *out = m;
    return true;
}

/* Stable per-parent merge order. Multiple simultaneously active sibling lists use disjoint work slices. */
static bool first(const AmPrimNode *a, const AmPrimNode *b) {
    return a->z > b->z || (a->z == b->z && a->order <= b->order);
}

static void sort(const AmPrimNode **work, const AmPrimNode **scratch, size_t n) {
    if (n < 2) return;
    size_t mid = n / 2;
    sort(work, scratch, mid);
    sort(work + mid, scratch + mid, n - mid);
    size_t a = 0, b = mid;
    for (size_t i = 0; i < n; ++i)
        scratch[i] = a < mid && (b == n || first(work[a], work[b])) ? work[a++] : work[b++];
    for (size_t i = 0; i < n; ++i) work[i] = scratch[i];
}

typedef struct {
    const AmPrimNode **work, **scratch;
    size_t work_cap, cap, count;
    int64_t *ids;
    AmPrimIssue *issues;
} Audit;

static bool pruned(const AmPrimNode *n) {
    return (n->flags & (AM_PRIM_HIDDEN | AM_PRIM_DISABLED)) != 0;
}

static bool prepare(Audit *a, const AmPrimNode *n, size_t start, unsigned depth) {
    if (!n || depth > 256 || start > a->work_cap || n->child_count > a->work_cap - start) return false;
    if (n->child_count == 0) return true;
    if (!n->children || !a->work || !a->scratch) return false;
    for (size_t i = 0; i < n->child_count; ++i) a->work[start + i] = &n->children[i];
    sort(a->work + start, a->scratch + start, n->child_count);
    return true;
}

static bool find_trap(Audit *a, const AmPrimNode *n, size_t start, unsigned depth, const AmPrimNode **trap) {
    if (pruned(n)) return true;
    if (!prepare(a, n, start, depth)) return false;
    for (size_t i = 0; i < n->child_count; ++i) {
        if (!find_trap(a, a->work[start + i], start + n->child_count, depth + 1, trap)) return false;
        if (*trap) return true;
    }
    if (n->flags & AM_PRIM_TRAP) *trap = n;
    return true;
}

static bool focus(Audit *a, const AmPrimNode *n, size_t start, unsigned depth) {
    if (pruned(n)) return true;
    if (!prepare(a, n, start, depth)) return false;
    if ((n->flags & (AM_PRIM_FOCUSABLE | AM_PRIM_INTERACTIVE)) ||
        n->role == AM_PRIM_HEADING || n->role == AM_PRIM_CONTROL) {
        if (a->count == a->cap) return false;
        a->ids[a->count++] = n->id;
    }
    for (size_t i = 0; i < n->child_count; ++i)
        if (!focus(a, a->work[start + i], start + n->child_count, depth + 1)) return false;
    return true;
}

bool am_prim_focus_order(const AmPrimNode *root, const AmPrimNode **work, const AmPrimNode **scratch,
                         size_t work_cap, int64_t *ids, size_t cap, size_t *count) {
    if (!root || !count || (cap > 0 && !ids)) return false;
    Audit a = {work, scratch, work_cap, cap, 0, ids, NULL};
    const AmPrimNode *trap = NULL;
    if (!find_trap(&a, root, 0, 1, &trap) || !focus(&a, trap ? trap : root, 0, 1)) return false;
    *count = a.count;
    return true;
}

static bool issue(Audit *a, int64_t id, AmPrimIssueCode code) {
    if (a->count == a->cap) return false;
    a->issues[a->count++] = (AmPrimIssue){id, code};
    return true;
}

static bool lint(Audit *a, const AmPrimNode *n, size_t start, unsigned depth, int64_t *level) {
    if (pruned(n)) return true;
    if (!prepare(a, n, start, depth)) return false;
    bool modal = (n->flags & AM_PRIM_MODAL) != 0;
    bool control = n->role == AM_PRIM_CONTROL || (n->flags & AM_PRIM_INTERACTIVE);
    if (control && ((!n->has_label && !issue(a, n->id, AM_PRIM_MISSING_LABEL)) ||
                    ((n->w < 704 || n->h < 704) && !issue(a, n->id, AM_PRIM_SMALL_TARGET)))) return false;
    if (((control && n->role != AM_PRIM_CONTROL) || (modal && n->role != AM_PRIM_DIALOG)) &&
        !issue(a, n->id, AM_PRIM_MISSING_ROLE)) return false;
    if (modal && !(n->flags & AM_PRIM_TRAP) && !issue(a, n->id, AM_PRIM_MODAL_NO_TRAP)) return false;
    int64_t prev = modal ? 0 : *level, rank = n->heading_level;
    bool heading = n->role == AM_PRIM_HEADING, valid = heading && rank >= 1 && rank <= 6;
    if ((heading || rank != 0) && (!valid || rank > prev + 1) && !issue(a, n->id, AM_PRIM_HEADING_HIERARCHY))
        return false;
    int64_t next = valid ? rank : prev;
    for (size_t i = 0; i < n->child_count; ++i)
        if (!lint(a, a->work[start + i], start + n->child_count, depth + 1, &next)) return false;
    if (!modal) *level = next;
    return true;
}

bool am_prim_lint_a11y(const AmPrimNode *root, const AmPrimNode **work, const AmPrimNode **scratch,
                       size_t work_cap, AmPrimIssue *issues, size_t cap, size_t *count) {
    if (!root || !count || (cap > 0 && !issues)) return false;
    Audit a = {work, scratch, work_cap, cap, 0, NULL, issues};
    int64_t level = 0;
    if (!lint(&a, root, 0, 1, &level)) return false;
    if (level == 0 && !pruned(root) && !(root->flags & AM_PRIM_MODAL) &&
        !issue(&a, root->id, AM_PRIM_MISSING_HEADING)) return false;
    *count = a.count;
    return true;
}
