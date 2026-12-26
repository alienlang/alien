/* C ABI of the sticky-header and gesture leaves in lib/touch/am_core_leaf_s.aln. */
#include "am_primitives.h"

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_core_leaf_s requires a little-endian target"
#endif
#pragma GCC visibility push(hidden)
int64_t am_core_s_prim_sticky(const int64_t *xs, int64_t n, int64_t y, int64_t *out_pinned);
int64_t am_core_s_prim_pull(int64_t s, int64_t e, int64_t drag);
int64_t am_core_s_prim_anchor(int64_t detent, int64_t viewport, int64_t kb, int64_t peek, int64_t top);
int64_t am_core_s_prim_sheet(int64_t s, int64_t e, int64_t y, int64_t velocity, int64_t viewport, int64_t kb,
                             int64_t peek, int64_t top, int64_t dismiss);
int64_t am_core_s_prim_swipe(int64_t s, int64_t e, int64_t travel, int64_t row, int64_t action);
#pragma GCC visibility pop
_Static_assert(AM_PRIM_DRAG == 0 && AM_PRIM_RELEASE == 1 && AM_PRIM_CANCEL == 2 && AM_PRIM_FINISH == 3 &&
               AM_PRIM_SETTLED == 4 && AM_PRIM_OPEN == 5 && AM_PRIM_INSETS == 6 && AM_PRIM_RESET == 7, "AmPrimEvent codes");

#ifndef __wasm__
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

AmPrimGesture am_prim_pull_step(AmPrimGesture s, AmPrimEvent e, int64_t drag) {
    return am_core_s_prim_pull(s, e, drag);
}

int64_t am_prim_sheet_anchor(int64_t detent, int64_t viewport, int64_t kb, int64_t peek, int64_t top) {
    return am_core_s_prim_anchor(detent, viewport, kb, peek, top);
}

AmPrimGesture am_prim_sheet_step(AmPrimGesture s, AmPrimEvent e, int64_t y, int64_t velocity, int64_t viewport,
                                 int64_t kb, int64_t peek, int64_t top, bool dismiss) {
    return am_core_s_prim_sheet(s, e, y, velocity, viewport, kb, peek, top, dismiss);
}

AmPrimGesture am_prim_swipe_step(AmPrimGesture s, AmPrimEvent e, int64_t travel, int64_t row, int64_t action) {
    return am_core_s_prim_swipe(s, e, travel, row, action);
}
