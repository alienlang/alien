/* Minimal freestanding C11 bridge companion to lib/touch/primitives.aln (sticky header
 * and gesture reducers only; grid, masonry, text measure, and a11y live in Pure Alien). */
#ifndef AM_PRIMITIVES_H
#define AM_PRIMITIVES_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct { int64_t id, top, height; } AmPrimSection;
typedef struct { int64_t id, y; } AmPrimPinned;
#ifndef __wasm__
bool am_prim_sticky_header(const AmPrimSection *sections, size_t count, int64_t y, AmPrimPinned *out);
#endif

typedef enum {
    AM_PRIM_DRAG, AM_PRIM_RELEASE, AM_PRIM_CANCEL, AM_PRIM_FINISH, AM_PRIM_SETTLED,
    AM_PRIM_OPEN, AM_PRIM_INSETS, AM_PRIM_RESET
} AmPrimEvent;
/* A nonnegative immediate: low three bits are the phase, upper bits the Q4 offset. */
typedef int64_t AmPrimGesture;
int64_t am_prim_state_kind(AmPrimGesture state);
int64_t am_prim_state_offset(AmPrimGesture state);
AmPrimGesture am_prim_pull_step(AmPrimGesture state, AmPrimEvent event, int64_t drag);
int64_t am_prim_sheet_anchor(int64_t detent, int64_t viewport, int64_t keyboard, int64_t peek, int64_t top);
AmPrimGesture am_prim_sheet_step(AmPrimGesture state, AmPrimEvent event, int64_t y,
                                int64_t velocity, int64_t viewport, int64_t keyboard,
                                int64_t peek, int64_t top, bool dismiss);
AmPrimGesture am_prim_swipe_step(AmPrimGesture state, AmPrimEvent event, int64_t travel,
                                int64_t row_width, int64_t action_width);
#endif
