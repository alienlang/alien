#include "am_primitives.h"

static int64_t min2(int64_t a, int64_t b) { return a < b ? a : b; }
static int64_t max2(int64_t a, int64_t b) { return a > b ? a : b; }
static int64_t clamp(int64_t x, int64_t lo, int64_t hi) { return min2(hi, max2(lo, x)); }
static int64_t extent(int64_t x) { return clamp(x, 0, INT32_MAX); }

#ifndef __wasm__
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_core_leaf_s requires a little-endian target"
#endif
#if defined(__GNUC__) || defined(__clang__)
__attribute__((visibility("hidden")))
#endif
extern int64_t am_core_s_prim_sticky(const int64_t *xs, int64_t n, int64_t y, int64_t *out_pinned);
#define AM_TY(S, f, T) _Generic(((S *)0)->f, T: 1, default: 0)
_Static_assert(sizeof(AmPrimSection) == 24U && offsetof(AmPrimSection, id) == 0U &&
               offsetof(AmPrimSection, top) == 8U && offsetof(AmPrimSection, height) == 16U &&
               sizeof(AmPrimPinned) == 16U && offsetof(AmPrimPinned, id) == 0U &&
               offsetof(AmPrimPinned, y) == 8U && INT32_MAX == 2147483647 &&
               AM_TY(AmPrimSection, id, int64_t) && AM_TY(AmPrimSection, top, int64_t) &&
               AM_TY(AmPrimSection, height, int64_t) && AM_TY(AmPrimPinned, id, int64_t) &&
               AM_TY(AmPrimPinned, y, int64_t), "AmPrimSection/Pinned ABI drift");
#undef AM_TY

bool am_prim_sticky_header(const AmPrimSection *xs, size_t n, int64_t y, AmPrimPinned *out) {
    if (n > (size_t)INT64_MAX) return false;
    return am_core_s_prim_sticky((const int64_t *)(const void *)xs, (int64_t)n, y, (int64_t *)(void *)out) != 0;
}
#endif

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
